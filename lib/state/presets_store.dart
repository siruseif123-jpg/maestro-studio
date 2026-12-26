import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../model/effects.dart';

/// User-named effect chains, stored as one JSON file so a chain built on one
/// track can be dropped onto any other track (or onto the master).
class PresetStore {
  static File? _file;

  static Future<File> file() async {
    final cached = _file;
    if (cached != null) return cached;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/maestro');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final f = File('${dir.path}/chain_presets.json');
    if (!f.existsSync()) f.writeAsStringSync('[]');
    _file = f;
    return f;
  }

  static Future<List<ChainPreset>> list() async {
    final f = await file();
    try {
      final raw = jsonDecode(await f.readAsString()) as List<dynamic>;
      return raw
          .map((dynamic e) => ChainPreset.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <ChainPreset>[];
    }
  }

  static Future<void> save(ChainPreset preset) async {
    final all = await list();
    all.removeWhere((ChainPreset p) => p.name == preset.name);
    all.add(preset);
    await _write(all);
  }

  static Future<void> delete(String name) async {
    final all = await list();
    all.removeWhere((ChainPreset p) => p.name == name);
    await _write(all);
  }

  static Future<void> _write(List<ChainPreset> all) async {
    final f = await file();
    await f.writeAsString(
      jsonEncode(all.map((ChainPreset p) => p.toJson()).toList()),
    );
  }
}
