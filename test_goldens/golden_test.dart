import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/model/effects.dart';
import 'package:maestro/model/take.dart';
import 'package:maestro/state/recorder_controller.dart';
import 'package:maestro/state/studio_controller.dart';
import 'package:maestro/ui/analysis_screen.dart';
import 'package:maestro/ui/credits_screen.dart';
import 'package:maestro/ui/effects_screen.dart';
import 'package:maestro/ui/export_screen.dart';
import 'package:maestro/ui/mixer_screen.dart';
import 'package:maestro/ui/mood_sheet.dart';
import 'package:maestro/ui/pads_screen.dart';
import 'package:maestro/ui/piano_roll_screen.dart';
import 'package:maestro/ui/projects_screen.dart';
import 'package:maestro/ui/record_screen.dart';
import 'package:maestro/ui/sounds_screen.dart';
import 'package:maestro/state/tutorial_controller.dart';
import 'package:maestro/ui/studio_screen.dart';
import 'package:maestro/ui/tutorial_overlay.dart';
import 'package:maestro/ui/theme.dart';

Future<void> _loadFonts() async {
  final cairo = FontLoader('Cairo')
    ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
  await cairo.load();
  // Without this every Icon renders as an empty box in the goldens.
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

Widget _wrap(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildMaestroTheme(),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(minimum: const EdgeInsets.all(6), child: child),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  // مقاس موبايل يوسف بالظبط: ٢٤٠٠×١٠٨٠ بكسل على dpr ٣ = ٨٠٠×٣٦٠dp.
  // الجولدنز كانت بتترسم على ١٢٠٠×٥٤٠dp فالباجز دي مكانت بتبان.
  Future<void> shot(WidgetTester tester, Widget screen, String name) async {
    tester.view.physicalSize = const Size(2400, 1080);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    StudioController.instance.booting = false;
    await tester.pumpWidget(_wrap(screen));
    await tester.pump(const Duration(milliseconds: 250));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('tour step over the studio', (WidgetTester t) async {
    final tut = TutorialController.instance;
    tut.active = true;
    tut.step = 2;
    addTearDown(() {
      tut.active = false;
      tut.step = 0;
    });
    await shot(
      t,
      const Stack(
        children: <Widget>[
          Positioned.fill(child: StudioScreen()),
          TutorialOverlay(),
        ],
      ),
      'tutorial',
    );
  });

  testWidgets('studio screen', (WidgetTester t) async {
    await shot(t, const StudioScreen(), 'studio');
  });

  testWidgets('pads screen', (WidgetTester t) async {
    await shot(t, const PadsScreen(), 'pads');
  });

  testWidgets('piano roll screen', (WidgetTester t) async {
    await shot(t, const PianoRollScreen(), 'piano');
  });

  testWidgets('analysis screen', (WidgetTester t) async {
    await shot(t, const AnalysisScreen(), 'analysis');
  });

  testWidgets('effects screen', (WidgetTester t) async {
    // Seed a realistic chain so the screenshot shows real plugin cards.
    final c = StudioController.instance;
    final kick = c.pattern.trackById('kick')!;
    if (kick.chain.effects.isEmpty) {
      kick.chain.add(EffectType.eq);
      kick.chain.add(EffectType.saturation);
      kick.chain.add(EffectType.reverb);
      kick.chain.effects[0].set('low', 3);
      kick.chain.effects[1].set('amount', 0.35);
    }
    await shot(t, const EffectsScreen(), 'effects');
  });

  testWidgets('mixer screen', (WidgetTester t) async {
    await shot(t, const MixerScreen(), 'mixer');
  });

  testWidgets('record screen', (WidgetTester t) async {
    await shot(t, const RecordScreen(), 'record');
  });

  testWidgets('record screen mid session', (WidgetTester t) async {
    // A real session: two takes, one already tuned, live input on the meter.
    final r = RecorderController.instance;
    r.takes = <Take>[
      Take(
        id: 'take_a',
        name: 'تيك ١',
        path: '/tmp/take_a.wav',
        createdAt: DateTime(2026, 12, 26, 10, 2),
        durationMs: 12400,
        correctedPath: '/tmp/take_a_tuned.wav',
        detectedNote: 'A3',
        correctionCents: -12,
      ),
      Take(
        id: 'take_b',
        name: 'تيك ٢',
        path: '/tmp/take_b.wav',
        createdAt: DateTime(2026, 12, 26, 10, 5),
        durationMs: 8200,
        detectedNote: 'C4',
        correctionCents: 34,
      ),
    ];
    r.history
      ..clear()
      ..addAll(<double>[
        for (int i = 0; i < 66; i++)
          (0.12 + 0.72 * ((i * 37) % 11) / 11).clamp(0.0, 1.0),
      ]);
    r.level = 0.58;
    r.elapsed = const Duration(seconds: 37);
    r.recording = true;
    await shot(t, const RecordScreen(), 'record_takes');
    r.takes = <Take>[];
    r.history.clear();
    r.level = 0;
    r.elapsed = Duration.zero;
    r.recording = false;
  });

  testWidgets('export screen', (WidgetTester t) async {
    await shot(t, const ExportScreen(), 'export');
  });

  testWidgets('projects screen', (WidgetTester t) async {
    await shot(t, const ProjectsScreen(), 'projects');
  });

  testWidgets('mood sheet', (WidgetTester t) async {
    await shot(t, const MoodSheet(), 'mood');
  });

  testWidgets('sounds screen', (WidgetTester t) async {
    await shot(t, const SoundsScreen(), 'sounds');
  });

  testWidgets('credits screen', (WidgetTester t) async {
    await shot(t, const CreditsScreen(), 'credits');
  });
}
