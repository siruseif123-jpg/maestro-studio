import 'dart:io';
import 'dart:typed_data';

/// Minimal WAV reader for the takes the recorder writes: PCM 16-bit or
/// IEEE float 32-bit, mono or stereo (stereo is summed to mono because the
/// tuner works on one voice).
class WavData {
  const WavData(this.samples, this.sampleRate);

  final Float32List samples;
  final int sampleRate;
}

WavData readWavMono(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  if (bytes.length < 44) {
    throw const FormatException('ملف صغير جداً');
  }
  var offset = 12;
  int? channels;
  int? sampleRate;
  int? bits;
  int? format;
  int? dataStart;
  int? dataLength;

  while (offset + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final size = data.getUint32(offset + 4, Endian.little);
    final body = offset + 8;
    if (id == 'fmt ') {
      format = data.getUint16(body, Endian.little);
      channels = data.getUint16(body + 2, Endian.little);
      sampleRate = data.getUint32(body + 4, Endian.little);
      bits = data.getUint16(body + 14, Endian.little);
    } else if (id == 'data') {
      dataStart = body;
      dataLength = size;
      break;
    }
    offset = body + size + (size.isOdd ? 1 : 0);
  }

  if (dataStart == null || channels == null || sampleRate == null || bits == null) {
    throw const FormatException('مش قادر أقرا هيدر الـWAV');
  }
  final available = (bytes.length - dataStart).clamp(0, dataLength ?? 0);
  final bytesPerSample = bits ~/ 8;
  final frames = available ~/ (bytesPerSample * channels);
  final out = Float32List(frames);

  for (var f = 0; f < frames; f++) {
    var sum = 0.0;
    for (var c = 0; c < channels; c++) {
      final i = dataStart + (f * channels + c) * bytesPerSample;
      if (bits == 16) {
        sum += data.getInt16(i, Endian.little) / 32768.0;
      } else if (bits == 32 && format == 3) {
        sum += data.getFloat32(i, Endian.little);
      } else if (bits == 24) {
        final b0 = data.getUint8(i);
        final b1 = data.getUint8(i + 1);
        final b2 = data.getInt8(i + 2);
        sum += ((b2 << 16) | (b1 << 8) | b0) / 8388608.0;
      } else if (bits == 8) {
        sum += (data.getUint8(i) - 128) / 128.0;
      }
    }
    out[f] = sum / channels;
  }
  return WavData(out, sampleRate);
}

/// Stereo PCM the MP3 encoder can take: 16-bit samples per channel.
class WavStereo {
  const WavStereo(this.left, this.right, this.sampleRate);

  final Int16List left;
  final Int16List right;
  final int sampleRate;
}

/// Reads a 16-bit WAV as two channels for the MP3 encoder. A mono file is
/// duplicated to both sides so nothing is lost.
WavStereo readWavStereo(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  if (bytes.length < 44) {
    throw const FormatException('ملف صغير جداً');
  }
  var offset = 12;
  int channels = 1;
  int sampleRate = 44100;
  int bits = 16;
  int dataStart = -1;
  int dataLength = 0;
  while (offset + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final size = data.getUint32(offset + 4, Endian.little);
    final body = offset + 8;
    if (id == 'fmt ') {
      channels = data.getUint16(body + 2, Endian.little);
      sampleRate = data.getUint32(body + 4, Endian.little);
      bits = data.getUint16(body + 14, Endian.little);
    } else if (id == 'data') {
      dataStart = body;
      dataLength = size;
      break;
    }
    offset = body + size + (size.isOdd ? 1 : 0);
  }
  if (dataStart < 0) {
    throw const FormatException('مش قادر أقرا هيدر الـWAV');
  }
  final available = (bytes.length - dataStart).clamp(0, dataLength);
  final bytesPerSample = bits ~/ 8;
  final frames = available ~/ (bytesPerSample * channels);
  final left = Int16List(frames);
  final right = Int16List(frames);
  for (var f = 0; f < frames; f++) {
    for (var c = 0; c < channels && c < 2; c++) {
      final i = dataStart + (f * channels + c) * bytesPerSample;
      int v;
      if (bits == 16) {
        v = data.getInt16(i, Endian.little);
      } else if (bits == 24) {
        final b0 = data.getUint8(i);
        final b1 = data.getUint8(i + 1);
        final b2 = data.getInt8(i + 2);
        v = (((b2 << 16) | (b1 << 8) | b0) / 256).round();
      } else if (bits == 32) {
        v = (data.getInt32(i, Endian.little) / 65536).round();
      } else {
        v = (data.getUint8(i) - 128) * 256;
      }
      if (channels == 1) {
        left[f] = v;
        right[f] = v;
      } else if (c == 0) {
        left[f] = v;
      } else {
        right[f] = v;
      }
    }
  }
  return WavStereo(left, right, sampleRate);
}
