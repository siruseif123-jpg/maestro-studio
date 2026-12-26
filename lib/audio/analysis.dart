import 'dart:math' as math;
import 'dart:typed_data';

/// Real, repeatable measurements of a mix.
///
/// Every number here is computed from the samples: nothing is estimated from a
/// guess and the same input always gives the same output. The auto mix/master
/// rules read these numbers and every decision they make is shown with the
/// value it was based on.
class MixAnalysis {
  const MixAnalysis({
    required this.peakDb,
    required this.truePeakDb,
    required this.rmsDb,
    required this.lufs,
    required this.crestDb,
    required this.bandDb,
    required this.stereoWidth,
    required this.clippingSamples,
    required this.dcOffset,
    required this.seconds,
  });

  final double peakDb;
  final double truePeakDb;
  final double rmsDb;
  final double lufs;
  final double crestDb;

  /// 8 bands: 20-60, 60-120, 120-250, 250-500, 500-1k, 1-2k, 2-4k, 4-16k Hz.
  final List<double> bandDb;
  final double stereoWidth;
  final int clippingSamples;
  final double dcOffset;
  final double seconds;

  bool get clips => clippingSamples > 0 || truePeakDb > -0.1;

  static const List<String> bandNames = <String>[
    'ساب',
    'باس',
    'لو ميد',
    'ميد',
    'هاي ميد',
    'بريزنس',
    'هاي',
    'إير',
  ];

  static const List<double> bandEdges = <double>[
    20,
    60,
    120,
    250,
    500,
    1000,
    2000,
    4000,
    16000,
  ];

  Map<String, dynamic> toJson() => <String, dynamic>{
        'peakDb': peakDb,
        'truePeakDb': truePeakDb,
        'rmsDb': rmsDb,
        'lufs': lufs,
        'crestDb': crestDb,
        'bandDb': bandDb,
        'stereoWidth': stereoWidth,
        'clippingSamples': clippingSamples,
        'dcOffset': dcOffset,
        'seconds': seconds,
      };
}

class Analyzer {
  /// [left] and [right] must have the same length.
  static MixAnalysis analyze(
    Float32List left,
    Float32List right,
    int sampleRate,
  ) {
    final n = math.min(left.length, right.length);
    if (n == 0) {
      return const MixAnalysis(
        peakDb: -120,
        truePeakDb: -120,
        rmsDb: -120,
        lufs: -120,
        crestDb: 0,
        bandDb: <double>[-120, -120, -120, -120, -120, -120, -120, -120],
        stereoWidth: 0,
        clippingSamples: 0,
        dcOffset: 0,
        seconds: 0,
      );
    }

    var peak = 0.0;
    var sumSq = 0.0;
    var dc = 0.0;
    var clipping = 0;
    var sideSq = 0.0;
    var midSq = 0.0;
    final mono = Float32List(n);
    for (var i = 0; i < n; i++) {
      final l = left[i];
      final r = right[i];
      mono[i] = (l + r) * 0.5;
      final a = math.max(l.abs(), r.abs());
      if (a > peak) peak = a;
      if (a >= 0.999) clipping++;
      final m = (l + r) * 0.5;
      final s = (l - r) * 0.5;
      midSq += m * m;
      sideSq += s * s;
      sumSq += mono[i] * mono[i];
      dc += mono[i];
    }

    final rms = math.sqrt(sumSq / n);
    final mid = math.sqrt(midSq / n);
    final side = math.sqrt(sideSq / n);

    return MixAnalysis(
      peakDb: toDb(peak),
      truePeakDb: toDb(truePeak(left, right)),
      rmsDb: toDb(rms),
      lufs: integratedLoudness(mono, sampleRate),
      crestDb: toDb(peak) - toDb(rms),
      bandDb: bandLevels(mono, sampleRate),
      stereoWidth: mid <= 1e-9 ? 0 : (side / mid).clamp(0.0, 2.0).toDouble(),
      clippingSamples: clipping,
      dcOffset: dc / n,
      seconds: n / sampleRate,
    );
  }

  static double toDb(double linear) =>
      linear <= 1e-9 ? -120.0 : 20 * math.log(linear) / math.ln10;

