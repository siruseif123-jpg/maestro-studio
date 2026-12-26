import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../state/pack_store.dart';

import '../model/pattern.dart';
import '../model/effects.dart';
import 'dsp.dart';
import 'kit_cache.dart';
import 'kit_synth.dart';

/// Which MIDI notes get a rendered sample. Two octaves cover every bass line
/// and melody a phone beat needs; outside the range we transpose by playback
/// speed instead of generating more samples.
const int kMidiLow = 24;
const int kMidiHigh = 48;

class GeneratedKit {
  const GeneratedKit(this.drums, this.voices);

  final Map<String, Uint8List> drums;
  final Map<String, Map<int, Uint8List>> voices;
}

/// Runs in a background isolate: pure Dart DSP, no plugins touched.
GeneratedKit generateKit(String kitId) {
  final spec = KitLibrary.byId(kitId);
  final drums = <String, Uint8List>{};
  for (final id in drumSoundIds) {
    final recipe = spec.drums[id];
    if (recipe == null) continue;
    drums[id] = wavMono(renderDrum(recipe, kSampleRate), kSampleRate);
  }
  final voices = <String, Map<int, Uint8List>>{};
  for (final voice in melodicVoiceIds) {
    final map = <int, Uint8List>{};
    for (var midi = kMidiLow; midi <= kMidiHigh; midi++) {
      final hz = midiToHz(midi);
      final buf = voice == 'bass'
          ? renderBass(
              hz,
              kSampleRate,
              decay: spec.bassDecay,
              drive: spec.bassDrive,
            )
          : renderLead(hz, kSampleRate, brightness: spec.leadBright);
      map[midi] = wavMono(buf, kSampleRate);
    }
    voices[voice] = map;
  }
  return GeneratedKit(drums, voices);
}

const int kSampleRate = 44100;

/// Thin wrapper around the single SoLoud engine.
///
/// Everything that must never allocate or block lives behind these calls: the
/// audio thread only ever sees already-loaded sources and scalar parameters.
class MaestroEngine {
  MaestroEngine._();

  static final MaestroEngine instance = MaestroEngine._();

  final SoLoud _so = SoLoud.instance;

  bool _ready = false;

  /// آخر جين ماستر اتطبّق، عشان نعيد تأكيده بعد التسجيل.
  double _masterGain = 0.9;
  bool get ready => _ready;

  String? _kitId;
  String? get kitId => _kitId;

  final Map<String, AudioSource> _drums = <String, AudioSource>{};

  /// The same kit, played backwards, for the reverse performance effect.
  final Map<String, AudioSource> _revDrums = <String, AudioSource>{};

  /// Voices started recently, so a tape stop can spool them down.
  final List<SoundHandle> _live = <SoundHandle>[];

  /// Last drum hit, so a stutter repeats what the user actually played.
  String? _lastDrum;
  double _lastDrumVelocity = 1.0;

  /// When true every drum hit plays its reversed sample.
  bool reverseMode = false;
  final Map<String, Map<int, AudioSource>> _voices =
      <String, Map<int, AudioSource>>{};

  /// One mixing bus per track: that is where each channel's effect chain
  /// lives, so the filters run on the engine's own audio thread.
  final Map<String, Bus> _buses = <String, Bus>{};

  static const List<String> chainTrackIds = <String>[
    'kick',
    'snare',
    'clap',
    'hat',
    'openhat',
    'perc',
    'tom',
    'rim',
    'bass',
    'lead',
  ];

  Future<void> init() async {
    if (_ready) return;
    // A phone can hang instead of failing: the audio device may simply never
    // answer. Each attempt gets its own deadline so a hang falls through to
    // the next, plainer configuration instead of freezing the boot screen.
    Object? lastError;
    final List<Future<void> Function()> attempts = <Future<void> Function()>[
      () => _so
          .init(
            sampleRate: kSampleRate,
            bufferSize: 2048,
            lowLatency: true,
            devicePeriodFrames: 512,
            renderAheadFrames: 1536,
          )
          .timeout(const Duration(seconds: 5)),
      () => _so
          .init(sampleRate: kSampleRate, bufferSize: 2048, lowLatency: false)
          .timeout(const Duration(seconds: 6)),
      () => _so
          .init(sampleRate: kSampleRate, bufferSize: 4096)
          .timeout(const Duration(seconds: 8)),
    ];
    for (final attempt in attempts) {
      try {
        await attempt();
      } catch (e) {
        lastError = e;
        debugPrint('SoLoud init attempt failed: $e');
      }
      if (_so.isInitialized) {
        _ready = true;
        break;
      }
      try {
        await _so.deinitAsync();
      } catch (_) {
        // Nothing was initialised, so there is nothing to tear down.
      }
    }
    if (!_ready) {
      throw StateError('محرك الصوت مشتغلش على الجهاز: $lastError');
    }
    _applyMaster(MasterPreset.byId('balanced'), 0.9);
    _ensureBuses();
  }

