import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ── Brand ────────────────────────────────────────────────────────────────
  static const primary = Color(0xFF16A34A);
  static const primaryDark = Color(0xFF15803D);
  static const primaryLight = Color(0xFFDCFCE7);
  static const secondary = Color(0xFFEF4444); // used for errors/snackbars

  // Gradient uses primary → a lighter tint of primary
  static const gradientStart = Color(0xFF16A34A);
  static const gradientEnd = Color(0xFF4ADE80); // green-400 — light variant

  // ── Backgrounds ──────────────────────────────────────────────────────────
  static const background = Color(0xFFF8FAFC);
  static const card = Color(0xFFFFFFFF);
  static const surface = card;
  static const inputFill = primaryLight;

  // ── Text ─────────────────────────────────────────────────────────────────
  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF64748B);
  static const muted = Color(0xFF94A3B8);
  static const border = Color(0xFFE2E8F0);
  static const divider = border;

  // ── Semantic ─────────────────────────────────────────────────────────────
  static const income = Color(0xFF22C55E);
  static const expense = Color(0xFFEF4444);
  static const warning = Color(0xFFF59E0B);
  static const savings = Color(0xFF14B8A6);
  static const success = income;
  static const successDark = primaryDark;
  static const danger = expense;
  static const dangerDark = Color(0xFFDC2626);

  // ── Budget-specific ───────────────────────────────────────────────────────
  static const cashIn = income;
  static const cashInLight = primaryLight;
  static const cashOut = expense;
  static const cashOutLight = Color(0xFFFEE2E2);
  static const profit = income;
  static const profitLight = primaryLight;
  static const loss = expense;
  static const lossLight = Color(0xFFFEE2E2);

  // ── Shadows ───────────────────────────────────────────────────────────────
  static const cardShadow = Color(0x0F0F172A); // textPrimary @ 6 % opacity

  // ── Dark theme tokens ──────────────────────────────────────────────────────
  // Used by the admin panel (built theme-aware) and the dark ThemeData. Legacy
  // business screens reference the light constants above directly, so they stay
  // light until migrated; new theme-aware surfaces pick these up automatically.
  static const backgroundDark = Color(0xFF0B1120);
  static const cardDark = Color(0xFF141B2D);
  static const surfaceDark = Color(0xFF1B2337);
  static const textPrimaryDark = Color(0xFFF1F5F9);
  static const textSecondaryDark = Color(0xFF94A3B8);
  static const mutedDark = Color(0xFF64748B);
  static const borderDark = Color(0xFF283349);
  static const primaryOnDark = Color(0xFF22C55E);
}
