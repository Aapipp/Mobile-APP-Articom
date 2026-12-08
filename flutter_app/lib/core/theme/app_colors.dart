import 'package:flutter/material.dart';

class AppColors {
  // Brand & Primary Academic Palette
  static const Color primary = Color(0xFF004AC6);
  static const Color primaryContainer = Color(0xFF1D4ED8);
  static const Color primaryFixed = Color(0xFFDBE1FF);
  static const Color primaryFixedDim = Color(0xFFB4C5FF);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFFEEEFFF);

  // Secondary Slate Neutral-Blue
  static const Color secondary = Color(0xFF475569);
  static const Color secondaryContainer = Color(0xFFDAE2FD);
  static const Color secondaryFixed = Color(0xFFDAE2FD);
  static const Color onSecondaryFixed = Color(0xFF131B2E);

  // Tonal Surface Hierarchy
  static const Color surface = Color(0xFFF8FAFF);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF1F5FD);
  static const Color surfaceContainer = Color(0xFFE7EEFC);
  static const Color surfaceContainerHigh = Color(0xFFDBE6FA);
  static const Color surfaceContainerHighest = Color(0xFFD0DDF7);

  // Ink & Contrast (>= 4.5:1 against light surfaces)
  static const Color onBackground = Color(0xFF0F172A);
  static const Color onSurface = Color(0xFF0F172A);
  static const Color onSurfaceVariant = Color(0xFF475569);
  static const Color inverseSurface = Color(0xFF1E293B);
  static const Color onInverseSurface = Color(0xFFF1F5F9);

  // Borders & Dividers
  static const Color outline = Color(0xFF64748B);
  static const Color outlineVariant = Color(0xFFCBD5E1);

  // Semantic States (Contrast-verified)
  static const Color success = Color(0xFF0F766E);
  static const Color successContainer = Color(0xFFCCFBF1);
  static const Color onSuccessContainer = Color(0xFF115E59);

  static const Color warning = Color(0xFFB45309);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color onWarningContainer = Color(0xFF92400E);

  static const Color error = Color(0xFFB91C1C);
  static const Color errorContainer = Color(0xFFFEE2E2);
  static const Color onErrorContainer = Color(0xFF7F1D1D);
}
