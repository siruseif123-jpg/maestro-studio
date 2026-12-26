import 'dart:math' as math;

import '../model/pattern.dart';

/// A maqam as the intervals it uses, in semitones from its root. A `.5` is a
/// half-flat (quarter tone): the note is played 50 cents below the semitone,
/// which the engine does by detuning the sample's playback speed.
class Maqam {
  const Maqam({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.degrees,
  });

  final String id;
  final String labelAr;
  final String labelEn;

  /// Seven degrees plus the octave.
  final List<double> degrees;

  /// How many degrees of this maqam carry a quarter tone.
  int get quarterToneCount =>
      degrees.where((double d) => d - d.floorToDouble() > 0.01).length;
}

/// The eight maqamat the composer writes in.
const List<Maqam> kMaqamat = <Maqam>[
  Maqam(
    id: 'ajam',
    labelAr: 'عجم',
    labelEn: 'Ajam (major)',
    degrees: <double>[0, 2, 4, 5, 7, 9, 11, 12],
  ),
  Maqam(
    id: 'nahawand',
    labelAr: 'نهاوند',
    labelEn: 'Nahawand (minor)',
    degrees: <double>[0, 2, 3, 5, 7, 8, 10, 12],
  ),
  Maqam(
    id: 'kurd',
    labelAr: 'كرد',
    labelEn: 'Kurd',
    degrees: <double>[0, 1, 3, 5, 7, 8, 10, 12],
  ),
  Maqam(
    id: 'hijaz',
    labelAr: 'حجاز',
    labelEn: 'Hijaz',
    degrees: <double>[0, 1, 4, 5, 7, 8, 10, 12],
  ),
  Maqam(
    id: 'bayati',
    labelAr: 'بياتي',
    labelEn: 'Bayati',
    degrees: <double>[0, 1.5, 3, 5, 7, 8, 10, 12],
  ),
  Maqam(
    id: 'saba',
    labelAr: 'صبا',
    labelEn: 'Saba',
    degrees: <double>[0, 1.5, 3, 4, 6, 8, 10, 12],
  ),
  Maqam(
    id: 'rast',
    labelAr: 'راست',
    labelEn: 'Rast',
    degrees: <double>[0, 2, 3.5, 5, 7, 9, 10.5, 12],
  ),
  Maqam(
    id: 'sikah',
    labelAr: 'سيكاه',
    labelEn: 'Sikah',
    degrees: <double>[0, 1.5, 3.5, 5, 7, 8.5, 10, 12],
  ),
];

/// An iqa' (rhythm) as 16-step doum/tek templates. Doum is the low hit, tek
/// the high one, so a template says what the darbuka player does on each step.
class Iqa {
  const Iqa({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.doum,
    required this.tek,
  });

  final String id;
  final String labelAr;
  final String labelEn;
  final List<int> doum;
  final List<int> tek;
}

const List<Iqa> kIqaat = <Iqa>[
  Iqa(
    id: 'maqsum',
    labelAr: 'مقسوم',
    labelEn: 'Maqsum',
    doum: <int>[0, 6],
    tek: <int>[2, 4, 8, 12],
  ),
  Iqa(
    id: 'baladi',
    labelAr: 'بلدي',
    labelEn: 'Baladi',
    doum: <int>[0, 2, 8],
    tek: <int>[4, 6, 12],
  ),
  Iqa(
    id: 'saidi',
    labelAr: 'سعيدي',
    labelEn: 'Saidi',
    doum: <int>[0, 4, 6],
    tek: <int>[2, 8, 12],
  ),
  Iqa(
    id: 'malfuf',
    labelAr: 'ملفوف',
    labelEn: 'Malfuf',
    doum: <int>[0, 8],
    tek: <int>[2, 4, 6, 10, 12, 14],
  ),
  Iqa(
    id: 'masmoudi',
    labelAr: 'مسموعي',
    labelEn: 'Masmoudi',
    doum: <int>[0, 2, 8],
    tek: <int>[6, 12],
  ),
  Iqa(
    id: 'dabke',
    labelAr: 'دابكة',
    labelEn: 'Dabke',
    doum: <int>[0, 6, 8],
    tek: <int>[4, 12],
  ),
  Iqa(
    id: 'shaabi',
    labelAr: 'شعبي',
    labelEn: 'Shaabi',
    doum: <int>[0, 6],
    tek: <int>[2, 8, 12],
  ),
  Iqa(
    id: 'fox',
    labelAr: 'فوكس',
    labelEn: 'Fox',
    doum: <int>[0, 8],
    tek: <int>[4, 12],
  ),
];

