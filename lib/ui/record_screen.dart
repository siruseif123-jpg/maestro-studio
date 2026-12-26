// goldens: record screen
import 'package:flutter/material.dart';

import '../audio/pitch.dart';
import '../model/take.dart';
import '../state/recorder_controller.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

class RecordScreen extends StatelessWidget {
  const RecordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = RecorderController.instance;
    final s = StudioController.instance;
    return AnimatedBuilder(
      animation: r,
      builder: (BuildContext context, Widget? _) {
        return Row(
          children: <Widget>[
            SizedBox(
              width: 300,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SectionTitle('تسجيل الصوت'),
                  const SizedBox(height: 8),
                  MPanel(
                    child: Column(
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                r.recording
                                    ? 'بيسجل…'
                                    : 'سجّل فوق البييت (${s.pattern.bpm.round()} BPM)',
                                style: MT.title,
                              ),
                            ),
                            Text(_fmt(r.elapsed), style: MT.mono),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 18,
                          child: LevelMeter(value: r.level, width: 220),
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () async {
                            if (r.recording) {
                              await r.stopRecording();
                            } else {
                              await r.startRecording(
                                pattern: s.pattern,
                                scheduler: s.scheduler,
                              );
                            }
                          },
                          child: Container(
                            height: 64,
                            decoration: BoxDecoration(
                              color: r.recording ? MColors.danger : MColors.accent,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(
                                  r.recording
                                      ? Icons.stop_rounded
                                      : Icons.fiber_manual_record_rounded,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  r.recording ? 'وقّف التسجيل' : 'ابدأ التسجيل',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'أفضل نتيجة: اسمع البييت في سماعة، والمايك بعيد شوية عن بقك.',
                          style: MT.label,
                        ),
                      ],
                    ),
                  ),
                  if (r.notice != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(r.notice!, style: MT.label),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SectionTitle(
                    'التيكات (${r.takes.length})',
                    trailing: MChip(
                      label: 'حدّث',
                      dense: true,
                      selected: false,
                      onTap: r.refresh,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: r.takes.isEmpty
                        ? const Center(
                            child: Text('مفيش تيكات لسه', style: MT.label),
                          )
                        : ListView.separated(
                            itemCount: r.takes.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 6),
                            itemBuilder: (BuildContext ctx, int i) {
                              final Take t = r.takes[i];
                              final playing = r.playingId == t.id;
                              return MPanel(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                child: Row(
                                  children: <Widget>[
                                    GestureDetector(
                                      onTap: () => playing
                                          ? r.stopPlayback()
                                          : r.playTake(t),
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: playing
                                              ? MColors.mint
                                              : MColors.panelAlt,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          playing
                                              ? Icons.stop_rounded
                                              : Icons.play_arrow_rounded,
                                          color: playing
                                              ? Colors.black
                                              : MColors.text,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(t.name,
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight:
                                                      FontWeight.w700)),
                                          Text(
                                            '${(t.durationMs / 1000).toStringAsFixed(1)} ثانية'
                                            '${t.detectedNote != null ? ' • ${t.detectedNote}' : ''}',
                                            style: MT.label,
                                          ),
                                        ],
                                      ),
                                    ),
                                    MChip(
                                      label: t.hasCorrection ? 'اتصحّح' : 'أوتوتيون',
                                      dense: true,
                                      color: t.hasCorrection
                                          ? MColors.mint
                                          : MColors.accent,
                                      selected: false,
                                      onTap: () => _tune(context, t),
                                    ),
                                    const SizedBox(width: 4),
                                    MChip(
                                      label: 'امسح',
                                      dense: true,
                                      color: MColors.danger,
                                      selected: false,
                                      onTap: () => r.deleteTake(t),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _tune(BuildContext context, Take take) {
    final r = RecorderController.instance;
    var root = 57; // A3
    var scale = kChromaticScale;
    var strength = 1.0;
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setState) {
          return AlertDialog(
            title: const Text('تصحيح النغمة'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('المقام', style: MT.label),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: <Widget>[
                      MChip(
                        label: 'كروماتيك',
                        dense: true,
                        selected: scale == kChromaticScale,
                        onTap: () => setState(() => scale = kChromaticScale),
                      ),
                      MChip(
                        label: 'ماچور',
                        dense: true,
                        selected: scale == kMajorScale,
                        onTap: () => setState(() => scale = kMajorScale),
                      ),
                      MChip(
                        label: 'ماينور',
                        dense: true,
                        selected: scale == kMinorScale,
                        onTap: () => setState(() => scale = kMinorScale),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text('النغمة الأساسية', style: MT.label),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: <Widget>[
                      for (final midi in <int>[57, 58, 59, 60, 61, 62, 63, 64])
                        MChip(
                          label: noteName(midi),
                          dense: true,
                          selected: root == midi,
                          onTap: () => setState(() => root = midi),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('قوة التصحيح ${(strength * 100).round()}%',
                      style: MT.label),
                  Slider(
                    value: strength,
                    onChanged: (double v) => setState(() => strength = v),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  r.applyAutotune(take,
                      rootMidi: root, scale: scale, strength: strength);
                },
                child: const Text('صحّح'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
