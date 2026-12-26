/// Pure timing helpers, unit-tested without an audio engine.
class Timing {
  static Duration stepDuration(double bpm) => Duration(
    microseconds: (60000000.0 / bpm.clamp(40.0, 220.0) / 4.0).round(),
  );

  static Duration swingOffset(double bpm, double swing, int step) {
    if (!step.isOdd) return Duration.zero;
    final s = stepDuration(bpm).inMicroseconds * swing.clamp(0.0, 0.6) * 0.5;
    return Duration(microseconds: s.round());
  }

  static int stepAtElapsed(
    double bpm,
    double swing,
    int totalSteps,
    Duration elapsed,
  ) {
    final stepUs = stepDuration(bpm).inMicroseconds;
    if (stepUs <= 0) return 0;
    final raw = (elapsed.inMicroseconds / stepUs).floor();
    return raw % totalSteps;
  }

  static Duration loopLength(double bpm, int totalSteps) =>
      stepDuration(bpm) * totalSteps;
}
