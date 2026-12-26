import 'dart:math' as math;
import 'dart:typed_data';

/// Deterministic white noise (xorshift32).
///
/// Every generated drum kit must be identical on every device and on every
/// test run, so nothing in the synth path uses `Random()`.
class Noise {
  int _s;

  Noise(int seed) : _s = (seed == 0 ? 0x9E3779B9 : seed) & 0xFFFFFFFF;

  double next() {
    var x = _s;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _s = x & 0xFFFFFFFF;
    return (_s / 0xFFFFFFFF) * 2.0 - 1.0;
  }
}

/// Transposed-direct-form-II biquad (RBJ cookbook coefficients).
class Biquad {
  double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  Biquad();

  static double _safeFreq(double freq, double sampleRate) {
    final max = sampleRate * 0.45;
    if (freq < 20) return 20;
    if (freq > max) return max;
    return freq;
  }

  void _set(
    double nb0,
    double nb1,
    double nb2,
    double na0,
    double na1,
    double na2,
  ) {
    b0 = nb0 / na0;
    b1 = nb1 / na0;
    b2 = nb2 / na0;
    a1 = na1 / na0;
    a2 = na2 / na0;
  }

  void lowPass(double sampleRate, double freq, double q) {
    final w0 = 2 * math.pi * _safeFreq(freq, sampleRate) / sampleRate;
    final cosw = math.cos(w0);
    final alpha = math.sin(w0) / (2 * math.max(0.05, q));
    _set(
      (1 - cosw) / 2,
      1 - cosw,
      (1 - cosw) / 2,
      1 + alpha,
      -2 * cosw,
      1 - alpha,
    );
  }

  void highPass(double sampleRate, double freq, double q) {
    final w0 = 2 * math.pi * _safeFreq(freq, sampleRate) / sampleRate;
    final cosw = math.cos(w0);
    final alpha = math.sin(w0) / (2 * math.max(0.05, q));
    _set(
      (1 + cosw) / 2,
      -(1 + cosw),
      (1 + cosw) / 2,
      1 + alpha,
      -2 * cosw,
      1 - alpha,
    );
  }

  void bandPass(double sampleRate, double freq, double q) {
    final w0 = 2 * math.pi * _safeFreq(freq, sampleRate) / sampleRate;
    final cosw = math.cos(w0);
    final alpha = math.sin(w0) / (2 * math.max(0.05, q));
    _set(alpha, 0, -alpha, 1 + alpha, -2 * cosw, 1 - alpha);
  }

  double process(double x) {
    final y = b0 * x + b1 * _x1 + b2 * _x2 - a1 * _y1 - a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }

  void reset() {
    _x1 = _x2 = _y1 = _y2 = 0;
  }
}

Float32List makeBuffer(int sampleRate, double seconds) {
  final frames = math.max(1, (sampleRate * seconds).round());
  return Float32List(frames);
}

void applyFilter(Float32List buf, Biquad filter) {
  for (var i = 0; i < buf.length; i++) {
    buf[i] = filter.process(buf[i]);
  }
}

void lowPass(Float32List buf, int sampleRate, double freq, double q) {
  applyFilter(buf, Biquad()..lowPass(sampleRate.toDouble(), freq, q));
}

void highPass(Float32List buf, int sampleRate, double freq, double q) {
  applyFilter(buf, Biquad()..highPass(sampleRate.toDouble(), freq, q));
}

void bandPass(Float32List buf, int sampleRate, double freq, double q) {
  applyFilter(buf, Biquad()..bandPass(sampleRate.toDouble(), freq, q));
}

/// Exponential amplitude envelope multiplied over the whole buffer.
void expEnvelope(
  Float32List buf,
  int sampleRate,
  double decaySeconds, {
  double attackMs = 1.0,
}) {
  final attack = math.max(1, (sampleRate * attackMs / 1000).round());
  final k = decaySeconds <= 0 ? 60.0 : 1.0 / (decaySeconds * sampleRate);
  for (var i = 0; i < buf.length; i++) {
    final env = math.exp(-i * k);
    final a = i < attack ? i / attack : 1.0;
    buf[i] *= env * a;
  }
}

