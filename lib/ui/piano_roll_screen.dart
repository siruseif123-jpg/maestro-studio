import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/pattern.dart';
import '../state/studio_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Basic piano roll for the melodic tracks: pitch rows against the step grid.
class PianoRollScreen extends StatefulWidget {
  const PianoRollScreen({super.key});

  @override
  State<PianoRollScreen> createState() => _PianoRollScreenState();
}

class _PianoRollScreenState extends State<PianoRollScreen> {
  String _voice = 'bass';
  int _octave = 0;

  static const int _rows = 12;

  @override
  Widget build(BuildContext context) {
    final c = StudioController.instance;
    final p = c.pattern;
    final track = p.trackById(_voice);
    final low = 24 + _octave * 12;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(child: SectionTitle('بيانو رول')),
            const SizedBox(width: 12),
            MChip(
              label: 'باس',
              selected: _voice == 'bass',
              onTap: () => setState(() => _voice = 'bass'),
            ),
            const SizedBox(width: 6),
            MChip(
              label: 'ليد',
              selected: _voice == 'lead',
              onTap: () => setState(() => _voice = 'lead'),
            ),
            const SizedBox(width: 12),
            MChip(
              label: 'أوكتاف −',
              selected: false,
              dense: true,
              onTap: () => setState(() => _octave = (_octave - 1).clamp(0, 1)),
            ),
            const SizedBox(width: 4),
            MChip(
              label: 'أوكتاف +',
              selected: false,
              dense: true,
              onTap: () => setState(() => _octave = (_octave + 1).clamp(0, 1)),
            ),
            const Spacer(),
            Text('${track?.notes.length ?? 0} نوتة', style: MT.label),
            const SizedBox(width: 8),
            MChip(
              label: 'امسح التراك',
              selected: false,
              dense: true,
              color: MColors.danger,
              onTap: () => c.clearTrack(_voice),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: MPanel(
            padding: const EdgeInsets.all(6),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 44,
                  child: Column(
                    children: <Widget>[
                      for (var r = _rows - 1; r >= 0; r--)
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _noteName(low + r),
                              style: TextStyle(
                                fontSize: 10,
                                color: (low + r) % 12 == 0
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
                      for (var r = _rows - 1; r >= 0; r--)
                        Expanded(
                          child: Row(
                            children: <Widget>[
                              for (var s = 0; s < p.totalSteps; s++)
                                Expanded(
                                  child: _Cell(
                                    on: (track?.notes ?? <Note>[]).any(
                                      (Note n) =>
                                          n.step == s && n.midi == low + r,
                                    ),
                                    beat: s % 4 == 0,
                                    playhead: s == c.currentStep,
                                    onTap: () {
                                      c.addNote(_voice, s, low + r);
                                      HapticFeedback.selectionClick();
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'دوس على الخانة تضيف نوتة، ودوس تاني تشيلها. النوتة طولها خطوة واحدة في النسخة دي.',
          style: MT.label,
        ),
      ],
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

class _Cell extends StatelessWidget {
  const _Cell({
    required this.on,
    required this.beat,
    required this.playhead,
    required this.onTap,
  });

  final bool on;
  final bool beat;
  final bool playhead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: on
              ? MColors.mint
              : (beat ? const Color(0xFF2A3145) : const Color(0xFF1A1F2B)),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: playhead ? MColors.accent : Colors.transparent,
            width: 1,
          ),
        ),
      ),
    );
  }
}
