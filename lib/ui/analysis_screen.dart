import 'package:flutter/material.dart';

import '../audio/analysis.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Shows the real measurements of the mix and every decision the system made,
/// each next to the number that produced it.
class AnalysisScreen extends StatelessWidget {
  const AnalysisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    final a = c.lastAnalysis;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(child: SectionTitle('تحليل التراك')),
                  if (c.analyzing)
                    Expanded(
                      child: LinearProgressIndicator(
                        value: c.analyzeProgress,
                        minHeight: 6,
                      ),
                    )
                  else
                    FilledButton.icon(
                      onPressed: c.analyzeMix,
                      icon: const Icon(Icons.graphic_eq_rounded, size: 18),
                      label: const Text('حلّل التراك'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (a == null)
                const Expanded(
                  child: Center(
                    child: Text(
                      'دوس «حلّل التراك» — التطبيق هيشغّل البيت ويقيس مخرج المحرك نفسه\n(LUFS، true peak، spectrum، crest factor) وبعدين يقولك الأرقام.',
                      textAlign: TextAlign.center,
                      style: MT.label,
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _metric(
                            'LUFS',
                            a.lufs.toStringAsFixed(1),
                            a.lufs > -9 ? MColors.danger : MColors.mint,
                          ),
                          _metric(
                            'True peak',
                            '${a.truePeakDb.toStringAsFixed(1)} dB',
                            a.truePeakDb > -1 ? MColors.danger : MColors.mint,
                          ),
                          _metric(
                            'Peak',
                            '${a.peakDb.toStringAsFixed(1)} dB',
                            MColors.text,
                          ),
                          _metric(
                            'RMS',
                            '${a.rmsDb.toStringAsFixed(1)} dB',
                            MColors.text,
                          ),
                          _metric(
                            'Crest',
                            '${a.crestDb.toStringAsFixed(1)} dB',
                            MColors.amber,
                          ),
                          _metric(
                            'Stereo width',
                            a.stereoWidth.toStringAsFixed(2),
                            MColors.text,
                          ),
                          _metric(
                            'Clipping',
                            '${a.clippingSamples}',
                            a.clippingSamples > 0
                                ? MColors.danger
                                : MColors.mint,
                          ),
                          _metric(
                            'DC offset',
                            a.dcOffset.toStringAsFixed(4),
                            MColors.text,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text('توزيع الترددات (dB)', style: MT.label),
                      const SizedBox(height: 6),
                      for (var i = 0; i < MixAnalysis.bandNames.length; i++)
                        _band(MixAnalysis.bandNames[i], a.bandDb[i]),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 330,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SectionTitle('قرارات الميكس والماستر'),
              const SizedBox(height: 6),
              Expanded(
                child: c.lastDecisions.isEmpty
                    ? const Center(
                        child: Text('مفيش قرارات لسه', style: MT.label),
                      )
                    : ListView.separated(
                        itemCount: c.lastDecisions.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (BuildContext ctx, int i) {
                          final d = c.lastDecisions[i];
                          return MPanel(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  d.title,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(d.reason, style: MT.label),
                                if (d.detail != null) ...<Widget>[
                                  const SizedBox(height: 2),
                                  Text(
                                    d.detail!,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: MColors.mint,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 6),
              FilledButton.icon(
                onPressed: a == null ? null : c.applyAutoMix,
                icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                label: const Text('طبّق الميكس والماستر المناسبين'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metric(String label, String value, Color color) {
    return Container(
      width: 132,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: MColors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: MT.label),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _band(String name, double db) {
    // -60..0 dB mapped to 0..1, so the bars are readable at a glance.
    final norm = ((db + 60) / 60).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          SizedBox(width: 64, child: Text(name, style: MT.label)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: norm,
                minHeight: 10,
                backgroundColor: MColors.panelAlt,
                valueColor: const AlwaysStoppedAnimation<Color>(MColors.mint),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 56,
            child: Text(
              '${db.toStringAsFixed(1)} dB',
              style: MT.mono,
              textAlign: TextAlign.left,
            ),
          ),
        ],
      ),
    );
  }
}
