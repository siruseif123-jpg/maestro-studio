import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// One downloadable sample inside a pack. Every file is listed with the URL it
/// comes from and the sha256 it must have, so a download can never silently
/// become a different file.
class PackSample {
  const PackSample({
    required this.drumId,
    required this.variant,
    required this.name,
    required this.sourcePath,
    required this.url,
    required this.sha256,
    required this.bytes,
  });

  final String drumId;
  final int variant;
  final String name;
  final String sourcePath;
  final String url;
  final String sha256;
  final int bytes;

  factory PackSample.fromJson(Map<String, dynamic> j) => PackSample(
        drumId: j['drumId'] as String,
        variant: (j['variant'] as num).toInt(),
        name: j['name'] as String,
        sourcePath: j['sourcePath'] as String? ?? '',
        url: j['url'] as String,
        sha256: j['sha256'] as String,
        bytes: (j['bytes'] as num).toInt(),
      );
}

/// A kit built from real recorded samples, with its provenance attached.
class PackKit {
  const PackKit({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.variant,
    required this.voiceKit,
  });

  final String id;
  final String labelAr;
  final String labelEn;

  /// Which sample variant of each drum this kit uses.
  final int variant;

  /// The synthesized kit that supplies the melodic voices (bass/lead).
  final String voiceKit;

  factory PackKit.fromJson(Map<String, dynamic> j) => PackKit(
        id: j['id'] as String,
        labelAr: j['labelAr'] as String,
        labelEn: j['labelEn'] as String? ?? '',
        variant: (j['variant'] as num).toInt(),
        voiceKit: j['voiceKit'] as String? ?? 'trap808',
      );
}

/// MIDI number for a note name like `C4`, `A#3` or `Bb2`.
int midiFromNoteName(String name) {
  final m = RegExp(r'^([A-Ga-g])([#b]?)(-?\d+)$').firstMatch(name.trim());
  if (m == null) throw FormatException('مش فاهم النغمة: $name');
  const Map<String, int> base = <String, int>{
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };
  var semis = base[m.group(1)!.toUpperCase()]!;
  if (m.group(2) == '#') semis += 1;
  if (m.group(2) == 'b') semis -= 1;
  final octave = int.parse(m.group(3)!);
  return (octave + 1) * 12 + semis;
}

/// One recorded note of a real instrument.
class PackInstrumentNote {
  const PackInstrumentNote({
    required this.name,
    required this.sourcePath,
    required this.url,
    required this.sha256,
    required this.bytes,
  });

  final String name;
  final String sourcePath;
  final String url;
  final String sha256;
  final int bytes;

  /// The note this file holds, read from its name (`FMPiano_C4_vl2.wav`).
  int get midi {
    final m = RegExp(r'([A-Ga-g][#b]?-?\d+)').firstMatch(name);
    return midiFromNoteName(m?.group(1) ?? 'C4');
  }

  factory PackInstrumentNote.fromJson(Map<String, dynamic> j) =>
      PackInstrumentNote(
        name: j['name'] as String,
        sourcePath: j['sourcePath'] as String? ?? '',
        url: j['url'] as String,
        sha256: j['sha256'] as String,
        bytes: (j['bytes'] as num).toInt(),
      );
}

/// A real recorded instrument that can replace a synthesized melodic voice.
class PackInstrument {
  const PackInstrument({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.notes,
  });

  final String id;
  final String labelAr;
  final String labelEn;
  final List<PackInstrumentNote> notes;

  int get lowMidi =>
      notes.map((PackInstrumentNote n) => n.midi).reduce(math.min);
  int get highMidi =>
      notes.map((PackInstrumentNote n) => n.midi).reduce(math.max);

  factory PackInstrument.fromJson(Map<String, dynamic> j) => PackInstrument(
        id: j['id'] as String,
        labelAr: j['labelAr'] as String,
        labelEn: j['labelEn'] as String? ?? '',
        notes: (j['notes'] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic e) =>
                PackInstrumentNote.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// A sound pack: licence, source, files and the kits it unlocks.
class SamplePack {
  const SamplePack({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.author,
    required this.licence,
    required this.licenceUrl,
    required this.sourceUrl,
    required this.noteAr,
    required this.kits,
    required this.samples,
    required this.totalBytes,
    this.instruments = const <PackInstrument>[],
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String author;
  final String licence;
  final String licenceUrl;
  final String sourceUrl;
  final String noteAr;
  final List<PackKit> kits;
  final List<PackSample> samples;
  final List<PackInstrument> instruments;
  final int totalBytes;

  /// The samples one kit needs, first variant per drum id.
  List<PackSample> samplesFor(PackKit kit) {
    final Map<String, PackSample> byDrum = <String, PackSample>{};
    for (final s in samples) {
      if (s.variant != kit.variant) continue;
      byDrum.putIfAbsent(s.drumId, () => s);
    }
    return byDrum.values.toList();
  }

  factory SamplePack.fromJson(Map<String, dynamic> j) => SamplePack(
        id: j['id'] as String,
        nameAr: j['nameAr'] as String,
        nameEn: j['nameEn'] as String? ?? '',
        author: j['author'] as String? ?? '',
        licence: j['licence'] as String,
        licenceUrl: j['licenceUrl'] as String? ?? '',
        sourceUrl: j['sourceUrl'] as String? ?? '',
        noteAr: j['noteAr'] as String? ?? '',
        kits: (j['kits'] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic e) => PackKit.fromJson(e as Map<String, dynamic>))
            .toList(),
        samples: (j['samples'] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic e) => PackSample.fromJson(e as Map<String, dynamic>))
            .toList(),
        totalBytes: (j['totalBytes'] as num?)?.toInt() ?? 0,
        instruments: (j['instruments'] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic e) =>
                PackInstrument.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  static SamplePack parse(String raw) =>
      SamplePack.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// The packs the app knows about, read from the bundled catalogue.
class PackCatalog {
  static const String indexAssetPath = 'assets/packs/index.json';
  static const String assetPath = 'assets/packs/stargate_cc0_drums.json';
  static const String registryAssetPath = 'assets/packs/registry.json';

  /// Every pack the app knows about, in the order the index lists them.
  static Future<List<SamplePack>> load() async {
    final rawIndex = await rootBundle.loadString(indexAssetPath);
    final index = jsonDecode(rawIndex) as Map<String, dynamic>;
    final names = (index['packs'] as List<dynamic>).cast<String>();
    final out = <SamplePack>[];
    for (final name in names) {
      final raw = await rootBundle.loadString('assets/packs/$name');
      out.add(SamplePack.parse(raw));
    }
    return out;
  }

  static Future<Map<String, dynamic>> registry() async {
    final raw = await rootBundle.loadString(registryAssetPath);
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}
