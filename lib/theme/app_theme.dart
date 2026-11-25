import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum AppThemeMode { system, light, dark }

enum AccentIntensity { low, medium, high }

class MotionCurves {
  static const Curve standard = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve decelerate = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve easeOutQuint = Cubic(0.23, 1.0, 0.32, 1.0);
  static const Curve easeOutBack = Cubic(0.34, 1.56, 0.64, 1.0);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration standardDuration = Duration(milliseconds: 260);
  static const Duration screenDuration = Duration(milliseconds: 280);
  static const Duration sheetDuration = Duration(milliseconds: 300);
}

class AccentPreset {
  final String id;
  final String label;
  final Color color;
  final Color darkColor;
  final Color softLightBg;

  const AccentPreset({
    required this.id,
    required this.label,
    required this.color,
    required this.darkColor,
    required this.softLightBg,
  });
}

class WallpaperPreset {
  final String id;
  final String label;

  const WallpaperPreset({
    required this.id,
    required this.label,
  });
}

class WallpaperTintPreset {
  final String id;
  final String label;
  final Color lightTop;
  final Color lightBottom;
  final Color darkTop;
  final Color darkBottom;
  final List<Color> lightColors;
  final List<Color> darkColors;

  const WallpaperTintPreset({
    required this.id,
    required this.label,
    required this.lightTop,
    required this.lightBottom,
    required this.darkTop,
    required this.darkBottom,
    this.lightColors = const [],
    this.darkColors = const [],
  });
}

class NovaColors extends ThemeExtension<NovaColors> {
  final bool isDark;
  final bool ultraDark;
  final bool blurEffect;
  final bool visualEffects;
  final AccentIntensity accentIntensity;
  final Color accent;
  final Color accentSoft;
  final Color accentBorder;
  final Color bgPrimary;
  final Color bgSecondary;
  final Color bgTertiary;
  final Color borderPrimary;
  final Color borderSecondary;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color incomingBubble;
  final Color inputBg;
  final Color glassSurface;
  final Color glassElevated;
  final Color glassBorder;

  const NovaColors({
    required this.isDark,
    required this.ultraDark,
    required this.blurEffect,
    required this.visualEffects,
    required this.accentIntensity,
    required this.accent,
    required this.accentSoft,
    required this.accentBorder,
    required this.bgPrimary,
    required this.bgSecondary,
    required this.bgTertiary,
    required this.borderPrimary,
    required this.borderSecondary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.incomingBubble,
    required this.inputBg,
    required this.glassSurface,
    required this.glassElevated,
    required this.glassBorder,
  });

  @override
  NovaColors copyWith({
    bool? isDark,
    bool? ultraDark,
    bool? blurEffect,
    bool? visualEffects,
    AccentIntensity? accentIntensity,
    Color? accent,
    Color? accentSoft,
    Color? accentBorder,
    Color? bgPrimary,
    Color? bgSecondary,
    Color? bgTertiary,
    Color? borderPrimary,
    Color? borderSecondary,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? incomingBubble,
    Color? inputBg,
    Color? glassSurface,
    Color? glassElevated,
    Color? glassBorder,
  }) {
    return NovaColors(
      isDark: isDark ?? this.isDark,
      ultraDark: ultraDark ?? this.ultraDark,
      blurEffect: blurEffect ?? this.blurEffect,
      visualEffects: visualEffects ?? this.visualEffects,
      accentIntensity: accentIntensity ?? this.accentIntensity,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentBorder: accentBorder ?? this.accentBorder,
      bgPrimary: bgPrimary ?? this.bgPrimary,
      bgSecondary: bgSecondary ?? this.bgSecondary,
      bgTertiary: bgTertiary ?? this.bgTertiary,
      borderPrimary: borderPrimary ?? this.borderPrimary,
      borderSecondary: borderSecondary ?? this.borderSecondary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      incomingBubble: incomingBubble ?? this.incomingBubble,
      inputBg: inputBg ?? this.inputBg,
      glassSurface: glassSurface ?? this.glassSurface,
      glassElevated: glassElevated ?? this.glassElevated,
      glassBorder: glassBorder ?? this.glassBorder,
    );
  }

