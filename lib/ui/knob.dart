import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// A real rotary knob: drag up/down to change, double-tap to reset.
class MKnob extends StatefulWidget {
  const MKnob({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    this.unit = '',
    this.color = MColors.mint,
    this.size = 58,
    this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String unit;
  final Color color;
  final double size;
  final ValueChanged<double>? onChanged;

  @override
  State<MKnob> createState() => _MKnobState();
}

class _MKnobState extends State<MKnob> {
  double _startValue = 0;

  double get _norm => ((widget.value - widget.min) / (widget.max - widget.min))
      .clamp(0.0, 1.0)
      .toDouble();

  void _handleDrag(DragUpdateDetails d) {
    final onChanged = widget.onChanged;
    if (onChanged == null) return;
    final range = widget.max - widget.min;
    final delta = -d.delta.dy / 180.0 * range;
    onChanged((widget.value + delta).clamp(widget.min, widget.max));
  }

  @override
  Widget build(BuildContext context) {
    final display = widget.value.abs() >= 100
        ? widget.value.round().toString()
        : widget.value.toStringAsFixed(widget.value.abs() < 10 ? 2 : 1);
    return GestureDetector(
      onVerticalDragStart: (_) => _startValue = widget.value,
      onVerticalDragUpdate: _handleDrag,
      onDoubleTap: widget.onChanged == null
          ? null
          : () => widget.onChanged!(
              (widget.min + widget.max) / 2 == 0 ? 0 : _startValue,
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _KnobPainter(
                norm: _norm,
                color: widget.color,
                active: widget.onChanged != null,
              ),
              child: Center(
                child: Text(
                  display,
                  style: TextStyle(
                    fontSize: widget.size * 0.22,
                    fontWeight: FontWeight.w700,
                    color: MColors.text,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.label,
            style: const TextStyle(fontSize: 10, color: MColors.muted),
          ),
          if (widget.unit.isNotEmpty)
            Text(
              widget.unit,
              style: const TextStyle(fontSize: 9, color: MColors.muted),
            ),
        ],
      ),
    );
  }
}

class _KnobPainter extends CustomPainter {
  _KnobPainter({required this.norm, required this.color, required this.active});

  final double norm;
  final Color color;
  final bool active;

  static const double _start = math.pi * 0.75;
  static const double _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = MColors.stroke;
    canvas.drawArc(rect, _start, _sweep, false, track);

    final value = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: _start,
        endAngle: _start + _sweep,
        colors: <Color>[
          color.withValues(alpha: active ? 1 : 0.4),
          MColors.accent,
        ],
        transform: const GradientRotation(_start),
      ).createShader(rect);
    canvas.drawArc(rect, _start, _sweep * norm, false, value);

    final knob = Paint()..color = MColors.panelAlt;
    canvas.drawCircle(center, radius - 8, knob);

    final angle = _start + _sweep * norm;
    final pointer = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final from = Offset(
      center.dx + math.cos(angle) * (radius - 18),
      center.dy + math.sin(angle) * (radius - 18),
    );
    final to = Offset(
      center.dx + math.cos(angle) * (radius - 9),
      center.dy + math.sin(angle) * (radius - 9),
    );
    canvas.drawLine(from, to, pointer);
  }

  @override
  bool shouldRepaint(_KnobPainter old) =>
      old.norm != norm || old.color != color || old.active != active;
}
