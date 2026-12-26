import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/dsp.dart';
import 'package:maestro/audio/mood_composer.dart';
import 'package:maestro/model/pattern.dart';

String signature(Pattern p) => jsonEncode(<String, dynamic>{
  'bpm': p.bpm.toStringAsFixed(3),
  'swing': p.swing.toStringAsFixed(3),
  'kit': p.kitId,
  'tracks': p.tracks
      .map(
        (Track t) => <String, dynamic>{
          'id': t.id,
          'steps': t.steps,
          'notes': t.notes
              .map((Note n) => <int>[n.step, n.midi, n.cents, n.length])
              .toList(),
        },
      )
      .toList(),
});

void main() {
  test('the same mood, genre and seed always build the same beat', () {
    final MoodResult a = MoodComposer.build(
      moodId: 'sad',
      genreId: 'oriental',
      seed: 7,
    );
    final MoodResult b = MoodComposer.build(
      moodId: 'sad',
      genreId: 'oriental',
      seed: 7,
    );
    expect(signature(a.pattern), signature(b.pattern));
    expect(a.decisions.length, b.decisions.length);
    for (var i = 0; i < a.decisions.length; i++) {
      expect(a.decisions[i].value, b.decisions[i].value);
    }
  });

  test('a new seed changes the beat', () {
    final MoodResult a = MoodComposer.build(
      moodId: 'sad',
      genreId: 'oriental',
      seed: 7,
    );
    final MoodResult b = MoodComposer.build(
      moodId: 'sad',
      genreId: 'oriental',
      seed: 8,
    );
    expect(signature(a.pattern), isNot(signature(b.pattern)));
  });

  test('every mood and genre stays inside the musical ranges', () {
    for (final Mood m in kMoods) {
      for (final Genre g in kGenres) {
        final Pattern p = MoodComposer.compose(
          moodId: m.id,
          genreId: g.id,
          seed: 3,
        );
        expect(p.bpm, inInclusiveRange(60, 180), reason: '${m.id}/${g.id}');
        // The genre owns the tempo: a mood can only move the beat inside the
        // genre's real range, never outside it.
        expect(
          p.bpm,
          inInclusiveRange(g.bpmLow, g.bpmHigh),
          reason: '${m.id}/${g.id} left the genre tempo range',
        );
        expect(p.swing, inInclusiveRange(0, 0.4));
        expect(p.tracks.length, 10);
        for (final Track t in p.tracks) {
          if (t.isDrum) {
            expect(
              t.steps.length,
              p.totalSteps,
              reason: '${m.id}/${g.id}/${t.id}',
            );
            for (final double v in t.steps) {
              expect(v, inInclusiveRange(0, 1));
            }
          } else {
            for (final Note n in t.notes) {
              expect(n.step, inInclusiveRange(0, p.totalSteps - 1));
              expect(n.velocity, inInclusiveRange(0.01, 1));
              expect(n.cents == 0 || n.cents == 50 || n.cents == -50, isTrue);
            }
          }
        }
      }
    }
  });

  test('the beat has drums and a melody, not just a grid', () {
    final Pattern p = MoodComposer.compose(
      moodId: 'happy',
      genreId: 'trap',
      seed: 1,
    );
    final Iterable<Track> drums = p.tracks.where((Track t) => t.isDrum);
    final int hits = drums.fold<int>(
      0,
      (int a, Track t) => a + t.steps.where((double v) => v > 0).length,
    );
    expect(hits, greaterThan(8));
    expect(p.trackById('bass')!.notes, isNotEmpty);
    expect(p.trackById('lead')!.notes, isNotEmpty);
  });

  test('eastern genres play an iqa and use the eastern kit', () {
    for (final String id in <String>['sha3bi', 'oriental']) {
      final MoodResult r = MoodComposer.build(
        moodId: 'longing',
        genreId: id,
        seed: 2,
      );
      expect(r.iqa, isNotNull);
      expect(r.pattern.kitId, 'sha3bi');
      final Track kick = r.pattern.trackById('kick')!;
      for (final int s in r.iqa!.doum) {
        expect(kick.steps[s], greaterThan(0), reason: 'doum $s');
      }
    }
  });

  test('quarter tones come out as 50 cent detunes', () {
    expect(MoodComposer.maqamById('bayati').quarterToneCount, greaterThan(0));
    expect(MoodComposer.maqamById('rast').quarterToneCount, greaterThan(0));
    expect(MoodComposer.maqamById('ajam').quarterToneCount, 0);
    var found = 0;
    for (var seed = 0; seed < 40 && found < 5; seed++) {
      final Pattern p = MoodComposer.compose(
        moodId: 'longing',
        genreId: 'oriental',
        seed: seed,
      );
      for (final Track t in p.tracks.where((Track t) => !t.isDrum)) {
        for (final Note n in t.notes) {
          if (n.cents == 50) found++;
        }
      }
    }
    expect(found, greaterThan(0));
  });

  test('a quarter tone shifts the sample by 3 percent, not the rhythm', () {
    expect(centsToSpeed(0), 1.0);
    expect(centsToSpeed(50), closeTo(1.0293, 0.0001));
    expect(centsToSpeed(-50), closeTo(0.9715, 0.0001));
    // A half second note gets 14 ms shorter; one 16th at 80 BPM is 187 ms.
    final double shortened = 0.5 / centsToSpeed(50);
    expect((0.5 - shortened) * 1000, closeTo(14.2, 0.5));
    expect(shortened, lessThan(0.5));
  });

  test('cents survive a project round trip', () {
    final Note n = Note(step: 3, midi: 41, length: 2, velocity: 0.8, cents: 50);
    final Note back = Note.fromJson(
      jsonDecode(jsonEncode(n.toJson())) as Map<String, dynamic>,
    );
    expect(back.cents, 50);
    expect(back.copy().cents, 50);
    final Pattern p = MoodComposer.compose(
      moodId: 'sad',
      genreId: 'oriental',
      seed: 5,
    );
    final Pattern restored = Pattern.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
    );
    expect(signature(restored), signature(p));
  });

  test('every genre sounds like its own genre', () {
    final Map<String, String> grids = <String, String>{};
    for (final Genre g in kGenres) {
      final Pattern p = MoodComposer.compose(
        moodId: 'sad',
        genreId: g.id,
        seed: 5,
      );
      final String sig = p.tracks
          .where((Track t) => t.isDrum)
          .map(
            (Track t) =>
                '${t.id}:${t.steps.map((double v) => v > 0 ? 1 : 0).join()}',
          )
          .join('|');
      for (final MapEntry<String, String> e in grids.entries) {
        expect(
          sig,
          isNot(e.value),
          reason: '${g.id} and ${e.key} build the same drum grid',
        );
      }
      grids[g.id] = sig;
    }
    expect(grids.length, kGenres.length);
  });

  test('every genre gets a bass line and a melody', () {
    for (final Genre g in kGenres) {
      final Pattern p = MoodComposer.compose(
        moodId: 'happy',
        genreId: g.id,
        seed: 2,
      );
      expect(p.trackById('bass')!.notes, isNotEmpty, reason: g.id);
      expect(
        p.trackById('lead')!.notes.length,
        greaterThanOrEqualTo(4),
        reason: '${g.id} has almost no melody',
      );
    }
  });

  test('fills and hat rolls only happen where the genre asks for them', () {
    final Pattern trap = MoodComposer.compose(
      moodId: 'sad',
      genreId: 'trap',
      seed: 3,
    );
    final Track trapTom = trap.trackById('tom')!;
    expect(trapTom.steps.where((double v) => v > 0), isNotEmpty);
    final Track trapHat = trap.trackById('hat')!;
    for (var s = trap.totalSteps - 4; s < trap.totalSteps; s++) {
      expect(
        trapHat.steps[s],
        greaterThan(0),
        reason: 'trap should roll hats on the last beat',
      );
    }
    final Pattern lofi = MoodComposer.compose(
      moodId: 'sad',
      genreId: 'lofi',
      seed: 3,
    );
    expect(
      lofi.trackById('tom')!.steps.where((double v) => v > 0),
      isEmpty,
      reason: 'lofi has no fill',
    );
  });

  test('a beat remembers the seed it was built from', () {
    final Pattern p = MoodComposer.compose(
      moodId: 'epic',
      genreId: 'drill',
      seed: 91,
    );
    p
      ..moodId = 'epic'
      ..genreId = 'drill'
      ..moodSeed = 91;
    final Pattern back = Pattern.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
    );
    expect(back.moodSeed, 91);
    expect(back.moodId, 'epic');
    expect(back.genreId, 'drill');
    final Pattern again = MoodComposer.compose(
      moodId: back.moodId!,
      genreId: back.genreId!,
      seed: back.moodSeed!,
    );
    expect(signature(again), signature(p));
  });

  test('the iqaat and the genre templates are valid 16 step grids', () {
    for (final Iqa i in kIqaat) {
      expect(i.doum, isNotEmpty);
      for (final int s in <int>[...i.doum, ...i.tek]) {
        expect(s, inInclusiveRange(0, 15), reason: i.id);
      }
      for (final int s in i.doum) {
        expect(
          i.tek.contains(s),
          isFalse,
          reason: '${i.id}: doum and tek overlap at $s',
        );
      }
    }
    for (final Genre g in kGenres) {
      for (final int s in <int>[
        ...g.kick,
        ...g.snare,
        ...g.clap,
        ...g.hat,
        ...g.openhat,
        ...g.perc,
      ]) {
        expect(s, inInclusiveRange(0, 15), reason: g.id);
      }
      expect(g.hat, isNotEmpty, reason: g.id);
    }
  });
}