  @override
  NovaColors lerp(ThemeExtension<NovaColors>? other, double t) {
    if (other is! NovaColors) return this;
    return NovaColors(
      isDark: t < 0.5 ? isDark : other.isDark,
      ultraDark: t < 0.5 ? ultraDark : other.ultraDark,
      blurEffect: t < 0.5 ? blurEffect : other.blurEffect,
      visualEffects: t < 0.5 ? visualEffects : other.visualEffects,
      accentIntensity: t < 0.5 ? accentIntensity : other.accentIntensity,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t) ?? accentSoft,
      accentBorder: Color.lerp(accentBorder, other.accentBorder, t) ?? accentBorder,
      bgPrimary: Color.lerp(bgPrimary, other.bgPrimary, t) ?? bgPrimary,
      bgSecondary: Color.lerp(bgSecondary, other.bgSecondary, t) ?? bgSecondary,
      bgTertiary: Color.lerp(bgTertiary, other.bgTertiary, t) ?? bgTertiary,
      borderPrimary: Color.lerp(borderPrimary, other.borderPrimary, t) ?? borderPrimary,
      borderSecondary: Color.lerp(borderSecondary, other.borderSecondary, t) ?? borderSecondary,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t) ?? textTertiary,
      incomingBubble: Color.lerp(incomingBubble, other.incomingBubble, t) ?? incomingBubble,
      inputBg: Color.lerp(inputBg, other.inputBg, t) ?? inputBg,
      glassSurface: Color.lerp(glassSurface, other.glassSurface, t) ?? glassSurface,
      glassElevated: Color.lerp(glassElevated, other.glassElevated, t) ?? glassElevated,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t) ?? glassBorder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NovaColors &&
        other.isDark == isDark &&
        other.ultraDark == ultraDark &&
        other.blurEffect == blurEffect &&
        other.visualEffects == visualEffects &&
        other.accentIntensity == accentIntensity &&
        other.accent == accent &&
        other.accentSoft == accentSoft &&
        other.accentBorder == accentBorder &&
        other.bgPrimary == bgPrimary &&
        other.bgSecondary == bgSecondary &&
        other.bgTertiary == bgTertiary &&
        other.borderPrimary == borderPrimary &&
        other.borderSecondary == borderSecondary &&
        other.textPrimary == textPrimary &&
        other.textSecondary == textSecondary &&
        other.textTertiary == textTertiary &&
        other.incomingBubble == incomingBubble &&
        other.inputBg == inputBg &&
        other.glassSurface == glassSurface &&
        other.glassElevated == glassElevated &&
        other.glassBorder == glassBorder;
  }

  @override
  int get hashCode => Object.hashAll([
        isDark,
        ultraDark,
        blurEffect,
        visualEffects,
        accentIntensity,
        accent,
        accentSoft,
        accentBorder,
        bgPrimary,
        bgSecondary,
        bgTertiary,
        borderPrimary,
        borderSecondary,
        textPrimary,
        textSecondary,
        textTertiary,
        incomingBubble,
        inputBg,
        glassSurface,
        glassElevated,
        glassBorder,
      ]);
}

class AppPalette {
  static const List<AccentPreset> accents = [
    AccentPreset(
      id: 'blue',
      label: 'آبی',
      color: Color(0xFF2563EB),
      darkColor: Color(0xFF3B82F6),
      softLightBg: Color(0xFFEFF6FF),
    ),
    AccentPreset(
      id: 'green',
      label: 'سبز',
      color: Color(0xFF16A34A),
      darkColor: Color(0xFF22C55E),
      softLightBg: Color(0xFFF0FDF4),
    ),
    AccentPreset(
      id: 'purple',
      label: 'بنفش',
      color: Color(0xFF7C3AED),
      darkColor: Color(0xFF8B5CF6),
      softLightBg: Color(0xFFF5F3FF),
    ),
    AccentPreset(
      id: 'orange',
      label: 'نارنجی',
      color: Color(0xFFEA580C),
      darkColor: Color(0xFFF97316),
      softLightBg: Color(0xFFFFF7ED),
    ),
    AccentPreset(
      id: 'rose',
      label: 'یاسی',
      color: Color(0xFFC026D3),
      darkColor: Color(0xFFD946EF),
      softLightBg: Color(0xFFFDF4FF),
    ),
    AccentPreset(
      id: 'teal',
      label: 'فیروزه‌ای تیره',
      color: Color(0xFF0F766E),
      darkColor: Color(0xFF14B8A6),
      softLightBg: Color(0xFFF0FDFA),
    ),
    AccentPreset(
      id: 'amber',
      label: 'کهربایی',
      color: Color(0xFFD97706),
      darkColor: Color(0xFFF59E0B),
      softLightBg: Color(0xFFFFFBEB),
    ),
    AccentPreset(
      id: 'red',
      label: 'قرمز',
      color: Color(0xFFDC2626),
      darkColor: Color(0xFFEF4444),
      softLightBg: Color(0xFFFEF2F2),
    ),
    AccentPreset(
      id: 'pink',
      label: 'صورتی',
      color: Color(0xFFDB2777),
      darkColor: Color(0xFFEC4899),
      softLightBg: Color(0xFFFDF2F8),
    ),
    AccentPreset(
      id: 'cyan',
      label: 'فیروزه‌ای روشن',
      color: Color(0xFF0891B2),
      darkColor: Color(0xFF06B6D4),
      softLightBg: Color(0xFFECFEFF),
    ),
  ];

