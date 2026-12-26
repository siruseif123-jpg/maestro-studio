import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/kit_synth.dart';
import '../model/drum_labels.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Full-screen drum pads plus a one-octave keyboard for the melodic tracks.
class PadsScreen extends StatelessWidget {
  const PadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    return Row(
      children: <Widget>[
        Expanded(
          flex: 3,
          child: Column(
            children: <Widget>[
              const SectionTitle('درم بادز'),
              const SizedBox(height: 6),
              // مؤثرات الأداء بتتسكرول أفقي على العرض الضيق بدل ما تطفح.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Text('مؤثرات أداء', style: MT.label),
                    const SizedBox(width: 8),
                    MChip(
                      label: 'تايب ستوب',
                      dense: true,
                      selected: false,
                      color: MColors.amber,
                      onTap: () => c.engine.tapeStop(),
                    ),
                    const SizedBox(width: 4),
                    MChip(
                      label: 'ستاتر',
                      dense: true,
                      selected: false,
                      color: MColors.accent,
                      onTap: () => c.engine.stutter(
                        repeats: 4,
                        stepMs: c.pattern.stepDuration.inMilliseconds.clamp(
                          60,
                          400,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    MChip(
                      label: 'ريفيرس',
                      dense: true,
                      selected: c.engine.reverseMode,
                      onTap: () {
                        c.engine.reverseMode = !c.engine.reverseMode;
                        HapticFeedback.selectionClick();
                        c.notifyNow();
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: <Widget>[
                    for (var row = 0; row < 2; row++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: row == 0 ? 8 : 0),
                          child: Row(
                            children: <Widget>[
                              for (final id
                                  in drumSoundIds.skip(row * 4).take(4))
                                Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      left:
                                          id == drumSoundIds.first ||
                                              id == drumSoundIds[4]
                                          ? 0
                                          : 8,
                                    ),
                                    child: _BigPad(
                                      label: drumLabelAr(id),
                                      sub: id,
                                      onTap: () {
                                        c.padHit(id);
                                        HapticFeedback.mediumImpact();
                                      },
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SectionTitle('كيبورد (الباس والليد)'),
              const SizedBox(height: 8),
              Expanded(
                child: _Keyboard(voice: 'bass', label: 'باس'),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _Keyboard(voice: 'lead', label: 'ليد'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BigPad extends StatefulWidget {
  const _BigPad({required this.label, required this.sub, required this.onTap});

  final String label;
  final String sub;
  final VoidCallback onTap;

  @override
  State<_BigPad> createState() => _BigPadState();
}

class _BigPadState extends State<_BigPad> {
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
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _down ? MColors.mint : MColors.stroke),
          boxShadow: _down
              ? <BoxShadow>[
                  BoxShadow(
                    color: MColors.mint.withValues(alpha: 0.35),
                    blurRadius: 18,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              widget.label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _down ? Colors.black : MColors.text,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              widget.sub,
              style: TextStyle(
                fontSize: 10,
                color: _down ? Colors.black54 : MColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Keyboard extends StatelessWidget {
  const _Keyboard({required this.voice, required this.label});

  final String voice;
  final String label;

  static const List<int> _midis = <int>[
    24,
    25,
    26,
    27,
    28,
    29,
    30,
    31,
    32,
    33,
    34,
    35,
    36,
  ];

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    return MPanel(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 34,
            child: RotatedBox(
              quarterTurns: 3,
              child: Center(child: Text(label, style: MT.label)),
            ),
          ),
          for (final m in _midis)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: GestureDetector(
                  onTapDown: (_) {
                    c.noteHit(voice, m);
                    HapticFeedback.selectionClick();
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: m % 12 == 0
                          ? MColors.accentSoft
                          : MColors.panelAlt,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: MColors.stroke),
                    ),
                    alignment: Alignment.bottomCenter,
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      _noteName(m),
                      style: const TextStyle(fontSize: 9, color: MColors.muted),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _noteName(int midi) {
    const names = <String>[
      'C',
      'C#',
      'D',
      'D#',
      'E',
      'F',
      'F#',
      'G',
      'G#',
      'A',
      'A#',
      'B',
    ];
    return '${names[midi % 12]}${(midi ~/ 12) - 1}';
  }
}
