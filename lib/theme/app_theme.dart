import 'package:cupertino_ui/cupertino_ui.dart';

enum AppThemeMode { system, light, dark }

class AccentPreset {
  final String id;
  final String label;
  final Color color;
  final Color darkColor;

  const AccentPreset({
    required this.id,
    required this.label,
    required this.color,
    required this.darkColor,
  });
}

class WallpaperPreset {
  final String id;
  final String label;
  final List<Color> lightColors;
  final List<Color> darkColors;

  const WallpaperPreset({
    required this.id,
    required this.label,
    required this.lightColors,
    required this.darkColors,
  });
}

class AppPalette {
  static const List<AccentPreset> accents = [
    AccentPreset(
      id: 'blue',
      label: 'آبی کلاسیک',
      color: Color(0xFF007AFF),
      darkColor: Color(0xFF0A84FF),
    ),
    AccentPreset(
      id: 'indigo',
      label: 'نیلی',
      color: Color(0xFF5856D6),
      darkColor: Color(0xFF5E5CE6),
    ),
    AccentPreset(
      id: 'teal',
      label: 'فیروزه‌ای',
      color: Color(0xFF00A896),
      darkColor: Color(0xFF32D7C0),
    ),
    AccentPreset(
      id: 'green',
      label: 'سبز',
      color: Color(0xFF34C759),
      darkColor: Color(0xFF30D158),
    ),
    AccentPreset(
      id: 'orange',
      label: 'نارنجی',
      color: Color(0xFFFF9500),
      darkColor: Color(0xFFFF9F0A),
    ),
    AccentPreset(
      id: 'pink',
      label: 'صورتی',
      color: Color(0xFFFF2D55),
      darkColor: Color(0xFFFF375F),
    ),
  ];

  static const List<WallpaperPreset> wallpapers = [
    WallpaperPreset(
      id: 'default',
      label: 'پیش‌فرض',
      lightColors: [Color(0xFFF2F2F7), Color(0xFFE9EDF5)],
      darkColors: [Color(0xFF0B0D12), Color(0xFF121620)],
    ),
    WallpaperPreset(
      id: 'ocean',
      label: 'اقیانوس',
      lightColors: [Color(0xFFE3F2FD), Color(0xFFEDE7F6)],
      darkColors: [Color(0xFF0A192F), Color(0xFF112240)],
    ),
    WallpaperPreset(
      id: 'mint',
      label: 'نعنایی',
      lightColors: [Color(0xFFE8F5E9), Color(0xFFE0F7FA)],
      darkColors: [Color(0xFF0D1F1A), Color(0xFF102A27)],
    ),
    WallpaperPreset(
      id: 'sunset',
      label: 'غروب',
      lightColors: [Color(0xFFFFF3E0), Color(0xFFFCE4EC)],
      darkColors: [Color(0xFF21131B), Color(0xFF181226)],
    ),
    WallpaperPreset(
      id: 'midnight',
      label: 'تیره خالص',
      lightColors: [Color(0xFFF5F5F7), Color(0xFFE5E5EA)],
      darkColors: [Color(0xFF000000), Color(0xFF0C0C0E)],
    ),
  ];

  static AccentPreset accentById(String id) {
    return accents.firstWhere((e) => e.id == id, orElse: () => accents.first);
  }

  static WallpaperPreset wallpaperById(String id) {
    return wallpapers.firstWhere((e) => e.id == id, orElse: () => wallpapers.first);
  }

  static Color darken(Color color, [double amount = 0.12]) {
    final hsl = HSLColor.fromColor(color);
    final lightness = (hsl.lightness - amount).clamp(0.0, 1.0);
    return hsl.withLightness(lightness).toColor();
  }

  static Color bgPrimary(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0xFF000000)
        : const Color(0xFFF2F2F7);
  }

  static Color bgSecondary(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0xFF1C1C1E)
        : const Color(0xFFFFFFFF);
  }

  static Color bgTertiary(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFE5E5EA);
  }

  static Color glassBar(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0xD9161618)
        : const Color(0xD9F9F9FB);
  }

  static Color border(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0x33FFFFFF)
        : const Color(0x1F000000);
  }

  static Color textPrimary(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);
  }

  static Color textSecondary(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0xFF98989F)
        : const Color(0xFF6C6C70);
  }

  static Color textTertiary(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0xFF636366)
        : const Color(0xFF8E8E93);
  }

  static Color incomingBubble(BuildContext context) {
    return CupertinoTheme.brightnessOf(context) == Brightness.dark
        ? const Color(0xFF1F1F24)
        : const Color(0xFFFFFFFF);
  }

  static Color danger(BuildContext context) {
    return CupertinoColors.destructiveRed.resolveFrom(context);
  }

  static Color success(BuildContext context) {
    return CupertinoColors.activeGreen.resolveFrom(context);
  }
}
