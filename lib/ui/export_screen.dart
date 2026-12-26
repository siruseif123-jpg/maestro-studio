import 'dart:io';

import 'package:flutter/material.dart';

import '../audio/m4a_export.dart';
import '../audio/timing.dart';
import '../state/recorder_controller.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

class ExportScreen extends StatelessWidget {
  const ExportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    final p = c.pattern;
    return Row(
      children: <Widget>[
        Expanded(
          flex: 3,
          // على ٣٦٠dp ارتفاع البانل أطول من الشاشة، فبيتسكرول.
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SectionTitle('تصدير التراك'),
                const SizedBox(height: 8),
                MPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(p.name, style: MT.title),
                      const SizedBox(height: 4),
                      Text(
                        '${p.bpm.round()} BPM • ${p.bars} بار • ${p.totalSteps} خطوة • كيت ${p.kitId}',
                        style: MT.label,
                      ),
                      const SizedBox(height: 14),
                      Builder(
                        builder: (BuildContext ctx) {
                          final Duration len =
                              Timing.loopLength(p.bpm, p.totalSteps) * 2 +
                              const Duration(milliseconds: 1500);
                          final ExportEstimate est = ExportEstimate(len);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'المدة ${(len.inSeconds / 1).toStringAsFixed(0)} ثانية • '
                                'WAV حوالي ${est.wavLabel} • M4A حوالي ${est.m4aLabel}',
                                style: MT.label,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: <Widget>[
                                  FilledButton.icon(
                                    onPressed: c.exporting
                                        ? null
                                        : () => c.exportWav(),
                                    icon: const Icon(
                                      Icons.ios_share_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('صدّر WAV'),
                                  ),
                                  const SizedBox(width: 10),
                                  OutlinedButton.icon(
                                    onPressed: c.exporting
                                        ? null
                                        : () => c.exportM4a(),
                                    icon: const Icon(
                                      Icons.music_note_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('صدّر M4A'),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Text('الصوت في التصدير', style: MT.label),
                      const SizedBox(height: 6),
                      AnimatedBuilder(
                        animation: RecorderController.instance,
                        builder: (BuildContext ctx, Widget? _) {
                          final takes = RecorderController.instance.takes;
                          return Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              MChip(
                                label: 'من غير صوت',
                                dense: true,
                                selected: c.exportTakePath == null,
                                onTap: () => c.setExportTake(null, ''),
                              ),
                              for (final t in takes)
                                MChip(
                                  label: t.name,
                                  dense: true,
                                  selected: c.exportTakePath == t.activePath,
                                  onTap: () =>
                                      c.setExportTake(t.activePath, t.name),
                                ),
                              if (takes.isEmpty)
                                const Text(
                                  'لسه مسجلتش تيك — سجّل من شاشة التسجيل وهيظهر هنا',
                                  style: MT.label,
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'التصدير بيتم من مخرج المحرك نفسه (نفس اللي بتسمعه) لمدة دورتين + ١.٥ ثانية ذيل.',
                              style: MT.label,
                            ),
                          ),
                        ],
                      ),
                      if (c.exporting) ...<Widget>[
                        const SizedBox(height: 14),
                        LinearProgressIndicator(value: c.exportProgress),
                        const SizedBox(height: 6),
                        Text(
                          '${(c.exportProgress * 100).round()}%',
                          style: MT.label,
                        ),
                      ],
                      if (c.notice != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.check_circle_rounded,
                              color: MColors.mint,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(c.notice!, style: MT.body)),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      const Text(
                        'WAV هو الماستر بدون خسارة. M4A بيتعمل من نفس الماستر بمشغّل أندرويد نفسه (AAC 192) وبيسيب الـWAV جنبه. لو اخترت تيك، بيتسمع مع البييت في التصدير.',
                        style: MT.label,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 280,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SectionTitle('الملفات'),
              const SizedBox(height: 6),
              Expanded(
                child: FutureBuilder<List<File>>(
                  future: c.exports(),
                  builder:
                      (BuildContext context, AsyncSnapshot<List<File>> snap) {
                        final files = snap.data ?? <File>[];
                        if (files.isEmpty) {
                          return const Center(
                            child: Text('مفيش ملفات لسه', style: MT.label),
                          );
                        }
                        return ListView.separated(
                          itemCount: files.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (BuildContext ctx, int i) {
                            final f = files[i];
                            final name = f.path.split('/').last;
                            final size = (f.lengthSync() / 1024 / 1024)
                                .toStringAsFixed(2);
                            return MPanel(
                              padding: const EdgeInsets.all(8),
                              child: Row(
                                children: <Widget>[
                                  const Icon(
                                    Icons.audiotrack_rounded,
                                    color: MColors.mint,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          name,
                                          style: const TextStyle(fontSize: 12),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text('$size MB', style: MT.label),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