  void _ensureBuses() {
    for (final id in chainTrackIds) {
      if (_buses.containsKey(id)) continue;
      final bus = _so.createMixingBus(name: 'track_$id');
      bus.playOnEngine();
      _buses[id] = bus;
    }
  }

  int busIdFor(String trackId) => _buses[trackId]?.busId ?? 0;

  /// The kit's WAVs: from disk when this kit was rendered before, otherwise
  /// rendered now and written to disk in the background for next launch.
  Future<GeneratedKit> _kitFor(String kitId) async {
    try {
      final dir = await KitCache.dirPath(kitId);
      final cached = await KitCache.load(kitId, dir);
      if (cached != null) return cached;
      final fresh = await compute(generateKit, kitId);
      unawaited(KitCache.save(dir, fresh));
      return fresh;
    } catch (_) {
      return compute(generateKit, kitId);
    }
  }

  Future<void> useKit(String kitId) async {
    if (!_ready) await init();
    if (_kitId == kitId) return;
    // A downloaded pack kit keeps its pack and kit id in the pattern, so a
    // saved project reopens on the same samples.
    if (kitId.startsWith('pack:')) {
      final parts = kitId.split(':');
      if (parts.length == 3) {
        final files = await PackStore.drumFiles(parts[1], parts[2]);
        if (files.isNotEmpty) {
          var voice = 'trap808';
          for (final r in await PackStore.installedRecords()) {
            if (r['packId'] == parts[1] &&
                r['kitId'] == parts[2] &&
                r['voiceKit'] is String) {
              voice = r['voiceKit'] as String;
            }
          }
          await useSampleKit(kitId, files, voiceKit: voice);
          return;
        }
      }
    }
    _kitId = kitId;
    final generated = await _kitFor(kitId);

    for (final src in _drums.values) {
      await _so.disposeSource(src);
    }
    for (final map in _voices.values) {
      for (final src in map.values) {
        await _so.disposeSource(src);
      }
    }
    _drums.clear();
    _voices.clear();

    for (final src in _revDrums.values) {
      await _so.disposeSource(src);
    }
    _revDrums.clear();
    for (final entry in generated.drums.entries) {
      _drums[entry.key] = await _so.loadMem(
        '${kitId}_${entry.key}.wav',
        entry.value,
      );
      _revDrums[entry.key] = await _so.loadMem(
        '${kitId}_${entry.key}_rev.wav',
        reverseWav16Mono(entry.value),
      );
    }
    for (final entry in generated.voices.entries) {
      final map = <int, AudioSource>{};
      for (final note in entry.value.entries) {
        map[note.key] = await _so.loadMem(
          '${kitId}_${entry.key}_${note.key}.wav',
          note.value,
        );
      }
      _voices[entry.key] = map;
    }
  }

  /// Loads a kit made of real recorded samples. Melodic voices still come from
  /// the synthesized kit, so a pack only needs the eight drum sounds.
  Future<void> useSampleKit(
    String kitId,
    Map<String, String> drumFiles, {
    String voiceKit = 'trap808',
  }) async {
    if (!_ready) await init();
    _kitId = kitId;
    final generated = await _kitFor(voiceKit);
    for (final src in _drums.values) {
      await _so.disposeSource(src);
    }
    for (final map in _voices.values) {
      for (final src in map.values) {
        await _so.disposeSource(src);
      }
    }
    _drums.clear();
    _voices.clear();
    for (final entry in generated.drums.entries) {
      if (drumFiles.containsKey(entry.key)) continue;
      _drums[entry.key] = await _so.loadMem(
        '${kitId}_${entry.key}.wav',
        entry.value,
      );
    }
    for (final entry in drumFiles.entries) {
      _drums[entry.key] = await _so.loadFile(entry.value);
    }
    for (final entry in generated.voices.entries) {
      final map = <int, AudioSource>{};
      for (final note in entry.value.entries) {
        map[note.key] = await _so.loadMem(
          '${kitId}_${entry.key}_${note.key}.wav',
          note.value,
        );
      }
      _voices[entry.key] = map;
    }
  }

