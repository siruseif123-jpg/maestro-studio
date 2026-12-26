import 'dart:io';
import 'dart:math' as math;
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

  if (dataStart == null ||
      channels == null ||
      sampleRate == null ||
      bits == null) {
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

/// مسجلات أندرويد بتكتب حجم الـdata في الهيدر = 0 لحد ما الملف يتقفل. لو
/// القفل ما كملش (مكالمة جت، التطبيق اتصغّر، أو `stop` رجع بخطأ) الملف
/// بيتقري فاضي: التيك بيتخزن، والمستخدم يدوس يسمع ومفيش صوت. بنصلّح الحجم
/// من طول الملف الحقيقي قبل ما التيك يتخزن.
bool fixWavSizes(String path) {
  final File f = File(path);
  if (!f.existsSync()) return false;
  final Uint8List bytes = f.readAsBytesSync();
  if (bytes.length < 44) return false;
  final ByteData data = ByteData.sublistView(bytes);
  if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') return false;
  bool changed = false;
  final int riffSize = bytes.length - 8;
  if (data.getUint32(4, Endian.little) != riffSize) {
    data.setUint32(4, riffSize, Endian.little);
    changed = true;
  }
  int offset = 12;
  while (offset + 8 <= bytes.length) {
    final String id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final int size = data.getUint32(offset + 4, Endian.little);
    if (id == 'data') {
      final int actual = bytes.length - (offset + 8);
      if (size != actual) {
        data.setUint32(offset + 4, actual, Endian.little);
        changed = true;
      }
      break;
    }
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  if (changed) f.writeAsBytesSync(bytes, flush: true);
  return changed;
}

/// عدد البايتات الصوتية الفعلية في ملف WAV، أو صفر لو الملف مش سليم.
int wavAudioBytes(String path) {
  final File f = File(path);
  if (!f.existsSync() || f.lengthSync() < 45) return 0;
  final Uint8List bytes = f.readAsBytesSync();
  final ByteData data = ByteData.sublistView(bytes);
  int offset = 12;
  while (offset + 8 <= bytes.length) {
    final String id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final int size = data.getUint32(offset + 4, Endian.little);
    if (id == 'data') {
      final int actual = bytes.length - (offset + 8);
      // size = 0 معناها الهيدر ما اتقفلش: الملف مش صالح للتشغيل لحد ما يتصلّح.
      if (size == 0) return 0;
      return math.min(size, actual);
    }
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  return 0;
}
