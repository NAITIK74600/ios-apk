import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  // Stitch Edufyi HR ONE Official Brand & Liquid Glass Tokens
  static const Color primary = Color(0xFF005455);
  static const Color primaryBright = Color(0xFF006E6F);
  static const Color primaryDeep = Color(0xFF053336);
  static const Color primaryDark = Color(0xFF053336);
  static const Color primarySoft = Color(0xFFDDF2EF);

  static const Color secondary = Color(0xFF0D9488);
  static const Color accentCyan = Color(0xFF14B8A6);
  static const Color electricCyan = Color(0xFF2DD4BF);
  static const Color navy = Color(0xFF053336);
  static const Color accentGold = Color(0xFFD97706);
  static const Color goldSoft = Color(0xFFFEF3C7);

  // Warm Alabaster Mesh Surfaces & Crisp Mineral Typography
  static const Color background = Color(0xFFF7FAF9);
  static const Color canvasAlabaster = Color(0xFFFBFAF7);
  static const Color canvasMid = Color(0xFFF4F3EE);
  static const Color canvasWarm = Color(0xFFF8F7F3);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSunken = Color(0xFFF2F6F5);
  static const Color ink = Color(0xFF0A2528);
  static const Color muted = Color(0xFF567477);
  static const Color border = Color(0xFFD6E2E3);

  // Obsidian-Emerald Dark Surfaces & Typography
  static const Color darkBackground = Color(0xFF062124);
  static const Color darkSurface = Color(0xFF0B181C);
  static const Color darkSurfaceElevated = Color(0xFF10242A);
  static const Color darkInputFill = Color(0xFF0D1E23);
  static const Color darkInk = Color(0xFFF1F5F4);
  static const Color darkMuted = Color(0xFF9FB5B5);
  static const Color darkBorder = Color(0xFF1B343B);

  // Semantic Status Tokens
  static const Color success = Color(0xFF059669);
  static const Color liveGreen = Color(0xFF10B981);
  static const Color successSoft = Color(0xFFE6F6F0);

  static const Color warning = Color(0xFFD97706);
  static const Color warningText = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFEF3C7);

  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEE2E2);

  static const Color info = Color(0xFF0284C7);
  static const Color infoSoft = Color(0xFFE0F2FE);

  // Official Stitch Signature Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[primaryBright, primaryDeep],
  );

  static const LinearGradient clockHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF053336), Color(0xFF07494B), Color(0xFF005E5F)],
  );

  static const LinearGradient cyanAccentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[primaryBright, secondary],
  );
}

@immutable
class EdufyiThemeTokens extends ThemeExtension<EdufyiThemeTokens> {
  const EdufyiThemeTokens({
    required this.isDark,
    required this.canvasBg,
    required this.ambientBlobTop,
    required this.ambientBlobBottom,
    required this.glassSurface,
    required this.glassHighlight,
    required this.glassBorder,
    required this.subtleBorder,
    required this.surfaceSunken,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.softAccent,
    required this.shadowColor,
    required this.navDockBg,
    required this.shimmerBase,
    required this.shimmerHighlight,
  });

  final bool isDark;
  final Color canvasBg;
  final Color ambientBlobTop;
  final Color ambientBlobBottom;
  final Color glassSurface;
  final Color glassHighlight;
  final Color glassBorder;
  final Color subtleBorder;
  final Color surfaceSunken;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color softAccent;
  final Color shadowColor;
  final Color navDockBg;
  final Color shimmerBase;
  final Color shimmerHighlight;

  static const EdufyiThemeTokens light = EdufyiThemeTokens(
    isDark: false,
    canvasBg: AppColors.canvasAlabaster,
    ambientBlobTop: Color(0x29D9B372),
    ambientBlobBottom: Color(0x14005455),
    glassSurface: Color(0xEBFFFFFF),
    glassHighlight: Color(0xFFFFFFFF),
    glassBorder: Color(0xFFD6E2E3),
    subtleBorder: Color(0xFFE1ECEB),
    surfaceSunken: AppColors.surfaceSunken,
    textPrimary: AppColors.ink,
    textSecondary: Color(0xFF284649),
    textMuted: AppColors.muted,
    accent: AppColors.primary,
    softAccent: AppColors.primarySoft,
    shadowColor: Color(0x12053336),
    navDockBg: Color(0xD9FFFFFF),
    shimmerBase: Color(0xFFE4EEEC),
    shimmerHighlight: Color(0xFFF6FAF9),
  );