/// A western/urban genre: its own 16-step drum template plus the tempo it
/// usually sits at.
class Genre {
  const Genre({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.kick,
    required this.snare,
    required this.clap,
    required this.hat,
    required this.openhat,
    this.perc = const <int>[],
    this.iqa,
    this.bpmLow = 100,
    this.bpmHigh = 112,
    this.swing = 0,
    this.kitId = 'trap808',
    this.eastern = false,
    this.bassStyle = 'sustain',
    this.hatRoll = false,
    this.fill = true,
    this.leadOctave = 1,
  });

  final String id;
  final String labelAr;
  final String labelEn;
  final List<int> kick;
  final List<int> snare;
  final List<int> clap;
  final List<int> hat;
  final List<int> openhat;
  final List<int> perc;

  /// When set, the drums follow this iqa' instead of the western template.
  final String? iqa;

  /// The tempo range this genre really lives in. The mood only decides where
  /// inside the range the beat sits, so a genre can never drift out of its
  /// own tempo (house stays house, mahraganat stays mahraganat).
  final double bpmLow;
  final double bpmHigh;
  final double swing;
  final String kitId;
  final bool eastern;

  /// How the bass line moves: sustain (808 holds), offbeat, walk (jazz),
  /// syncopated (afro), tumbao (latin) or root (straight eighths).
  final String bassStyle;

  /// Adds a 16th hat roll on the last beat of the last bar.
  final bool hatRoll;

  /// Adds a tom/snare fill at the end of the last bar.
  final bool fill;

  /// Octave offset for the lead, so jazz and pop sit higher than trap.
  final int leadOctave;
}

