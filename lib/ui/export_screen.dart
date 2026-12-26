import 'dart:io';

import 'package:flutter/material.dart';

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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    Row(
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: c.exporting ? null : () => c.exportWav(),
                          icon: const Icon(Icons.ios_share_rounded, size: 18),
                          label: const Text('صدّر WAV'),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: c.exporting
                              ? null
                              : () => c.exportMp3(bitRate: 320),
                          icon: const Icon(Icons.music_note_rounded, size: 18),
                          label: const Text('صدّر MP3'),
                        ),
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
                      Text('${(c.exportProgress * 100).round()}%',
                          style: MT.label),
                    ],
                    if (c.notice != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          const Icon(Icons.check_circle_rounded,
                              color: MColors.mint, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(c.notice!, style: MT.body),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'WAV هو الماستر بدون أي خسارة. MP3 بيطلع 320 كيلوبت/ثانية من نفس الماستر وبيسيب الـWAV جنبه.',
                      style: MT.label,
                    ),
                  ],
                ),
              ),
            ],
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
                  builder: (BuildContext context,
                      AsyncSnapshot<List<File>> snap) {
                    final files = snap.data ?? <File>[];
                    if (files.isEmpty) {
                      return const Center(
                        child: Text('مفيش ملفات لسه', style: MT.label),
                      );
                    }
                    return ListView.separated(
                      itemCount: files.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (BuildContext ctx, int i) {
                        final f = files[i];
                        final name = f.path.split('/').last;
                        final size = (f.lengthSync() / 1024 / 1024)
                            .toStringAsFixed(2);
                        return MPanel(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.audiotrack_rounded,
                                  color: MColors.mint, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(name,
                                        style: const TextStyle(fontSize: 12),
                                        overflow: TextOverflow.ellipsis),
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
