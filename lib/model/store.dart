import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../model/pattern.dart';

/// Projects live as plain JSON files in the app's documents directory, so a
/// project survives reinstall-free updates and can be exported by hand.
class ProjectStore {
  static Directory? _dir;

  static Future<Directory> dir() async {
    final cached = _dir;
    if (cached != null) return cached;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/maestro/projects');
    if (!d.existsSync()) {
      d.createSync(recursive: true);
    }
    _dir = d;
    return d;
  }

  static Future<List<Pattern>> list() async {
    final d = await dir();
    final out = <Pattern>[];
    for (final f in d.listSync().whereType<File>()) {
      if (!f.path.endsWith('.json')) continue;
      try {
        final map = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        out.add(Pattern.fromJson(map));
      } catch (_) {
        // A half-written file must never take the whole list down.
      }
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  static Future<File> save(Pattern p) async {
    final d = await dir();
    final f = File('${d.path}/${p.id}.json');
    await f.writeAsString(
      const JsonEncoder.withIndent('  ').convert(p.toJson()),
    );
    return f;
  }

  static Future<Pattern?> load(String id) async {
    final d = await dir();
    final f = File('${d.path}/$id.json');
    if (!f.existsSync()) return null;
    try {
      final map = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      return Pattern.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> delete(String id) async {
    final d = await dir();
    final f = File('${d.path}/$id.json');
    if (f.existsSync()) await f.delete();
  }

  /// First launch: create a starter beat so the app opens on music.
  static Future<Pattern> ensureStarter() async {
    final existing = await list();
    if (existing.isNotEmpty) return existing.first;
    final p = Pattern.starter(name: 'أول بيت');
    await save(p);
    return p;
  }
}
