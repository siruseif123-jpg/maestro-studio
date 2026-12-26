import 'package:flutter/material.dart';

import 'theme.dart';

/// Rounded, tappable surface used across the studio.
class MPanel extends StatelessWidget {
  const MPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.color = MColors.panel,
    this.radius = 14,
    this.border = true,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: border ? Border.all(color: MColors.stroke) : null,
      ),
      child: child,
    );
  }
}

class MIconButton extends StatelessWidget {
  const MIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.active = false,
    this.size = 42,
    this.color,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final bool active;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = active ? Colors.white : (color ?? MColors.text);
    final widget = Material(
      color: active ? MColors.accent : MColors.panelAlt,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: fg, size: size * 0.5),
        ),
      ),
    );
    return tooltip == null ? widget : Tooltip(message: tooltip!, child: widget);
  }
}

/// Small pill used for toggles (M / S / kit / bars).
class MChip extends StatelessWidget {
  const MChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = MColors.accent,
    this.dense = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color : MColors.panelAlt,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 8 : 12,
            vertical: dense ? 5 : 8,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: dense ? 12 : 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : MColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: MColors.mint,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        // على ٣٦٠dp العنوان الطويل كان بيطفح من غير سكرول ولا قطع.
        Expanded(
          child: Text(
            text,
            style: MT.title,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Vertical level meter for the master bus.
class LevelMeter extends StatelessWidget {
  const LevelMeter({super.key, required this.value, this.width = 10});

  final double value;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: MColors.panelAlt,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: MColors.stroke),
      ),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          heightFactor: value.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: const LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: <Color>[MColors.mint, MColors.amber, MColors.danger],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
