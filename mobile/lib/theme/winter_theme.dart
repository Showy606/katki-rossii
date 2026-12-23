import 'package:material_ui/material_ui.dart';

class WinterColors {
  // Тёмная палитра
  static const Color nightBg = Color(0xFF0D1522);
  static const Color nightSurface = Color(0xFF152033);
  static const Color nightElevated = Color(0xFF1D2B42);
  static const Color twilightSlate = Color(0xFF27364B);

  // Светлая (белая) зимняя палитра
  static const Color lightBg = Color(0xFFF4F8FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightElevated = Color(0xFFEAF1F8);
  static const Color lightBorder = Color(0xFFD5E1EE);

  // Текст
  static const Color inkDark = Color(0xFF172233);
  static const Color inkMutedLight = Color(0xFF5A6D85);
  static const Color inkMutedDark = Color(0xFF9EB0C7);

  // Акценты
  static const Color iceBlue = Color(0xFF4F8CC9);
  static const Color iceBlueDark = Color(0xFF245D99);
  static const Color iceBlueSoft = Color(0xFFDCEBF9);
  static const Color warmGold = Color(0xFFF2C572);
  static const Color warmGoldDark = Color(0xFF9A6E24);
  static const Color warmGoldSoft = Color(0xFFFFF4DC);
}

class WinterPalette {
  final bool isDark;
  final Color scaffoldBg;
  final Color cardBg;
  final Color elevatedBg;
  final Color glassTint;
  final Color navGlassTint;
  final Color border;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color inputBg;
  final Color chipBg;
  final Color chipSelectedBg;
  final Color chipSelectedFg;
  final Color shadowColor;

  const WinterPalette({
    required this.isDark,
    required this.scaffoldBg,
    required this.cardBg,
    required this.elevatedBg,
    required this.glassTint,
    required this.navGlassTint,
    required this.border,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.inputBg,
    required this.chipBg,
    required this.chipSelectedBg,
    required this.chipSelectedFg,
    required this.shadowColor,
  });

  factory WinterPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? dark : light;
  }

  static WinterPalette get dark => WinterPalette(
        isDark: true,
        scaffoldBg: WinterColors.nightBg,
        cardBg: WinterColors.nightSurface,
        elevatedBg: WinterColors.nightElevated,
        glassTint: WinterColors.nightSurface.withValues(alpha: 0.84),
        navGlassTint: WinterColors.nightSurface.withValues(alpha: 0.92),
        border: Colors.white.withValues(alpha: 0.12),
        divider: Colors.white.withValues(alpha: 0.10),
        textPrimary: Colors.white,
        textSecondary: WinterColors.inkMutedDark,
        accent: WinterColors.warmGold,
        inputBg: Colors.white.withValues(alpha: 0.08),
        chipBg: Colors.white.withValues(alpha: 0.08),
        chipSelectedBg: const Color(0xFFEEF3F8),
        chipSelectedFg: WinterColors.inkDark,
        shadowColor: Colors.black.withValues(alpha: 0.30),
      );

  static WinterPalette get light => WinterPalette(
        isDark: false,
        scaffoldBg: WinterColors.lightBg,
        cardBg: WinterColors.lightSurface,
        elevatedBg: WinterColors.lightElevated,
        glassTint: Colors.white.withValues(alpha: 0.88),
        navGlassTint: Colors.white.withValues(alpha: 0.95),
        border: WinterColors.lightBorder,
        divider: const Color(0xFFE2ECF5),
        textPrimary: WinterColors.inkDark,
        textSecondary: WinterColors.inkMutedLight,
        accent: WinterColors.iceBlueDark,
        inputBg: WinterColors.lightElevated,
        chipBg: WinterColors.lightElevated,
        chipSelectedBg: WinterColors.inkDark,
        chipSelectedFg: Colors.white,
        shadowColor: const Color(0xFF1A2D45).withValues(alpha: 0.10),
      );
}

ThemeData buildWinterTheme({required bool isDark}) {
  final p = isDark ? WinterPalette.dark : WinterPalette.light;

  return ThemeData(
    useMaterial3: true,
    brightness: isDark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: p.scaffoldBg,
    colorScheme: isDark
        ? const ColorScheme.dark(
            primary: WinterColors.iceBlue,
            secondary: WinterColors.warmGold,
            surface: WinterColors.nightSurface,
            onSurface: Colors.white,
          )
        : const ColorScheme.light(
            primary: WinterColors.iceBlueDark,
            secondary: WinterColors.warmGoldDark,
            surface: WinterColors.lightSurface,
            onSurface: WinterColors.inkDark,
          ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.cardBg,
      contentTextStyle: TextStyle(color: p.textPrimary),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.border),
      ),
    ),
  );
}