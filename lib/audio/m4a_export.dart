import 'dart:io';

import 'package:flutter/services.dart';

/// Exports a small, shareable file next to the WAV master using Android's own
/// AAC encoder. Nothing third-party is bundled, so there is no extra licence.
class M4aExporter {
  static const MethodChannel _channel = MethodChannel('maestro/m4a');

  /// 192 kbps keeps a beat clean on a phone and still small enough to send.
  static const int defaultBitRate = 192000;

  static Future<File> encode(File wav, {int bitRate = defaultBitRate}) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'encode',
      <String, dynamic>{'wavPath': wav.path, 'bitRate': bitRate},
    );
    final path = result?['path'] as String?;
    if (path == null) {
      throw StateError('الترميز مرجعش ملف');
    }
    return File(path);
  }
}

/// Sizes shown on the export screen before anything is written, so the user
/// knows what they are about to get.
class ExportEstimate {
  const ExportEstimate(
    this.duration, {
    this.bitRate = M4aExporter.defaultBitRate,
  });

  final Duration duration;
  final int bitRate;

  int get wavBytes => (44100 * 2 * 2 * duration.inMilliseconds / 1000).round();
  int get m4aBytes =>
      (bitRate / 8.0 * (duration.inMilliseconds / 1000.0)).round();

  String get wavLabel => _label(wavBytes);
  String get m4aLabel => _label(m4aBytes);

  static String _label(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ميجا';
    }
    return '${(bytes / 1024).round()} كيلو';
  }
}
