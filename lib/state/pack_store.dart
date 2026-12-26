import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../audio/dsp.dart';
import '../audio/wav_io.dart';
import '../model/sample_pack.dart';

/// Downloads pack samples once, verifies every byte against the sha256 in the
/// catalogue, and keeps them in the app's own folder so a kit works offline
/// from then on.
class PackStore {
  static Directory? _root;

  static Future<Directory> dir() async {
    final cached = _root;
    if (cached != null) return cached;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/maestro/packs');
    if (!d.existsSync()) d.createSync(recursive: true);
    _root = d;
    return d;
  }

  static Future<Directory> kitDir(String packId, String kitId) async {
    final root = await dir();
    final d = Directory('${root.path}/$packId/$kitId');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  /// The drum files of an installed kit, keyed by drum id. Empty when the kit
  /// is not installed.
  static Future<Map<String, String>> drumFiles(
    String packId,
    String kitId,
  ) async {
    final d = await kitDir(packId, kitId);
    final out = <String, String>{};
    if (!d.existsSync()) return out;
    for (final f in d.listSync()) {
      if (f is! File || !f.path.endsWith('.wav')) continue;
      final name = f.path.split('/').last.replaceAll('.wav', '');
      out[name] = f.path;
    }
    return out;
  }

  static Future<bool> isInstalled(String packId, String kitId) async {
    final files = await drumFiles(packId, kitId);
    return files.isNotEmpty;
  }

  static Future<List<String>> installedKits() async {
    final root = await dir();
    final out = <String>[];
    if (!root.existsSync()) return out;
    for (final pack in root.listSync()) {
      if (pack is! Directory) continue;
      final packId = pack.path.split('/').last;
      for (final kit in pack.listSync()) {
        if (kit is! Directory) continue;
        out.add('$packId/${kit.path.split('/').last}');
      }
    }
    return out;
  }

  /// Downloads one kit. [onProgress] reports 0..1 over the files.
  static Future<Map<String, String>> install(
    SamplePack pack,
    PackKit kit, {
    void Function(double progress, String label)? onProgress,
    HttpClient? client,
  }) async {
    final samples = pack.samplesFor(kit);
    final d = await kitDir(pack.id, kit.id);
    final http = client ?? HttpClient();
    final out = <String, String>{};
    try {
      for (var i = 0; i < samples.length; i++) {
        final s = samples[i];
        onProgress?.call(i / samples.length, s.name);
        final target = File('${d.path}/${s.drumId}.wav');
        final bytes = await _download(http, s.url);
        final got = sha256.convert(bytes).toString();
        if (got != s.sha256) {
          throw StateError(
            'الملف ${s.name} نزل ناقص أو اتغير (sha256 مش مطابق)',
          );
        }
        target.writeAsBytesSync(bytes, flush: true);
        out[s.drumId] = target.path;
      }
      onProgress?.call(1, 'خلص');
      return out;
    } finally {
      http.close(force: true);
    }
  }

  static Future<List<int>> _download(HttpClient http, String url) async {
    final req = await http.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.userAgentHeader, 'MaestroStudio/1.0');
    final res = await req.close();
    if (res.statusCode != HttpStatus.ok) {
      throw StateError('السيرفر رد ${res.statusCode} على $url');
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in res) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  static Future<Directory> instrumentDir(
    String packId,
    String instrumentId,
  ) async {
    final root = await dir();
    final d = Directory('${root.path}/$packId/inst_$instrumentId');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  /// Downloads a real instrument, checks every file against its sha256, and
  /// stores it cut to [seconds] so a phone never holds a 3 MB sustain.
  static Future<Map<int, String>> installInstrument(
    SamplePack pack,
    PackInstrument inst, {
    double seconds = 1.5,
    void Function(double progress, String label)? onProgress,
    HttpClient? client,
  }) async {
    final d = await instrumentDir(pack.id, inst.id);
    final http = client ?? HttpClient();
    final out = <int, String>{};
    final tmpDir = Directory.systemTemp.createTempSync('maestro_note');
    try {
      for (var i = 0; i < inst.notes.length; i++) {
        final note = inst.notes[i];
        onProgress?.call(i / inst.notes.length, note.name);
        final bytes = await _download(http, note.url);
        if (sha256.convert(bytes).toString() != note.sha256) {
          throw StateError('العينة ${note.name} مش مطابقة للهاش');
        }
        final tmp = File('${tmpDir.path}/${note.midi}.wav')
          ..writeAsBytesSync(bytes, flush: true);
        final wav = readWavMono(tmp.path);
        final cut = trimWithFade(wav.samples, wav.sampleRate, seconds);
        final target = File('${d.path}/${note.midi}.wav')
          ..writeAsBytesSync(wavMono(cut, wav.sampleRate), flush: true);
        out[note.midi] = target.path;
      }
      onProgress?.call(1, 'خلص');
      return out;
    } finally {
      http.close(force: true);
      if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
    }
  }

  /// The stored notes of an installed instrument, keyed by MIDI number.
  static Future<Map<int, String>> instrumentFiles(
    String packId,
    String instrumentId,
  ) async {
    final d = await instrumentDir(packId, instrumentId);
    final out = <int, String>{};
    if (!d.existsSync()) return out;
    for (final f in d.listSync()) {
      if (f is! File || !f.path.endsWith('.wav')) continue;
      final midi = int.tryParse(f.path.split('/').last.replaceAll('.wav', ''));
      if (midi != null) out[midi] = f.path;
    }
    return out;
  }

  static Future<bool> instrumentInstalled(
    String packId,
    String instrumentId,
  ) async {
    final files = await instrumentFiles(packId, instrumentId);
    return files.isNotEmpty;
  }

  static Future<void> remove(String packId, String kitId) async {
    final d = await kitDir(packId, kitId);
    if (d.existsSync()) d.deleteSync(recursive: true);
  }

  /// Small file recording what is installed and when, so the sounds screen can
  /// show the licence next to the copy that is actually on the phone.
  static Future<File> installedIndex() async {
    final root = await dir();
    final f = File('${root.path}/installed.json');
    if (!f.existsSync()) f.writeAsStringSync('[]');
    return f;
  }

  static Future<void> markInstalled(
    String packId,
    String kitId,
    int bytes,
    String voiceKit,
  ) async {
    final f = await installedIndex();
    List<dynamic> all;
    try {
      all = jsonDecode(await f.readAsString()) as List<dynamic>;
    } catch (_) {
      all = <dynamic>[];
    }
    all.removeWhere(
      (dynamic e) => e is Map && e['packId'] == packId && e['kitId'] == kitId,
    );
    all.add(<String, dynamic>{
      'packId': packId,
      'kitId': kitId,
      'bytes': bytes,
      'voiceKit': voiceKit,
      'installedAt': DateTime.now().toIso8601String(),
    });
    await f.writeAsString(jsonEncode(all));
  }

  static Future<List<Map<String, dynamic>>> installedRecords() async {
    final f = await installedIndex();
    try {
      final raw = jsonDecode(await f.readAsString()) as List<dynamic>;
      return raw.cast<Map<String, dynamic>>();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }
}
