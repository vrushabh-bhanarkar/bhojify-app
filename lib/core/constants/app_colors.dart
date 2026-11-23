import 'package:flutter/material.dart';

/// Bhojify RestPOS Brand Design System & Color Palette
/// Matches RestPOS brand design language with complete Dark and Light theme palettes.
class AppColors {
  AppColors._();

  // RestPOS Brand Colors (--color-base: 167, 139, 250 => #A78BFA)
  static const Color brandBase = Color(0xFFA78BFA); // Soft Lavender Violet
  static const Color brandPrimary = Color(0xFF7C3AED); // Deep Royal Purple
  static const Color brandPrimaryLight = Color(0xFF8B5CF6); // Vibrant Violet
  static const Color brandDark = Color(0xFF6D28D9); // Dark Violet
  static const Color brandPrimaryTintLight = Color(0xFFEDE9FE); // Violet 100
  static const Color brandPrimaryTintDark = Color(0xFF2E1065); // Violet 950

  // Backward compatible aliases
  static const Color primary = Color(0xFF111827); // Dark Slate/Gray-900
  static const Color primaryLight = Color(0xFF1F2937); // Gray-800
  static const Color accent = Color(0xFFA78BFA); // RestPOS Accent
  static const Color accentLight = Color(0xFFC4B5FD);

  // Status Colors (Matching Tailwind & RestPOS)
  static const Color statusPending = Color(0xFFF59E0B); // Amber-500
  static const Color statusAttended = Color(0xFF3B82F6); // Blue-500
  static const Color statusCompleted = Color(0xFF10B981); // Emerald-500
  static const Color statusDeclined = Color(0xFFEF4444); // Red-500
  static const Color statusCalling = Color(0xFFEF4444); // Urgent Red-500
  static const Color statusOccupied = Color(0xFF8B5CF6); // Brand Violet-500
  static const Color statusVacant = Color(0xFF10B981); // Emerald-500
  static const Color statusPreparing = Color(0xFFF59E0B); // In Kitchen Amber
  static const Color statusReadyToServe = Color(0xFF14B8A6); // Teal-500
  static const Color statusBilled = Color(0xFFEAB308); // Yellow-500

  // Background & Surface Dark (Tailwind Slate-950, 900 & 800)
  static const Color backgroundDark = Color(0xFF0F172A); // Slate-900
  static const Color surfaceDark = Color(0xFF1E293B); // Slate-800
  static const Color cardDark = Color(0xFF1E293B);
  static const Color cardBorderDark = Color(0xFF334155); // Slate-700
  static const Color inputBgDark = Color(0xFF0F172A); // Slate-900
  static const Color chipBgDark = Color(0xFF1E293B);

  // Background & Surface Light (Tailwind Gray-50 & Pure White)
  static const Color backgroundLight = Color(0xFFF8FAFC); // Slate-50
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardBorderLight = Color(0xFFE2E8F0); // Slate-200
  static const Color inputBgLight = Color(0xFFFFFFFF);
  static const Color chipBgLight = Color(0xFFF1F5F9); // Slate-100

  // Text Dark (High-Contrast, Crisp & Highly Visible)
  static const Color textPrimaryDark = Color(0xFFF8FAFC); // Slate-50
  static const Color textSecondaryDark = Color(0xFFCBD5E1); // Slate-300 (Elevated contrast)
  static const Color textMutedDark = Color(0xFF94A3B8); // Slate-400 (Clearly legible)

  // Text Light (High-Contrast, Deep Slate & Legible)
  static const Color textPrimaryLight = Color(0xFF0F172A); // Slate-900
  static const Color textSecondaryLight = Color(0xFF334155); // Slate-700 (High contrast)
  static const Color textMutedLight = Color(0xFF64748B); // Slate-500 (Clearly legible, non-faded)

  // Dynamic Theme Helpers
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color background(BuildContext context) =>
      isDark(context) ? backgroundDark : backgroundLight;

  static Color surface(BuildContext context) =>
      isDark(context) ? surfaceDark : surfaceLight;

  static Color card(BuildContext context) =>
      isDark(context) ? cardDark : cardLight;

  static Color cardBorder(BuildContext context) =>
      isDark(context) ? cardBorderDark : cardBorderLight;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? textPrimaryDark : textPrimaryLight;

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? textSecondaryDark : textSecondaryLight;

  static Color textMuted(BuildContext context) =>
      isDark(context) ? textMutedDark : textMutedLight;

  static Color brandAccent(BuildContext context) =>
      isDark(context) ? brandBase : brandPrimary;

  static Color inputBg(BuildContext context) =>
      isDark(context) ? inputBgDark : inputBgLight;

  static Color chipBg(BuildContext context) =>
      isDark(context) ? chipBgDark : chipBgLight;
}

/// Helpful Context Extension for quick, clean, readable theming throughout widgets
extension AppThemeContext on BuildContext {
  bool get isDarkMode => AppColors.isDark(this);
  Color get scaffoldBg => AppColors.background(this);
  Color get surfaceColor => AppColors.surface(this);
  Color get cardColor => AppColors.card(this);
  Color get cardBorderColor => AppColors.cardBorder(this);
  Color get textPrimaryColor => AppColors.textPrimary(this);
  Color get textSecondaryColor => AppColors.textSecondary(this);
  Color get textMutedColor => AppColors.textMuted(this);
  Color get brandAccent => AppColors.brandAccent(this);
  Color get primaryColor => isDarkMode ? AppColors.brandBase : AppColors.brandPrimary;
  Color get primaryContainerColor => isDarkMode
      ? AppColors.brandPrimary.withAlpha(45)
      : AppColors.brandPrimaryTintLight;
  Color get inputBgColor => AppColors.inputBg(this);
  Color get chipBgColor => AppColors.chipBg(this);
  Color get dividerColor => isDarkMode ? AppColors.cardBorderDark : AppColors.cardBorderLight;

  List<BoxShadow> get cardShadow => isDarkMode
      ? [
          BoxShadow(
            color: Colors.black.withAlpha(80),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFF64748B).withAlpha(15),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ];

  List<BoxShadow> get buttonShadow => isDarkMode
      ? [
          BoxShadow(
            color: AppColors.brandPrimary.withAlpha(60),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ]
      : [
          BoxShadow(
            color: AppColors.brandPrimary.withAlpha(45),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ];
}
