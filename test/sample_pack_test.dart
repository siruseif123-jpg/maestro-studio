import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/model/sample_pack.dart';

/// The sound library is a licence promise, so it is tested like one: every
/// file listed must have a public https source, a full sha256 and a licence
/// that allows shipping the sounds.
void main() {
  late Map<String, dynamic> rawPack;
  late Map<String, dynamic> rawRegistry;
  late SamplePack pack;

  setUpAll(() {
    rawPack = jsonDecode(File(PackCatalog.assetPath).readAsStringSync())
        as Map<String, dynamic>;
    rawRegistry = jsonDecode(File(PackCatalog.registryAssetPath).readAsStringSync())
        as Map<String, dynamic>;
    pack = SamplePack.fromJson(rawPack);
  });

  test('pack carries a licence that allows commercial use and redistribution', () {
    expect(pack.licence, contains('CC0'));
    expect(pack.licenceUrl, startsWith('https://'));
    expect(pack.sourceUrl, startsWith('https://github.com/'));
    expect(pack.noteAr, isNotEmpty);
  });

  test('every sample has a public url, a full hash and a real size', () {
    expect(pack.samples.length, greaterThanOrEqualTo(32));
    for (final s in pack.samples) {
      expect(s.url, startsWith('https://'), reason: s.name);
      expect(s.url, contains('/main/'), reason: s.name);
      expect(s.sha256.length, 64, reason: s.name);
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(s.sha256), isTrue,
          reason: s.name);
      expect(s.bytes, greaterThan(1000), reason: s.name);
      expect(s.name, endsWith('.wav'), reason: s.name);
    }
  });

  test('each kit resolves to one sample per drum', () {
    for (final kit in pack.kits) {
      final files = pack.samplesFor(kit);
      expect(files.length, 8, reason: kit.id);
      expect(files.map((PackSample s) => s.drumId).toSet().length, 8);
      for (final f in files) {
        expect(f.variant, kit.variant);
      }
    }
    expect(pack.kits.length, greaterThanOrEqualTo(2));
    final variants = pack.kits.map((PackKit k) => k.variant).toSet();
    expect(variants.length, pack.kits.length,
        reason: 'each kit must use its own set of samples');
  });

  test('the in-app registry matches the catalogue hash for hash', () {
    final packs = rawRegistry['packs'] as List<dynamic>;
    expect(packs.length, 1);
    final files = (packs.first as Map<String, dynamic>)['files'] as List<dynamic>;
    expect(files.length, pack.samples.length);
    final Map<String, String> registered = <String, String>{
      for (final f in files)
        (f as Map<String, dynamic>)['sourcePath'] as String:
            f['sha256'] as String,
    };
    for (final s in pack.samples) {
      expect(registered[s.sourcePath], s.sha256, reason: s.name);
    }
    expect(rawRegistry['licence'], pack.licence);
  });

  test('total size matches the sum of the files', () {
    final sum = pack.samples.fold<int>(0, (int a, PackSample s) => a + s.bytes);
    expect(pack.totalBytes, sum);
  });
}
