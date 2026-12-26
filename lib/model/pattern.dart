import 'dart:math' as math;

import 'drum_labels.dart';
import 'effects.dart';

/// Drum/percussion tracks ship with every project; melodic tracks carry notes.
enum TrackKind { drums, melodic }

class Note {
  int step;
  int midi;
  int length;
  double velocity;

  /// Detune in cents. Arabic maqamat need quarter tones (50 cents), which the
  /// engine plays by shifting the sample's speed by 2^(cents/1200).
  int cents;

  Note({
    required this.step,
    required this.midi,
    this.length = 1,
    this.velocity = 1.0,
    this.cents = 0,
  });

  Note copy() => Note(
        step: step,
        midi: midi,
        length: length,
        velocity: velocity,
        cents: cents,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'step': step,
        'midi': midi,
        'length': length,
        'velocity': velocity,
        'cents': cents,
      };

  static Note fromJson(Map<String, dynamic> j) => Note(
        step: (j['step'] as num).toInt(),
        midi: (j['midi'] as num).toInt(),
        length: (j['length'] as num?)?.toInt() ?? 1,
        velocity: (j['velocity'] as num?)?.toDouble() ?? 1.0,
        cents: (j['cents'] as num?)?.toInt() ?? 0,
      );
}

class Track {
  final String id;
  final String nameAr;
  final TrackKind kind;
  double volume;
  double pan;
  bool mute;
  bool solo;

  /// Drum tracks: velocity per step, 0 means the step is off.
  final List<double> steps;

  /// Melodic tracks: notes placed on the piano roll.
  final List<Note> notes;

  /// This channel's own effect chain (runs on the track's mixing bus).
  final EffectChain chain;

  Track({
    required this.id,
    required this.nameAr,
    required this.kind,
    this.volume = 0.85,
    this.pan = 0,
    this.mute = false,
    this.solo = false,
    List<double>? steps,
    List<Note>? notes,
    EffectChain? chain,
  })  : steps = steps ?? <double>[],
        notes = notes ?? <Note>[],
        chain = chain ?? EffectChain();

  bool get isDrum => kind == TrackKind.drums;

  Track copy() => Track(
        id: id,
        nameAr: nameAr,
        kind: kind,
        volume: volume,
        pan: pan,
        mute: mute,
        solo: solo,
        steps: List<double>.from(steps),
        notes: notes.map((n) => n.copy()).toList(),
        chain: chain.copy(),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'nameAr': nameAr,
        'kind': kind.name,
        'volume': volume,
        'pan': pan,
        'mute': mute,
        'solo': solo,
        'steps': steps,
        'notes': notes.map((n) => n.toJson()).toList(),
        'chain': chain.toJson(),
      };

  static Track fromJson(Map<String, dynamic> j) {
    final kind = TrackKind.values.firstWhere(
      (k) => k.name == (j['kind'] as String? ?? 'drums'),
      orElse: () => TrackKind.drums,
    );
    return Track(
      id: j['id'] as String,
      // الدرم بياخد اسمه من القائمة المشتركة، عشان مشروع قديم محفوظ
      // بأسماء قديمة يتصلح لوحده لما يتفتح.
      nameAr: kind == TrackKind.drums
          ? drumLabelAr(j['id'] as String)
          : (j['nameAr'] as String? ?? j['id'] as String),
      kind: kind,
      volume: (j['volume'] as num?)?.toDouble() ?? 0.85,
      pan: (j['pan'] as num?)?.toDouble() ?? 0,
      mute: j['mute'] as bool? ?? false,
      solo: j['solo'] as bool? ?? false,
      steps: (j['steps'] as List<dynamic>? ?? <dynamic>[])
          .map((e) => (e as num).toDouble())
          .toList(),
      notes: (j['notes'] as List<dynamic>? ?? <dynamic>[])
          .map((e) => Note.fromJson(e as Map<String, dynamic>))
          .toList(),
      chain: EffectChain.fromJson(j['chain'] as List<dynamic>?),
    );
  }
}

/// A whole track's worth of arrangement: kit, tempo, groove, tracks.
class Pattern {
  String id;
  String name;
  double bpm;
  double swing;
  int bars;
  int stepsPerBar;
  String kitId;
  double masterGain;
  String masterPreset;

  /// Which downloaded real instrument plays the bass and the lead, as
  /// `packId/instrumentId`. Null means the synthesized voice.
  String? bassInstrument;
  String? leadInstrument;

  /// How the beat was generated, so the same seed can rebuild it exactly.
  int? moodSeed;
  String? moodId;
  String? genreId;
  List<Track> tracks;