const List<Genre> kGenres = <Genre>[
  Genre(
    id: 'trap',
    labelAr: 'تراب',
    labelEn: 'Trap',
    kick: <int>[0, 6, 10],
    snare: <int>[4, 12],
    clap: <int>[12],
    hat: <int>[0, 2, 4, 6, 8, 10, 12, 14],
    openhat: <int>[14],
    bpmLow: 102,
    bpmHigh: 114,
    bassStyle: 'sustain',
    hatRoll: true,
    leadOctave: 1,
  ),
  Genre(
    id: 'drill',
    labelAr: 'دريل',
    labelEn: 'Drill',
    kick: <int>[0, 3, 8, 11],
    snare: <int>[4, 12],
    clap: <int>[4, 12],
    hat: <int>[0, 2, 4, 6, 8, 10, 12, 14],
    openhat: <int>[15],
    bpmLow: 100,
    bpmHigh: 112,
    bassStyle: 'sustain',
    hatRoll: true,
    leadOctave: 1,
  ),
  Genre(
    id: 'afro',
    labelAr: 'أفرو',
    labelEn: 'Afro',
    kick: <int>[0, 6, 10, 14],
    snare: <int>[4, 12],
    clap: <int>[3, 11],
    hat: <int>[0, 2, 4, 6, 8, 10, 12, 14],
    openhat: <int>[7],
    perc: <int>[2, 5, 9, 13],
    bpmLow: 105,
    bpmHigh: 113,
    bassStyle: 'syncopated',
    leadOctave: 1,
  ),
  Genre(
    id: 'latin',
    labelAr: 'لاتين',
    labelEn: 'Latin',
    kick: <int>[0, 8],
    snare: <int>[3, 11],
    clap: <int>[6, 14],
    hat: <int>[0, 2, 4, 6, 8, 10, 12, 14],
    openhat: <int>[15],
    perc: <int>[4, 10],
    bpmLow: 92,
    bpmHigh: 102,
    bassStyle: 'tumbao',
    leadOctave: 1,
  ),
  Genre(
    id: 'pop',
    labelAr: 'بوب',
    labelEn: 'Pop',
    kick: <int>[0, 8],
    snare: <int>[4, 12],
    clap: <int>[12],
    hat: <int>[2, 6, 10, 14],
    openhat: <int>[14],
    bpmLow: 100,
    bpmHigh: 118,
    bassStyle: 'offbeat',
    leadOctave: 2,
  ),
  Genre(
    id: 'rock',
    labelAr: 'روك',
    labelEn: 'Rock',
    kick: <int>[0, 8, 10],
    snare: <int>[4, 12],
    clap: <int>[],
    hat: <int>[0, 2, 4, 6, 8, 10, 12, 14],
    openhat: <int>[14],
    bpmLow: 108,
    bpmHigh: 128,
    kitId: 'electro',
    bassStyle: 'root',
    fill: true,
    leadOctave: 1,
  ),
  Genre(
    id: 'jazz',
    labelAr: 'چاز',
    labelEn: 'Jazz',
    kick: <int>[0, 10],
    snare: <int>[6, 14],
    clap: <int>[],
    hat: <int>[0, 4, 8, 12],
    openhat: <int>[6, 14],
    perc: <int>[2, 10],
    swing: 0.12,
    bpmLow: 96,
    bpmHigh: 132,
    kitId: 'boombap',
    bassStyle: 'walk',
    fill: true,
    leadOctave: 2,
  ),
  Genre(
    id: 'lofi',
    labelAr: 'لوفي',
    labelEn: 'Lo-fi',
    kick: <int>[0, 10],
    snare: <int>[4, 12],
    clap: <int>[],
    hat: <int>[2, 6, 10, 14],
    openhat: <int>[7],
    swing: 0.16,
    bpmLow: 70,
    bpmHigh: 84,
    kitId: 'boombap',
    bassStyle: 'sustain',
    fill: false,
    leadOctave: 1,
  ),
  Genre(
    id: 'house',
    labelAr: 'هاوس',
    labelEn: 'House',
    kick: <int>[0, 4, 8, 12],
    snare: <int>[],
    clap: <int>[4, 12],
    hat: <int>[2, 6, 10, 14],
    openhat: <int>[2, 6, 10, 14],
    bpmLow: 121,
    bpmHigh: 128,
    kitId: 'electro',
    bassStyle: 'offbeat',
    hatRoll: false,
    leadOctave: 1,
  ),
  Genre(
    id: 'mahraganat',
    labelAr: 'مهرجانات',
    labelEn: 'Mahraganat',
    kick: <int>[0, 4, 8, 12],
    snare: <int>[],
    clap: <int>[3, 11],
    hat: <int>[0, 2, 4, 6, 8, 10, 12, 14],
    openhat: <int>[7, 15],
    perc: <int>[5, 13],
    bpmLow: 104,
    bpmHigh: 112,
    kitId: 'sha3bi',
    bassStyle: 'syncopated',
    hatRoll: true,
    leadOctave: 1,
  ),
  Genre(
    id: 'sha3bi',
    labelAr: 'شعبي مصري',
    labelEn: 'Egyptian shaabi',
    kick: <int>[],
    snare: <int>[],
    clap: <int>[],
    hat: <int>[0, 2, 4, 6, 8, 10, 12, 14],
    openhat: <int>[15],
    iqa: 'baladi',
    bpmLow: 96,
    bpmHigh: 108,
    kitId: 'sha3bi',
    eastern: true,
    bassStyle: 'sustain',
    fill: true,
    leadOctave: 1,
  ),
  Genre(
    id: 'oriental',
    labelAr: 'شرقي',
    labelEn: 'Oriental',
    kick: <int>[],
    snare: <int>[],
    clap: <int>[],
    hat: <int>[0, 2, 4, 6, 8, 10, 12, 14],
    openhat: <int>[],
    iqa: 'maqsum',
    bpmLow: 88,
    bpmHigh: 104,
    kitId: 'sha3bi',
    eastern: true,
    bassStyle: 'sustain',
    fill: true,
    leadOctave: 1,
  ),
];

/// A mood: the tempo, groove and maqamat that fit it. This is the only place
/// in the app where randomness is allowed, and it is seeded, so the same mood,
/// genre and seed always produce exactly the same beat.
class Mood {
  const Mood({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.bpmLow,
    required this.bpmHigh,
    required this.maqamIds,
    required this.density,
    required this.swing,
  });

  final String id;
  final String labelAr;
  final String labelEn;
  final double bpmLow;
  final double bpmHigh;
  final List<String> maqamIds;

  /// How busy the melody and the ghost notes are, 0..1.
  final double density;
  final double swing;
}