  static const EdufyiThemeTokens dark = EdufyiThemeTokens(
    isDark: true,
    canvasBg: AppColors.darkBackground,
    ambientBlobTop: Color(0x260D9488),
    ambientBlobBottom: Color(0x1ED9B372),
    glassSurface: AppColors.darkSurface,
    glassHighlight: AppColors.darkSurfaceElevated,
    glassBorder: Color(0xFF1F3C44),
    subtleBorder: AppColors.darkBorder,
    surfaceSunken: Color(0xFF0E2127),
    textPrimary: AppColors.darkInk,
    textSecondary: Color(0xFFC5D5D5),
    textMuted: AppColors.darkMuted,
    accent: Color(0xFF2DD4BF),
    softAccent: Color(0x290D9488),
    shadowColor: Color(0x47000000),
    navDockBg: Color(0xE8081C20),
    shimmerBase: Color(0xFF0F252B),
    shimmerHighlight: Color(0xFF17353D),
  );

  static EdufyiThemeTokens of(BuildContext context) {
    return Theme.of(context).extension<EdufyiThemeTokens>() ?? light;
  }

  @override
  EdufyiThemeTokens copyWith({
    bool? isDark,
    Color? canvasBg,
    Color? ambientBlobTop,
    Color? ambientBlobBottom,
    Color? glassSurface,
    Color? glassHighlight,
    Color? glassBorder,
    Color? subtleBorder,
    Color? surfaceSunken,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? softAccent,
    Color? shadowColor,
    Color? navDockBg,
    Color? shimmerBase,
    Color? shimmerHighlight,
  }) {
    return EdufyiThemeTokens(
      isDark: isDark ?? this.isDark,
      canvasBg: canvasBg ?? this.canvasBg,
      ambientBlobTop: ambientBlobTop ?? this.ambientBlobTop,
      ambientBlobBottom: ambientBlobBottom ?? this.ambientBlobBottom,
      glassSurface: glassSurface ?? this.glassSurface,
      glassHighlight: glassHighlight ?? this.glassHighlight,
      glassBorder: glassBorder ?? this.glassBorder,
      subtleBorder: subtleBorder ?? this.subtleBorder,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      softAccent: softAccent ?? this.softAccent,
      shadowColor: shadowColor ?? this.shadowColor,
      navDockBg: navDockBg ?? this.navDockBg,
      shimmerBase: shimmerBase ?? this.shimmerBase,
      shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
    );
  }

  @override
  EdufyiThemeTokens lerp(
    covariant ThemeExtension<EdufyiThemeTokens>? other,
    double t,
  ) {
    if (other is! EdufyiThemeTokens) return this;
    return EdufyiThemeTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      canvasBg: Color.lerp(canvasBg, other.canvasBg, t) ?? canvasBg,
      ambientBlobTop:
          Color.lerp(ambientBlobTop, other.ambientBlobTop, t) ?? ambientBlobTop,
      ambientBlobBottom:
          Color.lerp(ambientBlobBottom, other.ambientBlobBottom, t) ??
              ambientBlobBottom,
      glassSurface:
          Color.lerp(glassSurface, other.glassSurface, t) ?? glassSurface,
      glassHighlight:
          Color.lerp(glassHighlight, other.glassHighlight, t) ?? glassHighlight,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t) ?? glassBorder,
      subtleBorder:
          Color.lerp(subtleBorder, other.subtleBorder, t) ?? subtleBorder,
      surfaceSunken:
          Color.lerp(surfaceSunken, other.surfaceSunken, t) ?? surfaceSunken,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      softAccent: Color.lerp(softAccent, other.softAccent, t) ?? softAccent,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t) ?? shadowColor,
      navDockBg: Color.lerp(navDockBg, other.navDockBg, t) ?? navDockBg,
      shimmerBase: Color.lerp(shimmerBase, other.shimmerBase, t) ?? shimmerBase,
      shimmerHighlight:
          Color.lerp(shimmerHighlight, other.shimmerHighlight, t) ??
              shimmerHighlight,
    );
  }
}
