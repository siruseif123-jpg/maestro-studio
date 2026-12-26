import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/model/effects.dart';
import 'package:maestro/model/pattern.dart';

void main() {
  test('every effect type has metadata, presets and safe defaults', () {
    for (final EffectType type in EffectType.values) {
      final meta = EffectMeta.byType(type);
      expect(meta.params, isNotEmpty, reason: '$type has no params');
      expect(
        EffectPresets.forType(type),
        isNotEmpty,
        reason: '$type has no presets',
      );
      final e = Effect(type: type);
      for (final ParamSpec p in meta.params) {
        final v = e.param(p.key);
        expect(v.isFinite, isTrue);
        expect(v, greaterThanOrEqualTo(p.min));
        expect(v, lessThanOrEqualTo(p.max));
      }
    }
  });

  test('every built-in preset stays inside its parameter ranges', () {
    for (final EffectType type in EffectType.values) {
      final meta = EffectMeta.byType(type);
      final presets = EffectPresets.forType(type);
      expect(presets.length, greaterThanOrEqualTo(2), reason: '$type');
      for (final MapEntry<String, Map<String, double>> entry
          in presets.entries) {
        for (final MapEntry<String, double> kv in entry.value.entries) {
          final ParamSpec spec = meta.params.firstWhere(
            (ParamSpec p) => p.key == kv.key,
          );
          expect(
            kv.value,
            inInclusiveRange(spec.min, spec.max),
            reason: '$type/${entry.key}/${kv.key}',
          );
        }
      }
    }
  });

  test('the plugin set covers the studio list', () {
    // 9 core mix/master plugins plus flanger, harmonizer, doubler, glitch and
    // gross beat.
    expect(EffectType.values.length, greaterThanOrEqualTo(14));
    expect(EffectType.values.toSet().length, EffectType.values.length);
  });

  test('parameters are clamped to the documented range', () {
    final eq = Effect(type: EffectType.eq);
    eq.set('low', 999);
    expect(eq.param('low'), 12);
    eq.set('low', -999);
    expect(eq.param('low'), -12);
  });

  test('db to linear gain is exact at 0 dB and doubles at ~6 dB', () {
    expect(dbToGain(0), closeTo(1.0, 1e-9));
    expect(dbToGain(6), closeTo(1.9953, 1e-3));
    expect(dbToGain(-6), closeTo(0.5012, 1e-3));
  });

  test('chain JSON round trip keeps order, state and params', () {
    final chain = EffectChain();
    chain.add(EffectType.eq);
    chain.add(EffectType.reverb);
    chain.effects[0].set('high', 3.5);
    chain.effects[1].enabled = false;
    final back = EffectChain.fromJson(chain.toJson());
    expect(back.effects.length, 2);
    expect(back.effects[0].type, EffectType.eq);
    expect(back.effects[0].param('high'), 3.5);
    expect(back.effects[1].type, EffectType.reverb);
    expect(back.effects[1].enabled, isFalse);
  });

  test('chain move and remove stay in bounds', () {
    final chain = EffectChain();
    chain.add(EffectType.eq);
    chain.add(EffectType.delay);
    chain.add(EffectType.limiter);
    chain.move(0, 2);
    expect(chain.effects.last.type, EffectType.eq);
    chain.move(2, 99);
    expect(chain.effects.length, 3);
    chain.removeAt(99);
    expect(chain.effects.length, 3);
    chain.removeAt(0);
    expect(chain.effects.length, 2);
  });

  test('a track chain and the master chain survive project JSON', () {
    final p = Pattern.starter();
    p.trackById('kick')!.chain.add(EffectType.saturation);
    p.trackById('kick')!.chain.effects.first.set('amount', 0.5);
    p.masterChain.add(EffectType.eq);
    final back = Pattern.fromJson(p.toJson());
    expect(
      back.trackById('kick')!.chain.effects.single.type,
      EffectType.saturation,
    );
    expect(back.trackById('kick')!.chain.effects.single.param('amount'), 0.5);
    expect(
      back.masterChain.effects.any((Effect e) => e.type == EffectType.eq),
      isTrue,
    );
  });

  test('the default master chain always ends with a limiter', () {
    final p = Pattern.starter();
    expect(p.masterChain.effects.last.type, EffectType.limiter);
  });
}
