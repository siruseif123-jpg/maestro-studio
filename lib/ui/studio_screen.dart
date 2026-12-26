// goldens: ten lanes
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/kit_synth.dart';
import '../model/drum_labels.dart';
import '../model/pattern.dart';
import '../state/shell.dart';
import '../state/studio_controller.dart';
import 'mood_sheet.dart';
import 'theme.dart';
import 'widgets.dart';

class StudioScreen extends StatelessWidget {
  const StudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        // على موبايل ٣٦٠dp ارتفاع، البادز ١٠٤dp كانت بتاكل مساحة السيكوينسر
        // فالصفوف تبقى أضيق من كلامها ويتراكب. البادز بتصغر مع الشاشة القصيرة.
        final double padsH = (box.maxHeight * 0.20)
            .clamp(64.0, 104.0)
            .toDouble();
        return Column(
          children: <Widget>[
            const _TransportBar(),
            const SizedBox(height: 6),
            const Expanded(child: _Sequencer()),
            const SizedBox(height: 6),
            SizedBox(height: padsH, child: const _PadStrip()),
          ],
        );
      },
    );
  }
}

class _TransportBar extends StatelessWidget {
  const _TransportBar();

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    final p = c.pattern;
    return MPanel(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: () => _renameDialog(context, c),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(p.name, style: MT.title),
                Text('كيت ${KitLibrary.labelFor(p.kitId)}', style: MT.label),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // شغّل + سجّل ثابتين على الشمال، والباقي بيتسكرول أفقي لو الشاشة
          // أضيق من إنها تشيله — قبل كده كان الصف بيطلع بره الشاشة تحت شريط
          // التنقل فزرار «+» نفسه مكانش بيتلمس.
          MIconButton(
            icon: c.playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
            active: c.playing,
            size: 48,
            tooltip: c.playing ? 'وقف' : 'شغّل',
            onTap: c.togglePlay,
          ),
          const SizedBox(width: 8),
          _recordButton(),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _bpmControl(c),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 130,
                    child: Row(
                      children: <Widget>[
                        const Text('سوينج', style: MT.label),
                        Expanded(
                          child: Slider(
                            value: p.swing,
                            max: 0.6,
                            onChanged: c.setSwing,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _barsControl(c),
                  const SizedBox(width: 6),
                  _stepsControl(c),
                  const SizedBox(width: 10),
                  _kitButton(context, c),
                  const SizedBox(width: 6),
                  MChip(
                    label: 'تراجع',
                    dense: true,
                    selected: false,
                    color: c.canUndo ? MColors.amber : MColors.stroke,
                    onTap: c.canUndo ? c.undo : () {},
                  ),
                  const SizedBox(width: 6),
                  MChip(
                    label: 'مزاج',
                    dense: true,
                    selected: false,
                    color: MColors.mint,
                    onTap: () => showMoodSheet(context),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 40,
                    child: LevelMeter(value: c.engine.approximateVolume),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// التسجيل كان مخبّي في تاب في شريط التنقل، ويوسف قال إنه مش عارف يسجل.
  /// الزرار ده على الشاشة الأولى دايماً.
  Widget _recordButton() {
    return GestureDetector(
      onTap: () => goToTab(6),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: MColors.danger,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          children: <Widget>[
            Icon(
              Icons.fiber_manual_record_rounded,
              color: Colors.white,
              size: 18,
            ),
            SizedBox(width: 6),
            Text(
              'سجّل',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bpmControl(StudioController c) {
    return MPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: MColors.panelAlt,
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => c.nudgeBpm(-1),
            icon: const Icon(Icons.remove_rounded, size: 18),
            color: MColors.muted,
            visualDensity: VisualDensity.compact,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(c.pattern.bpm.round().toString(), style: MT.mono),
              const Text(
                'BPM',
                style: TextStyle(fontSize: 9, color: MColors.muted),
              ),
            ],
          ),
          IconButton(
            onPressed: () => c.nudgeBpm(1),
            icon: const Icon(Icons.add_rounded, size: 18),
            color: MColors.muted,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _barsControl(StudioController c) {
    return Row(
      children: <Widget>[
        const Text('بارات', style: MT.label),
        const SizedBox(width: 4),
        for (final b in <int>[1, 2, 4])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: MChip(
              label: '$b',
              dense: true,
              selected: c.pattern.bars == b,
              onTap: () => c.setBars(b),
            ),
          ),
      ],
    );
  }

  Widget _stepsControl(StudioController c) {
    return Row(
      children: <Widget>[
        const Text('خطوات', style: MT.label),
        const SizedBox(width: 4),
        for (final s in <int>[16, 32])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: MChip(
              label: '$s',
              dense: true,
              selected: c.pattern.stepsPerBar == s,
              onTap: () => c.setStepsPerBar(s),
            ),
          ),
      ],
    );
  }

  Widget _kitButton(BuildContext context, StudioController c) {
    return PopupMenuButton<String>(
      color: MColors.panelAlt,
      onSelected: c.setKit,
      itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
        for (final k in KitLibrary.all)
          PopupMenuItem<String>(
            value: k.id,
            child: Row(
              children: <Widget>[
                Icon(
                  c.pattern.kitId == k.id
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 16,
                  color: MColors.mint,
                ),
                const SizedBox(width: 8),
                Text(k.labelAr),
                const SizedBox(width: 6),
                Text(k.labelEn, style: MT.label),
              ],
            ),
          ),
      ],
      child: MChip(
        label: 'الكيت: ${KitLibrary.labelFor(c.pattern.kitId)}',
        selected: false,
        onTap: () {},
      ),
    );
  }

  void _renameDialog(BuildContext context, StudioController c) {
    final ctrl = TextEditingController(text: c.pattern.name);
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('اسم المشروع'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'مثلاً: بيت حزين'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              c.renameProject(ctrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
  }
}

class _Sequencer extends StatelessWidget {
  const _Sequencer();

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    final p = c.pattern;
    final total = p.totalSteps;
    return Row(
      children: <Widget>[
        SizedBox(
          width: 118,
          child: Column(
            children: <Widget>[
              const SizedBox(height: 22),
              for (final t in p.tracks)
                Expanded(
                  child: _TrackHeader(track: t, controller: c),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: MPanel(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
            child: Column(
              children: <Widget>[
                SizedBox(
                  height: 18,
                  child: Row(
                    children: <Widget>[
                      for (var i = 0; i < total; i++)
                        Expanded(
                          child: Center(
                            child: Text(
                              i % 4 == 0 ? '${(i ~/ 4) + 1}' : '',
                              style: TextStyle(
                                fontSize: 10,
                                color: i == c.currentStep
                                    ? MColors.mint
                                    : MColors.muted,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: <Widget>[
                      for (final t in p.tracks)
                        Expanded(
                          child: _TrackLane(
                            track: t,
                            totalSteps: total,
                            currentStep: c.currentStep,
                            controller: c,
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

class _TrackHeader extends StatelessWidget {
  const _TrackHeader({required this.track, required this.controller});

  final Track track;
  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          // على ارتفاع ٣٦٠dp الصف بيبقى ~٢٧dp: سطرين كلام مش بيدخلوا، فالسطر
          // الإنجليزي بيتشال واللي فاضل بيتصغّر بدل ما يتراكب على الصف اللي تحته.
          final bool roomForEnglish = box.maxHeight >= 26;
          return Row(
            children: <Widget>[
              Expanded(
                child: GestureDetector(
                  onLongPress: () => controller.clearTrack(track.id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _fit(
                        Text(
                          track.isDrum ? drumLabelAr(track.id) : track.nameAr,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            color: MColors.text,
                          ),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // الاسم الإنجليزي تحت العربي: «كيك» بخط القاهرة بتتشابه
                      // مع «فيك» على الحجم الصغير، والسطر ده بيقطع الشك.
                      if (roomForEnglish)
                        _fit(
                          Text(
                            track.id,
                            style: const TextStyle(
                              fontSize: 9,
                              height: 1.0,
                              color: MColors.muted,
                            ),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              _tiny(
                'M',
                track.mute,
                MColors.danger,
                () => controller.toggleMute(track.id),
              ),
              _tiny(
                'S',
                track.solo,
                MColors.mint,
                () => controller.toggleSolo(track.id),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: child,
  );

  Widget _tiny(String label, bool on, Color color, VoidCallback tap) {
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: GestureDetector(
        onTap: tap,
        child: Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? color : MColors.panelAlt,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: on ? Colors.black : MColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackLane extends StatelessWidget {
  const _TrackLane({
    required this.track,
    required this.totalSteps,
    required this.currentStep,
    required this.controller,
  });

  final Track track;
  final int totalSteps;
  final int currentStep;
  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    final isDrum = track.isDrum;
    final noteSteps = <int>{for (final n in track.notes) n.step};
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < totalSteps; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i % 4 == 3 ? 3 : 1, left: 1),
                child: _cell(i, isDrum, noteSteps),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(int i, bool isDrum, Set<int> noteSteps) {
    final on = isDrum
        ? (i < track.steps.length ? track.steps[i] : 0.0)
        : (noteSteps.contains(i) ? 1.0 : 0.0);
    final isPlayhead = i == currentStep;
    final base = i % 4 == 0 ? const Color(0xFF2A3145) : const Color(0xFF1A1F2B);
    Color color;
    if (on > 0) {
      color = track.solo ? MColors.mint : MColors.accent;
      if (on < 0.7) color = color.withValues(alpha: 0.62);
    } else {
      color = base;
    }
    return GestureDetector(
      onTap: () {
        if (isDrum) {
          controller.toggleStep(track.id, i);
          HapticFeedback.selectionClick();
        }
      },
      onLongPress: isDrum
          ? () {
              final v = track.steps[i];
              final next = v > 0.85 ? 0.6 : (v > 0.5 ? 0.3 : 1.0);
              controller.setStepVelocity(track.id, i, next);
              HapticFeedback.lightImpact();
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: isPlayhead ? MColors.mint : Colors.transparent,
            width: isPlayhead ? 1.4 : 0,
          ),
        ),
      ),
    );
  }
}

class _PadStrip extends StatelessWidget {
  const _PadStrip();

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    return MPanel(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: <Widget>[
          for (final id in drumSoundIds)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _Pad(
                  label: drumLabelAr(id),
                  onTap: () {
                    c.padHit(id);
                    HapticFeedback.lightImpact();
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pad extends StatefulWidget {
  const _Pad({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_Pad> createState() => _PadState();
}

class _PadState extends State<_Pad> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        setState(() => _down = true);
        widget.onTap();
      },
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: _down
                ? <Color>[MColors.mint, MColors.accent]
                : <Color>[MColors.panelAlt, MColors.panel],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: MColors.stroke),
        ),
        child: Center(
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _down ? Colors.black : MColors.text,
            ),
          ),
        ),
      ),
    );
  }
}
