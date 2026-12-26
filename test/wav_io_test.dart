import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/wav_io.dart';

/// Builds a 16-bit stereo WAV in memory so the MP3 path can be tested without
/// the native encoder.
Uint8List stereoWav(List<int> left, List<int> right, int sampleRate) {
  final frames = left.length;
  final dataBytes = frames * 4;
  final bytes = ByteData(44 + dataBytes);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  bytes.setUint32(4, 36 + dataBytes, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 2, Endian.little); // stereo
  bytes.setUint32(24, sampleRate, Endian.little);
  bytes.setUint32(28, sampleRate * 4, Endian.little);
  bytes.setUint16(32, 4, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  bytes.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < frames; i++) {
    bytes.setInt16(44 + i * 4, left[i], Endian.little);
    bytes.setInt16(46 + i * 4, right[i], Endian.little);
  }
  return bytes.buffer.asUint8List();
}

void main() {
  test('a stereo wav reads back as two separate channels', () {
    final dir = Directory.systemTemp.createTempSync('maestro_stereo');
    final file = File('${dir.path}/st.wav')
      ..writeAsBytesSync(stereoWav(
        <int>[1000, -2000, 3000, 0],
        <int>[-1000, 2000, -3000, 500],
        44100,
      ));
    final s = readWavStereo(file.path);
    expect(s.sampleRate, 44100);
    expect(s.left.length, 4);
    expect(s.right.length, 4);
    expect(s.left.toList(), <int>[1000, -2000, 3000, 0]);
    expect(s.right.toList(), <int>[-1000, 2000, -3000, 500]);
    dir.deleteSync(recursive: true);
  });

  test('a mono wav is duplicated to both channels', () {
    final dir = Directory.systemTemp.createTempSync('maestro_mono');
    final frames = <int>[500, -500, 250];
    final dataBytes = frames.length * 2;
    final bytes = ByteData(44 + dataBytes);
    void ascii(int at, String s) {
      for (var i = 0; i < s.length; i++) {
        bytes.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    bytes.setUint32(4, 36 + dataBytes, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little);
    bytes.setUint16(20, 1, Endian.little);
    bytes.setUint16(22, 1, Endian.little);
    bytes.setUint32(24, 22050, Endian.little);
    bytes.setUint32(28, 44100, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    bytes.setUint32(40, dataBytes, Endian.little);
    for (var i = 0; i < frames.length; i++) {
      bytes.setInt16(44 + i * 2, frames[i], Endian.little);
    }
    final file = File('${dir.path}/mono.wav')
      ..writeAsBytesSync(bytes.buffer.asUint8List());
    final s = readWavStereo(file.path);
    expect(s.sampleRate, 22050);
    expect(s.left.toList(), frames);
    expect(s.right.toList(), frames);
    dir.deleteSync(recursive: true);
  });
}