const List<Mood> kMoods = <Mood>[
  Mood(
    id: 'sad',
    labelAr: 'حزين',
    labelEn: 'Sad',
    bpmLow: 68,
    bpmHigh: 84,
    maqamIds: <String>['nahawand', 'kurd', 'bayati', 'saba'],
    density: 0.35,
    swing: 0.06,
  ),
  Mood(
    id: 'happy',
    labelAr: 'فرحان',
    labelEn: 'Happy',
    bpmLow: 100,
    bpmHigh: 118,
    maqamIds: <String>['ajam', 'rast', 'nahawand'],
    density: 0.6,
    swing: 0.04,
  ),
  Mood(
    id: 'energy',
    labelAr: 'طاقة',
    labelEn: 'Energy',
    bpmLow: 126,
    bpmHigh: 150,
    maqamIds: <String>['hijaz', 'rast', 'sikah'],
    density: 0.78,
    swing: 0,
  ),
  Mood(
    id: 'calm',
    labelAr: 'هادي',
    labelEn: 'Calm',
    bpmLow: 64,
    bpmHigh: 78,
    maqamIds: <String>['rast', 'bayati', 'ajam'],
    density: 0.3,
    swing: 0.08,
  ),
  Mood(
    id: 'romantic',
    labelAr: 'رومانسي',
    labelEn: 'Romantic',
    bpmLow: 78,
    bpmHigh: 92,
    maqamIds: <String>['nahawand', 'kurd', 'bayati'],
    density: 0.42,
    swing: 0.06,
  ),
  Mood(
    id: 'angry',
    labelAr: 'غاضب',
    labelEn: 'Angry',
    bpmLow: 140,
    bpmHigh: 162,
    maqamIds: <String>['hijaz', 'saba', 'kurd'],
    density: 0.85,
    swing: 0,
  ),
  Mood(
    id: 'longing',
    labelAr: 'حنين',
    labelEn: 'Longing',
    bpmLow: 84,
    bpmHigh: 100,
    maqamIds: <String>['bayati', 'saba', 'sikah'],
    density: 0.5,
    swing: 0.07,
  ),
  Mood(
    id: 'epic',
    labelAr: 'ملحمي',
    labelEn: 'Epic',
    bpmLow: 90,
    bpmHigh: 110,
    maqamIds: <String>['hijaz', 'rast', 'nahawand'],
    density: 0.65,
    swing: 0.02,
  ),
];

/// One decision the composer made, with the number behind it.
class MoodDecision {
  const MoodDecision(this.labelAr, this.value);
  final String labelAr;
  final String value;
}

class MoodComposer {
  static Maqam maqamById(String id) => kMaqamat.firstWhere(
    (Maqam m) => m.id == id,
    orElse: () => kMaqamat.first,
  );

  static Genre genreById(String id) =>
      kGenres.firstWhere((Genre g) => g.id == id, orElse: () => kGenres.first);

  static Mood moodById(String id) =>
      kMoods.firstWhere((Mood m) => m.id == id, orElse: () => kMoods.first);

  static Iqa iqaById(String id) =>
      kIqaat.firstWhere((Iqa i) => i.id == id, orElse: () => kIqaat.first);

  /// The seed a fresh press of "شكل تاني" uses. Stored in the project, so a
  /// beat can always be rebuilt exactly.
  static int nextSeed(int previous) => previous + 1;

  /// Builds a pattern. Deterministic: the same mood, genre, seed and bar count
  /// always give the same notes, the same velocities and the same tempo.
  static Pattern compose({
    required String moodId,
    required String genreId,
    required int seed,
    int bars = 2,
    String? kitId,
  }) => build(
    moodId: moodId,
    genreId: genreId,
    seed: seed,
    bars: bars,
    kitId: kitId,
  ).pattern;

