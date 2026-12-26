import 'dart:math' as math;
import 'dart:typed_data';

import 'pitch.dart';

/// Result of running the tuner over one take.
class TuneResult {
  const TuneResult({
    required this.samples,
    required this.medianHz,
    required this.targetHz,
    required this.centsOff,
    required this.targetNote,
    required this.voicedFrames,
    required this.totalFrames,
  });

  final Float32List samples;
  final double medianHz;
  final double targetHz;
  final double centsOff;
  final String targetNote;
  final int voicedFrames;
  final int totalFrames;

  bool get hadPitch => voicedFrames > 0;
}

/// Offline pitch correction (autotune) on a recorded take.
///
/// The take is split into voiced segments (runs of frames with a clear pitch).
/// Each segment is resampled by the ratio between its own median pitch and the
/// nearest note of the chosen scale, then written back starting at the same
/// position with short cross-fades. Resampling is exact, so the corrected pitch
/// is the measured pitch times the ratio: nothing is guessed.
///
/// Limit, stated plainly: a segment's length changes by the same ratio (a few
/// percent at most, since corrections are capped), so very long sustained notes
/// can drift slightly. Unvoiced parts (breaths, consonants) are copied as-is.
TuneResult autotune(
  Float32List input, {
  required int sampleRate,
  int rootMidi = 57, // A3
  List<int> scale = kChromaticScale,
  double strength = 1.0,
  double maxShiftSemitones = 3.0,
  double minHz = 70,
  double maxHz = 900,
}) {
  const hop = 256;
  const frameSize = 2048;
  final n = input.length;
  final out = Float32List(n);

  final frames = <double?>[];
  for (var start = 0; start + frameSize <= n; start += hop) {
    frames.add(
      detectPitch(
        Float32List.sublistView(input, start, start + frameSize),
        sampleRate: sampleRate,
        minHz: minHz,
        maxHz: maxHz,
      ),
    );
  }

  // Group consecutive voiced frames into segments.
  final segments = <List<int>>[];
  int? startIdx;
  for (var i = 0; i < frames.length; i++) {
    final voiced = frames[i] != null;
    if (voiced && startIdx == null) startIdx = i;
    if (!voiced && startIdx != null) {
      segments.add(<int>[startIdx, i]);
      startIdx = null;
    }
  }
  if (startIdx != null) segments.add(<int>[startIdx, frames.length]);

  var voicedFrames = 0;
  for (final seg in segments) {
    final from = seg[0] * hop;
    final to = math.min(n, seg[1] * hop + frameSize ~/ 2);
    if (to - from < 256) continue;

    final pitches = <double>[];
    for (var i = seg[0]; i < seg[1]; i++) {
      final p = frames[i];
      if (p != null) pitches.add(p);
    }
    if (pitches.isEmpty) continue;
    voicedFrames += pitches.length;
    pitches.sort();
    final hz = pitches[pitches.length ~/ 2];

    final targetMidi = snapToScale(hz, rootMidi, scale);
    final targetHz = midiToFreq(targetMidi);
    final cents = centsBetween(
      targetHz,
      hz,
    ).clamp(-maxShiftSemitones * 100, maxShiftSemitones * 100);
    final ratio = math.pow(2, (cents * strength) / 1200).toDouble();

    final segLen = to - from;
    final newLen = (segLen / ratio).round();
    final fade = math.min(256, newLen ~/ 4);
    for (var i = 0; i < newLen; i++) {
      final src = i * ratio;
      final i0 = src.floor();
      if (from + i0 + 1 >= n) break;
      final frac = src - i0;
      final s = input[from + i0] * (1 - frac) + input[from + i0 + 1] * frac;
      // Short fades stop a corrected segment from clicking into its neighbours.
      var gain = 1.0;
      if (i < fade) gain = i / fade;
      if (i > newLen - fade) gain = (newLen - i) / fade;
      final dst = from + i;
      if (dst < n) out[dst] += s * gain;
    }
  }

  // Everything the tuner did not touch is copied unchanged.
  final touched = Float32List(n);
  for (final seg in segments) {
    final from = seg[0] * hop;
    final to = math.min(n, seg[1] * hop + frameSize ~/ 2);
    for (var i = from; i < to; i++) {
      touched[i] = 1;
    }
  }
  for (var i = 0; i < n; i++) {
    if (touched[i] == 0) out[i] = input[i];
  }

  final track = pitchTrack(input, sampleRate: sampleRate, hop: hop);
  final median = medianPitch(track) ?? 0;
  final targetMidi = median > 0
      ? snapToScale(median, rootMidi, scale)
      : rootMidi;
  final targetHz = midiToFreq(targetMidi);

  return TuneResult(
    samples: out,
    medianHz: median,
    targetHz: targetHz,
    centsOff: median > 0 ? centsBetween(median, targetHz) : 0,
    targetNote: noteName(targetMidi),
    voicedFrames: voicedFrames,
    totalFrames: frames.length,
  );
}
