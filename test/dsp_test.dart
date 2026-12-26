import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/dsp.dart';
import 'package:maestro/audio/kit_synth.dart';

void main() {
  const sr = 44100;

  group('DSP primitives', () {
    test('every generated drum sound is finite, click-free and peak-safe', () {
      for (final kit in KitLibrary.all) {
        for (final id in drumSoundIds) {
          final recipe = kit.drums[id]!;
          final buf = renderDrum(recipe, sr);
          expect(buf.length, greaterThan(sr ~/ 20), reason: '${kit.id}/$id too short');
          expect(hasNonFinite(buf), isFalse, reason: '${kit.id}/$id has NaN/Inf');
          final peak = peakOf(buf);
          expect(peak, lessThanOrEqualTo(0.96), reason: '${kit.id}/$id clips');
          expect(peak, greaterThan(0.2), reason: '${kit.id}/$id is silent');
          expect(rmsOf(buf), greaterThan(0.001), reason: '${kit.id}/$id is too quiet');
          // Edge fades: first and last sample must be near zero (no click).
          expect(buf.first.abs(), lessThan(0.02), reason: '${kit.id}/$id start click');
          expect(buf.last.abs(), lessThan(0.02), reason: '${kit.id}/$id end click');
        }
      }
    });

    test('DC offset is removed', () {
      final buf = Float32List.fromList(List<double>.generate(1000, (i) => 0.5));
      removeDc(buf);
      final mean = buf.reduce((a, b) => a + b) / buf.length;
      expect(mean.abs(), lessThan(1e-6));
    });

    test('bass and lead notes render cleanly across the range', () {
      for (final midi in <int>[24, 31, 36, 43, 48]) {
        final bass = renderBass(midiToHz(midi), sr);
        final lead = renderLead(midiToHz(midi), sr);
        for (final Float32List buf in <Float32List>[bass, lead]) {
          expect(hasNonFinite(buf), isFalse);
        }
        expect(peakOf(bass), lessThanOrEqualTo(0.95));
        expect(peakOf(lead), lessThanOrEqualTo(0.95));
      }
    });

    test('wav header is valid and matches the data length', () {
      final buf = renderDrum(KitLibrary.trap808.drums['kick']!, sr);
      final wav = wavMono(buf, sr);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      final dataLen = wav.length - 44;
      expect(dataLen, buf.length * 2);
      expect(hasNonFinite(buf), isFalse);
    });

    test('generation is deterministic', () {
      final a = renderDrum(KitLibrary.boombap.drums['snare']!, sr);
      final b = renderDrum(KitLibrary.boombap.drums['snare']!, sr);
      for (var i = 0; i < a.length; i += 97) {
        expect(a[i], b[i]);
      }
    });
  });
}