  /// Same as [compose], but keeps every decision the composer made so the
  /// screen can show the numbers it used.
  static MoodResult build({
    required String moodId,
    required String genreId,
    required int seed,
    int bars = 2,
    String? kitId,
  }) {
    final Mood mood = moodById(moodId);
    final Genre genre = genreById(genreId);
    final math.Random rng = math.Random(seed);

    final Maqam maqam = maqamById(
      mood.maqamIds[rng.nextInt(mood.maqamIds.length)],
    );
    final int rootMidi = 36 + <int>[0, 2, 3, 5, 7][rng.nextInt(5)];
    // Where the mood sits on the slow-to-fast scale (0..1). The genre owns
    // the actual tempo range; the mood only picks a spot inside it.
    final double moodPos = (((mood.bpmLow + mood.bpmHigh) / 2) - 64.0) / 98.0;
    final double bpm =
        (genre.bpmLow +
                (genre.bpmHigh - genre.bpmLow) * moodPos.clamp(0.0, 1.0) +
                (rng.nextDouble() - 0.5))
            .clamp(genre.bpmLow, genre.bpmHigh);

    final Pattern p = Pattern(
      id: Pattern.newId(),
      name: '${mood.labelAr} • ${genre.labelAr}',
      bpm: bpm,
      swing: (mood.swing + genre.swing).clamp(0.0, 0.4),
      bars: bars,
      stepsPerBar: 16,
      kitId: kitId ?? genre.kitId,
    );
    p.tracks = Pattern.defaultTracks(p.totalSteps);

    final Track kick = p.trackById('kick')!;
    final Track snare = p.trackById('snare')!;
    final Track clap = p.trackById('clap')!;
    final Track hat = p.trackById('hat')!;
    final Track openhat = p.trackById('openhat')!;
    final Track perc = p.trackById('perc')!;
    final Track bass = p.trackById('bass')!;
    final Track lead = p.trackById('lead')!;

    void put(Track t, List<int> steps, double velocity) {
      for (var bar = 0; bar < bars; bar++) {
        for (final s in steps) {
          final i = bar * 16 + s;
          if (i < 0 || i >= p.totalSteps) continue;
          t.steps[i] = velocity;
        }
      }
    }

    // ---- drums: an iqa' for eastern genres, a western template otherwise.
    List<int> doumSteps;
    List<int> tekSteps;
    if (genre.iqa != null) {
      final Iqa iqa = iqaById(genre.iqa!);
      doumSteps = iqa.doum;
      tekSteps = iqa.tek;
      put(kick, doumSteps, 0.95);
      put(snare, tekSteps, 0.8);
      put(perc, tekSteps.map((int s) => s + 1).toList(), 0.4);
    } else {
      doumSteps = genre.kick;
      tekSteps = genre.snare;
      put(kick, genre.kick, 0.95);
      put(snare, genre.snare, 0.82);
      put(clap, genre.clap, 0.6);
      put(perc, genre.perc, 0.45);
    }
    put(hat, genre.hat, 0.36);
    put(openhat, genre.openhat, 0.32);

    // Density adds hats and ghost hits, always from the same seeded stream.
    for (var i = 0; i < p.totalSteps; i++) {
      if (hat.steps[i] == 0 && rng.nextDouble() < mood.density * 0.35) {
        hat.steps[i] = 0.22;
      }
      if (snare.steps[i] == 0 && rng.nextDouble() < mood.density * 0.12) {
        snare.steps[i] = 0.25;
      }
    }

    // ---- bass: the root on every doum, a maqam degree on the way back.
    double degreeToMidi(int degreeIndex, int octave) {
      final int idx = degreeIndex.clamp(0, maqam.degrees.length - 1);
      return rootMidi + maqam.degrees[idx] + 12.0 * octave;
    }

    void addBass(int step, double midi, int length, double velocity) {
      if (step < 0 || step >= p.totalSteps) return;
      bass.notes.add(
        Note(
          step: step,
          midi: midi.floor(),
          cents: ((midi - midi.floorToDouble()) * 100).round(),
          length: length,
          velocity: velocity,
        ),
      );
    }

    for (var bar = 0; bar < bars; bar++) {
      final int base = bar * 16;
      switch (genre.bassStyle) {
        case 'offbeat':
          for (final s in <int>[2, 6, 10, 14]) {
            addBass(base + s, degreeToMidi(0, 0), 1, 0.8);
          }
          for (final s in doumSteps) {
            addBass(base + s, degreeToMidi(0, 0), 1, 0.95);
          }
          break;
        case 'walk':
          final List<int> walk = <int>[0, 2, 4, 1];
          for (var beat = 0; beat < 4; beat++) {
            addBass(
              base + beat * 4,
              degreeToMidi(walk[(beat + bar) % 4], 0),
              3,
              0.85,
            );
          }
          break;
        case 'syncopated':
          for (final s in doumSteps) {
            addBass(base + s, degreeToMidi(0, 0), 2, 0.95);
            addBass(base + s + 3, degreeToMidi(4, 0), 1, 0.6);
          }
          break;
        case 'tumbao':
          addBass(base + 0, degreeToMidi(0, 0), 2, 0.95);
          addBass(base + 6, degreeToMidi(4, 0), 1, 0.7);
          addBass(base + 8, degreeToMidi(0, 0), 2, 0.9);
          addBass(base + 14, degreeToMidi(4, 0), 1, 0.7);
          break;
        case 'root':
          for (final s in <int>[0, 2, 4, 6, 8, 10, 12, 14]) {
            addBass(base + s, degreeToMidi(0, 0), 1, 0.85);
          }
          break;
        case 'sustain':
        default:
          for (final s in doumSteps) {
            final bool lift = rng.nextDouble() < 0.35;
            addBass(base + s, degreeToMidi(lift ? 2 : 0, 0), 4, 0.95);
          }
          break;
      }
    }

    // ---- lead: a phrase that walks the maqam on the tek steps.
    // The melody needs real positions to sit on: the tek steps, plus the
    // offbeats when the genre's snare pattern is too sparse to carry a line.
    final List<int> leadSteps = <int>{
      ...tekSteps,
      if (tekSteps.length < 4) ...<int>[2, 6, 10, 14],
      if (tekSteps.length < 4) ...<int>[0, 8],
    }.toList()..sort();
    int lastDegree = 0;
    for (var bar = 0; bar < bars; bar++) {
      for (final s in leadSteps) {
        final int step = bar * 16 + s;
        if (step >= p.totalSteps) continue;
        if (rng.nextDouble() > mood.density) continue;
        final int move = rng.nextInt(5) - 2; // -2..+2 degrees
        lastDegree = (lastDegree + move).clamp(0, 6);
        final double midi = degreeToMidi(lastDegree, genre.leadOctave);
        lead.notes.add(
          Note(
            step: step,
            midi: midi.floor(),
            cents: ((midi - midi.floorToDouble()) * 100).round(),
            length: rng.nextBool() ? 1 : 2,
            velocity: 0.6 + rng.nextDouble() * 0.25,
          ),
        );
      }
    }

    // ---- hat roll on the last beat (trap, drill, mahraganat).
    if (genre.hatRoll && bars > 0) {
      final int last = p.totalSteps - 4;
      for (var s = last; s < p.totalSteps; s++) {
        if (hat.steps[s] == 0) hat.steps[s] = 0.4;
      }
      hat.steps[p.totalSteps - 2] = 0.55;
    }

    // ---- fill at the end of the last bar: toms and a ghost snare.
    if (genre.fill && bars > 0) {
      final Track tom = p.trackById('tom')!;
      final int last = p.totalSteps - 4;
      for (var i = 0; i < 4; i++) {
        final int step = last + i;
        if (step >= p.totalSteps) break;
        if (i.isEven) {
          tom.steps[step] = 0.5 + i * 0.1;
        } else if (snare.steps[step] == 0) {
          snare.steps[step] = 0.35;
        }
      }
    }

    return MoodResult(
      pattern: p,
      mood: mood,
      genre: genre,
      maqam: maqam,
      rootMidi: rootMidi,
      iqa: genre.iqa == null ? null : iqaById(genre.iqa!),
      seed: seed,
    );
  }
}

