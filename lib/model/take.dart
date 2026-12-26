import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// One recorded take: the raw microphone file plus, once the user asks for it,
/// the pitch-corrected version.
class Take {
  Take({
    required this.id,
    required this.name,
    required this.path,
    required this.createdAt,
    required this.durationMs,
    this.correctedPath,
    this.detectedNote,
    this.correctionCents,
  });

  final String id;
  String name;
  final String path;
  final DateTime createdAt;
  final int durationMs;
  String? correctedPath;

  /// Filled in by the tuner: the note the take sat closest to and how far off
  /// it was, so the user sees the real measurement.
  String? detectedNote;
  double? correctionCents;

  String get activePath => correctedPath ?? path;

  bool get hasCorrection => correctedPath != null;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'path': path,
        'createdAt': createdAt.toIso8601String(),
        'durationMs': durationMs,
        'correctedPath': correctedPath,
        'detectedNote': detectedNote,
        'correctionCents': correctionCents,
      };

  static Take fromJson(Map<String, dynamic> j) => Take(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'تيك',
        path: j['path'] as String,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ??
            DateTime.now(),
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
        correctedPath: j['correctedPath'] as String?,
        detectedNote: j['detectedNote'] as String?,
        correctionCents: (j['correctionCents'] as num?)?.toDouble(),
      );
}

class TakeStore {
  static Directory? _dir;

  static Future<Directory> dir() async {
    final cached = _dir;
    if (cached != null) return cached;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/maestro/takes');
    if (!d.existsSync()) d.createSync(recursive: true);
    _dir = d;
    return d;
  }

  static Future<File> indexFile() async {
    final d = await dir();
    final f = File('${d.path}/takes.json');
    if (!f.existsSync()) f.writeAsStringSync('[]');
    return f;
  }

  static Future<List<Take>> list() async {
    final f = await indexFile();
    try {
      final raw = jsonDecode(await f.readAsString()) as List<dynamic>;
      return raw
          .map((dynamic e) => Take.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((Take a, Take b) => b.createdAt.compareTo(a.createdAt));
    } catch (_) {
      return <Take>[];
    }
  }

  static Future<void> saveAll(List<Take> takes) async {
    final f = await indexFile();
    await f.writeAsString(
        jsonEncode(takes.map((Take t) => t.toJson()).toList()));
  }

  static Future<void> upsert(Take take) async {
    final all = await list();
    all.removeWhere((Take t) => t.id == take.id);
    all.add(take);
    await saveAll(all);
  }

  static Future<void> delete(Take take) async {
    final all = await list();
    all.removeWhere((Take t) => t.id == take.id);
    await saveAll(all);
    for (final p in <String?>[take.path, take.correctedPath]) {
      if (p == null) continue;
      final f = File(p);
      if (f.existsSync()) {
        try {
          await f.delete();
        } catch (_) {
          // A file already gone is not an error.
        }
      }
    }
  }
}
