import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/dsp.dart';
import 'package:maestro/audio/kit_synth.dart';
import 'package:maestro/audio/wav_io.dart';

void main() {
  performanceFxTests();
  reverseWavTests();
  const sr = 44100;

  group('DSP primitives', () {
    test('every generated drum sound is finite, click-free and peak-safe', () {
      for (final kit in KitLibrary.all) {
        for (final id in drumSoundIds) {
          final recipe = kit.drums[id]!;
          final buf = renderDrum(recipe, sr);
          expect(
            buf.length,
            greaterThan(sr ~/ 20),
            reason: '${kit.id}/$id too short',
          );
          expect(
            hasNonFinite(buf),
            isFalse,
            reason: '${kit.id}/$id has NaN/Inf',
          );
          final peak = peakOf(buf);
          expect(peak, lessThanOrEqualTo(0.96), reason: '${kit.id}/$id clips');
          expect(peak, greaterThan(0.2), reason: '${kit.id}/$id is silent');
          expect(
            rmsOf(buf),
            greaterThan(0.001),
            reason: '${kit.id}/$id is too quiet',
          );
          // Edge fades: first and last sample must be near zero (no click).
          expect(
            buf.first.abs(),
            lessThan(0.02),
            reason: '${kit.id}/$id start click',
          );
          expect(
            buf.last.abs(),
            lessThan(0.02),
            reason: '${kit.id}/$id end click',
          );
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

void performanceFxTests() {
  test('reverse plays the buffer backwards exactly', () {
    final x = Float32List.fromList(<double>[1, 2, 3, 4, 5]);
    final r = reverseSamples(x);
    expect(r.toList(), <double>[5, 4, 3, 2, 1]);
    expect(reverseSamples(r).toList(), x.toList());
    expect(reverseSamples(Float32List(0)).length, 0);
  });

  test('tape stop ramps down to a stop without a jump to silence', () {
    final ramp = tapeStopRamp(16);
    expect(ramp.length, 16);
    expect(ramp.first, lessThan(1.0));
    expect(ramp.last, closeTo(0.05, 1e-9));
    for (var i = 1; i < ramp.length; i++) {
      expect(
        ramp[i],
        lessThanOrEqualTo(ramp[i - 1]),
        reason: 'the speed must only fall',
      );
    }
    expect(tapeStopRamp(0), <double>[0.05]);
  });

  test('stutter repeats land on the step grid', () {
    expect(stutterTimesMs(125, 3), <int>[125, 250, 375]);
    expect(stutterTimesMs(62, 4), <int>[62, 124, 186, 248]);
    expect(stutterTimesMs(100, 0), isEmpty);
  });
}

void reverseWavTests() {
  test('a generated wav reverses sample for sample', () {
    final src = Float32List.fromList(<double>[0.1, 0.2, -0.3, 0.4, 0.5]);
    final wav = wavMono(src, 44100);
    final rev = reverseWav16Mono(wav);
    expect(rev.length, wav.length);
    final dir = Directory.systemTemp.createTempSync('maestro_rev');
    final f = File('${dir.path}/rev.wav')..writeAsBytesSync(rev);
    final back = readWavMono(f.path);
    expect(back.sampleRate, 44100);
    expect(back.samples.length, src.length);
    for (var i = 0; i < src.length; i++) {
      expect(back.samples[i], closeTo(src[src.length - 1 - i], 0.0001));
    }
    dir.deleteSync(recursive: true);
  });

  test('a non 16 bit mono wav is left untouched', () {
    final junk = Uint8List.fromList(List<int>.generate(64, (int i) => i));
    expect(reverseWav16Mono(junk), junk);
  });
}
