import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/model/pattern.dart';

void main() {
  test('starter pattern has audible content on the grid', () {
    final p = Pattern.starter();
    expect(p.tracks.length, 10);
    final kick = p.trackById('kick')!;
    expect(kick.steps.where((s) => s > 0).length, greaterThan(0));
    expect(p.trackById('bass')!.notes, isNotEmpty);
  });

  test('json round trip keeps every edit', () {
    final p = Pattern.starter(name: 'تجربة');
    p.bpm = 123;
    p.swing = 0.2;
    p.resize(2, 32);
    p.trackById('hat')!.steps[9] = 0.4;
    p.trackById('lead')!.notes.add(Note(step: 5, midi: 40));
    final back = Pattern.fromJson(p.toJson());
    expect(back.name, 'تجربة');
    expect(back.bpm, 123);
    expect(back.swing, 0.2);
    expect(back.totalSteps, 64);
    expect(back.trackById('hat')!.steps[9], 0.4);
    expect(back.trackById('lead')!.notes.single.midi, 40);
  });

  test('resize keeps drum lanes and drops notes past the end', () {
    final p = Pattern.starter();
    p.trackById('bass')!.notes.add(Note(step: 60, midi: 36));
    p.resize(1, 16);
    expect(p.totalSteps, 16);
    expect(p.trackById('kick')!.steps.length, 16);
    expect(p.trackById('bass')!.notes.any((n) => n.step >= 16), isFalse);
  });

  test('clamps protect the audio engine from bad values', () {
    expect(clampBpm(1000), 220);
    expect(clampBpm(1), 40);
    expect(clampSwing(5), 0.6);
    expect(clampGain(-2), 0);
    expect(clampPan(9), 1);
  });

  test('changing bars up and down repeatedly never breaks the lanes', () {
    final p = Pattern.starter();
    for (final bars in <int>[4, 1, 3, 2]) {
      p.resize(bars, 16);
      expect(p.trackById('kick')!.steps.length, p.totalSteps);
      expect(p.trackById('hat')!.steps.length, p.totalSteps);
    }
    p.resize(1, 32);
    expect(p.totalSteps, 32);
    expect(p.trackById('snare')!.steps.length, 32);
  });
}
