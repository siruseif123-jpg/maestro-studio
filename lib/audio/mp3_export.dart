import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_lame_update/flutter_lame_update.dart';

import 'wav_io.dart';

/// Encodes the exported WAV to MP3 with the bundled LAME encoder. The WAV is
/// still the master; MP3 is what a phone can send on WhatsApp.
class Mp3Exporter {
  /// [bitRate] is kbps. 320 keeps a beat indistinguishable from the master on
  /// a phone speaker; 192 is the smaller option.
  static Future<File> encode(
    File wav, {
    int bitRate = 320,
    void Function(double progress)? onProgress,
  }) async {
    final stereo = readWavStereo(wav.path);
    final out = File('${wav.path.substring(0, wav.path.length - 4)}.mp3');
    final encoder = LameMp3Encoder(
      numChannels: 2,
      sampleRate: stereo.sampleRate,
      bitRate: bitRate,
    );
    final sink = out.openWrite();
    // Ten seconds at a time: the encode is a platform call, so keeping the
    // chunks small keeps the UI alive and the progress honest.
    final chunk = math.max(1, stereo.sampleRate * 10);
    try {
      for (var start = 0; start < stereo.left.length; start += chunk) {
        final end = math.min(start + chunk, stereo.left.length);
        final frame = await encoder.encode(
          leftChannel: stereo.left.sublist(start, end),
          rightChannel: stereo.right.sublist(start, end),
        );
        sink.add(frame);
        onProgress?.call(end / stereo.left.length);
        await Future<void>.delayed(Duration.zero);
      }
      final tail = await encoder.flush();
      sink.add(tail);
    } finally {
      await sink.close();
      await encoder.close();
    }
    return out;
  }
}
