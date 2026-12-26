import 'package:flutter/material.dart';

import '../model/effects.dart';
import '../model/pattern.dart';
import '../state/studio_controller.dart';
import 'knob.dart';
import 'theme.dart';
import 'widgets.dart';

/// One screen for every plugin: each effect gets its own card, its own colour
/// and its own knobs, plus ready-made presets and a chain you can save by name
/// and reuse on any other track.
class EffectsScreen extends StatefulWidget {
  const EffectsScreen({super.key});

  @override
  State<EffectsScreen> createState() => _EffectsScreenState();
}

class _EffectsScreenState extends State<EffectsScreen> {
  String _target = 'kick';

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    final chain = c.chainFor(_target);
    final isMaster = _target == StudioController.masterTarget;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const SizedBox(width: 96, child: SectionTitle('بلاجنز')),
            const SizedBox(width: 10),
            // ١٠ قنوات + الماستر مبيشيلهمش عرض ٧١٦dp، فالقنوات بتتسكرول.
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    MChip(
                      label: 'ماستر',
                      selected: isMaster,
                      onTap: () => setState(
                        () => _target = StudioController.masterTarget,
                      ),
                    ),
                    const SizedBox(width: 6),
                    for (final Track t in c.pattern.tracks)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: MChip(
                          label: t.nameAr,
                          dense: true,
                          selected: _target == t.id,
                          onTap: () => setState(() => _target = t.id),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            MChip(
              label: 'احفظ السلسلة باسم',
              selected: false,
              dense: true,
              onTap: () => _saveChain(context, c),
            ),
            const SizedBox(width: 6),
            if (c.chainPresets.isNotEmpty)
              PopupMenuButton<String>(
                color: MColors.panelAlt,
                onSelected: (String name) => c.applyChainPreset(name, _target),
                itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
                  for (final ChainPreset p in c.chainPresets)
                    PopupMenuItem<String>(
                      value: p.name,
                      child: Row(
                        children: <Widget>[
                          Expanded(child: Text(p.name)),
                          Text('${p.chain.effects.length}', style: MT.label),
                        ],
                      ),
                    ),
                ],
                child: MChip(
                  label: 'طبّق سلسلة محفوظة',
                  selected: false,
                  dense: true,
                  onTap: () {},
                ),
              ),
            const Spacer(),
            Text('${chain.effects.length} / 6 بلاجن', style: MT.label),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: chain.effects.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Text('مفيش بلاجنز على التراك ده', style: MT.label),
                      const SizedBox(height: 10),
                      _addButton(c),
                    ],
                  ),
                )
              : ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    for (var i = 0; i < chain.effects.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _EffectCard(
                          effect: chain.effects[i],
                          index: i,
                          target: _target,
                          controller: c,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Center(child: _addButton(c)),
                    ),
                  ],
                ),
        ),
        if (c.notice != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(c.notice!, style: MT.label),
          ),
      ],
    );
  }

  Widget _addButton(StudioController c) {
    return PopupMenuButton<EffectType>(
      color: MColors.panelAlt,
      onSelected: (EffectType t) => c.addEffect(_target, t),
      itemBuilder: (BuildContext ctx) => <PopupMenuEntry<EffectType>>[
        for (final EffectMeta m in EffectMeta.all)
          PopupMenuItem<EffectType>(
            value: m.type,
            child: Row(
              children: <Widget>[
                Icon(_iconFor(m.type), size: 16, color: MColors.mint),
                const SizedBox(width: 8),
                Text(m.labelAr),
                const SizedBox(width: 6),
                Text(m.labelEn, style: MT.label),
              ],
            ),
          ),
      ],
      child: Container(
        width: 110,
        height: 200,
        decoration: BoxDecoration(
          color: MColors.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: MColors.stroke, style: BorderStyle.solid),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.add_rounded, color: MColors.mint, size: 26),
            SizedBox(height: 6),
            Text('زوّد بلاجن', style: MT.label),
          ],
        ),
      ),
    );
  }

  void _saveChain(BuildContext context, StudioController c) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('اسم السلسلة'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'مثلاً: باس سميك'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              c.saveChainPreset(ctrl.text, _target);
              Navigator.pop(ctx);
            },
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
  }
}

