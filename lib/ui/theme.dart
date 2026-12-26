import 'package:flutter/material.dart';

/// Maestro's dark studio palette.
class MColors {
  static const Color bg = Color(0xFF0B0D12);
  static const Color panel = Color(0xFF151922);
  static const Color panelAlt = Color(0xFF1C2130);
  static const Color stroke = Color(0xFF2A3040);
  static const Color accent = Color(0xFF7C5CFF);
  static const Color accentSoft = Color(0xFF3A2E7A);
  static const Color mint = Color(0xFF23E5C4);
  static const Color amber = Color(0xFFFFB84D);
  static const Color danger = Color(0xFFFF5C7A);
  static const Color text = Color(0xFFE9ECF5);
  static const Color muted = Color(0xFF8A93A8);
}

ThemeData buildMaestroTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: MColors.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: MColors.accent,
      secondary: MColors.mint,
      surface: MColors.panel,
      error: MColors.danger,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: MColors.text,
      displayColor: MColors.text,
      fontFamily: 'Cairo',
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: MColors.accent,
      inactiveTrackColor: MColors.stroke,
      thumbColor: MColors.mint,
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
    ),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: MColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: MColors.stroke),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: MColors.panelAlt,
      contentTextStyle: TextStyle(color: MColors.text),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Arabic-first text styles, sized for one-hand landscape use.
class MT {
  static const TextStyle title = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: MColors.text,
  );
  static const TextStyle label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: MColors.muted,
  );
  static const TextStyle body = TextStyle(fontSize: 14, color: MColors.text);
  static const TextStyle big = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: MColors.text,
  );
  static const TextStyle mono = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: MColors.mint,
    letterSpacing: 0.4,
  );
}

// Screenshot harness trigger: the golden set renders every screen.