  /// Master bus chain: EQ/compressor/saturation/limiter across the whole mix.
  EffectChain masterChain;

  Pattern({
    required this.id,
    required this.name,
    this.bpm = 90,
    this.swing = 0,
    this.bars = 1,
    this.stepsPerBar = 16,
    this.kitId = 'trap808',
    this.masterGain = 0.9,
    this.masterPreset = 'balanced',
    this.bassInstrument,
    this.leadInstrument,
    this.moodSeed,
    this.moodId,
    this.genreId,
    List<Track>? tracks,
    EffectChain? masterChain,
  })  : tracks = tracks ?? <Track>[],
        masterChain = masterChain ??
            EffectChain(effects: <Effect>[Effect(type: EffectType.limiter)]);

  int get totalSteps => bars * stepsPerBar;

  /// 16th-note duration for the current tempo.
  Duration get stepDuration => Duration(
      microseconds: (60000000.0 / bpm / 4.0).round().clamp(1000, 4000000));

  double get barDuration => (60.0 / bpm) * 4.0;

  bool get hasSolo => tracks.any((t) => t.solo);

  Track? trackById(String id) {
    for (final t in tracks) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Grow or shrink every drum lane when the bar/step count changes.
  void resize(int newBars, int newStepsPerBar) {
    bars = newBars;
    stepsPerBar = newStepsPerBar;
    final total = totalSteps;
    for (final t in tracks) {
      if (t.isDrum) {
        if (t.steps.length < total) {
          t.steps.addAll(List<double>.filled(total - t.steps.length, 0, growable: true));
        } else if (t.steps.length > total) {
          t.steps.removeRange(total, t.steps.length);
        }
      } else {
        t.notes.removeWhere((n) => n.step >= total);
      }
    }
  }

  Pattern copy() => Pattern(
        id: id,
        name: name,
        bpm: bpm,
        swing: swing,
        bars: bars,
        stepsPerBar: stepsPerBar,
        kitId: kitId,
        masterGain: masterGain,
        masterPreset: masterPreset,
        bassInstrument: bassInstrument,
        leadInstrument: leadInstrument,
        moodSeed: moodSeed,
        moodId: moodId,
        genreId: genreId,
        tracks: tracks.map((t) => t.copy()).toList(),
        masterChain: masterChain.copy(),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'id': id,
        'name': name,
        'bpm': bpm,
        'swing': swing,
        'bars': bars,
        'stepsPerBar': stepsPerBar,
        'kitId': kitId,
        'masterGain': masterGain,
        'masterPreset': masterPreset,
        'bassInstrument': bassInstrument,
        'leadInstrument': leadInstrument,
        'moodSeed': moodSeed,
        'moodId': moodId,
        'genreId': genreId,
        'tracks': tracks.map((t) => t.toJson()).toList(),
        'masterChain': masterChain.toJson(),
      };

  static Pattern fromJson(Map<String, dynamic> j) {
    final p = Pattern(
      id: j['id'] as String,
      name: j['name'] as String? ?? 'مشروع',
      bpm: (j['bpm'] as num?)?.toDouble() ?? 90,
      swing: (j['swing'] as num?)?.toDouble() ?? 0,
      bars: (j['bars'] as num?)?.toInt() ?? 1,
      stepsPerBar: (j['stepsPerBar'] as num?)?.toInt() ?? 16,
      kitId: j['kitId'] as String? ?? 'trap808',
      masterGain: (j['masterGain'] as num?)?.toDouble() ?? 0.9,
      masterPreset: j['masterPreset'] as String? ?? 'balanced',
      bassInstrument: j['bassInstrument'] as String?,
      leadInstrument: j['leadInstrument'] as String?,
      moodSeed: (j['moodSeed'] as num?)?.toInt(),
      moodId: j['moodId'] as String?,
      genreId: j['genreId'] as String?,
      tracks: (j['tracks'] as List<dynamic>? ?? <dynamic>[])
          .map((e) => Track.fromJson(e as Map<String, dynamic>))
          .toList(),
      masterChain: j['masterChain'] == null
          ? null
          : EffectChain.fromJson(j['masterChain'] as List<dynamic>),
    );
    if (p.tracks.isEmpty) {
      p.tracks = defaultTracks(p.totalSteps);
    }
    // Projects saved before the tom/rim lanes existed get them added here, so
    // an old project still opens with a full grid.
    final defaults = defaultTracks(p.totalSteps);
    for (var i = 0; i < defaults.length; i++) {
      final d = defaults[i];
      if (!p.tracks.any((Track t) => t.id == d.id)) {
        p.tracks.insert(i.clamp(0, p.tracks.length), d);
      }
    }
    for (final t in p.tracks) {
      if (t.isDrum && t.steps.length < p.totalSteps) {
        t.steps.addAll(
            List<double>.filled(p.totalSteps - t.steps.length, 0, growable: true));
      }
    }
    return p;
  }

  static List<Track> defaultTracks(int totalSteps) {
    Track drum(String id, String name, {double volume = 0.85}) => Track(
          id: id,
          nameAr: name,
          kind: TrackKind.drums,
          volume: volume,
          steps: List<double>.filled(totalSteps, 0, growable: true),
        );
    return <Track>[
      drum('kick', drumLabelAr('kick'), volume: 0.95),
      drum('snare', drumLabelAr('snare'), volume: 0.8),
      drum('clap', drumLabelAr('clap'), volume: 0.7),
      drum('hat', drumLabelAr('hat'), volume: 0.48),
      drum('openhat', drumLabelAr('openhat'), volume: 0.44),
      drum('perc', drumLabelAr('perc'), volume: 0.55),
      drum('tom', drumLabelAr('tom'), volume: 0.6),
      drum('rim', drumLabelAr('rim'), volume: 0.45),
      Track(
        id: 'bass',
        nameAr: 'باس',
        kind: TrackKind.melodic,
        volume: 0.9,
        notes: <Note>[],
      ),
      Track(
        id: 'lead',
        nameAr: 'لِيد',
        kind: TrackKind.melodic,
        volume: 0.65,
        notes: <Note>[],
      ),
    ];
  }

  static String newId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    return 'p$now';
  }

