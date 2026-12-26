import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/model/effects.dart';
import 'package:maestro/state/studio_controller.dart';
import 'package:maestro/ui/analysis_screen.dart';
import 'package:maestro/ui/credits_screen.dart';
import 'package:maestro/ui/effects_screen.dart';
import 'package:maestro/ui/export_screen.dart';
import 'package:maestro/ui/mixer_screen.dart';
import 'package:maestro/ui/pads_screen.dart';
import 'package:maestro/ui/piano_roll_screen.dart';
import 'package:maestro/ui/projects_screen.dart';
import 'package:maestro/ui/record_screen.dart';
import 'package:maestro/ui/studio_screen.dart';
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
        body: SafeArea(
          minimum: const EdgeInsets.all(6),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  Future<void> shot(WidgetTester tester, Widget screen, String name) async {
    tester.view.physicalSize = const Size(2400, 1080);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    StudioController.instance.booting = false;
    await tester.pumpWidget(_wrap(screen));
    await tester.pump(const Duration(milliseconds: 250));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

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

  testWidgets('export screen', (WidgetTester t) async {
    await shot(t, const ExportScreen(), 'export');
  });

  testWidgets('projects screen', (WidgetTester t) async {
    await shot(t, const ProjectsScreen(), 'projects');
  });

  testWidgets('credits screen', (WidgetTester t) async {
    await shot(t, const CreditsScreen(), 'credits');
  });
}
