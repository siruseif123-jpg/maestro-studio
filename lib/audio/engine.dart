import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../model/pattern.dart';
import 'dsp.dart';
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
          ? renderBass(hz, kSampleRate, decay: spec.bassDecay, drive: spec.bassDrive)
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
  bool get ready => _ready;

  String? _kitId;
  String? get kitId => _kitId;

  final Map<String, AudioSource> _drums = <String, AudioSource>{};
  final Map<String, Map<int, AudioSource>> _voices =
      <String, Map<int, AudioSource>>{};

  Future<void> init() async {
    if (_ready) return;
    try {
      await _so.init(
        sampleRate: kSampleRate,
        bufferSize: 2048,
        lowLatency: true,
        devicePeriodFrames: 512,
        renderAheadFrames: 1536,
      );
    } on SoLoudException catch (e) {
      debugPrint('SoLoud init failed, retrying with safe settings: $e');
      await _so.init(
        sampleRate: kSampleRate,
        bufferSize: 2048,
        lowLatency: false,
      );
    }
    _ready = true;
    _applyMaster(MasterPreset.byId('balanced'), 0.9);
  }

  Future<void> useKit(String kitId) async {
    if (!_ready) await init();
    if (_kitId == kitId) return;
    _kitId = kitId;
    final generated = await compute(generateKit, kitId);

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
      _drums[entry.key] = await _so.loadMem('${kitId}_${entry.key}.wav', entry.value);
    }
    for (final entry in generated.voices.entries) {
      final map = <int, AudioSource>{};
      for (final note in entry.value.entries) {
        map[note.key] = await _so.loadMem(
            '${kitId}_${entry.key}_${note.key}.wav', note.value);
      }
      _voices[entry.key] = map;
    }
  }

  Duration get now => _ready ? _so.getEngineTime() : Duration.zero;

  AudioSource? drumSource(String id) => _drums[id];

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
    final src = _drums[soundId];
    if (src == null) return;
    final v = (velocity.clamp(0.0, 1.0) * volume.clamp(0.0, 1.5)).clamp(0.0, 2.0);
    if (v <= 0.0001) return;
    final p = pan.clamp(-1.0, 1.0);
    if (at == null) {
      _so.playScheduled(src, now, volume: v, pan: p);
    } else {
      _so.playScheduled(src, at, volume: v, pan: p);
    }
  }

  void playNote(
    String voice,
    int midi, {
    double velocity = 1.0,
    double volume = 1.0,
    double pan = 0,
    Duration? at,
  }) {
    if (!_ready) return;
    final src = noteSource(voice, midi);
    if (src == null) return;
    final v = (velocity.clamp(0.0, 1.0) * volume.clamp(0.0, 1.5)).clamp(0.0, 2.0);
    if (v <= 0.0001) return;
    final p = pan.clamp(-1.0, 1.0);
    final speed = speedFor(midi);
    final when = at ?? now;
    _so.playScheduled(src, when, volume: v, pan: p, scale: speed);
  }

  void applyMaster(MasterPreset preset, double masterGain) {
    if (!_ready) return;
    _applyMaster(preset, masterGain);
  }

  void _applyMaster(MasterPreset preset, double masterGain) {
    final limiter = _so.filters.limiterFilter;
    limiter.activate();
    limiter.threshold.value = preset.thresholdDb;
    limiter.outputCeiling.value = preset.ceilingDb;
    limiter.attackTime.value = 2;
    limiter.releaseTime.value = 80;
    _so.setGlobalVolume(masterGain.clamp(0.0, 1.2));
  }

  /// Fast level check for the UI meter (0..1).
  double get approximateVolume {
    if (!_ready) return 0;
    try {
      return ((_so.getApproximateVolume(0) + _so.getApproximateVolume(1)) / 2).clamp(0.0, 1.0);
    } catch (_) {
      return 0;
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