  static const List<WallpaperPreset> wallpapers = [
    WallpaperPreset(id: 'none', label: 'بدون الگو'),
    WallpaperPreset(id: 'tg-astronaut-cats', label: 'گربه‌های فضانورد'),
    WallpaperPreset(id: 'tg-cats', label: 'گربه و سگ'),
    WallpaperPreset(id: 'tg-games', label: 'بازی‌ها'),
    WallpaperPreset(id: 'tg-magic', label: 'جادو'),
    WallpaperPreset(id: 'tg-space', label: 'فضا'),
  ];

  static const List<WallpaperTintPreset> wallpaperTints = [
    WallpaperTintPreset(
      id: 'theme',
      label: 'پیش‌فرض تم',
      lightTop: Color(0xFFFFFFFF),
      lightBottom: Color(0xFFFFFFFF),
      darkTop: Color(0xFF000000),
      darkBottom: Color(0xFF000000),
    ),
    WallpaperTintPreset(
      id: 'telegram',
      label: 'کلاسیک',
      lightTop: Color(0xFFDBDDBB),
      lightBottom: Color(0xFF6BA587),
      darkTop: Color(0xFF1E3557),
      darkBottom: Color(0xFF151A36),
      lightColors: [Color(0xFFDBDDBB), Color(0xFF6BA587), Color(0xFFD5D88D), Color(0xFF88B884)],
      darkColors: [Color(0xFF1E3557), Color(0xFF151A36), Color(0xFF1C4352), Color(0xFF2A4541)],
    ),
    WallpaperTintPreset(
      id: 'ocean',
      label: 'آسمان آبی',
      lightTop: Color(0xFF8DC0EB),
      lightBottom: Color(0xFFC6B1EF),
      darkTop: Color(0xFF1D223F),
      darkBottom: Color(0xFF141631),
      lightColors: [Color(0xFF8DC0EB), Color(0xFFB9D1EA), Color(0xFFC6B1EF), Color(0xFFEBD7EF)],
      darkColors: [Color(0xFF1D223F), Color(0xFF1D1832), Color(0xFF1B2943), Color(0xFF141631)],
    ),
    WallpaperTintPreset(
      id: 'emerald',
      label: 'نعنایی',
      lightTop: Color(0xFFB0CDEB),
      lightBottom: Color(0xFFBBEAD5),
      darkTop: Color(0xFF203439),
      darkBottom: Color(0xFF102028),
      lightColors: [Color(0xFFB0CDEB), Color(0xFF9FB0EA), Color(0xFFBBEAD5), Color(0xFFB2E3DD)],
      darkColors: [Color(0xFF203439), Color(0xFF102028), Color(0xFF1D3C3A), Color(0xFF172635)],
    ),
    WallpaperTintPreset(
      id: 'rose',
      label: 'پاستلی',
      lightTop: Color(0xFF97BEEB),
      lightBottom: Color(0xFFEFB7DC),
      darkTop: Color(0xFF3A1C3A),
      darkBottom: Color(0xFF1A1632),
      lightColors: [Color(0xFF97BEEB), Color(0xFFB1E9EA), Color(0xFFC6B1EF), Color(0xFFEFB7DC)],
      darkColors: [Color(0xFF3A1C3A), Color(0xFF24193C), Color(0xFF392E3E), Color(0xFF1A1632)],
    ),
    WallpaperTintPreset(
      id: 'lavender',
      label: 'شفق',
      lightTop: Color(0xFF8ADBF2),
      lightBottom: Color(0xFFE39FEA),
      darkTop: Color(0xFF111236),
      darkBottom: Color(0xFF3B315D),
      lightColors: [Color(0xFF8ADBF2), Color(0xFF888DEC), Color(0xFFE39FEA), Color(0xFF679CED)],
      darkColors: [Color(0xFF111236), Color(0xFF14424F), Color(0xFF0B2334), Color(0xFF3B315D)],
    ),
    WallpaperTintPreset(
      id: 'amber',
      label: 'بهاری',
      lightTop: Color(0xFFDCEB92),
      lightBottom: Color(0xFF85D685),
      darkTop: Color(0xFF2D4836),
      darkBottom: Color(0xFF103231),
      lightColors: [Color(0xFFDCEB92), Color(0xFF8FE1D6), Color(0xFF67A3F2), Color(0xFF85D685)],
      darkColors: [Color(0xFF2D4836), Color(0xFF172B19), Color(0xFF364331), Color(0xFF103231)],
    ),
    WallpaperTintPreset(
      id: 'sunset',
      label: 'غروب گرم',
      lightTop: Color(0xFFEAA36E),
      lightBottom: Color(0xFFF29EBF),
      darkTop: Color(0xFF2C211B),
      darkBottom: Color(0xFF3B2D36),
      lightColors: [Color(0xFFEAA36E), Color(0xFFF0E486), Color(0xFFF29EBF), Color(0xFFE8C06E)],
      darkColors: [Color(0xFF2C211B), Color(0xFF44332A), Color(0xFF22191F), Color(0xFF3B2D36)],
    ),
    WallpaperTintPreset(
      id: 'peach',
      label: 'شکوفه',
      lightTop: Color(0xFFFFC3B2),
      lightBottom: Color(0xFFF8CECE),
      darkTop: Color(0xFF1C2731),
      darkBottom: Color(0xFF1B1B21),
      lightColors: [Color(0xFFFFC3B2), Color(0xFFE2C0FF), Color(0xFFFFE7B2), Color(0xFFF8CECE)],
      darkColors: [Color(0xFF1C2731), Color(0xFF1A1C25), Color(0xFF27303B), Color(0xFF1B1B21)],
    ),
    WallpaperTintPreset(
      id: 'blue_solid',
      label: 'آبی ملایم',
      lightTop: Color(0xFFD3DFEA),
      lightBottom: Color(0xFFA5C5DB),
      darkTop: Color(0xFF1D2D3C),
      darkBottom: Color(0xFF111B26),
    ),
    WallpaperTintPreset(
      id: 'green_solid',
      label: 'سبز ملایم',
      lightTop: Color(0xFFD2E3A9),
      lightBottom: Color(0xFFA4D48E),
      darkTop: Color(0xFF1F361F),
      darkBottom: Color(0xFF131F15),
    ),
    WallpaperTintPreset(
      id: 'violet_solid',
      label: 'بنفش ملایم',
      lightTop: Color(0xFFDAC2ED),
      lightBottom: Color(0xFFD3A5E7),
      darkTop: Color(0xFF3C2E43),
      darkBottom: Color(0xFF291C2E),
    ),
  ];