  Duration get now => _ready ? _so.getEngineTime() : Duration.zero;

  AudioSource? drumSource(String id) => _drums[id];

  int _nearestMidi(Map<int, AudioSource> map, int midi) {
    var best = map.keys.first;
    var bestGap = (midi - best).abs();
    for (final key in map.keys) {
      final gap = (midi - key).abs();
      if (gap < bestGap) {
        best = key;
        bestGap = gap;
      }
    }
    return best;
  }

  /// Swaps one melodic voice (bass or lead) for a downloaded real instrument.
  /// The notes are already trimmed files on disk, so nothing is decoded here.
  Future<void> useInstrument(String voice, Map<int, String> files) async {
    if (!_ready) await init();
    if (files.isEmpty) return;
    final old = _voices[voice];
    if (old != null) {
      for (final src in old.values) {
        await _so.disposeSource(src);
      }
    }
    final map = <int, AudioSource>{};
    for (final entry in files.entries) {
      map[entry.key] = await _so.loadFile(entry.value);
    }
    _voices[voice] = map;
  }

  /// Puts the synthesized voice back after a real instrument was in use.
  Future<void> restoreSynthVoice(String voice, String kitId) async {
    if (!_ready) await init();
    final generated = await compute(generateKit, kitId);
    final old = _voices[voice];
    if (old != null) {
      for (final src in old.values) {
        await _so.disposeSource(src);
      }
    }
    final notes = generated.voices[voice];
    if (notes == null) return;
    final map = <int, AudioSource>{};
    for (final entry in notes.entries) {
      map[entry.key] = await _so.loadMem(
        '${kitId}_${voice}_${entry.key}.wav',
        entry.value,
      );
    }
    _voices[voice] = map;
  }

  AudioSource? noteSource(String voice, int midi) {
    final map = _voices[voice];
    if (map == null) return null;
    final clamped = midi.clamp(kMidiLow, kMidiHigh);
    return map[clamped];
  }

  /// Speed used when a note falls outside the rendered octaves.
  double speedFor(int midi) {
    if (midi < kMidiLow) {
      return 1.0 / (1 << (kMidiLow - midi).clamp(0, 2));
    }
    if (midi > kMidiHigh) {
      return 1.0 * (1 << (midi - kMidiHigh).clamp(0, 2));
    }
    return 1.0;
  }

  /// Trigger a drum hit. [at] null means "as soon as possible", which uses the
  /// engine's render-ahead ring so the pad feels instant.
  void playDrum(
    String soundId, {
    double velocity = 1.0,
    double volume = 1.0,
    double pan = 0,
    Duration? at,
  }) {
    if (!_ready) return;
    final src = (reverseMode ? _revDrums[soundId] : null) ?? _drums[soundId];
    if (src == null) return;
    final v = (velocity.clamp(0.0, 1.0) * volume.clamp(0.0, 1.5)).clamp(
      0.0,
      2.0,
    );
    if (v <= 0.0001) return;
    final p = pan.clamp(-1.0, 1.0);
    final bus = busIdFor(soundId);
    _track(_so.playScheduled(src, at ?? now, volume: v, pan: p, busId: bus));
    _lastDrum = soundId;
    _lastDrumVelocity = velocity.clamp(0.0, 1.0);
  }

  void _track(SoundHandle handle) {
    _live.add(handle);
    if (_live.length > 96) _live.removeRange(0, _live.length - 96);
  }

  /// Tape stop: spool every voice that is playing down to a stop. The curve is
  /// the deterministic one in [tapeStopRamp], so it always sounds the same.
  Future<void> tapeStop({int milliseconds = 480, int steps = 16}) async {
    if (!_ready) return;
    final handles = List<SoundHandle>.from(_live);
    if (handles.isEmpty) return;
    final ramp = tapeStopRamp(steps);
    final interval = Duration(milliseconds: (milliseconds / steps).round());
    for (final speed in ramp) {
      for (final h in handles) {
        try {
          _so.setRelativePlaySpeed(h, speed);
        } catch (_) {
          // The voice already finished; nothing to slow down.
        }
      }
      await Future<void>.delayed(interval);
    }
    for (final h in handles) {
      try {
        _so.stop(h);
      } catch (_) {
        // Already stopped.
      }
    }
    _live.clear();
  }

