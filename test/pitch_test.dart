import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/autotune.dart';
import 'package:maestro/audio/dsp.dart';
import 'package:maestro/audio/pitch.dart';
import 'package:maestro/audio/wav_io.dart';

const int sr = 44100;

Float32List tone(double hz, int n, {double amp = 0.4}) {
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    out[i] = amp * math.sin(2 * math.pi * hz * i / sr);
  }
  return out;
}

double measure(Float32List x) {
  final start = x.length ~/ 3;
  return detectPitch(
        Float32List.sublistView(x, start, start + 4096),
        sampleRate: sr,
      ) ??
      -1;
}

void main() {
  test('pitch detection is accurate on a clean tone', () {
    expect(measure(tone(220, sr)), closeTo(220, 1));
    expect(measure(tone(440, sr)), closeTo(440, 1));
    expect(measure(tone(110, sr)), closeTo(110, 1));
  });

  test('silence and noise report no pitch instead of a fake one', () {
    expect(detectPitch(Float32List(4096), sampleRate: sr), isNull);
    final rnd = math.Random(7);
    final noise = Float32List(4096);
    for (var i = 0; i < noise.length; i++) {
      noise[i] = (rnd.nextDouble() * 2 - 1) * 0.2;
    }
    final p = detectPitch(noise, sampleRate: sr);
    // Either nothing, or at least never a plausible sung note from noise.
    expect(p == null || p < 60 || p > 1100, isTrue);
  });

  test('scale snapping picks the nearest note in the scale', () {
    expect(snapToScale(440, 60, kMajorScale), 69); // A4 stays A4
    expect(snapToScale(311.13, 60, kMajorScale), 64); // Eb4 -> E4
    expect(snapToScale(311.13, 60, kChromaticScale), 63); // Eb4 stays Eb4
    expect(noteName(69), 'A4');
  });

  test('autotune pulls a 40 cent sharp A3 back to A3', () {
    final sharp = 220.0 * math.pow(2, 40 / 1200).toDouble();
    final input = tone(sharp, sr * 2);
    final result = autotune(input, sampleRate: sr, rootMidi: 57);
    expect(result.hadPitch, isTrue);
    expect(measure(result.samples), closeTo(220.0, 4.0));
    expect(centsBetween(measure(result.samples), 220.0).abs(), lessThan(35));
    expect(result.samples.length, input.length);
  });

  test('autotune with no strength changes nothing', () {
    final input = tone(225.1, sr);
    final result = autotune(input, sampleRate: sr, strength: 0);
    expect(measure(result.samples), closeTo(225.1, 2));
  });

  test('autotune leaves an in-tune note alone', () {
    final input = tone(440, sr);
    final result = autotune(input, sampleRate: sr, rootMidi: 57);
    expect(measure(result.samples), closeTo(440, 4));
  });

  test('wav round trip keeps the samples', () {
    final samples = tone(330, 4410);
    final path = '${Directory.systemTemp.path}/maestro_wav_test.wav';
    File(path).writeAsBytesSync(wavMono(samples, sr));
    final back = readWavMono(path);
    expect(back.sampleRate, sr);
    expect(back.samples.length, samples.length);
    for (var i = 0; i < samples.length; i += 97) {
      expect(back.samples[i], closeTo(samples[i], 0.001));
    }
    File(path).deleteSync();
  });
}
