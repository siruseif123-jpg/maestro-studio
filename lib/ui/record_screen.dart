// goldens: record screen
import 'package:flutter/material.dart';

import '../audio/pitch.dart';
import '../model/take.dart';
import '../state/recorder_controller.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Records the voice over the beat, keeps every take, and corrects pitch.
/// Right side: the transport and the live meter. The rest of the screen is the
/// take list, so a recording session always shows what you already have.
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  /// Play the beat while recording: on by default, because recording over the
  /// beat is the whole point of this screen.
  bool playBeat = true;

  @override
  Widget build(BuildContext context) {
    final r = RecorderController.instance;
    final s = StudioController.instance;
    return AnimatedBuilder(
      animation: r,
      builder: (BuildContext context, Widget? _) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(width: 320, child: _transport(r, s)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _beatStrip(s),
                  const SizedBox(height: 10),
                  SizedBox(height: 120, child: _meter(r)),
                  const SizedBox(height: 10),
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
                        ? _emptyState()
                        : ListView.separated(
                            itemCount: r.takes.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 6),
                            itemBuilder: _takeTile,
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

  Widget _transport(RecorderController r, StudioController s) {
    // العمود ده أطول من ٣٤٨dp على موبايل يوسف، فبيتسكرول بدل ما يطفح.
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SectionTitle('تسجيل الصوت'),
          const SizedBox(height: 8),
          MPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        r.recording ? 'بيسجل…' : 'جاهز للتسجيل',
                        style: MT.title,
                      ),
                    ),
                    Text(
                      _fmt(r.elapsed),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: r.recording ? MColors.danger : MColors.mint,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'البييت: ${s.pattern.bpm.round()} BPM • '
                  '${s.pattern.bars} بار • ${_kitAr(s.pattern.kitId)}',
                  style: MT.label,
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 14,
                  child: LevelMeter(value: r.level, width: 260),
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
                        playBeat: playBeat,
                      );
                    }
                  },
                  child: Container(
                    height: 68,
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
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    MChip(
                      label: 'البييت مع التسجيل',
                      dense: true,
                      selected: playBeat,
                      onTap: () => setState(() => playBeat = !playBeat),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        r.tuning ? 'بصجّل النغمة…' : 'سماعة = أحسن نتيجة',
                        style: MT.label,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'المايك بعيد شوية عن بقك، وسجّل على نفس البييت كل مرة.',
                  style: MT.label,
                ),
                if (r.notice != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    r.notice!,
                    style: MT.label.copyWith(color: MColors.mint),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _beatStrip(StudioController s) {
    return MPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      // كل معلومات البييت مبيشيلهاش عرض ٣٨٤dp، فبتتسكرول أفقي.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.graphic_eq_rounded, color: MColors.mint, size: 18),
            const SizedBox(width: 8),
            Text('سجّل فوق البييت', style: MT.title),
            const SizedBox(width: 14),
            _kv('الإيقاع', '${s.pattern.bpm.round()} BPM'),
            _kv('الأطوال', '${s.pattern.bars} بار × ${s.pattern.stepsPerBar}'),
            _kv('الكيت', _kitAr(s.pattern.kitId)),
            const SizedBox(width: 14),
            Text(
              s.playing ? 'البييت شغّال' : 'البييت واقف',
              style: MT.label.copyWith(
                color: s.playing ? MColors.mint : MColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: <Widget>[
          Text('$k ', style: MT.label),
          Text(
            v,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _meter(RecorderController r) {
    return MPanel(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: r.recording ? MColors.danger : MColors.stroke,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                r.recording ? 'المايك بيسمع دلوقتي' : 'المايك مستني',
                style: MT.label,
              ),
              const Spacer(),
              Text('${(r.level * 100).round()}%', style: MT.mono),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _Wave(history: r.history, live: r.recording),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return MPanel(
      child: Row(
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: MColors.accentSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.mic_rounded, color: MColors.mint, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('لسه مفيش تيكات', style: MT.title),
                  SizedBox(height: 4),
                  Text(
                    '١) دوس ابدأ التسجيل والبييت هيشتغل معاك\n'
                    '٢) غنّي أو اعمل أدليب، وكل تيك بيتحفظ لوحده\n'
                    '٣) بعد كده صحّح النغمة واسمعه من هنا',
                    style: MT.label,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _takeTile(BuildContext ctx, int i) {
    final r = RecorderController.instance;
    final Take t = r.takes[i];
    final playing = r.playingId == t.id;
    return MPanel(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: <Widget>[
          // الزرار اتكبّر واتفصل عن «امسح»: كان جنبه على ٤ بكسل والصباع
          // كان بيجيب «امسح» بدل «شغّل» فيمسح التيك.
          GestureDetector(
            onTap: () => playing ? r.stopPlayback() : r.playTake(t),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: playing ? MColors.mint : MColors.panelAlt,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                color: playing ? Colors.black : MColors.text,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${(t.durationMs / 1000).toStringAsFixed(1)} ثانية'
                  '${t.detectedNote != null ? ' • ${t.detectedNote}' : ''}'
                  '${t.correctionCents != null ? ' • كان فارق ${t.correctionCents!.abs().toStringAsFixed(0)} سنت' : ''}',
                  style: MT.label,
                ),
              ],
            ),
          ),
          MChip(
            label: t.hasCorrection ? 'اتصحّح' : 'أوتوتيون',
            dense: true,
            color: t.hasCorrection ? MColors.mint : MColors.accent,
            selected: false,
            onTap: () => _tune(ctx, t),
          ),
          const SizedBox(width: 4),
          const SizedBox(width: 10),
          MChip(
            label: 'امسح',
            dense: true,
            color: MColors.danger,
            selected: false,
            onTap: () => _confirmDelete(ctx, t),
          ),
        ],
      ),
    );
  }

  String _kitAr(String id) {
    const Map<String, String> names = <String, String>{
      'trap808': 'تراب ٨٠٨',
      'boombap': 'بوم باب',
      'electro': 'إلكترو',
      'sha3bi': 'شعبي',
    };
    return names[id] ?? id;
  }

  /// مسح تيك كان بيحصل بلمسة واحدة جنب زرار التشغيل. بقى بيسأل الأول.
  Future<void> _confirmDelete(BuildContext context, Take take) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('تمسح التيك ده؟'),
        content: Text('«${take.name}» هيتشال نهائي.', style: MT.body),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('لأ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (ok == true) await RecorderController.instance.deleteTake(take);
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
                  Text(
                    'قوة التصحيح ${(strength * 100).round()}%',
                    style: MT.label,
                  ),
                  Slider(
                    value: strength,
                    onChanged: (double v) => setState(() => strength = v),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  r.applyAutotune(
                    take,
                    rootMidi: root,
                    scale: scale,
                    strength: strength,
                  );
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

/// Live input waveform: the meter history as bars, so the user sees the voice
/// rather than a single moving level.
class _Wave extends StatelessWidget {
  const _Wave({required this.history, required this.live});

  final List<double> history;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _WavePainter(history, live),
      size: Size.infinite,
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.history, this.live);

  final List<double> history;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    const int bars = 72;
    const double gap = 3;
    final double w = (size.width - gap * (bars - 1)) / bars;
    final double mid = size.height / 2;
    final double maxH = size.height - 6;
    final Paint paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w < 2 ? 2 : w;
    for (int i = 0; i < bars; i++) {
      final double v = i < history.length ? history[i] : 0.0;
      final double h = v <= 0 ? 3 : (v * maxH).clamp(3.0, maxH);
      final double x = i * (w + gap) + w / 2;
      if (v >= 0.92) {
        paint.color = MColors.danger;
      } else if (v >= 0.7) {
        paint.color = MColors.amber;
      } else if (live) {
        paint.color = MColors.mint;
      } else {
        paint.color = MColors.stroke;
      }
      canvas.drawLine(Offset(x, mid - h / 2), Offset(x, mid + h / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}