  static WallpaperTintPreset wallpaperTintById(String id) {
    return wallpaperTints.firstWhere((e) => e.id == id, orElse: () => wallpaperTints.first);
  }

  static const List<Color> senderColorsLight = [
    Color(0xFFCC3333),
    Color(0xFFC25900),
    Color(0xFF7B3FA0),
    Color(0xFF217A36),
    Color(0xFF0E7C7B),
    Color(0xFF1D65C1),
    Color(0xFFB83280),
  ];

  static const List<Color> senderColorsDark = [
    Color(0xFFFF6B6B),
    Color(0xFFFFA94D),
    Color(0xFFC084FC),
    Color(0xFF51CF66),
    Color(0xFF38D9A9),
    Color(0xFF60A5FA),
    Color(0xFFF472B6),
  ];

  static AccentPreset accentById(String id) {
    return accents.firstWhere((e) => e.id == id, orElse: () => accents.first);
  }

  static WallpaperPreset wallpaperById(String id) {
    final mappedId = switch (id) {
      'none' || 'midnight' => 'none',
      'tg-astronaut-cats' || 'tg-doodles' || 'doodles' || 'default' || 'topography' => 'tg-astronaut-cats',
      'tg-cats' => 'tg-cats',
      'tg-games' => 'tg-games',
      'tg-magic' => 'tg-magic',
      'tg-space' || 'cosmos' || 'tg-stars' => 'tg-space',
      _ => 'tg-astronaut-cats',
    };
    return wallpapers.firstWhere((e) => e.id == mappedId, orElse: () => wallpapers[1]);
  }

  static Color mixHex(Color primary, Color neutral, double keepRatio) {
    return Color.lerp(neutral, primary, keepRatio.clamp(0.0, 1.0)) ?? primary;
  }

