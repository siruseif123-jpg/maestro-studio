import 'dart:async';

import '../model/pattern.dart';
import 'engine.dart';

/// Sample-accurate step scheduler.
///
/// A short Dart timer only decides *which* steps to hand to the engine; the
/// engine itself starts each hit at an absolute time, so jitter from the UI
/// isolate never reaches the audio.
class BeatScheduler {
  BeatScheduler(this.engine);

  final MaestroEngine engine;

  Pattern? pattern;
  bool playing = false;
  int currentStep = 0;

  void Function(int step)? onStep;
  void Function()? onStop;

  Timer? _timer;
  Duration _nextHit = Duration.zero;
  int _index = 0;

  static const Duration _lookahead = Duration(milliseconds: 90);
  static const Duration _tick = Duration(milliseconds: 12);
  static const Duration _startDelay = Duration(milliseconds: 60);

  void start(Pattern p) {
    pattern = p;
    playing = true;
    _index = 0;
    currentStep = 0;
    _nextHit = engine.now + _startDelay;
    _timer?.cancel();
    _timer = Timer.periodic(_tick, (_) => _schedule());
    _schedule();
  }

  void stop() {
    playing = false;
    _timer?.cancel();
    _timer = null;
    engine.stopAll();
    currentStep = 0;
    onStep?.call(0);
    onStop?.call();
  }

  void _schedule() {
    final p = pattern;
    if (p == null || !playing) return;
    final horizon = engine.now + _lookahead;
    final stepDur = p.stepDuration;
    var guard = 0;
    while (_nextHit <= horizon && guard++ < 64) {
      final step = _index % p.totalSteps;
      final swingOffset = step.isOdd
          ? Duration(
              microseconds: (stepDur.inMicroseconds * p.swing * 0.5).round(),
            )
          : Duration.zero;
      _trigger(p, step, _nextHit + swingOffset);
      currentStep = step;
      onStep?.call(step);
      _nextHit += stepDur;
      _index++;
    }
  }

  void _trigger(Pattern p, int step, Duration at) {
    final anySolo = p.hasSolo;
    for (final t in p.tracks) {
      if (t.mute) continue;
      if (anySolo && !t.solo) continue;
      if (t.isDrum) {
        if (step >= t.steps.length) continue;
        final v = t.steps[step];
        if (v <= 0) continue;
        engine.playDrum(
          t.id,
          velocity: v,
          volume: t.volume,
          pan: t.pan,
          at: at,
        );
      } else {
        for (final n in t.notes) {
          if (n.step != step) continue;
          engine.playNote(
            t.id,
            n.midi,
            velocity: n.velocity,
            volume: t.volume,
            pan: t.pan,
            cents: n.cents.toDouble(),
            at: at,
          );
        }
      }
    }
  }

  /// Restart cleanly after a tempo or length change.
  void resync(Pattern p) {
    pattern = p;
    if (!playing) return;
    _nextHit = engine.now + _startDelay;
    _index = currentStep;
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
