import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:path_provider/path_provider.dart';

import '../model/pattern.dart';
import 'engine.dart';
import 'scheduler.dart';
import 'timing.dart';

/// Renders the current pattern to a real WAV file by capturing the engine's own
/// master output: the file is the exact mix the user heard, limiter included.
class Exporter {
  static Future<Directory> exportDir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/maestro/exports');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  static String safeName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return cleaned.isEmpty ? 'maestro' : cleaned;
  }

  /// [repeats] plays the pattern this many times before the tail.
  static Future<File> exportWav({
    required Pattern pattern,
    required BeatScheduler scheduler,
    int repeats = 2,
    Duration tail = const Duration(milliseconds: 1500),
    String? takePath,
    void Function(double progress)? onProgress,
  }) async {
    final so = SoLoud.instance;
    final dir = await exportDir();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/${safeName(pattern.name)}_$stamp.wav');

    final sink = file.openWrite();
    final stream = so.startMixerOutputStream(format: MixerOutputFormat.wav);
    final sub = stream.listen(sink.add);

    final loop = Timing.loopLength(pattern.bpm, pattern.totalSteps);
    final totalUs = loop.inMicroseconds * repeats + tail.inMicroseconds;

    scheduler.start(pattern);
    // A recorded take starts with the beat, so the capture is the song the
    // user actually made, not just the beat.
    if (takePath != null) {
      await MaestroEngine.instance.playTakeFile(takePath);
    }

    final sw = Stopwatch()..start();
    while (sw.elapsedMicroseconds < totalUs) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      onProgress?.call(
        (sw.elapsedMicroseconds / totalUs).clamp(0.0, 1.0).toDouble(),
      );
    }

    scheduler.stop();
    await MaestroEngine.instance.stopTake();
    // Stop first: the tail of the capture buffer is flushed synchronously.
    so.stopMixerOutputStream();
    await sub.cancel();
    await sink.close();

    final header = so.getMixerOutputWavHeader();
    if (header.length == 44) {
      final raf = file.openSync(mode: FileMode.writeOnlyAppend)
        ..setPositionSync(0)
        ..writeFromSync(Uint8List.fromList(header));
      raf.closeSync();
    }
    return file;
  }
}
