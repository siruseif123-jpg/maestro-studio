import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/main.dart';
import 'package:maestro/state/tutorial_controller.dart';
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
import 'package:maestro/ui/studio_screen.dart';
import 'package:maestro/ui/theme.dart';

/// موبايل يوسف: ٢٤٠٠×١٠٨٠ بكسل على dpr ٣ = ٨٠٠×٣٦٠dp، وناقص شريط التنقل
/// (٦٤ + ٨) والحواف (٦×٢) المحتوى بيبقى ٧١٦dp عرض و٣٤٨dp ارتفاع.
/// كل شاشة لازم تتحمّل المقاس ده من غير overflow. الاختبار ده هو الحارس:
/// أي Row أو Column بيطفح بيرمي في الاختبار فالبيلد يفشل.
const Size kPhonePx = Size(2400, 1080);
const double kPhoneDpr = 3.0;

Widget _shell(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildMaestroTheme(),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          minimum: const EdgeInsets.all(6),
          child: Row(
            children: <Widget>[
              Container(width: 64),
              const SizedBox(width: 8),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    StudioController.instance.booting = false;
  });

  Future<void> check(WidgetTester tester, Widget screen, String name) async {
    tester.view.physicalSize = kPhonePx;
    tester.view.devicePixelRatio = kPhoneDpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_shell(screen));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: '$name مفيش مكان يطفح فيه');
  }

  final Map<String, Widget> screens = <String, Widget>{
    'الاستوديو': const StudioScreen(),
    'البادز': const PadsScreen(),
    'البيانو': const PianoRollScreen(),
    'البلاجنز': const EffectsScreen(),
    'التحليل': const AnalysisScreen(),
    'الميكس': const MixerScreen(),
    'التسجيل': const RecordScreen(),
    'التصدير': const ExportScreen(),
    'المشاريع': const ProjectsScreen(),
    'الأصوات': const SoundsScreen(),
    'عن التطبيق': const CreditsScreen(),
  };

  for (final MapEntry<String, Widget> e in screens.entries) {
    testWidgets('${e.key} على ٣٦٠dp', (WidgetTester tester) async {
      await check(tester, e.value, e.key);
    });
  }

  testWidgets('شيت المزاج على ٣٦٠dp', (WidgetTester tester) async {
    tester.view.physicalSize = kPhonePx;
    tester.view.devicePixelRatio = kPhoneDpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_shell(const StudioScreen()));
    final BuildContext ctx = tester.element(find.byType(Scaffold));
    showMoodSheet(ctx);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'شيت المزاج');
    // المحتوى بيتسكرول فعلاً: زرار «اعمل البييت» لازم يتوصل له.
    expect(find.text('اعمل البييت'), findsOneWidget);
  });

  testWidgets('كل تاب في الشريط ظاهر ومتلموس على ٣٦٠dp', (
    WidgetTester tester,
  ) async {
    // «الميكس اختفى»: ١١ تاب على ارتفاع ٣٤٨dp كانوا بيمتدوا تحت الشاشة.
    StudioController.instance.booting = false;
    TutorialController.instance.seen = true;
    TutorialController.instance.active = false;
    tester.view.physicalSize = kPhonePx;
    tester.view.devicePixelRatio = kPhoneDpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: RootShell()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    for (int i = 0; i < kNavIcons.length; i++) {
      final Finder f = find.byKey(ValueKey<String>('nav-$i'));
      expect(f, findsOneWidget, reason: 'التاب $i مش موجود');
      final Rect r = tester.getRect(f);
      expect(
        r.left >= 0 && r.right <= screen.width,
        isTrue,
        reason: 'التاب $i بره الشاشة أفقياً',
      );
      expect(
        r.top >= 0 && r.bottom <= screen.height,
        isTrue,
        reason: 'التاب $i بره الشاشة رأسياً',
      );
      expect(
        r.width >= 30 && r.height >= 30,
        isTrue,
        reason: 'مساحة لمس التاب $i صغيرة',
      );
    }
  });
}