  static Color resolveAccent({
    required String accentId,
    required bool isDark,
    required AccentIntensity intensity,
  }) {
    final preset = accentById(accentId);
    final base = isDark ? preset.darkColor : preset.color;
    final neutral = isDark ? const Color(0xFF9CA3AF) : const Color(0xFFFFFFFF);
    final keep = switch (intensity) {
      AccentIntensity.low => 0.64,
      AccentIntensity.medium => 0.78,
      AccentIntensity.high => 1.0,
    };
    return mixHex(base, neutral, keep);
  }

  static Color darken(Color color, [double amount = 0.12]) {
    final hsl = HSLColor.fromColor(color);
    final lightness = (hsl.lightness - amount).clamp(0.0, 1.0);
    return hsl.withLightness(lightness).toColor();
  }

  static Color lighten(Color color, [double amount = 0.12]) {
    final hsl = HSLColor.fromColor(color);
    final lightness = (hsl.lightness + amount).clamp(0.0, 1.0);
    return hsl.withLightness(lightness).toColor();
  }

  static Color senderColor(BuildContext context, String userId) {
    final palette = Theme.of(context).brightness == Brightness.dark ? senderColorsDark : senderColorsLight;
    var hash = 0;
    for (var i = 0; i < userId.length; i++) {
      hash = (hash * 31 + userId.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return palette[hash % palette.length];
  }

  static NovaColors buildNovaColors({
    required bool isDark,
    required String accentId,
    required AccentIntensity accentIntensity,
    required bool ultraDark,
    required bool blurEffect,
    required bool visualEffects,
  }) {
    final accent = resolveAccent(
      accentId: accentId,
      isDark: isDark,
      intensity: accentIntensity,
    );
    final accentSoft = accent.withValues(alpha: isDark ? 0.18 : 0.12);
    final accentBorder = accent.withValues(alpha: isDark ? 0.36 : 0.28);

    if (!isDark) {
      return NovaColors(
        isDark: false,
        ultraDark: false,
        blurEffect: blurEffect,
        visualEffects: visualEffects,
        accentIntensity: accentIntensity,
        accent: accent,
        accentSoft: accentSoft,
        accentBorder: accentBorder,
        bgPrimary: const Color(0xFFFFFFFF),
        bgSecondary: const Color(0xFFF9FAFB),
        bgTertiary: const Color(0xFFF3F4F6),
        borderPrimary: const Color(0xFFF3F4F6),
        borderSecondary: const Color(0xFFE5E7EB),
        textPrimary: const Color(0xFF111827),
        textSecondary: const Color(0xFF6B7280),
        textTertiary: const Color(0xFF9CA3AF),
        incomingBubble: const Color(0xFFFFFFFF),
        inputBg: const Color(0xFFF3F4F6),
        glassSurface: blurEffect ? const Color(0xE0F9FAFB) : const Color(0xFFFCFCFD),
        glassElevated: blurEffect ? const Color(0xD8FFFFFF) : const Color(0xFFFFFFFF),
        glassBorder: const Color(0x22000000),
      );
    }

    if (ultraDark) {
      return NovaColors(
        isDark: true,
        ultraDark: true,
        blurEffect: blurEffect,
        visualEffects: visualEffects,
        accentIntensity: accentIntensity,
        accent: accent,
        accentSoft: accentSoft,
        accentBorder: accentBorder,
        bgPrimary: const Color(0xFF000000),
        bgSecondary: const Color(0xFF141414),
        bgTertiary: const Color(0xFF1F1F1F),
        borderPrimary: const Color(0xFF2A2A2A),
        borderSecondary: const Color(0xFF363636),
        textPrimary: const Color(0xFFF3F4F6),
        textSecondary: const Color(0xFFD1D5DB),
        textTertiary: const Color(0xFF9CA3AF),
        incomingBubble: const Color(0xFF1B1B1B),
        inputBg: const Color(0xFF1B1B1B),
        glassSurface: blurEffect ? const Color(0xD9101012) : const Color(0xFF141414),
        glassElevated: blurEffect ? const Color(0xE618181B) : const Color(0xFF1C1C1F),
        glassBorder: const Color(0x28FFFFFF),
      );
    }

    return NovaColors(
      isDark: true,
      ultraDark: false,
      blurEffect: blurEffect,
      visualEffects: visualEffects,
      accentIntensity: accentIntensity,
      accent: accent,
      accentSoft: accentSoft,
      accentBorder: accentBorder,
      bgPrimary: const Color(0xFF1B1D21),
      bgSecondary: const Color(0xFF22252B),
      bgTertiary: const Color(0xFF2A2E35),
      borderPrimary: const Color(0xFF313741),
      borderSecondary: const Color(0xFF3B4350),
      textPrimary: const Color(0xFFF3F4F6),
      textSecondary: const Color(0xFFD1D5DB),
      textTertiary: const Color(0xFF9CA3AF),
      incomingBubble: const Color(0xFF2D323C),
      inputBg: const Color(0xFF2D323C),
      glassSurface: blurEffect ? const Color(0xD91E2025) : const Color(0xFF22252B),
      glassElevated: blurEffect ? const Color(0xE6262930) : const Color(0xFF2A2E35),
      glassBorder: const Color(0x24FFFFFF),
    );
  }

  static ThemeData buildThemeData({
    required bool isDark,
    required String accentId,
    required AccentIntensity accentIntensity,
    required bool ultraDark,
    required bool blurEffect,
    required bool visualEffects,
  }) {
    final nova = buildNovaColors(
      isDark: isDark,
      accentId: accentId,
      accentIntensity: accentIntensity,
      ultraDark: ultraDark,
      blurEffect: blurEffect,
      visualEffects: visualEffects,
    );

    final baseScheme = ColorScheme.fromSeed(
      seedColor: nova.accent,
      brightness: isDark ? Brightness.dark : Brightness.light,
      surface: nova.bgPrimary,
      primary: nova.accent,
    );

    final colorScheme = baseScheme.copyWith(
      primary: nova.accent,
      onPrimary: Colors.white,
      surface: nova.bgPrimary,
      surfaceContainerLowest: nova.bgPrimary,
      surfaceContainerLow: nova.bgSecondary,
      surfaceContainer: nova.bgSecondary,
      surfaceContainerHigh: nova.bgTertiary,
      surfaceContainerHighest: nova.bgTertiary,
      onSurface: nova.textPrimary,
      onSurfaceVariant: nova.textSecondary,
      outline: nova.borderSecondary,
      outlineVariant: nova.borderPrimary,
      error: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: nova.bgPrimary,
      fontFamily: 'Nunito',
      fontFamilyFallback: const ['Vazir', 'sans-serif'],
      splashFactory: InkRipple.splashFactory,
      splashColor: nova.textPrimary.withValues(alpha: isDark ? 0.12 : 0.07),
      highlightColor: nova.textPrimary.withValues(alpha: isDark ? 0.06 : 0.04),
      dividerColor: nova.borderPrimary,
      dividerTheme: DividerThemeData(
        color: nova.borderPrimary,
        thickness: 0.7,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: nova.glassSurface,
        foregroundColor: nova.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: nova.bgSecondary,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: nova.bgSecondary,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      extensions: [nova],
    );
  }

  static NovaColors of(BuildContext context) {
    final ext = Theme.of(context).extension<NovaColors>();
    if (ext != null) return ext;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return buildNovaColors(
      isDark: dark,
      accentId: 'blue',
      accentIntensity: AccentIntensity.high,
      ultraDark: true,
      blurEffect: true,
      visualEffects: true,
    );
  }

  static Color bgPrimary(BuildContext context) => of(context).bgPrimary;
  static Color bgSecondary(BuildContext context) => of(context).bgSecondary;
  static Color bgTertiary(BuildContext context) => of(context).bgTertiary;
  static Color glassBar(BuildContext context) => of(context).glassSurface;
  static Color border(BuildContext context) => of(context).borderSecondary;
  static Color textPrimary(BuildContext context) => of(context).textPrimary;
  static Color textSecondary(BuildContext context) => of(context).textSecondary;
  static Color textTertiary(BuildContext context) => of(context).textTertiary;
  static Color incomingBubble(BuildContext context) => of(context).incomingBubble;
  static Color danger(BuildContext context) => const Color(0xFFE53935);
  static Color success(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
}

class NovaBouncingScrollPhysics extends BouncingScrollPhysics {
  const NovaBouncingScrollPhysics({
    super.decelerationRate = ScrollDecelerationRate.normal,
    super.parent,
  });

  @override
  NovaBouncingScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return NovaBouncingScrollPhysics(
      parent: buildParent(ancestor),
      decelerationRate: decelerationRate,
    );
  }

  @override
  double frictionFactor(double overscrollFraction) {
    final clamped = overscrollFraction.clamp(0.0, 1.0);
    return 0.24 * math.pow(1.0 - clamped, 2);
  }
}