  /// Stutter: repeat the last drum hit on the step grid.
  void stutter({int repeats = 4, int stepMs = 125}) {
    final id = _lastDrum;
    if (!_ready || id == null) return;
    final velocity = _lastDrumVelocity;
    for (final ms in stutterTimesMs(stepMs, repeats)) {
      Future<void>.delayed(Duration(milliseconds: ms), () {
        playDrum(id, velocity: velocity);
      });
    }
  }

  void playNote(
    String voice,
    int midi, {
    double velocity = 1.0,
    double volume = 1.0,
    double pan = 0,
    double cents = 0,
    Duration? at,
  }) {
    if (!_ready) return;
    final map = _voices[voice];
    if (map == null || map.isEmpty) return;
    final nearest = _nearestMidi(map, midi);
    final src = map[nearest];
    if (src == null) return;
    final v = (velocity.clamp(0.0, 1.0) * volume.clamp(0.0, 1.5)).clamp(
      0.0,
      2.0,
    );
    if (v <= 0.0001) return;
    final p = pan.clamp(-1.0, 1.0);
    // A sparse real-instrument map plays the nearest recorded note and shifts
    // its speed by the exact interval, so the pitch is right to the cent.
    final speed =
        math.pow(2.0, (midi - nearest) / 12.0).toDouble() * centsToSpeed(cents);
    final when = at ?? now;
    _track(
      _so.playScheduled(
        src,
        when,
        volume: v,
        pan: p,
        scale: speed,
        busId: busIdFor(voice),
      ),
    );
  }

  void applyMaster(MasterPreset preset, double masterGain) {
    if (!_ready) return;
    _applyMaster(preset, masterGain);
  }

  void _applyMaster(MasterPreset preset, double masterGain) {
    final limiter = _so.filters.limiterFilter;
    // SoLoud refuses to add the same filter type twice, so the limiter is
    // only activated when it is not already on the global chain.
    if (!limiter.isActive) limiter.activate();
    limiter.threshold.value = preset.thresholdDb;
    limiter.outputCeiling.value = preset.ceilingDb;
    limiter.attackTime.value = 2;
    limiter.releaseTime.value = 80;
    _masterGain = masterGain;
    _so.setGlobalVolume(masterGain.clamp(0.0, 1.2));
  }

  /// Fast level check for the UI meter (0..1).
  double get approximateVolume {
    if (!_ready) return 0;
    try {
      return ((_so.getApproximateVolume(0) + _so.getApproximateVolume(1)) / 2)
          .clamp(0.0, 1.0);
    } catch (_) {
      return 0;
    }
  }

  // ----------------------------------------------------------- effect chains

  /// Rebuilds one track's chain on its bus. Only parameters and filter order
  /// change, so nothing is allocated on the audio thread.
  void applyTrackChain(String trackId, EffectChain chain) {
    if (!_ready) return;
    try {
      final bus = _buses[trackId];
      if (bus == null) return;
      final f = bus.filters;
      for (final filter in _busFilters(f)) {
        if (filter.isActive) filter.deactivate();
      }
      // Some plugins take more than one native filter slot (a doubler is a
      // short echo plus a detune), so each activation reports what it used.
      var slot = 0;
      for (final e in chain.effects) {
        if (!e.enabled) continue;
        if (slot >= 8) break; // SoLoud gives a bus eight filter slots
        slot += _activateOnBus(f, e, slot);
      }
    } catch (e) {
      // A filter that refuses to load must never take the app down.
      debugPrint('applyTrackChain($trackId) failed: $e');
    }
  }

