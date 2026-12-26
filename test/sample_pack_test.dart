import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/model/sample_pack.dart';

/// The sound library is a licence promise, so it is tested like one: every
/// file listed must have a public https source, a full sha256 and a licence
/// that allows shipping the sounds.
void main() {
  late Map<String, dynamic> rawRegistry;
  late List<SamplePack> packs;

  setUpAll(() {
    final index = jsonDecode(
      File(PackCatalog.indexAssetPath).readAsStringSync(),
    ) as Map<String, dynamic>;
    packs = <SamplePack>[
      for (final name in (index['packs'] as List<dynamic>).cast<String>())
        SamplePack.parse(File('assets/packs/$name').readAsStringSync()),
    ];
    rawRegistry = jsonDecode(
      File(PackCatalog.registryAssetPath).readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  test('the index lists the shipped packs', () {
    expect(packs.length, greaterThanOrEqualTo(3));
    expect(packs.map((SamplePack p) => p.id).toSet().length, packs.length);
  });

  test('every pack carries a licence that allows commercial use', () {
    for (final SamplePack pack in packs) {
      expect(pack.licence, contains('CC0'), reason: pack.id);
      expect(pack.licenceUrl, startsWith('https://'), reason: pack.id);
      expect(
        pack.sourceUrl,
        startsWith('https://github.com/'),
        reason: pack.id,
      );
      expect(pack.noteAr, isNotEmpty, reason: pack.id);
      expect(pack.author, isNotEmpty, reason: pack.id);
    }
  });

  test('every sample has a public url, a full hash and a real size', () {
    final int total = packs.fold<int>(
      0,
      (int a, SamplePack p) => a + p.samples.length,
    );
    expect(total, greaterThanOrEqualTo(48));
    for (final SamplePack pack in packs)
      for (final s in pack.samples) {
        expect(s.url, startsWith('https://'), reason: s.name);
        expect(
          s.url,
          anyOf(contains('/main/'), contains('/master/')),
          reason: s.name,
        );
        expect(s.sha256.length, 64, reason: s.name);
        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(s.sha256),
          isTrue,
          reason: s.name,
        );
        expect(s.bytes, greaterThan(1000), reason: s.name);
        expect(s.name, endsWith('.wav'), reason: s.name);
      }
  });

  test('each kit resolves to one sample per drum', () {
    for (final SamplePack pack in packs.where(
      (SamplePack p) => p.kits.isNotEmpty,
    ))
      for (final kit in pack.kits) {
        final files = pack.samplesFor(kit);
        expect(files.length, 8, reason: kit.id);
        expect(files.map((PackSample s) => s.drumId).toSet().length, 8);
        for (final f in files) {
          expect(f.variant, kit.variant);
        }
      }
    for (final SamplePack pack in packs.where(
      (SamplePack p) => p.kits.isNotEmpty,
    )) {
      expect(pack.kits.length, greaterThanOrEqualTo(2), reason: pack.id);
      final variants = pack.kits.map((PackKit k) => k.variant).toSet();
      expect(
        variants.length,
        pack.kits.length,
        reason: 'each kit must use its own set of samples: ${pack.id}',
      );
    }
  });

  test('the in-app registry matches every pack hash for hash', () {
    final registered = rawRegistry['packs'] as List<dynamic>;
    expect(registered.length, packs.length);
    for (final SamplePack pack in packs) {
      Map<String, dynamic>? entry;
      for (final dynamic e in registered) {
        if ((e as Map<String, dynamic>)['id'] == pack.id) entry = e;
      }
      expect(entry, isNotNull, reason: pack.id);
      final files = entry!['files'] as List<dynamic>;
      expect(files.length, pack.samples.length, reason: pack.id);
      final Map<String, String> hashes = <String, String>{
        for (final dynamic f in files)
          (f as Map<String, dynamic>)['sourcePath'] as String:
              f['sha256'] as String,
      };
      for (final s in pack.samples) {
        expect(hashes[s.sourcePath], s.sha256, reason: s.name);
      }
      expect(entry['licence'], pack.licence);
    }
  });

  test('instrument packs list real notes with hashes', () {
    final withInstruments = packs
        .where((SamplePack p) => p.instruments.isNotEmpty)
        .toList();
    expect(withInstruments, isNotEmpty);
    for (final SamplePack pack in withInstruments) {
      for (final PackInstrument inst in pack.instruments) {
        expect(inst.notes.length, greaterThanOrEqualTo(4), reason: inst.id);
        expect(inst.lowMidi, lessThan(inst.highMidi), reason: inst.id);
        for (final PackInstrumentNote n in inst.notes) {
          expect(n.url, startsWith('https://'), reason: n.name);
          expect(n.sha256.length, 64, reason: n.name);
          expect(n.bytes, greaterThan(1000), reason: n.name);
        }
        final midis = inst.notes.map((PackInstrumentNote n) => n.midi).toSet();
        expect(
          midis.length,
          inst.notes.length,
          reason: '${inst.id}: two notes share a MIDI number',
        );
      }
    }
  });

  test('note names parse to the right MIDI numbers', () {
    expect(midiFromNoteName('C4'), 60);
    expect(midiFromNoteName('A4'), 69);
    expect(midiFromNoteName('C1'), 24);
    expect(midiFromNoteName('C7'), 96);
    expect(midiFromNoteName('F#3'), 54);
    expect(midiFromNoteName('Bb2'), 46);
    expect(() => midiFromNoteName('H4'), throwsFormatException);
  });

  test('total size matches the sum of the files', () {
    for (final SamplePack pack in packs) {
      final sum =
          pack.samples.fold<int>(0, (int a, PackSample s) => a + s.bytes) +
          pack.instruments.fold<int>(
            0,
            (int a, PackInstrument i) =>
                a +
                i.notes.fold<int>(
                  0,
                  (int b, PackInstrumentNote n) => b + n.bytes,
                ),
          );
      expect(pack.totalBytes, sum, reason: pack.id);
    }
  });
}
