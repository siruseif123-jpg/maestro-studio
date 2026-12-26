import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/wav_io.dart';

/// مسجلات أندرويد بتسيب حجم الـdata في الهيدر = 0. الملف وقتها بيتقري فاضي
/// والتيك بيتخزن من غير صوت. الاختبار ده بيثبت إننا بنصلّح الهيدر قبل الخزن.
Uint8List _wav({required int dataBytes, required int riffSize, required int dataSizeField}) {
  final int total = 44 + dataBytes;
  final Uint8List b = Uint8List(total);
  final ByteData d = ByteData.sublistView(b);
  void tag(int at, String s) {
    for (int i = 0; i < 4; i++) {
      b[at + i] = s.codeUnitAt(i);
    }
  }

  tag(0, 'RIFF');
  d.setUint32(4, riffSize, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  d.setUint32(16, 16, Endian.little);
  d.setUint16(20, 1, Endian.little); // PCM
  d.setUint16(22, 1, Endian.little); // mono
  d.setUint32(24, 44100, Endian.little);
  d.setUint32(28, 88200, Endian.little);
  d.setUint16(32, 2, Endian.little);
  d.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  d.setUint32(40, dataSizeField, Endian.little);
  for (int i = 0; i < dataBytes; i++) {
    b[44 + i] = (i % 200);
  }
  return b;
}

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('wavfix'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('a header with data size 0 is repaired from the real file length', () {
    final File f = File('${dir.path}/take.wav')
      ..writeAsBytesSync(_wav(dataBytes: 400, riffSize: 0, dataSizeField: 0));
    expect(wavAudioBytes(f.path), 0, reason: 'قبل الإصلاح الهيدر بيقول فاضي');

    expect(fixWavSizes(f.path), isTrue);

    final ByteData d = ByteData.sublistView(f.readAsBytesSync());
    expect(d.getUint32(4, Endian.little), 44 + 400 - 8);
    expect(d.getUint32(40, Endian.little), 400);
    expect(wavAudioBytes(f.path), 400);
    // والملف بعد الإصلاح بيتقري فعلاً.
    final WavData wav = readWavMono(f.path);
    expect(wav.samples.length, 200);
    expect(wav.sampleRate, 44100);
  });

  test('a correct header is left alone', () {
    final File f = File('${dir.path}/ok.wav')
      ..writeAsBytesSync(_wav(dataBytes: 200, riffSize: 44 + 200 - 8, dataSizeField: 200));
    expect(fixWavSizes(f.path), isFalse);
    expect(wavAudioBytes(f.path), 200);
  });

  test('a file with no audio at all is reported as empty', () {
    final File f = File('${dir.path}/empty.wav')
      ..writeAsBytesSync(_wav(dataBytes: 0, riffSize: 36, dataSizeField: 0));
    expect(wavAudioBytes(f.path), 0);
  });
}
