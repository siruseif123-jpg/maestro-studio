import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../audio/autotune.dart';
import '../audio/dsp.dart';
import '../audio/engine.dart';
import '../audio/pitch.dart';
import '../audio/wav_io.dart';
import '../audio/scheduler.dart';
import '../model/pattern.dart';
import '../model/take.dart';

/// Records the microphone over the beat, keeps every take, and plays them back
/// through the same engine so what you hear is what gets exported.
class RecorderController extends ChangeNotifier {
  RecorderController._();

  static final RecorderController instance = RecorderController._();

  // Created on first use: constructing it touches a platform channel, which
  // must not happen during widget tests or before the user records anything.
  AudioRecorder? _recorder;

  AudioRecorder get _rec => _recorder ??= AudioRecorder();

  bool recording = false;
  bool playing = false;
  double level = 0;

  /// Rolling meter history so the record screen can draw a live waveform.
  /// Newest value last; capped so the list never grows without bound.
  final List<double> history = <double>[];
  Duration elapsed = Duration.zero;
  List<Take> takes = <Take>[];
  String? notice;
  String? playingId;

  Timer? _timer;
  StreamSubscription<Amplitude>? _ampSub;
  DateTime? _startedAt;
  BeatScheduler? _scheduler;

  Future<void> boot() async {
    // A broken takes folder must never keep the app from opening.
    try {
      takes = await TakeStore.list();
    } catch (_) {
      takes = <Take>[];
    }
    notifyListeners();
  }

