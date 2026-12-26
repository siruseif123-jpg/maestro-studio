import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/timing.dart';
import 'package:maestro/model/pattern.dart';

void main() {
  test('16th note duration follows tempo', () {
    expect(Timing.stepDuration(120).inMicroseconds, 125000);
    expect(Timing.stepDuration(60).inMicroseconds, 250000);
  });

  test('swing only delays odd steps', () {
    expect(Timing.swingOffset(90, 0.5, 0), Duration.zero);
    expect(Timing.swingOffset(90, 0.5, 1), isNot(Duration.zero));
    expect(Timing.swingOffset(90, 0, 1), Duration.zero);
  });

  test('loop length covers every step', () {
    final p = Pattern.starter();
    expect(
      Timing.loopLength(p.bpm, p.totalSteps).inMicroseconds,
      Timing.stepDuration(p.bpm).inMicroseconds * p.totalSteps,
    );
  });

  test('playhead step wraps around', () {
    final step = Timing.stepDuration(120);
    expect(Timing.stepAtElapsed(120, 0, 16, step * 3), 3);
    expect(Timing.stepAtElapsed(120, 0, 16, step * 19), 3);
  });
}
