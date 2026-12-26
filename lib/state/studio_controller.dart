import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../audio/engine.dart';
import '../audio/exporter.dart';
import '../audio/m4a_export.dart';
import '../audio/analysis.dart';
import '../audio/kit_synth.dart';
import '../audio/mood_composer.dart';
import '../model/sample_pack.dart';
import 'pack_store.dart';
import '../audio/mix_capture.dart';
import '../audio/scheduler.dart';
import '../model/effects.dart';
import '../model/pattern.dart';
import '../model/store.dart';
import 'presets_store.dart';

/// One decision the analysis made, always carrying the measurement behind it.
class AutoDecision {
  AutoDecision({
    required this.title,
    required this.reason,
    this.detail,
    this.effect,
    this.suggestedGain,
  });

  final String title;
  final String reason;
  final String? detail;
  final Effect? effect;
  final double? suggestedGain;
}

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

  /// The step the boot is on right now, and the failure if one happened.
  /// Both are shown on screen: a loading screen that never says which step
  /// it is stuck on is useless when something breaks on someone's phone.
  String bootStep = '';
  String? bootError;
  int bootStartedAt = 0;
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

  MixAnalysis? lastAnalysis;
  List<AutoDecision> lastDecisions = <AutoDecision>[];
  bool analyzing = false;
  double analyzeProgress = 0;

  static const String masterTarget = 'master';

  /// Boots the studio. Every step has a name, a time limit and a place in the
  /// error card: if a phone cannot start the audio engine, the screen says so
  /// instead of spinning forever.
  Future<void> boot() async {
    if (_booted) return;
    _booted = true;
    booting = true;
    bootError = null;
    bootStartedAt = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    try {
      await _bootStep(
        'بنشغّل محرك الصوت…',
        engine.init,
        const Duration(seconds: 30),
      );
      engineReady = true;

      await _bootStep('بنقرا المشروع…', () async {
        pattern = await ProjectStore.ensureStarter();
      }, const Duration(seconds: 8));

      await _bootStep(
        'بنجهّز أصوات الكيت…',
        () => engine.useKit(pattern.kitId),
        const Duration(seconds: 25),
      );

      await _bootStep(
        'بنحمّل الآلات…',
        () => _loadProjectInstruments(pattern),
        const Duration(seconds: 12),
      );

      engine.applyMaster(
        MasterPreset.byId(pattern.masterPreset),
        pattern.masterGain,
      );

      await _bootStep('بنقرا المشاريع…', () async {
        projects = await ProjectStore.list();
        chainPresets = await PresetStore.list();
      }, const Duration(seconds: 8));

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
    } catch (e, st) {
      // Stay on the boot screen, but with the failing step and the reason.
      bootError = e.toString();
      engineReady = false;
      bootLabel = 'وقفت عند: $bootStep';
      debugPrint('boot failed at "$bootStep": $e\n$st');
    }
    notifyListeners();
  }

  Future<void> _bootStep(
    String label,
    Future<void> Function() run,
    Duration limit,
  ) async {
    bootStep = label;
    bootLabel = label;
    notifyListeners();
    await run().timeout(limit);
  }

  /// Tries the boot again from the top, after the user sees what failed.
  Future<void> retryBoot() async {
    _booted = false;
    bootError = null;
    booting = true;
    engineReady = false;
    notifyListeners();
    // Every retry starts from a clean engine: half-registered filters from a
    // failed attempt are exactly what makes the next one fail too.
    await engine.reset();
    await boot();
  }

  /// The kit a genre should use: a downloaded pack kit when one fits the
  /// genre and is installed, otherwise the synthesized kit the genre names.
  Future<String?> _kitForGenre(String genreId) async {
    const Map<String, String> packKits = <String, String>{
      'oriental': 'pack:vcsl_world:vcsl_oriental',
      'sha3bi': 'pack:vcsl_world:vcsl_oriental',
      'mahraganat': 'pack:vcsl_world:vcsl_oriental',
      'afro': 'pack:vcsl_world:vcsl_afro',
      'latin': 'pack:vcsl_world:vcsl_afro',
    };
    final wanted = packKits[genreId];
    if (wanted != null) {
      final parts = wanted.split(':');
      if (await PackStore.isInstalled(parts[1], parts[2])) return wanted;
      return null; // fall back to the genre's synthesized kit
    }
    // Everything else keeps the kit the user already picked, if it is a pack.
    return pattern.kitId.startsWith('pack:') ? pattern.kitId : null;
  }

  // ------------------------------------------------------------------ undo

  /// Snapshots of the pattern before anything destructive, newest last. A
  /// cleared track is one tap away from coming back.
  final List<Pattern> _undo = <Pattern>[];

  bool get canUndo => _undo.isNotEmpty;

  void _snapshot() {
    _undo.add(pattern.copy());
    if (_undo.length > 20) _undo.removeAt(0);
  }

  Future<void> undo() async {
    if (_undo.isEmpty) return;
    stop();
    pattern = _undo.removeLast();
    booting = true;
    bootLabel = 'برجّع اللي قبله…';
    notifyListeners();
    await ProjectStore.save(pattern);
    await engine.useKit(pattern.kitId);
    engine.applyMaster(
      MasterPreset.byId(pattern.masterPreset),
      pattern.masterGain,
    );
    for (final t in pattern.tracks) {
      engine.applyTrackChain(t.id, t.chain);
    }
    engine.applyMasterChain(pattern.masterChain);
    await _loadProjectInstruments(pattern);
    booting = false;
    notice = 'رجّعت الخطوة اللي قبل كده';
    notifyListeners();
  }

  // ------------------------------------------------------------ instruments

  bool instrumentBusy = false;
  double instrumentProgress = 0;
  String instrumentLabel = '';
  String? instrumentNotice;

  /// Downloads a real instrument from a pack and puts it on the bass or lead.
  Future<void> installInstrument(
    SamplePack pack,
    PackInstrument inst,
    String voice,
  ) async {
    if (instrumentBusy) return;
    instrumentBusy = true;
    instrumentProgress = 0;
    instrumentLabel = 'بننزّل ${inst.labelAr}…';
    instrumentNotice = null;
    notifyListeners();
    try {
      final files = await PackStore.installInstrument(
        pack,
        inst,
        onProgress: (double p, String label) {
          instrumentProgress = p;
          instrumentLabel = 'بننزّل: $label';
          notifyListeners();
        },
      );
      await engine.useInstrument(voice, files);
      final ref = '${pack.id}/${inst.id}';
      if (voice == 'bass') {
        pattern.bassInstrument = ref;
      } else {
        pattern.leadInstrument = ref;
      }
      await ProjectStore.save(pattern);
      instrumentNotice = 'اتنزّل ${files.length} نوتة واتحطّت على $voice';
    } catch (e) {
      instrumentNotice = 'النزول وقف: $e';
    } finally {
      instrumentBusy = false;
      notifyListeners();
    }
  }

  /// Goes back to the synthesized voice for this track.
  Future<void> clearInstrument(String voice) async {
    final kit = pattern.kitId.startsWith('pack:') ? 'trap808' : pattern.kitId;
    await engine.restoreSynthVoice(voice, kit);
    if (voice == 'bass') {
      pattern.bassInstrument = null;
    } else {
      pattern.leadInstrument = null;
    }
    await ProjectStore.save(pattern);
    notifyListeners();
  }

  /// Reloads the instruments a saved project asks for.
  Future<void> _loadProjectInstruments(Pattern p) async {
    for (final voice in <String>['bass', 'lead']) {
      final ref = voice == 'bass' ? p.bassInstrument : p.leadInstrument;
      if (ref == null || !ref.contains('/')) continue;
      final parts = ref.split('/');
      final files = await PackStore.instrumentFiles(parts[0], parts[1]);
      if (files.isNotEmpty) await engine.useInstrument(voice, files);
    }
  }

  // ------------------------------------------------------------------ moods

  MoodResult? lastMood;
  String moodId = 'sad';
  String genreId = 'oriental';
  int moodSeed = 1;

  /// Builds a beat from the mood and genre the user picked and makes it the
  /// current project. Same mood + genre + seed always gives the same beat.
  Future<void> applyMood({
    String? mood,
    String? genre,
    int? seed,
    int bars = 2,
  }) async {
    stop();
    _snapshot();
    if (mood != null) moodId = mood;
    if (genre != null) genreId = genre;
    if (seed != null) moodSeed = seed;
    final result = MoodComposer.build(
      moodId: moodId,
      genreId: genreId,
      seed: moodSeed,
      bars: bars,
      kitId: await _kitForGenre(genreId),
    );
    pattern = result.pattern;
    pattern
      ..moodId = moodId
      ..genreId = genreId
      ..moodSeed = moodSeed;
    lastMood = result;
    booting = true;
    bootLabel = 'بنجهّز كيت ${KitLibrary.labelFor(pattern.kitId)}…';
    notifyListeners();
    await ProjectStore.save(pattern);
    await engine.useKit(pattern.kitId);
    engine.applyMaster(
      MasterPreset.byId(pattern.masterPreset),
      pattern.masterGain,
    );
    for (final t in pattern.tracks) {
      engine.applyTrackChain(t.id, t.chain);
    }
    engine.applyMasterChain(pattern.masterChain);
    projects = await ProjectStore.list();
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
    engine.applyMaster(
      MasterPreset.byId(pattern.masterPreset),
      pattern.masterGain,
    );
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

  // ---- sample packs ------------------------------------------------------

  bool packBusy = false;
  double packProgress = 0;
  String packLabel = '';
  String? packNotice;

  /// Downloads a pack kit (verifying every file) and switches the pattern to it.
  Future<void> installPackKit(SamplePack pack, PackKit kit) async {
    if (packBusy) return;
    packBusy = true;
    packProgress = 0;
    packNotice = null;
    packLabel = 'بننزّل ${kit.labelAr}…';
    notifyListeners();
    try {
      final files = await PackStore.install(
        pack,
        kit,
        onProgress: (double p, String label) {
          packProgress = p;
          packLabel = 'بننزّل: $label';
          notifyListeners();
        },
      );
      final bytes = pack
          .samplesFor(kit)
          .fold<int>(0, (int a, PackSample s) => a + s.bytes);
      await PackStore.markInstalled(pack.id, kit.id, bytes, kit.voiceKit);
      KitLibrary.extraLabels[kit.id] = kit.labelAr;
      packNotice = 'اتنزّل ${files.length} صوت واتأكد من الـsha256';
      packBusy = false;
      notifyListeners();
      await setKit('pack:${pack.id}:${kit.id}');
    } catch (e) {
      packBusy = false;
      packNotice = 'النزول وقف: $e';
      notifyListeners();
    }
  }

  Future<void> removePackKit(SamplePack pack, PackKit kit) async {
    await PackStore.remove(pack.id, kit.id);
    packNotice = 'اتمسح من الموبايل';
    notifyListeners();
  }

  Future<void> setKit(String kitId) async {
    if (pattern.kitId == kitId) return;
    pattern.kitId = kitId;
    booting = true;
    bootLabel = 'بنجهّز كيت ${KitLibrary.labelFor(kitId)}…';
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
    final existing = t.notes.indexWhere(
      (n) => n.step == step && n.midi == midi,
    );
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
    _snapshot();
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
    _snapshot();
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
    engine.playDrum(
      soundId,
      velocity: velocity,
      volume: t?.volume ?? 0.9,
      pan: t?.pan ?? 0,
    );
  }

  void noteHit(String voice, int midi, {double velocity = 1.0}) {
    final t = pattern.trackById(voice);
    engine.playNote(
      voice,
      midi,
      velocity: velocity,
      volume: t?.volume ?? 0.8,
      pan: t?.pan ?? 0,
    );
  }

  // ---------------------------------------------------------------- projects

  Future<void> newProject({String? name}) async {
    stop();
    _snapshot();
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
    await _loadProjectInstruments(p);
    booting = false;
    notifyListeners();
  }

  // --------------------------------------------------------------- analysis

  Future<void> analyzeMix() async {
    if (analyzing) return;
    stop();
    analyzing = true;
    analyzeProgress = 0;
    lastDecisions = <AutoDecision>[];
    notifyListeners();
    try {
      lastAnalysis = await captureAndAnalyze(
        pattern: pattern,
        scheduler: scheduler,
        loops: 2,
        onProgress: (double p) {
          analyzeProgress = p;
          notifyListeners();
        },
      );
      lastDecisions = autoMixRules(lastAnalysis!, pattern);
    } catch (e) {
      notice = 'التحليل وقع: $e';
    } finally {
      analyzing = false;
      notifyListeners();
    }
  }

  /// Applies the deterministic decisions the analysis produced. Every decision
  /// already carries the number it was based on.
  void applyAutoMix() {
    final a = lastAnalysis;
    if (a == null) return;
    final decisions = autoMixRules(a, pattern);
    final chain = pattern.masterChain;
    chain.effects.clear();
    for (final d in decisions) {
      if (d.effect == null) continue;
      chain.effects.add(d.effect!);
    }
    if (!chain.effects.any((Effect e) => e.type == EffectType.limiter)) {
      chain.effects.add(Effect(type: EffectType.limiter));
    }
    double? gain;
    for (final d in decisions) {
      if (d.suggestedGain != null) gain = d.suggestedGain;
    }
    if (gain != null) pattern.masterGain = clampGain(gain);
    lastDecisions = decisions;
    engine.applyMasterChain(chain);
    engine.applyMaster(
      MasterPreset.byId(pattern.masterPreset),
      pattern.masterGain,
    );
    notice = 'اتطبق الميكس والماستر المناسبين على الماستر';
    _touch();
  }

  /// Pure, repeatable rules. Same measurement in, same decisions out.
  static List<AutoDecision> autoMixRules(MixAnalysis a, Pattern p) {
    final out = <AutoDecision>[];

    // 1. Loudness target -14 LUFS (streaming standard), max +6 dB of gain.
    final lufsGap = -14.0 - a.lufs;
    final gainDb = lufsGap.clamp(-8.0, 6.0);
    final gain = (p.masterGain * dbToGain(gainDb)).clamp(0.05, 1.2);
    out.add(
      AutoDecision(
        title: 'مستوى الصوت',
        reason:
            'LUFS = ${a.lufs.toStringAsFixed(1)} • الهدف -14، فالتعديل ${gainDb.toStringAsFixed(1)} dB',
        detail: 'الماستر جين هيبقى ${(gain * 100).round()}%',
        suggestedGain: gain,
      ),
    );

    // 2. Peaks and clipping.
    if (a.clips || a.truePeakDb > -1.0) {
      final lim = Effect(type: EffectType.limiter);
      lim.set('threshold', a.truePeakDb > 0 ? -6 : -3);
      lim.set('ceiling', -1);
      lim.set('release', 70);
      out.add(
        AutoDecision(
          title: 'ليميتر',
          reason:
              'true peak = ${a.truePeakDb.toStringAsFixed(1)} dBFS • clipping samples = ${a.clippingSamples}',
          detail: 'عتبة -3 dB وسقف -1 dB عشان مفيش قص',
          effect: lim,
        ),
      );
    } else {
      final lim = Effect(type: EffectType.limiter);
      lim.set('threshold', -2);
      lim.set('ceiling', -1);
      out.add(
        AutoDecision(
          title: 'ليميتر',
          reason:
              'true peak = ${a.truePeakDb.toStringAsFixed(1)} dBFS (آمن) — الليميتر سايب كحماية',
          detail: 'عتبة -2 dB وسقف -1 dB',
          effect: lim,
        ),
      );
    }

    // 3. Low end balance against the mids.
    final low = a.bandDb[1];
    final mid = a.bandDb[3];
    final lowGap = low - mid;
    if (lowGap > 6) {
      final eq = Effect(type: EffectType.eq);
      eq.set('low', -3);
      out.add(
        AutoDecision(
          title: 'إيكولايزر — لو',
          reason:
              'الباس ${low.toStringAsFixed(1)} dB أعلى من الميد ${mid.toStringAsFixed(1)} dB بفرق ${lowGap.toStringAsFixed(1)} dB',
          detail: 'قص -3 dB على اللو',
          effect: eq,
        ),
      );
    } else if (lowGap < -8) {
      final eq = Effect(type: EffectType.eq);
      eq.set('low', 2);
      out.add(
        AutoDecision(
          title: 'إيكولايزر — لو',
          reason:
              'الباس ${low.toStringAsFixed(1)} dB أضعف من الميد ${mid.toStringAsFixed(1)} dB',
          detail: 'رفع +2 dB على اللو',
          effect: eq,
        ),
      );
    }

    // 4. Brightness.
    final air = a.bandDb[7];
    if (air < -48) {
      final eq = Effect(type: EffectType.eq);
      eq.set('high', 3);
      out.add(
        AutoDecision(
          title: 'إيكولايزر — هاي',
          reason: 'نطاق الإير = ${air.toStringAsFixed(1)} dB (داكن)',
          detail: 'رفع +3 dB على الهاي',
          effect: eq,
        ),
      );
    }

    // 5. Dynamics: too flat or too spiky.
    if (a.crestDb < 6) {
      final comp = Effect(type: EffectType.compressor);
      comp.set('threshold', -10);
      comp.set('ratio', 2);
      out.add(
        AutoDecision(
          title: 'كومبريسر',
          reason: 'crest factor = ${a.crestDb.toStringAsFixed(1)} dB (مضغوط)',
          detail: 'كومبريشن خفيف 2:1 بدل الضغط الزيادة',
          effect: comp,
        ),
      );
    } else if (a.crestDb > 18) {
      final comp = Effect(type: EffectType.compressor);
      comp.set('threshold', -14);
      comp.set('ratio', 3);
      comp.set('attack', 6);
      comp.set('release', 140);
      out.add(
        AutoDecision(
          title: 'كومبريسر',
          reason:
              'crest factor = ${a.crestDb.toStringAsFixed(1)} dB (فيه قفزات)',
          detail: 'كومبريشن 3:1 يلم القفزات',
          effect: comp,
        ),
      );
    }

    // 6. Stereo width.
    if (a.stereoWidth < 0.05) {
      final ch = Effect(type: EffectType.chorus);
      ch.set('wet', 0.2);
      out.add(
        AutoDecision(
          title: 'كورس',
          reason:
              'العرض الستيريو = ${a.stereoWidth.toStringAsFixed(2)} (مونو تقريبًا)',
          detail: 'كورس خفيف يفتح الصوت',
          effect: ch,
        ),
      );
    }

    return out;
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
    String targetId,
    int index,
    Map<String, double> preset,
  ) {
    final chain = chainFor(targetId);
    if (index < 0 || index >= chain.effects.length) return;
    preset.forEach((String k, double v) => chain.effects[index].set(k, v));
    _syncChain(targetId);
  }

  Future<void> saveChainPreset(String name, String targetId) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    await PresetStore.save(
      ChainPreset(name: clean, chain: chainFor(targetId).copy()),
    );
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

  /// The recorded take to mix into the export, if the user picked one.
  String? exportTakePath;
  String exportTakeName = '';

  void setExportTake(String? path, String name) {
    exportTakePath = path;
    exportTakeName = path == null ? '' : name;
    notifyListeners();
  }

  /// Exports the mix twice: the WAV master, plus an M4A made from it with
  /// Android's own AAC encoder.
  Future<void> exportM4a({
    int repeats = 2,
    int bitRate = M4aExporter.defaultBitRate,
  }) async {
    if (exporting) return;
    exporting = true;
    exportProgress = 0;
    stop();
    notifyListeners();
    try {
      final wav = await Exporter.exportWav(
        pattern: pattern,
        scheduler: scheduler,
        repeats: repeats,
        takePath: exportTakePath,
        onProgress: (double p) {
          exportProgress = p * 0.7;
          notifyListeners();
        },
      );
      exportProgress = 0.75;
      notifyListeners();
      final m4a = await M4aExporter.encode(wav, bitRate: bitRate);
      lastExportPath = m4a.path;
      final kb = (m4a.lengthSync() / 1024).round();
      notice = 'اتصدّر M4A ($kb كيلو) والـWAV جنبه';
    } catch (e) {
      notice = 'التصدير وقعه: $e';
    } finally {
      exporting = false;
      notifyListeners();
    }
  }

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
        takePath: exportTakePath,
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

  /// Repaint after a change the engine made directly (performance FX).
  void notifyNow() => notifyListeners();

  void _touch() {
    notifyListeners();
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 700), () {
      ProjectStore.save(pattern).then((_) {}, onError: (_) {});
    });
  }
}
