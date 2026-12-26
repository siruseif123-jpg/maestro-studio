import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'state/shell.dart';
import 'state/recorder_controller.dart';
import 'state/studio_controller.dart';
import 'state/tutorial_controller.dart';
import 'ui/tutorial_overlay.dart';
import 'ui/analysis_screen.dart';
import 'ui/credits_screen.dart';
import 'ui/effects_screen.dart';
import 'ui/export_screen.dart';
import 'ui/mixer_screen.dart';
import 'ui/pads_screen.dart';
import 'ui/piano_roll_screen.dart';
import 'ui/projects_screen.dart';
import 'ui/record_screen.dart';
import 'ui/sounds_screen.dart';
import 'ui/studio_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const MaestroApp());
}

class MaestroApp extends StatefulWidget {
  const MaestroApp({super.key});

  @override
  State<MaestroApp> createState() => _MaestroAppState();
}

class _MaestroAppState extends State<MaestroApp> {
  @override
  void initState() {
    super.initState();
    StudioController.instance.boot();
    RecorderController.instance.boot();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Maestro',
      debugShowCheckedModeBanner: false,
      theme: buildMaestroTheme(),
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 0.85,
            maxScaleFactor: 1.25,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const RootShell(),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tab = 0;
  final TutorialController _tutorial = TutorialController.instance;

  @override
  void initState() {
    super.initState();
    _tutorial.addListener(_onTutorial);
    kTabRequest.addListener(_onTabRequest);
    StudioController.instance.addListener(_maybeStartTour);
    _tutorial.load().then((_) => _maybeStartTour());
  }

  @override
  void dispose() {
    _tutorial.removeListener(_onTutorial);
    kTabRequest.removeListener(_onTabRequest);
    StudioController.instance.removeListener(_maybeStartTour);
    super.dispose();
  }

  /// The tour opens by itself the first time, and only after the studio has
  /// finished booting, so it never covers the loading screen.
  void _maybeStartTour() {
    final studio = StudioController.instance;
    if (_tutorial.active || _tutorial.seen || studio.booting) return;
    if (!studio.engineReady) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_tutorial.seen && !_tutorial.active) {
        _tutorial.start();
      }
    });
  }

  /// «سجّل» من الاستوديو بينقّل على تاب التسجيل.
  void _onTabRequest() {
    final int t = kTabRequest.value;
    if (t < 0 || !mounted) return;
    if (t != _tab) setState(() => _tab = t);
    // نرجّعه لصفر عشان نفس الزرار يشتغل تاني بعد ما المستخدم يتنقل لغيره.
    kTabRequest.value = -1;
  }

  void _onTutorial() {
    if (!_tutorial.active) {
      if (mounted) setState(() {});
      return;
    }
    final target =
        kTutorialSteps[_tutorial.step.clamp(0, kTutorialSteps.length - 1)].tab;
    setState(() {
      if (_tab != target) _tab = target;
    });
  }

  static const List<String> _titles = <String>[
    'الاستوديو',
    'البادز',
    'البيانو',
    'البلاجنز',
    'التحليل',
    'الميكس',
    'التسجيل',
    'التصدير',
    'المشاريع',
    'الأصوات',
    'عن التطبيق',
  ];

  static const List<IconData> iconsForTest = <IconData>[
    Icons.grid_view_rounded,
    Icons.apps_rounded,
    Icons.piano_rounded,
    Icons.tune_rounded,
    Icons.graphic_eq_rounded,
    Icons.insights_rounded,
    Icons.mic_rounded,
    Icons.ios_share_rounded,
    Icons.folder_copy_rounded,
    Icons.library_music_rounded,
    Icons.info_outline_rounded,
  ];

  static const List<IconData> _icons = <IconData>[
    Icons.grid_view_rounded,
    Icons.apps_rounded,
    Icons.piano_rounded,
    Icons.tune_rounded,
    Icons.graphic_eq_rounded,
    Icons.insights_rounded,
    Icons.mic_rounded,
    Icons.ios_share_rounded,
    Icons.folder_copy_rounded,
    Icons.library_music_rounded,
    Icons.info_outline_rounded,
  ];

  Widget _body() {
    switch (_tab) {
      case 1:
        return const PadsScreen();
      case 2:
        return const PianoRollScreen();
      case 3:
        return const EffectsScreen();
      case 4:
        return const AnalysisScreen();
      case 5:
        return const MixerScreen();
      case 6:
        return const RecordScreen();
      case 7:
        return const ExportScreen();
      case 8:
        return const ProjectsScreen();
      case 9:
        return const SoundsScreen();
      case 10:
        return const CreditsScreen();
      case 0:
      default:
        return const StudioScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    return AnimatedBuilder(
      animation: c,
      builder: (BuildContext context, Widget? _) {
        return Scaffold(
          body: SafeArea(
            minimum: const EdgeInsets.all(6),
            child: Row(
              children: <Widget>[
                _NavRail(
                  icons: _icons,
                  labels: _titles,
                  selected: _tab,
                  onSelect: (int i) => setState(() => _tab = i),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(child: _body()),
                      if (_tutorial.active) const TutorialOverlay(),
                      if (c.booting) const _BootOverlay(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// أيقونات التابات، عشان اختبار الـ٣٦٠dp يتأكد إن كلها ظاهرة.
const List<IconData> kNavIcons = _RootShellState.iconsForTest;

class _NavRail extends StatelessWidget {
  const _NavRail({
    required this.icons,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  final List<IconData> icons;
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        // ١١ تاب على ارتفاع ٣٤٨dp: عمود واحد محتاج ~٦٠٠dp، فالميكس والتسجيل
        // والتصدير كانوا بيقعدوا تحت الشاشة ومش باينين خالص. على الشاشة
        // القصيرة الشريط بيبقى عمودين.
        final bool twoCols = box.maxHeight < icons.length * 50.0 + 56;
        return Container(
          width: twoCols ? 100 : 64,
          decoration: BoxDecoration(
            color: MColors.panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: MColors.stroke),
          ),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Column(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    colors: <Color>[MColors.accent, MColors.mint],
                  ),
                ),
                child: const Icon(
                  Icons.multitrack_audio_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: twoCols ? _grid() : _column()),
            ],
          ),
        );
      },
    );
  }

  Widget _column() {
    return ListView.builder(
      itemCount: icons.length,
      itemBuilder: (BuildContext context, int i) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: _tab(i, 44, 22),
      ),
    );
  }

  Widget _grid() {
    final int rows = (icons.length + 1) ~/ 2;
    return SingleChildScrollView(
      child: Column(
        children: <Widget>[
          for (int r = 0; r < rows; r++)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                for (int c = 0; c < 2; c++)
                  if (r * 2 + c < icons.length)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: _tab(r * 2 + c, 40, 20),
                    )
                  else
                    const SizedBox(width: 40),
              ],
            ),
        ],
      ),
    );
  }

  Widget _tab(int i, double size, double iconSize) {
    final bool active = i == selected;
    return Tooltip(
      message: labels[i],
      child: Material(
        color: active ? MColors.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onSelect(i),
          child: SizedBox(
            key: ValueKey<String>('nav-$i'),
            width: size,
            height: size,
            child: Icon(
              icons[i],
              color: active ? Colors.white : MColors.muted,
              size: iconSize,
            ),
          ),
        ),
      ),
    );
  }
}

