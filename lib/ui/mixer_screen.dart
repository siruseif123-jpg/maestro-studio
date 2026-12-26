import 'package:flutter/material.dart';

import '../model/pattern.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

class MixerScreen extends StatelessWidget {
  const MixerScreen({super.key});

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
              const SectionTitle('الميكس'),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(
                  children: <Widget>[
                    for (final t in p.tracks)
                      _TrackStrip(track: t, controller: c),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 260,
          // عمود الماستر أطول من ٣٤٨dp، فبيتسكرول بدل ما يطفح.
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SectionTitle('الماستر'),
                const SizedBox(height: 6),
                MPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text('بريست الماستر', style: MT.label),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final preset in MasterPreset.all)
                            MChip(
                              label: preset.labelAr,
                              dense: true,
                              selected: p.masterPreset == preset.id,
                              onTap: () => c.setMasterPreset(preset.id),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          const Text('الجين', style: MT.label),
                          Expanded(
                            child: Slider(
                              value: p.masterGain,
                              max: 1.2,
                              onChanged: c.setMasterGain,
                            ),
                          ),
                          Text(
                            '${(p.masterGain * 100).round()}%',
                            style: MT.mono,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'الليميتر شغال على آخر السلسلة: أي زيادة في الجين بتتقص بأمان من غير تكسير.',
                        style: MT.label,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                MPanel(
                  color: MColors.panelAlt,
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: MColors.mint,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'الليمس والكومبريسر بيشتغلوا native على صوت المحرك نفسه.',
                          style: MT.label,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackStrip extends StatelessWidget {
  const _TrackStrip({required this.track, required this.controller});

  final Track track;
  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: MPanel(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 62,
              child: Text(
                track.nameAr,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            MChip(
              label: 'M',
              dense: true,
              selected: track.mute,
              color: MColors.danger,
              onTap: () => controller.toggleMute(track.id),
            ),
            const SizedBox(width: 4),
            MChip(
              label: 'S',
              dense: true,
              selected: track.solo,
              color: MColors.mint,
              onTap: () => controller.toggleSolo(track.id),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.volume_up_rounded, size: 16, color: MColors.muted),
            Expanded(
              child: Slider(
                value: track.volume,
                max: 1.4,
                onChanged: (double v) => controller.setVolume(track.id, v),
              ),
            ),
            Text('${(track.volume * 100).round()}', style: MT.mono),
            const SizedBox(width: 10),
            const Icon(
              Icons.swap_horiz_rounded,
              size: 16,
              color: MColors.muted,
            ),
            Expanded(
              child: Slider(
                value: track.pan,
                min: -1,
                max: 1,
                onChanged: (double v) => controller.setPan(track.id, v),
              ),
            ),
            Text(
              track.pan == 0
                  ? 'C'
                  : (track.pan < 0
                        ? 'L${(-track.pan * 100).round()}'
                        : 'R${(track.pan * 100).round()}'),
              style: MT.mono,
            ),
          ],
        ),
      ),
    );
  }
}