  /// The master chain lives on the engine's global filter chain. The limiter
  /// is always kept last so the output can never clip.
  void applyMasterChain(EffectChain chain) {
    if (!_ready) return;
    try {
      final f = _so.filters;
      for (final filter in _globalFilters(f)) {
        if (filter.isActive) filter.deactivate();
      }
      var slot = 0;
      var hasLimiter = false;
      for (final e in chain.effects) {
        if (!e.enabled) continue;
        if (e.type == EffectType.limiter) hasLimiter = true;
        if (slot >= 8) break;
        slot += _activateOnGlobal(f, e, slot);
      }
      if (!hasLimiter) {
        final limiter = f.limiterFilter;
        if (!limiter.isActive) limiter.activate();
        limiter.threshold.value = -3;
        limiter.outputCeiling.value = -1;
        limiter.attackTime.value = 2;
        limiter.releaseTime.value = 80;
      }
    } catch (e) {
      debugPrint('applyMasterChain failed: $e');
    }
  }

  /// A clean engine for «حاول تاني»: nothing half-registered survives.
  Future<void> reset() async {
    try {
      await _so.deinitAsync();
    } catch (_) {
      // Already down.
    }
    _ready = false;
    _kitId = null;
    _drums.clear();
    _voices.clear();
    _revDrums.clear();
    _buses.clear();
  }

  List<FilterBase> _busFilters(FiltersSingle f) => <FilterBase>[
    f.biquadResonantFilter,
    f.echoFilter,
    f.lofiFilter,
    f.flangerFilter,
    f.bassBoostFilter,
    f.waveShaperFilter,
    f.robotizeFilter,
    f.freeverbFilter,
    f.pitchShiftFilter,
    f.limiterFilter,
    f.compressorFilter,
    f.parametricEqFilter,
    f.amplitudeModulatorFilter,
  ];

  List<FilterBase> _globalFilters(FiltersGlobal f) => <FilterBase>[
    f.biquadResonantFilter,
    f.echoFilter,
    f.lofiFilter,
    f.flangerFilter,
    f.bassBoostFilter,
    f.waveShaperFilter,
    f.robotizeFilter,
    f.freeverbFilter,
    f.pitchShiftFilter,
    f.limiterFilter,
    f.compressorFilter,
    f.parametricEqFilter,
    f.amplitudeModulatorFilter,
  ];

  int _activateOnBus(FiltersSingle f, Effect e, int index) {
    switch (e.type) {
      case EffectType.eq:
        final eq = f.parametricEqFilter;
        if (!eq.isActive) eq.activate(index: index);
        eq.numBands().value = 3;
        eq.bandGain(0).value = dbToGain(e.param('low')).clamp(0.0, 4.0);
        eq.bandGain(1).value = dbToGain(e.param('mid')).clamp(0.0, 4.0);
        eq.bandGain(2).value = dbToGain(e.param('high')).clamp(0.0, 4.0);
        break;
      case EffectType.compressor:
        final c = f.compressorFilter;
        if (!c.isActive) c.activate(index: index);
        c.threshold().value = e.param('threshold');
        c.ratio().value = e.param('ratio');
        c.attackTime().value = e.param('attack');
        c.releaseTime().value = e.param('release');
        break;
      case EffectType.saturation:
        final w = f.waveShaperFilter;
        if (!w.isActive) w.activate(index: index);
        w.amount().value = (e.param('amount') * 0.95).clamp(-1.0, 1.0);
        break;
      case EffectType.reverb:
        final r = f.freeverbFilter;
        if (!r.isActive) r.activate(index: index);
        r.roomSize().value = e.param('room');
        r.damp().value = e.param('damp');
        r.wet().value = e.param('wet');
        break;
      case EffectType.delay:
        final d = f.echoFilter;
        if (!d.isActive) d.activate(index: index);
        d.delay().value = e.param('time');
        d.decay().value = e.param('feedback');
        d.wet().value = e.param('wet');
        break;
      case EffectType.filter:
        final b = f.biquadResonantFilter;
        if (!b.isActive) b.activate(index: index);
        b.type().value = e.param('mode');
        b.frequency().value = e.param('freq');
        b.resonance().value = e.param('res');
        break;
      case EffectType.chorus:
        final fl = f.flangerFilter;
        if (!fl.isActive) fl.activate(index: index);
        fl.delay().value = e.param('depth');
        fl.freq().value = e.param('rate');
        fl.wet().value = e.param('wet');
        break;
      case EffectType.bitcrush:
        final l = f.lofiFilter;
        if (!l.isActive) l.activate(index: index);
        l.samplerate().value = e.param('rate');
        l.bitdepth().value = e.param('bits');
        break;
      case EffectType.limiter:
        final li = f.limiterFilter;
        if (!li.isActive) li.activate(index: index);
        li.threshold().value = e.param('threshold');
        li.outputCeiling().value = e.param('ceiling');
        li.releaseTime().value = e.param('release');
        break;
      case EffectType.flanger:
        final fl = f.flangerFilter;
        if (!fl.isActive) fl.activate(index: index);
        fl.delay().value = (e.param('depth') / 1000.0).clamp(0.001, 0.05);
        fl.freq().value = e.param('rate');
        fl.wet().value = e.param('wet');
        break;
      case EffectType.harmonizer:
        final ps = f.pitchShiftFilter;
        if (!ps.isActive) ps.activate(index: index);
        ps.wet().value = e.param('wet');
        ps.semitones().value = e.param('shift');
        break;
      case EffectType.doubler:
        final ec = f.echoFilter;
        if (!ec.isActive) ec.activate(index: index);
        ec.delay().value = (e.param('time') / 1000.0).clamp(0.005, 0.06);
        ec.decay().value = 0.35;
        ec.wet().value = (e.param('wet') * 0.6).clamp(0.0, 1.0);
        final dPs = f.pitchShiftFilter;
        dPs.activate(index: index + 1);
        dPs.wet().value = e.param('wet');
        dPs.semitones().value = e.param('detune') / 100.0;
        return 2;
      case EffectType.glitch:
        final gl = f.lofiFilter;
        if (!gl.isActive) gl.activate(index: index);
        gl.samplerate().value = 8000;
        gl.bitdepth().value = e.param('bits');
        final am = f.amplitudeModulatorFilter;
        am.activate(index: index + 1);
        am.waveform().value = 2; // square: hard on/off slices
        am.frequency().value = e.param('rate');
        am.wet().value = e.param('wet');
        return 2;
      case EffectType.grossBeat:
        final gb = f.amplitudeModulatorFilter;
        if (!gb.isActive) gb.activate(index: index);
        gb.waveform().value = 2;
        gb.frequency().value = e.param('gate');
        gb.wet().value = e.param('wet');
        final gL = f.lofiFilter;
        gL.activate(index: index + 1);
        gL.samplerate().value = 12000;
        gL.bitdepth().value = e.param('bits');
        return 2;
    }
    return 1;
  }

