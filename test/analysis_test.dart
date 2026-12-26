import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/analysis.dart';

Float32List _sine(double ampDb, int n, int sr, double hz) {
  final amp = math.pow(10, ampDb / 20).toDouble();
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    out[i] = amp * math.sin(2 * math.pi * hz * i / sr);
  }
  return out;
}

void main() {
  const sr = 44100;

  test('a -20 dBFS 1 kHz sine measures about -23 LUFS (BS.1770)', () {
    final l = _sine(-20, sr * 2, sr, 1000);
    final a = Analyzer.analyze(l, l, sr);
    expect(a.lufs, closeTo(-23.0, 1.0));
    expect(a.peakDb, closeTo(-20.0, 0.2));
    expect(a.rmsDb, closeTo(-23.0, 0.3));
    expect(a.crestDb, closeTo(3.0, 0.4));
  });

  test('measurement is repeatable: same input, same numbers', () {
    final l = _sine(-12, sr, sr, 220);
    final a = Analyzer.analyze(l, l, sr);
    final b = Analyzer.analyze(l, l, sr);
    expect(a.lufs, b.lufs);
    expect(a.truePeakDb, b.truePeakDb);
    expect(a.bandDb, b.bandDb);
  });

  test('clipping is detected and reported', () {
    final l = Float32List(sr);
    for (var i = 0; i < l.length; i++) {
      l[i] = i.isEven ? 1.0 : -1.0;
    }
    final a = Analyzer.analyze(l, l, sr);
    expect(a.clippingSamples, greaterThan(0));
    expect(a.clips, isTrue);
  });

  test('silence never produces NaN or a fake number', () {
    final a = Analyzer.analyze(Float32List(sr), Float32List(sr), sr);
    expect(a.lufs, -120);
    expect(a.peakDb, -120);
    expect(a.bandDb.every((double v) => v.isFinite), isTrue);
  });

  test('a mono signal reports near-zero stereo width', () {
    final l = _sine(-10, sr, sr, 440);
    final a = Analyzer.analyze(l, l, sr);
    expect(a.stereoWidth, lessThan(0.01));
  });

  test('band levels put a 2 kHz tone in the upper-mid bands', () {
    final l = _sine(-12, sr, sr, 2000);
    final a = Analyzer.analyze(l, l, sr);
    var best = 0;
    for (var i = 1; i < a.bandDb.length; i++) {
      if (a.bandDb[i] > a.bandDb[best]) best = i;
    }
    expect(best, inInclusiveRange(4, 6));
  });
}