  /// Inter-sample peak estimate: cubic (Catmull-Rom) interpolation at 4x,
  /// which is the standard way to catch peaks that sit between samples.
  static double truePeak(Float32List left, Float32List right) {
    final n = math.min(left.length, right.length);
    var peak = 0.0;
    double cubic(Float32List x, int i) {
      final i0 = (i - 1).clamp(0, n - 1);
      final i1 = i.clamp(0, n - 1);
      final i2 = (i + 1).clamp(0, n - 1);
      final i3 = (i + 2).clamp(0, n - 1);
      final p0 = x[i0];
      final p1 = x[i1];
      final p2 = x[i2];
      final p3 = x[i3];
      var best = 0.0;
      for (var k = 1; k < 4; k++) {
        final t = k / 4.0;
        final a = -0.5 * p0 + 1.5 * p1 - 1.5 * p2 + 0.5 * p3;
        final b = p0 - 2.5 * p1 + 2.0 * p2 - 0.5 * p3;
        final c = -0.5 * p0 + 0.5 * p2;
        final v = ((a * t + b) * t + c) * t + p1;
        if (v.abs() > best) best = v.abs();
      }
      return best;
    }

    for (var i = 0; i < n; i++) {
      final a = math.max(left[i].abs(), right[i].abs());
      if (a > peak) peak = a;
      final bl = cubic(left, i);
      final br = cubic(right, i);
      if (bl > peak) peak = bl;
      if (br > peak) peak = br;
    }
    return peak;
  }

  /// ITU-R BS.1770 style integrated loudness: K-weighting, 400 ms blocks with
  /// 75% overlap, absolute -70 LUFS gate, relative -10 LU gate.
  static double integratedLoudness(Float32List mono, int sampleRate) {
    final k = _KWeighting(sampleRate);
    final weighted = Float32List(mono.length);
    for (var i = 0; i < mono.length; i++) {
      weighted[i] = k.process(mono[i]);
    }
    final block = (sampleRate * 0.4).round();
    final hop = (block * 0.25).round();
    if (block <= 0 || weighted.length < block) {
      return _blockLoudness(weighted);
    }
    final blocks = <double>[];
    for (var start = 0; start + block <= weighted.length; start += hop) {
      var sum = 0.0;
      for (var i = start; i < start + block; i++) {
        sum += weighted[i] * weighted[i];
      }
      blocks.add(_blockLoudness(weighted.sublist(start, start + block)));
      assert(sum >= 0);
    }
    if (blocks.isEmpty) return -120;
    final gated = blocks.where((double v) => v > -70).toList();
    if (gated.isEmpty) return -120;
    final mean = _energyMean(gated);
    final relative = mean - 10;
    final loud = gated.where((double v) => v > relative).toList();
    return loud.isEmpty ? mean : _energyMean(loud);
  }

  static double _blockLoudness(Float32List block) {
    if (block.isEmpty) return -120;
    var sum = 0.0;
    for (final v in block) {
      sum += v * v;
    }
    final ms = sum / block.length;
    return ms <= 1e-12 ? -120 : -0.691 + 10 * math.log(ms) / math.ln10;
  }

  static double _energyMean(List<double> loudnessDb) {
    var sum = 0.0;
    for (final v in loudnessDb) {
      sum += math.pow(10, (v + 0.691) / 10).toDouble();
    }
    final ms = sum / loudnessDb.length;
    return ms <= 1e-12 ? -120 : -0.691 + 10 * math.log(ms) / math.ln10;
  }

  /// Band levels in dB using a real FFT over up to 8 windows of 4096 samples.
  static List<double> bandLevels(Float32List mono, int sampleRate) {
    const fftSize = 4096;
    if (mono.length < fftSize) {
      return List<double>.filled(8, -120);
    }
    final windows = math.min(8, mono.length ~/ fftSize);
    final acc = List<double>.filled(fftSize ~/ 2, 0);
    for (var w = 0; w < windows; w++) {
      final start = (mono.length - fftSize) * w ~/ math.max(1, windows - 1);
      final re = Float64List(fftSize);
      final im = Float64List(fftSize);
      for (var i = 0; i < fftSize; i++) {
        // Hann window keeps the band numbers stable across windows.
        final wnd = 0.5 - 0.5 * math.cos(2 * math.pi * i / (fftSize - 1));
        re[i] = mono[start + i] * wnd;
      }
      _fft(re, im);
      for (var i = 0; i < fftSize ~/ 2; i++) {
        acc[i] += re[i] * re[i] + im[i] * im[i];
      }
    }
    final binHz = sampleRate / fftSize;
    final out = <double>[];
    for (var b = 0; b < 8; b++) {
      final lo = MixAnalysis.bandEdges[b];
      final hi = MixAnalysis.bandEdges[b + 1];
      var energy = 0.0;
      var count = 0;
      for (var i = 0; i < acc.length; i++) {
        final hz = i * binHz;
        if (hz < lo) continue;
        if (hz >= hi) break;
        energy += acc[i];
        count++;
      }
      if (count == 0) {
        out.add(-120);
      } else {
        final amp = math.sqrt(energy / count) / (fftSize / 4);
        out.add(toDb(amp));
      }
    }
    return out;
  }

