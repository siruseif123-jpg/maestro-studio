import 'dart:math' as math;
import 'dart:typed_data';

/// Note names and scale helpers.
const List<String> _noteNames = <String>[
  'C',
  'C#',
  'D',
  'D#',
  'E',
  'F',
  'F#',
  'G',
  'G#',
  'A',
  'A#',
  'B',
];

String noteName(int midi) => '${_noteNames[midi % 12]}${(midi ~/ 12) - 1}';

double midiToFreq(int midi) =>
    440.0 * math.pow(2, (midi - 69) / 12.0).toDouble();

int freqToMidi(double hz) =>
    (69 + 12 * (math.log(hz / 440.0) / math.ln2)).round();

double centsBetween(double a, double b) => 1200 * (math.log(a / b) / math.ln2);

/// Major and natural minor, as semitone offsets from the root.
const List<int> kMajorScale = <int>[0, 2, 4, 5, 7, 9, 11];
const List<int> kMinorScale = <int>[0, 2, 3, 5, 7, 8, 10];
const List<int> kChromaticScale = <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];

/// Snaps a frequency to the nearest note of a scale.
int snapToScale(double hz, int rootMidi, List<int> scale) {
  final midi = 69 + 12 * (math.log(hz / 440.0) / math.ln2);
  final rounded = midi.round();
  var best = rounded;
  var bestDistance = double.infinity;
  for (var candidate = rounded - 3; candidate <= rounded + 3; candidate++) {
    final degree = (candidate - rootMidi) % 12;
    final normalized = degree < 0 ? degree + 12 : degree;
    if (!scale.contains(normalized)) continue;
    final distance = (candidate - midi).abs();
    if (distance < bestDistance) {
      bestDistance = distance;
      best = candidate;
    }
  }
  return best;
}

/// YIN pitch detector. Returns null for unvoiced or silent frames, so the
/// caller can leave those frames untouched instead of inventing a pitch.
double? detectPitch(
  Float32List x, {
  required int sampleRate,
  double minHz = 70,
  double maxHz = 1000,
  double threshold = 0.15,
}) {
  final n = x.length;
  final minTau = math.max(2, (sampleRate / maxHz).floor());
  final maxTau = math.min(n ~/ 2, (sampleRate / minHz).ceil());
  if (maxTau <= minTau + 2) return null;

  // Silence gate: never report a pitch for a frame that is basically quiet.
  var energy = 0.0;
  for (var i = 0; i < n; i++) {
    energy += x[i] * x[i];
  }
  if (math.sqrt(energy / n) < 0.005) return null;

  final diff = Float64List(maxTau + 2);
  for (var tau = minTau; tau <= maxTau; tau++) {
    var sum = 0.0;
    for (var i = 0; i + tau < n; i++) {
      final d = x[i] - x[i + tau];
      sum += d * d;
    }
    diff[tau] = sum;
  }

  final cmnd = Float64List(maxTau + 2);
  var running = 0.0;
  for (var tau = minTau; tau <= maxTau; tau++) {
    running += diff[tau];
    cmnd[tau] = running <= 1e-12
        ? 1.0
        : diff[tau] * (tau - minTau + 1) / running;
  }

  for (var tau = minTau; tau <= maxTau; tau++) {
    if (cmnd[tau] >= threshold) continue;
    while (tau + 1 <= maxTau && cmnd[tau + 1] < cmnd[tau]) {
      tau++;
    }
    if (tau <= minTau || tau >= maxTau) {
      return sampleRate / tau;
    }
    final s0 = cmnd[tau - 1];
    final s1 = cmnd[tau];
    final s2 = cmnd[tau + 1];
    final denom = 2 * (2 * s1 - s2 - s0);
    final shift = denom.abs() < 1e-12 ? 0.0 : (s2 - s0) / denom;
    return sampleRate / (tau + shift);
  }
  return null;
}

/// Pitch over time, one entry per hop. Null means "no clear pitch here".
List<double?> pitchTrack(
  Float32List x, {
  required int sampleRate,
  int frameSize = 2048,
  int hop = 512,
}) {
  final out = <double?>[];
  for (var start = 0; start + frameSize <= x.length; start += hop) {
    final frame = Float32List.sublistView(x, start, start + frameSize);
    out.add(detectPitch(frame, sampleRate: sampleRate));
  }
  return out;
}

/// The median pitch of a take, ignoring unvoiced frames: the one number we can
/// honestly show the user as "انت قريب من النوتة دي".
double? medianPitch(List<double?> track) {
  final voiced = track.whereType<double>().toList()..sort();
  if (voiced.isEmpty) return null;
  return voiced[voiced.length ~/ 2];
}
