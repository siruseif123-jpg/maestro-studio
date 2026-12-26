import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

import '../model/pattern.dart';
import 'analysis.dart';
import 'scheduler.dart';
import 'timing.dart';

/// Plays the pattern through the real engine and measures the engine's own
/// master output. That is the only honest way to analyse what the user hears:
/// every effect, the limiter and the master gain are already in the signal.
Future<MixAnalysis> captureAndAnalyze({
  required Pattern pattern,
  required BeatScheduler scheduler,
  int loops = 2,
  void Function(double progress)? onProgress,
}) async {
  final so = SoLoud.instance;
  final builder = BytesBuilder(copy: false);
  final stream = so.startMixerOutputStream(format: MixerOutputFormat.pcmF32le);
  final sub = stream.listen(builder.add);

  final loop = Timing.loopLength(pattern.bpm, pattern.totalSteps);
  final total = loop * loops + const Duration(milliseconds: 700);

  scheduler.start(pattern);
  final sw = Stopwatch()..start();
  while (sw.elapsed < total) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final p = sw.elapsedMicroseconds / total.inMicroseconds;
    onProgress?.call(p.clamp(0.0, 1.0));
  }
  scheduler.stop();
  so.stopMixerOutputStream();
  await sub.cancel();

  final bytes = builder.takeBytes();
  final data = ByteData.sublistView(bytes);
  final frames = bytes.lengthInBytes ~/ 8; // stereo float32
  final left = Float32List(frames);
  final right = Float32List(frames);
  for (var i = 0; i < frames; i++) {
    left[i] = data.getFloat32(i * 8, Endian.little);
    right[i] = data.getFloat32(i * 8 + 4, Endian.little);
  }

  // Drop the first 200 ms: the output device starts a little before the first
  // scheduled hit and that silence must not drag the numbers down.
  final trim = math.min(frames ~/ 2, (so.sampleRate * 0.2).round());
  final l = Float32List.sublistView(left, trim);
  final r = Float32List.sublistView(right, trim);
  return Analyzer.analyze(l, r, so.sampleRate);
}