  static void _fft(Float64List re, Float64List im) {
    final n = re.length;
    var j = 0;
    for (var i = 0; i < n; i++) {
      if (i < j) {
        final tr = re[i];
        re[i] = re[j];
        re[j] = tr;
        final ti = im[i];
        im[i] = im[j];
        im[j] = ti;
      }
      var m = n >> 1;
      while (m >= 1 && j >= m) {
        j -= m;
        m >>= 1;
      }
      j += m;
    }
    for (var size = 2; size <= n; size <<= 1) {
      final half = size >> 1;
      final step = -2 * math.pi / size;
      for (var i = 0; i < n; i += size) {
        for (var k = 0; k < half; k++) {
          final ang = step * k;
          final wr = math.cos(ang);
          final wi = math.sin(ang);
          final ur = re[i + k];
          final ui = im[i + k];
          final vr = re[i + k + half] * wr - im[i + k + half] * wi;
          final vi = re[i + k + half] * wi + im[i + k + half] * wr;
          re[i + k] = ur + vr;
          im[i + k] = ui + vi;
          re[i + k + half] = ur - vr;
          im[i + k + half] = ui - vi;
        }
      }
    }
  }
}

/// K-weighting for BS.1770: a high shelf followed by a high-pass, both as
/// biquads with the standard coefficients for the running sample rate.
class _KWeighting {
  _KWeighting(this.sampleRate) {
    _designShelf();
    _designHighPass();
  }

  final int sampleRate;

  double _b0 = 1, _b1 = 0, _b2 = 0, _a1 = 0, _a2 = 0;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  void _designShelf() {
    // Stage 1: +4 dB high shelf around 1.5 kHz.
    final f0 = 1681.974450955533;
    final gainDb = 3.999843853973347;
    final q = 0.7071752369554196;
    final k = math.tan(math.pi * f0 / sampleRate);
    final vh = math.pow(10, gainDb / 20).toDouble();
    final vb = math.pow(vh, 0.4996667741545416).toDouble();
    final a0 = 1 + k / q + k * k;
    _b0 = (vh + vb * k / q + k * k) / a0;
    _b1 = 2 * (k * k - vh) / a0;
    _b2 = (vh - vb * k / q + k * k) / a0;
    _a1 = 2 * (k * k - 1) / a0;
    _a2 = (1 - k / q + k * k) / a0;
  }

  void _designHighPass() {
    // Stage 2: high-pass at 38 Hz (applied on top of the shelf coefficients).
    final f0 = 38.13547087602444;
    final q = 0.5003270373238773;
    final k = math.tan(math.pi * f0 / sampleRate);
    final a0 = 1 + k / q + k * k;
    _hb0 = 1 / a0;
    _hb1 = -2 / a0;
    _hb2 = 1 / a0;
    _ha1 = 2 * (k * k - 1) / a0;
    _ha2 = (1 - k / q + k * k) / a0;
  }

  double _hb0 = 1, _hb1 = 0, _hb2 = 0, _ha1 = 0, _ha2 = 0;
  double _hx1 = 0, _hx2 = 0, _hy1 = 0, _hy2 = 0;

  double process(double x) {
    final y = _b0 * x + _b1 * _x1 + _b2 * _x2 - _a1 * _y1 - _a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    final z = _hb0 * y + _hb1 * _hx1 + _hb2 * _hx2 - _ha1 * _hy1 - _ha2 * _hy2;
    _hx2 = _hx1;
    _hx1 = y;
    _hy2 = _hy1;
    _hy1 = z;
    return z;
  }
}
