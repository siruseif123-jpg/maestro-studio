import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'engine.dart';
import 'kit_synth.dart';

/// Bumped whenever the synth recipes change, so a stale cache is thrown away
/// instead of playing yesterday's drum.
const int kKitCacheVersion = 1;

/// A kit's rendered WAVs, kept on disk after the first render. Rendering the
/// whole kit costs real time on a phone; reading the same bytes back does not.
class KitCache {
  static Future<String> dirPath(String kitId) async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/maestro/kits/$kitId');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d.path;
  }

  static String _stamp() => '$kKitCacheVersion|$kSampleRate';

  /// Returns the cached kit, or null when there is none (or it is from an
  /// older synth). A half-written cache reads as "no cache": never a crash.
  static Future<GeneratedKit?> load(String kitId, String dirPath) async {
    try {
      final stamp = File('$dirPath/version.txt');
      if (!stamp.existsSync()) return null;
      if ((await stamp.readAsString()).trim() != _stamp()) return null;

      final drums = <String, Uint8List>{};
      for (final id in drumSoundIds) {
        final f = File('$dirPath/drum_$id.wav');
        if (!f.existsSync()) return null;
        drums[id] = await f.readAsBytes();
      }
      final voices = <String, Map<int, Uint8List>>{};
      for (final voice in melodicVoiceIds) {
        final map = <int, Uint8List>{};
        for (var midi = kMidiLow; midi <= kMidiHigh; midi++) {
          final f = File('$dirPath/${voice}_$midi.wav');
          if (!f.existsSync()) return null;
          map[midi] = await f.readAsBytes();
        }
        voices[voice] = map;
      }
      if (drums.isEmpty || voices.isEmpty) return null;
      return GeneratedKit(drums, voices);
    } catch (_) {
      return null;
    }
  }

  /// Writes the kit in a background isolate. Fire and forget: the app is
  /// already playable while this runs.
  static Future<void> save(String dirPath, GeneratedKit kit) async {
    try {
      await compute(_write, <Object>[
        dirPath,
        kit.drums,
        kit.voices,
        _stamp(),
      ]);
    } catch (_) {
      // A cache that cannot be written only costs time next launch.
    }
  }

  static void _write(List<Object> args) {
    final dirPath = args[0] as String;
    final drums = args[1] as Map<String, Uint8List>;
    final voices = args[2] as Map<String, Map<int, Uint8List>>;
    final stamp = args[3] as String;
    final d = Directory(dirPath);
    if (!d.existsSync()) d.createSync(recursive: true);
    for (final e in drums.entries) {
      File('$dirPath/drum_${e.key}.wav').writeAsBytesSync(e.value);
    }
    for (final v in voices.entries) {
      for (final n in v.value.entries) {
        File('$dirPath/${v.key}_${n.key}.wav').writeAsBytesSync(n.value);
      }
    }
    // Written last: the stamp only exists once every sample is on disk.
    File('$dirPath/version.txt').writeAsStringSync(stamp);

    // A cached kit is about 4 MB. Keep the four most recent ones and drop the
    // rest, so switching kits cannot quietly fill the phone.
    try {
      final dirs = Directory(dirPath)
          .parent
          .listSync()
          .whereType<Directory>()
          .toList()
        ..sort((a, b) =>
            b.statSync().modified.compareTo(a.statSync().modified));
      for (final d in dirs.skip(4)) {
        try {
          d.deleteSync(recursive: true);
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Removes every cached kit. Used by tests and when a user clears data.
  static Future<void> clearAll() async {
    try {
      final base = await getApplicationSupportDirectory();
      final d = Directory('${base.path}/maestro/kits');
      if (d.existsSync()) d.deleteSync(recursive: true);
    } catch (_) {}
  }
}