  int _activateOnGlobal(FiltersGlobal f, Effect e, int index) {
    switch (e.type) {
      case EffectType.eq:
        final eq = f.parametricEqFilter;
        if (!eq.isActive) eq.activate(index: index);
        eq.numBands.value = 3;
        eq.bandGain(0).value = dbToGain(e.param('low')).clamp(0.0, 4.0);
        eq.bandGain(1).value = dbToGain(e.param('mid')).clamp(0.0, 4.0);
        eq.bandGain(2).value = dbToGain(e.param('high')).clamp(0.0, 4.0);
        break;
      case EffectType.compressor:
        final c = f.compressorFilter;
        if (!c.isActive) c.activate(index: index);
        c.threshold.value = e.param('threshold');
        c.ratio.value = e.param('ratio');
        c.attackTime.value = e.param('attack');
        c.releaseTime.value = e.param('release');
        break;
      case EffectType.saturation:
        final w = f.waveShaperFilter;
        if (!w.isActive) w.activate(index: index);
        w.amount.value = (e.param('amount') * 0.95).clamp(-1.0, 1.0);
        break;
      case EffectType.reverb:
        final r = f.freeverbFilter;
        if (!r.isActive) r.activate(index: index);
        r.roomSize.value = e.param('room');
        r.damp.value = e.param('damp');
        r.wet.value = e.param('wet');
        break;
      case EffectType.delay:
        final d = f.echoFilter;
        if (!d.isActive) d.activate(index: index);
        d.delay.value = e.param('time');
        d.decay.value = e.param('feedback');
        d.wet.value = e.param('wet');
        break;
      case EffectType.filter:
        final b = f.biquadResonantFilter;
        if (!b.isActive) b.activate(index: index);
        b.type.value = e.param('mode');
        b.frequency.value = e.param('freq');
        b.resonance.value = e.param('res');
        break;
      case EffectType.chorus:
        final fl = f.flangerFilter;
        if (!fl.isActive) fl.activate(index: index);
        fl.delay.value = e.param('depth');
        fl.freq.value = e.param('rate');
        fl.wet.value = e.param('wet');
        break;
      case EffectType.bitcrush:
        final l = f.lofiFilter;
        if (!l.isActive) l.activate(index: index);
        l.samplerate.value = e.param('rate');
        l.bitdepth.value = e.param('bits');
        break;
      case EffectType.limiter:
        final li = f.limiterFilter;
        if (!li.isActive) li.activate(index: index);
        li.threshold.value = e.param('threshold');
        li.outputCeiling.value = e.param('ceiling');
        li.releaseTime.value = e.param('release');
        break;
      case EffectType.flanger:
        final fl = f.flangerFilter;
        if (!fl.isActive) fl.activate(index: index);
        fl.delay.value = (e.param('depth') / 1000.0).clamp(0.001, 0.05);
        fl.freq.value = e.param('rate');
        fl.wet.value = e.param('wet');
        break;
      case EffectType.harmonizer:
        final ps = f.pitchShiftFilter;
        if (!ps.isActive) ps.activate(index: index);
        ps.wet.value = e.param('wet');
        ps.semitones.value = e.param('shift');
        break;
      case EffectType.doubler:
        final ec = f.echoFilter;
        if (!ec.isActive) ec.activate(index: index);
        ec.delay.value = (e.param('time') / 1000.0).clamp(0.005, 0.06);
        ec.decay.value = 0.35;
        ec.wet.value = (e.param('wet') * 0.6).clamp(0.0, 1.0);
        final dPs = f.pitchShiftFilter;
        dPs.activate(index: index + 1);
        dPs.wet.value = e.param('wet');
        dPs.semitones.value = e.param('detune') / 100.0;
        return 2;
      case EffectType.glitch:
        final gl = f.lofiFilter;
        if (!gl.isActive) gl.activate(index: index);
        gl.samplerate.value = 8000;
        gl.bitdepth.value = e.param('bits');
        final am = f.amplitudeModulatorFilter;
        am.activate(index: index + 1);
        am.waveform.value = 2;
        am.frequency.value = e.param('rate');
        am.wet.value = e.param('wet');
        return 2;
      case EffectType.grossBeat:
        final gb = f.amplitudeModulatorFilter;
        if (!gb.isActive) gb.activate(index: index);
        gb.waveform.value = 2;
        gb.frequency.value = e.param('gate');
        gb.wet.value = e.param('wet');
        final gL = f.lofiFilter;
        gL.activate(index: index + 1);
        gL.samplerate.value = 12000;
        gL.bitdepth.value = e.param('bits');
        return 2;
    }
    return 1;
  }