  /// A starting point that already sounds like a beat, so the first screen the
  /// user sees is music and not an empty grid.
  static Pattern starter({String name = 'بيت جديد'}) {
    final p = Pattern(id: newId(), name: name, bpm: 92);
    p.tracks = defaultTracks(p.totalSteps);
    final kick = p.trackById('kick')!;
    final snare = p.trackById('snare')!;
    final hat = p.trackById('hat')!;
    final openhat = p.trackById('openhat')!;
    final clap = p.trackById('clap')!;
    final bass = p.trackById('bass')!;

    for (final i in <int>[0, 6, 10]) {
      kick.steps[i] = 1.0;
    }
    for (final i in <int>[4, 12]) {
      snare.steps[i] = 0.9;
    }
    clap.steps[12] = 0.6;
    for (var i = 0; i < p.totalSteps; i += 2) {
      hat.steps[i] = i % 4 == 0 ? 0.7 : 0.45;
    }
    openhat.steps[14] = 0.55;

    bass.notes.addAll(<Note>[
      Note(step: 0, midi: 36, length: 2, velocity: 0.95),
      Note(step: 6, midi: 36, length: 2, velocity: 0.8),
      Note(step: 10, midi: 39, length: 2, velocity: 0.9),
      Note(step: 14, midi: 34, length: 2, velocity: 0.85),
    ]);
    return p;
  }
}

/// Master presets map to a limiter/compressor setting in the audio engine.
class MasterPreset {
  final String id;
  final String labelAr;
  final double thresholdDb;
  final double ceilingDb;
  final double drive;

  const MasterPreset({
    required this.id,
    required this.labelAr,
    required this.thresholdDb,
    required this.ceilingDb,
    this.drive = 1.0,
  });

  static const List<MasterPreset> all = <MasterPreset>[
    MasterPreset(
        id: 'balanced',
        labelAr: 'متوازن',
        thresholdDb: -3,
        ceilingDb: -1,
        drive: 1.0),
    MasterPreset(
        id: 'loud',
        labelAr: 'عالي',
        thresholdDb: -8,
        ceilingDb: -0.6,
        drive: 1.25),
    MasterPreset(
        id: 'loudest',
        labelAr: 'أعلى حاجة',
        thresholdDb: -12,
        ceilingDb: -0.3,
        drive: 1.45),
    MasterPreset(
        id: 'gentle',
        labelAr: 'هادي',
        thresholdDb: -1,
        ceilingDb: -1.5,
        drive: 1.0),
  ];

  static MasterPreset byId(String id) {
    for (final p in all) {
      if (p.id == id) return p;
    }
    return all.first;
  }
}

/// Clamp helpers used by the UI so a bad value can never reach the audio
/// thread.
double clampBpm(double v) => v.clamp(40.0, 220.0);
double clampSwing(double v) => v.clamp(0.0, 0.6);
double clampGain(double v) => v.clamp(0.0, 1.5);
double clampPan(double v) => math.max(-1.0, math.min(1.0, v));