IconData _iconFor(EffectType type) {
  switch (type) {
    case EffectType.eq:
      return Icons.equalizer_rounded;
    case EffectType.compressor:
      return Icons.compress_rounded;
    case EffectType.saturation:
      return Icons.local_fire_department_rounded;
    case EffectType.reverb:
      return Icons.blur_on_rounded;
    case EffectType.delay:
      return Icons.multiple_stop_rounded;
    case EffectType.filter:
      return Icons.filter_alt_rounded;
    case EffectType.chorus:
      return Icons.waves_rounded;
    case EffectType.bitcrush:
      return Icons.grid_on_rounded;
    case EffectType.limiter:
      return Icons.vertical_align_top_rounded;
    case EffectType.flanger:
      return Icons.waves_rounded;
    case EffectType.harmonizer:
      return Icons.multitrack_audio_rounded;
    case EffectType.doubler:
      return Icons.content_copy_rounded;
    case EffectType.glitch:
      return Icons.blur_linear_rounded;
    case EffectType.grossBeat:
      return Icons.grid_view_rounded;
  }
}

Color _colorFor(EffectType type) {
  switch (type) {
    case EffectType.eq:
      return MColors.mint;
    case EffectType.compressor:
      return const Color(0xFF6EC6FF);
    case EffectType.saturation:
      return const Color(0xFFFF9F45);
    case EffectType.reverb:
      return const Color(0xFFB388FF);
    case EffectType.delay:
      return const Color(0xFF4DD0E1);
    case EffectType.filter:
      return const Color(0xFFFFD54F);
    case EffectType.chorus:
      return const Color(0xFF81C784);
    case EffectType.bitcrush:
      return const Color(0xFFFF8A65);
    case EffectType.limiter:
      return const Color(0xFFFF5C7A);
    case EffectType.flanger:
      return const Color(0xFF4FC3F7);
    case EffectType.harmonizer:
      return const Color(0xFFBA68C8);
    case EffectType.doubler:
      return const Color(0xFF4DB6AC);
    case EffectType.glitch:
      return const Color(0xFFF06292);
    case EffectType.grossBeat:
      return const Color(0xFFFFB74D);
  }
}

class _EffectCard extends StatelessWidget {
  const _EffectCard({
    required this.effect,
    required this.index,
    required this.target,
    required this.controller,
  });

  final Effect effect;
  final int index;
  final String target;
  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    final meta = EffectMeta.byType(effect.type);
    final color = _colorFor(effect.type);
    final presets = EffectPresets.forType(effect.type);
    return Container(
      width: 214,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: MColors.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: effect.enabled
              ? color.withValues(alpha: 0.55)
              : MColors.stroke,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(_iconFor(effect.type), size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      meta.labelAr,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(meta.labelEn, style: MT.label),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => controller.toggleEffect(target, index),
                child: Container(
                  width: 30,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: effect.enabled ? color : MColors.panelAlt,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    effect.enabled ? 'ON' : 'OFF',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: effect.enabled ? Colors.black : MColors.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              _mini(
                Icons.arrow_back_rounded,
                () => controller.moveEffect(target, index, 1),
              ),
              _mini(
                Icons.arrow_forward_rounded,
                () => controller.moveEffect(target, index, -1),
              ),
              const Spacer(),
              _mini(
                Icons.delete_outline_rounded,
                () => controller.removeEffect(target, index),
              ),
            ],
          ),
          const Divider(color: MColors.stroke, height: 12),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final ParamSpec p in meta.params)
                    MKnob(
                      label: p.labelAr,
                      value: effect.param(p.key),
                      min: p.min,
                      max: p.max,
                      unit: p.unit,
                      color: color,
                      size: 52,
                      onChanged: (double v) =>
                          controller.setEffectParam(target, index, p.key, v),
                    ),
                ],
              ),
            ),
          ),
          const Divider(color: MColors.stroke, height: 10),
          SizedBox(
            height: 26,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                for (final String name in presets.keys)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: MChip(
                      label: name,
                      dense: true,
                      selected: false,
                      color: color,
                      onTap: () => controller.applyBuiltInPreset(
                        target,
                        index,
                        presets[name]!,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mini(IconData icon, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Icon(icon, size: 16, color: MColors.muted),
      ),
    );
  }
}