  Future<void> startRecording({
    required Pattern pattern,
    required BeatScheduler scheduler,
    bool playBeat = true,
  }) async {
    if (recording) return;
    final AudioRecorder rec = _rec;
    final allowed = await rec.hasPermission();
    if (!allowed) {
      notice = 'محتاج إذن المايك من إعدادات الموبايل';
      notifyListeners();
      return;
    }
    final dir = await TakeStore.dir();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = '${dir.path}/take_$stamp.wav';
    try {
      await rec.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 44100,
          numChannels: 1,
          autoGain: false,
          echoCancel: false,
          noiseSuppress: false,
        ),
        path: path,
      );
    } catch (e) {
      notice = 'التسجيل ما بدأش: $e';
      notifyListeners();
      return;
    }

    recording = true;
    elapsed = Duration.zero;
    level = 0;
    history.clear();
    _startedAt = DateTime.now();
    _scheduler = scheduler;
    if (playBeat) {
      scheduler.start(pattern);
    }
    _ampSub = rec.onAmplitudeChanged(const Duration(milliseconds: 120)).listen((
      Amplitude a,
    ) {
      // dBFS (-60..0) mapped to a 0..1 meter.
      level = ((a.current + 60) / 60).clamp(0.0, 1.0).toDouble();
      history.add(level);
      if (history.length > 72) history.removeAt(0);
      notifyListeners();
    });
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_startedAt == null) return;
      elapsed = DateTime.now().difference(_startedAt!);
      notifyListeners();
    });
    notifyListeners();
  }

  Future<Take?> stopRecording() async {
    if (!recording) return null;
    recording = false;
    _timer?.cancel();
    _timer = null;
    await _ampSub?.cancel();
    _ampSub = null;
    _scheduler?.stop();
    final startedAt = _startedAt ?? DateTime.now();
    _startedAt = null;
    level = 0;

    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {
      path = null;
    }
    if (path == null || !File(path).existsSync()) {
      notice = 'التسجيل مطلعش ملف';
      notifyListeners();
      return null;
    }
    // الهيدر ممكن يكون بحجم data = 0، والملف وقتها بيتقري فاضي: التيك
    // بيتحفظ والمستخدم يدوس يسمع ومفيش صوت.
    try {
      fixWavSizes(path);
    } catch (_) {
      // لو الفيكس فشل بنكمل؛ الاختبار تحت بيقول إن الملف سليم ولا لأ.
    }
    if (wavAudioBytes(path) <= 0) {
      notice = 'التسجيل مطلعش صوت — اتأكد من إذن المايك وجرّب تاني';
      notifyListeners();
      return null;
    }
    final take = Take(
      id: 'take_${startedAt.millisecondsSinceEpoch}',
      name: 'تيك ${takes.length + 1}',
      path: path,
      createdAt: startedAt,
      durationMs: DateTime.now().difference(startedAt).inMilliseconds,
    );
    await TakeStore.upsert(take);
    takes = await TakeStore.list();
    notice = 'اتسجل تيك جديد';
    notifyListeners();
    return take;
  }

  Future<void> playTake(Take take) async {
    if (recording) return;
    final bool ok = await MaestroEngine.instance.playTakeFile(take.activePath);
    if (!ok) {
      // قبل كده كان بيفشل في صمت والمستخدم يفتكر إن الزرار مش شغال.
      notice = 'التيك مش بيتعزف — الملف مش سليم، جرّب تسجّل تاني';
      playing = false;
      playingId = null;
      notifyListeners();
      return;
    }
    playing = true;
    playingId = take.id;
    notifyListeners();
    final ms = take.durationMs <= 0 ? 30000 : take.durationMs + 300;
    Timer(Duration(milliseconds: ms), () {
      if (playingId == take.id) {
        playing = false;
        playingId = null;
        notifyListeners();
      }
    });
  }

  Future<void> stopPlayback() async {
    await MaestroEngine.instance.stopTake();
    playing = false;
    playingId = null;
    notifyListeners();
  }

  Future<void> deleteTake(Take take) async {
    if (playingId == take.id) await stopPlayback();
    await TakeStore.delete(take);
    takes = await TakeStore.list();
    notifyListeners();
  }

  Future<void> renameTake(Take take, String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    take.name = clean;
    await TakeStore.upsert(take);
    takes = await TakeStore.list();
    notifyListeners();
  }

  bool tuning = false;

  /// Runs the tuner over one take in a background isolate and writes the
  /// corrected file next to the original. The take keeps both, so the user can
  /// always A/B them.
  Future<void> applyAutotune(
    Take take, {
    int rootMidi = 57,
    List<int> scale = kChromaticScale,
    double strength = 1.0,
  }) async {
    if (tuning) return;
    tuning = true;
    notice = 'بصجّل النغمة…';
    notifyListeners();
    try {
      final result = await compute(_runTune, <String, dynamic>{
        'path': take.path,
        'rootMidi': rootMidi,
        'scale': scale,
        'strength': strength,
      });
      if (result == null) {
        notice = 'مفيش نغمة واضحة في التيك ده';
        return;
      }
      final tuned = result['samples'] as Float32List;
      final sr = result['sampleRate'] as int;
      final dir = await TakeStore.dir();
      final outPath = '${dir.path}/${take.id}_tuned.wav';
      File(outPath).writeAsBytesSync(wavMono(tuned, sr));
      take.correctedPath = outPath;
      take.detectedNote = result['note'] as String;
      take.correctionCents = result['cents'] as double;
      await TakeStore.upsert(take);
      takes = await TakeStore.list();
      notice =
          'التيك اتصحّح على ${take.detectedNote} (كان فارق ${(take.correctionCents ?? 0).toStringAsFixed(0)} سنت)';
    } catch (e) {
      notice = 'التصحيح وقع: $e';
    } finally {
      tuning = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    takes = await TakeStore.list();
    notifyListeners();
  }

  static Map<String, dynamic>? _runTune(Map<String, dynamic> args) {
    final wav = readWavMono(args['path'] as String);
    final result = autotune(
      wav.samples,
      sampleRate: wav.sampleRate,
      rootMidi: args['rootMidi'] as int,
      scale: (args['scale'] as List<dynamic>).cast<int>(),
      strength: args['strength'] as double,
    );
    if (!result.hadPitch) return null;
    return <String, dynamic>{
      'samples': result.samples,
      'sampleRate': wav.sampleRate,
      'note': result.targetNote,
      'cents': result.centsOff,
    };
  }

  void clearNotice() {
    notice = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ampSub?.cancel();
    super.dispose();
  }
}
