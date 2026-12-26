import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/mood_composer.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// The mood sheet: pick a mood and a genre, see every number the composer used,
/// and take a different shape of the same beat by bumping the seed.
class MoodSheet extends StatefulWidget {
  const MoodSheet({super.key, this.onApply});

  final Future<void> Function(MoodResult result)? onApply;

  @override
  State<MoodSheet> createState() => _MoodSheetState();
}

class _MoodSheetState extends State<MoodSheet> {
  late String _mood;
  late String _genre;
  late int _seed;
  int _bars = 2;

  @override
  void initState() {
    super.initState();
    final c = StudioController.instance;
    // Reopening a generated beat continues from the seed it was built with.
    _mood = c.pattern.moodId ?? c.moodId;
    _genre = c.pattern.genreId ?? c.genreId;
    _seed = c.pattern.moodSeed ?? c.moodSeed;
    _bars = c.pattern.bars;
  }

  MoodResult get _result => MoodComposer.build(
    moodId: _mood,
    genreId: _genre,
    seed: _seed,
    bars: _bars,
  );

  @override
  Widget build(BuildContext context) {
    final MoodResult r = _result;
    // ٧٦٠ ثابت كان أوسع من الشاشة (٨٠٠dp ناقص شريط التنقل)، فالكلام اللي تحت
    // والشيت مش قادر يتسكرول. العرض بيتبع الشاشة والمحتوى بيتسكرول.
    final Size screen = MediaQuery.sizeOf(context);
    final double w = math.min(760.0, screen.width - 48);
    return SizedBox(
      width: w,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screen.height - 40),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: MColors.mint,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text('اعمل بييت على مزاجك', style: MT.title),
                  const Spacer(),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text('seed $_seed', style: MT.mono),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('المزاج', style: MT.label),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final m in kMoods)
                    MChip(
                      label: m.labelAr,
                      selected: _mood == m.id,
                      onTap: () => setState(() => _mood = m.id),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text('النوع', style: MT.label),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final g in kGenres)
                    MChip(
                      label: g.labelAr,
                      dense: true,
                      selected: _genre == g.id,
                      onTap: () => setState(() => _genre = g.id),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  const Text('الأطوال', style: MT.label),
                  const SizedBox(width: 6),
                  for (final b in <int>[1, 2, 4])
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: MChip(
                        label: '$b بار',
                        dense: true,
                        selected: _bars == b,
                        onTap: () => setState(() => _bars = b),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              MPanel(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('اللي اتبنى بالظبط', style: MT.label),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 18,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final d in r.decisions)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text('${d.labelAr}: ', style: MT.label),
                              Text(
                                d.value,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  MChip(
                    label: 'شكل تاني',
                    dense: false,
                    selected: false,
                    onTap: () =>
                        setState(() => _seed = MoodComposer.nextSeed(_seed)),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('إلغاء'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final c = StudioController.instance;
                      await c.applyMood(
                        mood: _mood,
                        genre: _genre,
                        seed: _seed,
                        bars: _bars,
                      );
                      // A new beat should be heard, not just drawn.
                      if (!c.playing) c.togglePlay();
                      await widget.onApply?.call(_result);
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('اعمل البييت'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showMoodSheet(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => const Dialog(
      backgroundColor: MColors.panel,
      insetPadding: EdgeInsets.all(12),
      child: Padding(padding: EdgeInsets.all(16), child: MoodSheet()),
    ),
  );
}