/// A composed beat plus everything the composer decided on the way.
class MoodResult {
  MoodResult({
    required this.pattern,
    required this.mood,
    required this.genre,
    required this.maqam,
    required this.rootMidi,
    required this.iqa,
    required this.seed,
  });

  final Pattern pattern;
  final Mood mood;
  final Genre genre;
  final Maqam maqam;
  final int rootMidi;
  final Iqa? iqa;
  final int seed;

  String get maqamName =>
      iqa == null ? maqam.labelAr : '${maqam.labelAr} • ${iqa!.labelAr}';

  /// Every decision, with the number behind it.
  List<MoodDecision> get decisions => <MoodDecision>[
    MoodDecision('المزاج', '${mood.labelAr} (${mood.labelEn})'),
    MoodDecision('النوع', '${genre.labelAr} (${genre.labelEn})'),
    MoodDecision('المقام', '${maqam.labelAr} (${maqam.labelEn})'),
    MoodDecision(
      'الإيقاع',
      iqa == null
          ? 'قالب ${genre.labelEn}'
          : '${iqa!.labelAr} (${iqa!.labelEn})',
    ),
    MoodDecision('السرعة', '${pattern.bpm.toStringAsFixed(1)} BPM'),
    MoodDecision('السوينج', '${(pattern.swing * 100).round()}%'),
    MoodDecision('الجذر', '$rootMidi MIDI'),
    MoodDecision('أرباع التون', '${maqam.quarterToneCount} درجة في المقام'),
    MoodDecision('الأطوال', '${pattern.bars} بار × ${pattern.stepsPerBar}'),
    MoodDecision('الـseed', '$seed'),
  ];
}
