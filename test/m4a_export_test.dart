import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/audio/m4a_export.dart';

void main() {
  test('the size estimate matches the maths for WAV and M4A', () {
    const est = ExportEstimate(Duration(seconds: 60));
    // 44100 frames/s * 2 channels * 2 bytes = 176400 bytes per second.
    expect(est.wavBytes, 44100 * 2 * 2 * 60);
    // 192 kbps = 24000 bytes per second.
    expect(est.m4aBytes, 192000 ~/ 8 * 60);
    expect(est.wavLabel, '10.1 ميجا');
    expect(est.m4aLabel, '1.4 ميجا');
  });

  test('a short beat reports kilobytes, not megabytes', () {
    const est = ExportEstimate(Duration(milliseconds: 6700));
    expect(est.m4aLabel, endsWith('كيلو'));
    expect(est.m4aBytes, lessThan(200 * 1024));
    expect(est.wavBytes, greaterThan(1000000));
  });

  test('a higher bit rate means a bigger M4A and the same WAV', () {
    const low = ExportEstimate(Duration(seconds: 30), bitRate: 96000);
    const high = ExportEstimate(Duration(seconds: 30), bitRate: 320000);
    expect(high.m4aBytes, greaterThan(low.m4aBytes));
    expect(high.wavBytes, low.wavBytes);
  });
}