class _BootOverlay extends StatefulWidget {
  const _BootOverlay();

  @override
  State<_BootOverlay> createState() => _BootOverlayState();
}

class _BootOverlayState extends State<_BootOverlay> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // A counter that moves proves the app is alive and says how long it has
    // been on this step, so "stuck" and "slow" stop looking the same.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    final started = c.bootStartedAt;
    final seconds = started == 0
        ? 0
        : (DateTime.now().millisecondsSinceEpoch - started) ~/ 1000;
    final failed = c.bootError != null;
    return Positioned.fill(
      child: ColoredBox(
        color: MColors.bg.withValues(alpha: 0.94),
        child: Center(
          child: MPanel(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (!failed)
                  const SizedBox(
                    width: 34,
                    height: 34,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: MColors.mint,
                    ),
                  ),
                if (!failed) const SizedBox(height: 16),
                Text(c.bootLabel, style: MT.title, textAlign: TextAlign.center),
                if (!failed) ...<Widget>[
                  const SizedBox(height: 4),
                  Text('$seconds ثانية', style: MT.mono),
                ],
                if (failed) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    'حصل خطأ في الخطوة دي:\n${c.bootError!}',
                    style: MT.label,
                    textAlign: TextAlign.center,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  MChip(
                    label: 'حاول تاني',
                    selected: true,
                    onTap: () => StudioController.instance.retryBoot(),
                  ),
                ],
                const SizedBox(height: 10),
                const Text(
                  'مفيش أي تنزيل أوتوماتيك — التنزيل بقرارك من شاشة الأصوات',
                  style: MT.label,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