  AudioSource? _takeSource;
  SoundHandle? _takeHandle;

  /// Plays a recorded take through the engine, so it goes through the master
  /// chain and lands in the exported mix like everything else.
  /// بيرجع false لو التيك ما اتحمّلش، عشان الشاشة تقول للمستخدم بدل ما
  /// يفضل يضغط على زرار مش بيرد.
  Future<bool> playTakeFile(String path) async {
    if (!_ready) return false;
    final File f = File(path);
    if (!f.existsSync() || f.lengthSync() <= 44) return false;
    await stopTake();
    try {
      final src = await _so.loadFile(path);
      _takeSource = src;
      _takeHandle = _so.play(src, volume: 1.0);
      // الجين بيتعاد بعد التسجيل: أندرويد ساعات بياخد تركيز الصوت للمسجل
      // ويرجّعه على مستوى تاني.
      _so.setGlobalVolume(_masterGain.clamp(0.0, 1.0));
      return _takeHandle != null;
    } catch (e) {
      debugPrint('take playback failed: $e');
      return false;
    }
  }

  Future<void> stopTake() async {
    final handle = _takeHandle;
    _takeHandle = null;
    if (handle != null) {
      try {
        await _so.stop(handle, fadeOut: const Duration(milliseconds: 30));
      } catch (_) {
        // Already ended.
      }
    }
    final src = _takeSource;
    _takeSource = null;
    if (src != null) {
      try {
        await _so.disposeSource(src);
      } catch (_) {
        // Already disposed.
      }
    }
  }

  void stopAll() {
    if (!_ready) return;
    _so.stopAll();
  }

  Future<void> dispose() async {
    if (!_ready) return;
    await _so.deinitAsync();
    _ready = false;
    _kitId = null;
    _drums.clear();
    _voices.clear();
  }
}
