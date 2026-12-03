import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Hadaq colours: one royal-purple background on every screen, white text and
/// white 2px edges on boxes and buttons (high contrast for low vision).
abstract class HC {
  static const bg = Color(0xFF32106B); // the unified background
  static const bgTop = Color(0xFF3A1479);
  static const bgBottom = Color(0xFF2A0D5C);
  static const navy = Color(0xFF1C0A45);
  static const card = Color(0xFF45208A);
  static const cardBorder = Colors.white;
  static const blue = Color(0xFF5BA8FF);
  static const blueLight = Color(0xFFA9D2FF);
  static const violet = Color(0xFF8E6BFF);
  static const purple = Color(0xFF8E6BFF);
  static const pink = Color(0xFFE15BFF);
  static const cyan = Color(0xFF4FE3FF);
  static const green = Color(0xFF2ECC71);
  static const amber = Color(0xFFFFB627);
  static const red = Color(0xFFFF2E4C); // emergency
  static const sosBg = Color(0xFF5A0F2A);
  static const text = Colors.white;
  static const textDim = Color(0xFFE6DCFF); // still ≥ 10:1 on bg
  static const edge = 2.0; // white border width for boxes and buttons
}

/// Box/button surface: a light frosted fill with a solid white 2px edge.
/// [tint] fills it with a solid colour (red for the emergency button).
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final double? width;
  const Glass({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.radius = 22, this.tint, this.width});

  @override
  Widget build(BuildContext context) {
    final t = tint;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          width: width,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: t,
            gradient: t != null
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white.withValues(alpha: 0.14), Colors.white.withValues(alpha: 0.04)],
                  ),
            border: Border.all(color: Colors.white, width: HC.edge),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Font size that keeps long text inside the screen: the longer the text, the smaller.
double fitFont(String s, double base) {
  final n = s.length;
  if (n <= 70) return base;
  if (n <= 140) return base * 0.85;
  if (n <= 260) return base * 0.72;
  return base * 0.62;
}

ThemeData hadaqTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: HC.bg,
    colorScheme: const ColorScheme.dark(primary: Colors.white, surface: HC.bg),
    useMaterial3: true,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Tajawal', bodyColor: Colors.white, displayColor: Colors.white),
  );
}