/// dart:math has no hyperbolic tangent, so here is the standard one.
double tanhApprox(double x) {
  if (x > 20) return 1.0;
  if (x < -20) return -1.0;
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

void softClip(Float32List buf, double drive) {
  final d = math.max(1.0, drive);
  final norm = tanhApprox(d);
  for (var i = 0; i < buf.length; i++) {
    buf[i] = tanhApprox(buf[i] * d) / norm;
  }
}

void removeDc(Float32List buf) {
  if (buf.isEmpty) return;
  var sum = 0.0;
  for (final v in buf) {
    sum += v;
  }
  final mean = sum / buf.length;
  for (var i = 0; i < buf.length; i++) {
    buf[i] -= mean;
  }
}

double peakOf(Float32List buf) {
  var p = 0.0;
  for (final v in buf) {
    final a = v.abs();
    if (a > p) p = a;
  }
  return p;
}

double rmsOf(Float32List buf) {
  if (buf.isEmpty) return 0;
  var sum = 0.0;
  for (final v in buf) {
    sum += v * v;
  }
  return math.sqrt(sum / buf.length);
}

bool hasNonFinite(Float32List buf) {
  for (final v in buf) {
    if (v.isNaN || v.isInfinite) return true;
  }
  return false;
}

void normalizePeak(Float32List buf, double target) {
  final p = peakOf(buf);
  if (p <= 1e-9) return;
  final gain = target / p;
  for (var i = 0; i < buf.length; i++) {
    buf[i] *= gain;
  }
}

/// Short fades at both ends: a sample that starts or stops mid-cycle clicks.
void fadeEdges(Float32List buf, int sampleRate, {double ms = 2.0}) {
  final n = math.min((sampleRate * ms / 1000).round(), buf.length ~/ 2);
  if (n <= 0) return;
  for (var i = 0; i < n; i++) {
    final g = i / n;
    buf[i] *= g;
    buf[buf.length - 1 - i] *= g;
  }
}

/// 16-bit PCM mono WAV, ready for SoLoud's `loadMem`.
Uint8List wavMono(Float32List data, int sampleRate) {
  final bytes = ByteData(44 + data.length * 2);
  void ascii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  final dataBytes = data.length * 2;
  ascii(0, 'RIFF');
  bytes.setUint32(4, 36 + dataBytes, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, sampleRate, Endian.little);
  bytes.setUint32(28, sampleRate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  bytes.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < data.length; i++) {
    final v = (data[i].clamp(-1.0, 1.0) * 32767).round();
    bytes.setInt16(44 + i * 2, v, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

/// Final touches every generated sound gets: DC-free, click-free, peak-safe.
Float32List finishSample(Float32List buf, int sampleRate, double peak) {
  removeDc(buf);
  fadeEdges(buf, sampleRate, ms: 2.0);
  normalizePeak(buf, peak);
  return buf;
}

/// Playback speed for a detune in cents. 50 cents (a quarter tone) is x1.0293,
/// which shortens a 0.5 s note by 14 ms: far inside one 16th step, so the
/// rhythm never moves.
double centsToSpeed(double cents) {
  if (cents == 0) return 1.0;
  return math.pow(2.0, cents / 1200.0).toDouble();
}

/// Reverses a mono buffer: the last sample first. Used by the reverse
/// performance effect, which plays the kit's own samples backwards instead of
/// trying to seek a playing voice.
Float32List reverseSamples(Float32List x) {
  final out = Float32List(x.length);
  for (var i = 0; i < x.length; i++) {
    out[i] = x[x.length - 1 - i];
  }
  return out;
}

/// Playback speeds for a tape stop over [steps] updates. The curve falls like
/// a tape spooling down: fast at first, then crawling, ending at 0.05 and then
/// stopping. Deterministic, so the same call always sounds the same.
List<double> tapeStopRamp(int steps) {
  if (steps <= 0) return <double>[0.05];
  final out = <double>[];
  for (var i = 0; i < steps; i++) {
    final t = (i + 1) / steps;
    final speed = 1.0 - 0.95 * (t * t);
    out.add(speed < 0.05 ? 0.05 : speed);
  }
  return out;
}

/// Millisecond offsets for a stutter: repeat the last hit [repeats] times,
/// one [stepMs] apart, starting one step after the trigger.
List<int> stutterTimesMs(int stepMs, int repeats) {
  final out = <int>[];
  for (var i = 1; i <= repeats; i++) {
    out.add(stepMs * i);
  }
  return out;
}

/// Reverses the samples of a 16-bit mono WAV produced by [wavMono]. Anything
/// else is returned untouched, so a pack sample in another format can never be
/// mangled by the reverse effect.
Uint8List reverseWav16Mono(Uint8List wav) {
  if (wav.length < 44) return wav;
  final bd = ByteData.sublistView(wav);
  bool tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      if (bd.getUint8(at + i) != s.codeUnitAt(i)) return false;
    }
    return true;
  }

  if (!tag(0, 'RIFF') || !tag(8, 'WAVE')) return wav;
  var offset = 12;
  int channels = 0;
  int bits = 0;
  int dataStart = -1;
  int dataLength = 0;
  while (offset + 8 <= wav.length) {
    final id = String.fromCharCodes(wav.sublist(offset, offset + 4));
    final size = bd.getUint32(offset + 4, Endian.little);
    if (id == 'fmt ') {
      channels = bd.getUint16(offset + 10, Endian.little);
      bits = bd.getUint16(offset + 22, Endian.little);
    } else if (id == 'data') {
      dataStart = offset + 8;
      dataLength = size;
      break;
    }
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  if (dataStart < 0 || channels != 1 || bits != 16) return wav;
  final count = (dataLength ~/ 2).clamp(0, (wav.length - dataStart) ~/ 2);
  final out = Uint8List.fromList(wav);
  final obd = ByteData.sublistView(out);
  for (var i = 0; i < count; i++) {
    final v = bd.getInt16(dataStart + i * 2, Endian.little);
    obd.setInt16(dataStart + (count - 1 - i) * 2, v, Endian.little);
  }
  return out;
}

/// Cuts a recorded instrument note to [seconds] and fades the tail so the cut
/// never clicks. Used when a 3 MB VCSL sustain is loaded on a phone.
Float32List trimWithFade(
  Float32List x,
  int sampleRate,
  double seconds, {
  double fade = 0.06,
}) {
  final want = (seconds * sampleRate).round();
  final n = x.length <= want ? x.length : want;
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    out[i] = x[i];
  }
  final fadeN = (fade * sampleRate).round().clamp(0, n);
  for (var i = 0; i < fadeN; i++) {
    final g = 1.0 - i / fadeN;
    out[n - 1 - i] *= g;
  }
  return out;
}
