import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../audio/engine.dart';
import '../audio/exporter.dart';
import '../audio/kit_synth.dart';
import '../audio/scheduler.dart';
import '../model/effects.dart';
import '../model/pattern.dart';
import '../model/store.dart';
import 'presets_store.dart';

/// Single source of truth for the studio UI.
class StudioController extends ChangeNotifier {
  StudioController._();

  static final StudioController instance = StudioController._();

  final MaestroEngine engine = MaestroEngine.instance;
  late final BeatScheduler scheduler = BeatScheduler(engine);

  Pattern pattern = Pattern.starter();
  List<Pattern> projects = <Pattern>[];

  bool booting = true;
  String bootLabel = 'بنحضّر الأصوات…';
  bool engineReady = false;
  bool playing = false;
  int currentStep = 0;
  String? lastExportPath;
  double exportProgress = 0;
  bool exporting = false;
  String? notice;

  bool _booted = false;
  Timer? _saveDebounce;

  List<ChainPreset> chainPresets = <ChainPreset>[];

  static const String masterTarget = 'master';

  Future<void> boot() async {
    if (_booted) return;
    _booted = true;
    booting = true;
    bootLabel = 'بنحضّر الاستوديو…';
    notifyListeners();

    await engine.init();
    engineReady = true;

    pattern = await ProjectStore.ensureStarter();
    bootLabel = 'بنجهّز أصوات الكيت…';
    notifyListeners();
    await engine.useKit(pattern.kitId);
    engine.applyMaster(MasterPreset.byId(pattern.masterPreset), pattern.masterGain);

    projects = await ProjectStore.list();
    chainPresets = await PresetStore.list();
    for (final t in pattern.tracks) {
      engine.applyTrackChain(t.id, t.chain);
    }
    engine.applyMasterChain(pattern.masterChain);
    scheduler.onStep = (s) {
      currentStep = s;
      notifyListeners();
    };
    scheduler.onStop = () {
      playing = false;
      notifyListeners();
    };

    booting = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------- transport

  void togglePlay() {
    if (playing) {
      scheduler.stop();
      playing = false;
      notifyListeners();
      return;
    }
    scheduler.start(pattern);
    playing = true;
    notifyListeners();
  }

  void stop() {
    if (!playing) return;
    scheduler.stop();
    playing = false;
    notifyListeners();
  }

  void setBpm(double v) {
    pattern.bpm = clampBpm(v);
    scheduler.resync(pattern);
    _touch();
  }

  void nudgeBpm(double delta) => setBpm(pattern.bpm + delta);

  void setSwing(double v) {
    pattern.swing = clampSwing(v);
    scheduler.resync(pattern);
    _touch();
  }

  void setMasterGain(double v) {
    pattern.masterGain = clampGain(v);
    engine.applyMaster(MasterPreset.byId(pattern.masterPreset), pattern.masterGain);
    _touch();
  }

  void setMasterPreset(String id) {
    pattern.masterPreset = id;
    engine.applyMaster(MasterPreset.byId(id), pattern.masterGain);
    _touch();
  }

  void setBars(int bars) {
    pattern.resize(bars.clamp(1, 4), pattern.stepsPerBar);
    scheduler.resync(pattern);
    _touch();
  }

  void setStepsPerBar(int steps) {
    pattern.resize(pattern.bars, steps == 32 ? 32 : 16);
    scheduler.resync(pattern);
    _touch();
  }

  Future<void> setKit(String kitId) async {
    if (pattern.kitId == kitId) return;
    pattern.kitId = kitId;
    booting = true;
    bootLabel = 'بنجهّز كيت ${KitLibrary.byId(kitId).labelAr}…';
    notifyListeners();
    await engine.useKit(kitId);
    booting = false;
    _touch();
  }

  // ------------------------------------------------------------------- edits

  void toggleStep(String trackId, int step) {
    final t = pattern.trackById(trackId);
    if (t == null || !t.isDrum) return;
    if (step < 0 || step >= t.steps.length) return;
    t.steps[step] = t.steps[step] > 0 ? 0 : 1.0;
    if (t.steps[step] > 0 && !playing) {
      // Audition the hit so building a pattern is not silent.
      engine.playDrum(trackId, velocity: 1.0, volume: t.volume, pan: t.pan);
    }
    _touch();
  }

  void setStepVelocity(String trackId, int step, double v) {
    final t = pattern.trackById(trackId);
    if (t == null || !t.isDrum) return;
    if (step < 0 || step >= t.steps.length) return;
    t.steps[step] = v.clamp(0.0, 1.0);
    _touch();
  }

  void toggleMute(String trackId) {
    final t = pattern.trackById(trackId);
    if (t == null) return;
    t.mute = !t.mute;
    _touch();
  }

  void toggleSolo(String trackId) {
    final t = pattern.trackById(trackId);
    if (t == null) return;
    t.solo = !t.solo;
    _touch();
  }

  void setVolume(String trackId, double v) {
    final t = pattern.trackById(trackId);
    if (t == null) return;
    t.volume = clampGain(v);
    _touch();
  }

  void setPan(String trackId, double v) {
    final t = pattern.trackById(trackId);
    if (t == null) return;
    t.pan = clampPan(v);
    _touch();
  }

  void addNote(String trackId, int step, int midi) {
    final t = pattern.trackById(trackId);
    if (t == null || t.isDrum) return;
    final existing = t.notes.indexWhere((n) => n.step == step && n.midi == midi);
    if (existing >= 0) {
      t.notes.removeAt(existing);
    } else {
      t.notes.removeWhere((n) => n.step == step && n.midi == midi);
      t.notes.add(Note(step: step, midi: midi));
      if (!playing) {
        engine.playNote(trackId, midi, volume: t.volume, pan: t.pan);
      }
    }
    _touch();
  }

  void clearTrack(String trackId) {
    final t = pattern.trackById(trackId);
    if (t == null) return;
    if (t.isDrum) {
      for (var i = 0; i < t.steps.length; i++) {
        t.steps[i] = 0;
      }
    } else {
      t.notes.clear();
    }
    _touch();
  }

  void clearAll() {
    for (final t in pattern.tracks) {
      if (t.isDrum) {
        for (var i = 0; i < t.steps.length; i++) {
          t.steps[i] = 0;
        }
      } else {
        t.notes.clear();
      }
    }
    _touch();
  }

  /// Live pad / keyboard hit, straight to the engine with no scheduler delay.
  void padHit(String soundId, {double velocity = 1.0}) {
    final t = pattern.trackById(soundId);
    engine.playDrum(soundId,
        velocity: velocity, volume: t?.volume ?? 0.9, pan: t?.pan ?? 0);
  }

  void noteHit(String voice, int midi, {double velocity = 1.0}) {
    final t = pattern.trackById(voice);
    engine.playNote(voice, midi,
        velocity: velocity, volume: t?.volume ?? 0.8, pan: t?.pan ?? 0);
  }

  // ---------------------------------------------------------------- projects

  Future<void> newProject({String? name}) async {
    stop();
    final p = Pattern.starter(name: name ?? 'بيت ${projects.length + 1}');
    await ProjectStore.save(p);
    pattern = p;
    projects = await ProjectStore.list();
    _touch();
  }

  Future<void> openProject(String id) async {
    stop();
    final p = await ProjectStore.load(id);
    if (p == null) return;
    pattern = p;
    booting = true;
    bootLabel = 'بنجهّز الكيت…';
    notifyListeners();
    await engine.useKit(p.kitId);
    engine.applyMaster(MasterPreset.byId(p.masterPreset), p.masterGain);
    for (final t in p.tracks) {
      engine.applyTrackChain(t.id, t.chain);
    }
    engine.applyMasterChain(p.masterChain);
    booting = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------- effects

  EffectChain chainFor(String targetId) => targetId == masterTarget
      ? pattern.masterChain
      : (pattern.trackById(targetId)?.chain ?? EffectChain());

  void _syncChain(String targetId) {
    if (targetId == masterTarget) {
      engine.applyMasterChain(pattern.masterChain);
    } else {
      final t = pattern.trackById(targetId);
      if (t != null) engine.applyTrackChain(t.id, t.chain);
    }
    _touch();
  }

  void addEffect(String targetId, EffectType type) {
    final chain = chainFor(targetId);
    if (chain.effects.length >= 6) return;
    chain.add(type);
    _syncChain(targetId);
  }

  void removeEffect(String targetId, int index) {
    chainFor(targetId).removeAt(index);
    _syncChain(targetId);
  }

  void moveEffect(String targetId, int index, int delta) {
    chainFor(targetId).move(index, index + delta);
    _syncChain(targetId);
  }

  void toggleEffect(String targetId, int index) {
    final chain = chainFor(targetId);
    if (index < 0 || index >= chain.effects.length) return;
    chain.effects[index].enabled = !chain.effects[index].enabled;
    _syncChain(targetId);
  }

  void setEffectParam(String targetId, int index, String key, double value) {
    final chain = chainFor(targetId);
    if (index < 0 || index >= chain.effects.length) return;
    chain.effects[index].set(key, value);
    _syncChain(targetId);
  }

  void applyBuiltInPreset(
      String targetId, int index, Map<String, double> preset) {
    final chain = chainFor(targetId);
    if (index < 0 || index >= chain.effects.length) return;
    preset.forEach((String k, double v) => chain.effects[index].set(k, v));
    _syncChain(targetId);
  }

  Future<void> saveChainPreset(String name, String targetId) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    await PresetStore.save(
        ChainPreset(name: clean, chain: chainFor(targetId).copy()));
    chainPresets = await PresetStore.list();
    notice = 'اتحفظت السلسلة باسم "$clean"';
    notifyListeners();
  }

  Future<void> applyChainPreset(String name, String targetId) async {
    for (final p in chainPresets) {
      if (p.name != name) continue;
      final target = chainFor(targetId);
      target.effects
        ..clear()
        ..addAll(p.chain.effects.map((Effect e) => e.copy()));
      _syncChain(targetId);
      notice = 'اتطبقت السلسلة "$name"';
      notifyListeners();
      return;
    }
  }

  Future<void> deleteChainPreset(String name) async {
    await PresetStore.delete(name);
    chainPresets = await PresetStore.list();
    notifyListeners();
  }

  Future<void> saveProject() async {
    await ProjectStore.save(pattern);
    projects = await ProjectStore.list();
    notifyListeners();
  }

  Future<void> deleteProject(String id) async {
    await ProjectStore.delete(id);
    projects = await ProjectStore.list();
    if (pattern.id == id && projects.isNotEmpty) {
      await openProject(projects.first.id);
    } else {
      notifyListeners();
    }
  }

  void renameProject(String name) {
    pattern.name = name.trim().isEmpty ? pattern.name : name.trim();
    _touch();
  }

  // ------------------------------------------------------------------ export

  Future<void> exportWav({int repeats = 2}) async {
    if (exporting) return;
    exporting = true;
    exportProgress = 0;
    stop();
    notifyListeners();
    try {
      final file = await Exporter.exportWav(
        pattern: pattern,
        scheduler: scheduler,
        repeats: repeats,
        onProgress: (p) {
          exportProgress = p;
          notifyListeners();
        },
      );
      lastExportPath = file.path;
      notice = 'التراك اتصدّر: ${file.path.split('/').last}';
    } catch (e) {
      notice = 'التصدير وقع: $e';
    } finally {
      exporting = false;
      notifyListeners();
    }
  }

  Future<List<File>> exports() async {
    final d = await Exporter.exportDir();
    final files = d
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.wav'))
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  void clearNotice() {
    notice = null;
    notifyListeners();
  }

  void _touch() {
    notifyListeners();
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 700), () {
      ProjectStore.save(pattern).then((_) {}, onError: (_) {});
    });
  }
}
