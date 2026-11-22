import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/chat_wallpaper_layer.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import '../widgets/telegram_icons.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _pushSubPage(Widget page) {
    final state = AppScope.read(context);
    Navigator.of(context, rootNavigator: true).push(
      novaPageRoute(
        visualEffects: state.visualEffects,
        builder: (_) => page,
      ),
    );
  }

  void _showServerUrlDialog() {
    final state = AppScope.read(context);
    final ctrl = TextEditingController(text: state.api.baseUrl);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('آدرس سرور'),
        content: TextField(
          controller: ctrl,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            hintText: 'https://novaroom.ir',
            filled: true,
            fillColor: AppPalette.of(context).inputBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
          FilledButton(
            onPressed: () async {
              await state.setServerBaseUrl(ctrl.text);
              if (ctx.mounted) Navigator.of(ctx).pop();
              state.showToast('آدرس سرور ذخیره شد', type: 'success');
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;
    final headerTop = pad.top + (hasMusic ? 60.0 : 8.0);
    final user = state.currentUser;
    final hasDeletion = user?.deletionScheduledFor != null;

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(16, headerTop + 66, 16, 108 + pad.bottom),
            children: [
              _tgIsland(
                nova,
                children: [
                  _tgRow(
                    nova,
                    iconWidget: const TgSettingsChatIcon(size: 24, color: Colors.white),
                    iconBg: const Color(0xFFF09F1B),
                    iconBgBottom: const Color(0xFFE18A11),
                    title: 'تنظیمات گفتگو و ظاهر',
                    subtitle: 'پس‌زمینه، تم‌ها، اندازه متن و حباب پیام',
                    onTap: () => _pushSubPage(const _ThemeSettingsPage()),
                  ),
                  _tgRow(
                    nova,
                    iconWidget: const TgSettingsPrivacyIcon(size: 24, color: Colors.white),
                    iconBg: const Color(0xFF55CA47),
                    iconBgBottom: const Color(0xFF27B434),
                    title: 'حریم خصوصی و امنیت',
                    subtitle: 'رمز عبور، کلمات بازیابی و نمایش پروفایل',
                    dotColor: hasDeletion ? const Color(0xFFEF4444) : null,
                    onTap: () => _pushSubPage(const _PrivacyPage()),
                  ),
                  _tgRow(
                    nova,
                    iconWidget: const TgSettingsSoundsIcon(size: 24, color: Colors.white),
                    iconBg: const Color(0xFFF45255),
                    iconBgBottom: const Color(0xFFDF3955),
                    title: 'اعلان‌ها و صداها',
                    subtitle: 'پیام‌ها، شطرنج، صدا و اعلان هوشمند',
                    onTap: () => _pushSubPage(const _NotificationsPage()),
                  ),
                  _tgRow(
                    nova,
                    iconWidget: const TgSettingsDataIcon(size: 24, color: Colors.white),
                    iconBg: const Color(0xFF4F85F6),
                    iconBgBottom: const Color(0xFF3568E8),
                    title: 'داده‌ها و ذخیره‌سازی',
                    subtitle: 'حافظه پنهان و دانلود خودکار رسانه',
                    onTap: () => _pushSubPage(const _DataStoragePage()),
                  ),
                  _tgRow(
                    nova,
                    iconWidget: const TgSettingsDevicesIcon(size: 24, color: Colors.white),
                    iconBg: const Color(0xFF32C0CE),
                    iconBgBottom: const Color(0xFF1D9CC6),
                    title: 'دستگاه‌ها',
                    subtitle: 'نشست‌های فعال و گزارش ورود',
                    dotColor: state.hasUnseenLoginLogs ? nova.accent : null,
                    onTap: () => _pushSubPage(const _DevicesPage()),
                  ),
                ],
              ),
              if (!kReleaseMode) ...[
                const SizedBox(height: 16),
                _tgIsland(
                  nova,
                  children: [
                    _tgRow(
                      nova,
                      iconWidget: const TgSettingsFeaturesIcon(size: 24, color: Colors.white),
                      iconBg: const Color(0xFF1CA5ED),
                      iconBgBottom: const Color(0xFF1488E1),
                      title: 'آدرس سرور',
                      subtitle: state.api.baseUrl,
                      onTap: _showServerUrlDialog,
                    ),
                  ],
                ),
              ],
            ],
          ),
          Positioned(
            top: headerTop,
            left: 12,
            right: 12,
            child: const Center(
              child: NovaTitlePill(
                title: 'تنظیمات',
                fontSize: 16.5,
                padding: EdgeInsets.symmetric(horizontal: 22, vertical: 11),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _tgIsland(NovaColors nova, {required List<Widget> children}) {
  return Material(
    color: nova.bgSecondary,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(26),
      side: BorderSide(color: nova.borderPrimary, width: 0.7),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

Widget _tgDivider(NovaColors nova) {
  return Divider(height: 0.7, thickness: 0.7, indent: 60, color: nova.borderPrimary);
}

Widget _tgSectionHeader(NovaColors nova, String title, {String? trailing}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: nova.accent,
          ),
        ),
        if (trailing != null && trailing.isNotEmpty)
          Text(
            trailing,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: nova.accent,
            ),
          ),
      ],
    ),
  );
}

Widget _tgSectionFooter(NovaColors nova, String text) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        height: 1.5,
        color: nova.textSecondary,
      ),
    ),
  );
}

Widget _tgHeroHeader(
  NovaColors nova, {
  required Widget badge,
  required String subtitle,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Column(
      children: [
        badge,
        const SizedBox(height: 12),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            color: nova.textSecondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ],
    ),
  );
}

Widget _tgSwitchRow(
  NovaColors nova, {
  required String title,
  String? subtitle,
  required bool value,
  required ValueChanged<bool>? onChanged,
  IconData? icon,
  Widget? iconWidget,
  Color? iconBg,
  Color? iconBgBottom,
}) {
  final enabled = onChanged != null;
  return InkWell(
    onTap: enabled ? () => onChanged(!value) : null,
    splashColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.12 : 0.07),
    highlightColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.06 : 0.04),
    child: AnimatedOpacity(
      duration: MotionCurves.fast,
      opacity: enabled ? 1.0 : 0.45,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        child: Row(
          children: [
            if (icon != null || iconWidget != null) ...[
              SettingsIconBadge(
                icon: icon,
                backgroundColor: iconBg ?? nova.accent,
                gradientBottomColor: iconBgBottom,
                size: 28,
                borderRadius: 10,
                child: iconWidget,
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: nova.textPrimary,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: nova.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Switch.adaptive(
              value: value,
              activeTrackColor: nova.accent,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    ),
  );
}

Future<bool> _showTgConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  Color? confirmColor,
}) async {
  final nova = AppPalette.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: nova.bgSecondary,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: nova.borderPrimary, width: 0.7),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: nova.textPrimary,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: TextStyle(
                  color: nova.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  NovaTapButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    borderRadius: BorderRadius.circular(999),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text(
                      'انصراف',
                      style: TextStyle(
                        color: nova.accent,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  NovaTapButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    color: confirmColor ?? nova.accent,
                    borderRadius: BorderRadius.circular(999),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    child: Text(
                      confirmLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return result == true;
}

Widget _tgRow(
  NovaColors nova, {
  IconData? icon,
  Widget? iconWidget,
  Color? iconBg,
  Color? iconBgBottom,
  required String title,
  String? subtitle,
  Color? dotColor,
  Color? titleColor,
  Widget? trailing,
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    splashColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.12 : 0.07),
    highlightColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.06 : 0.04),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          if (icon != null || iconWidget != null) ...[
            SettingsIconBadge(
              icon: icon,
              backgroundColor: iconBg ?? nova.accent,
              gradientBottomColor: iconBgBottom,
              size: 28,
              borderRadius: 10,
              child: iconWidget,
            ),
            const SizedBox(width: 16),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: titleColor ?? nova.textPrimary,
                  ),
                ),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: nova.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (dotColor != null)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
          if (trailing != null) ...[
            if (dotColor != null) const SizedBox(width: 8),
            trailing,
          ],
        ],
      ),
    ),
  );
}

class _SettingsSubScaffold extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  const _SettingsSubScaffold({
    required this.title,
    this.trailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: ScreenTransitionWrapper(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: NovaSubpageHeader(
                  title: title,
                  trailing: trailing,
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 10, 16, pad.bottom + 28),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemePresetSpec {
  final String id;
  final String label;
  final AppThemeMode mode;
  final bool ultraDark;
  final String accentId;
  final String tintId;

  const _ThemePresetSpec({
    required this.id,
    required this.label,
    required this.mode,
    required this.ultraDark,
    required this.accentId,
    required this.tintId,
  });
}

class _ThemeSettingsPage extends StatelessWidget {
  const _ThemeSettingsPage();

  static const List<_ThemePresetSpec> _lightThemePresets = [
    _ThemePresetSpec(
      id: 'classic',
      label: 'کلاسیک',
      mode: AppThemeMode.light,
      ultraDark: false,
      accentId: 'blue',
      tintId: 'telegram',
    ),
    _ThemePresetSpec(
      id: 'day_ocean',
      label: 'روز آبی',
      mode: AppThemeMode.light,
      ultraDark: false,
      accentId: 'cyan',
      tintId: 'ocean',
    ),
    _ThemePresetSpec(
      id: 'spring',
      label: 'بهاری',
      mode: AppThemeMode.light,
      ultraDark: false,
      accentId: 'green',
      tintId: 'amber',
    ),
    _ThemePresetSpec(
      id: 'rose',
      label: 'شکوفه',
      mode: AppThemeMode.light,
      ultraDark: false,
      accentId: 'pink',
      tintId: 'rose',
    ),
    _ThemePresetSpec(
      id: 'sunset',
      label: 'غروب گرم',
      mode: AppThemeMode.light,
      ultraDark: false,
      accentId: 'orange',
      tintId: 'sunset',
    ),
    _ThemePresetSpec(
      id: 'aurora_day',
      label: 'شفق',
      mode: AppThemeMode.light,
      ultraDark: false,
      accentId: 'purple',
      tintId: 'lavender',
    ),
  ];

  static const List<_ThemePresetSpec> _darkThemePresets = [
    _ThemePresetSpec(
      id: 'night_slate',
      label: 'تاریک شیک',
      mode: AppThemeMode.dark,
      ultraDark: false,
      accentId: 'blue',
      tintId: 'ocean',
    ),
    _ThemePresetSpec(
      id: 'midnight',
      label: 'نیمه‌شب',
      mode: AppThemeMode.dark,
      ultraDark: true,
      accentId: 'purple',
      tintId: 'theme',
    ),
    _ThemePresetSpec(
      id: 'night_classic',
      label: 'اقیانوس شب',
      mode: AppThemeMode.dark,
      ultraDark: false,
      accentId: 'cyan',
      tintId: 'telegram',
    ),
    _ThemePresetSpec(
      id: 'emerald',
      label: 'زمردی',
      mode: AppThemeMode.dark,
      ultraDark: false,
      accentId: 'teal',
      tintId: 'emerald',
    ),
    _ThemePresetSpec(
      id: 'lavender',
      label: 'شفق شب',
      mode: AppThemeMode.dark,
      ultraDark: true,
      accentId: 'rose',
      tintId: 'lavender',
    ),
    _ThemePresetSpec(
      id: 'espresso',
      label: 'اسپرسو',
      mode: AppThemeMode.dark,
      ultraDark: false,
      accentId: 'amber',
      tintId: 'sunset',
    ),
  ];

  bool _isPresetActive(AppState state, _ThemePresetSpec preset, bool effectiveDark) {
    final modeMatches = effectiveDark
        ? (preset.mode == AppThemeMode.dark && state.ultraDarkMode == preset.ultraDark)
        : (preset.mode == AppThemeMode.light);
    return modeMatches &&
        state.accentId == preset.accentId &&
        state.wallpaperTintId == preset.tintId;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final effectiveDark = Theme.of(context).brightness == Brightness.dark;
    final wpLabel = AppPalette.wallpaperById(state.wallpaperId).label;
    final tintLabel = AppPalette.wallpaperTintById(state.wallpaperTintId).label;
    final visiblePresets = effectiveDark ? _darkThemePresets : _lightThemePresets;

    return _SettingsSubScaffold(
      title: 'تنظیمات گفتگو و ظاهر',
      children: [
        _tgSectionHeader(
          nova,
          'اندازه متن پیام‌ها',
          trailing: toPersianDigits(state.messageFontSize.round()),
        ),
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Text(
                    'آ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: nova.textSecondary,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: state.messageFontSize,
                      min: 12,
                      max: 22,
                      divisions: 10,
                      activeColor: nova.accent,
                      onChanged: (v) => state.setMessageFontSize(v),
                    ),
                  ),
                  Text(
                    'آ',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: nova.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
              child: _ChatAppearancePreviewBox(
                fontSize: state.messageFontSize,
                bubbleRadius: state.messageBubbleRadius,
                wallpaperId: state.wallpaperId,
                wallpaperIntensity: state.wallpaperIntensity,
                wallpaperScale: state.wallpaperScale,
                wallpaperTintId: state.wallpaperTintId,
                wallpaperBlur: state.wallpaperBlur,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(nova, 'ظاهر و پس‌زمینه'),
        _tgIsland(
          nova,
          children: [
            _tgRow(
              nova,
              iconWidget: const TgWallpaperGlyphIcon(size: 18, color: Colors.white),
              iconBg: const Color(0xFF4F85F6),
              iconBgBottom: const Color(0xFF3568E8),
              title: 'تغییر پس‌زمینه گفتگو',
              subtitle: '$wpLabel، $tintLabel',
              onTap: () {
                Navigator.of(context).push(
                  novaPageRoute(
                    visualEffects: state.visualEffects,
                    builder: (_) => const _WallpaperPickerPage(),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: nova.bgTertiary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    _modeSegment(
                      nova,
                      label: 'خودکار',
                      icon: Icons.brightness_auto_rounded,
                      selected: state.themeMode == AppThemeMode.system,
                      onTap: () => state.setThemeMode(AppThemeMode.system),
                    ),
                    _modeSegment(
                      nova,
                      label: 'روشن',
                      icon: Icons.light_mode_rounded,
                      selected: state.themeMode == AppThemeMode.light,
                      onTap: () => state.setThemeMode(AppThemeMode.light),
                    ),
                    _modeSegment(
                      nova,
                      label: 'تاریک',
                      icon: Icons.dark_mode_rounded,
                      selected: state.themeMode == AppThemeMode.dark,
                      onTap: () => state.setThemeMode(AppThemeMode.dark),
                    ),
                  ],
                ),
              ),
            ),
            if (effectiveDark)
              _tgSwitchRow(
                nova,
                iconWidget: const TgMoonGlyphIcon(size: 18, color: Colors.white),
                iconBg: const Color(0xFF334155),
                iconBgBottom: const Color(0xFF0F172A),
                title: 'حالت فوق تاریک',
                subtitle: 'پس‌زمینه کاملاً مشکی',
                value: state.ultraDarkMode,
                onChanged: (v) => state.setUltraDarkMode(v),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(nova, effectiveDark ? 'تم‌های تاریک' : 'تم‌های روشن'),
        _tgIsland(
          nova,
          children: [
            SizedBox(
              height: 146,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                itemCount: visiblePresets.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (ctx, i) {
                  final preset = visiblePresets[i];
                  final selected = _isPresetActive(state, preset, effectiveDark);
                  final isPresetDark = preset.mode == AppThemeMode.dark;
                  final previewNova = AppPalette.buildNovaColors(
                    isDark: isPresetDark,
                    accentId: preset.accentId,
                    accentIntensity: state.accentIntensity,
                    ultraDark: preset.ultraDark,
                    blurEffect: state.blurEffect,
                    visualEffects: state.visualEffects,
                  );
                  final tint = AppPalette.wallpaperTintById(preset.tintId);
                  final bgTop = isPresetDark ? tint.darkTop : tint.lightTop;
                  final bgBottom = isPresetDark ? tint.darkBottom : tint.lightBottom;

                  return NovaTapButton(
                    onPressed: () => state.applyThemePreset(
                      mode: state.themeMode == AppThemeMode.system ? AppThemeMode.system : preset.mode,
                      ultraDark: preset.ultraDark,
                      accent: preset.accentId,
                      tint: preset.tintId,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    child: AnimatedContainer(
                      duration: MotionCurves.fast,
                      width: 86,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? previewNova.accent : nova.borderSecondary,
                          width: selected ? 2.2 : 0.8,
                        ),
                        gradient: tint.id == 'theme'
                            ? null
                            : LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [bgTop, bgBottom],
                              ),
                        color: tint.id == 'theme' ? previewNova.bgPrimary : null,
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: previewNova.accent,
                                  shape: BoxShape.circle,
                                ),
                                child: selected
                                    ? const Icon(Icons.check_rounded, size: 10, color: Colors.white)
                                    : null,
                              ),
                              Container(
                                width: 28,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: previewNova.textPrimary.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Container(
                              width: 48,
                              height: 16,
                              decoration: BoxDecoration(
                                color: previewNova.incomingBubble,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Container(
                              width: 52,
                              height: 16,
                              decoration: BoxDecoration(
                                color: previewNova.accent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            decoration: BoxDecoration(
                              color: previewNova.bgSecondary.withValues(alpha: 0.88),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              preset.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                color: previewNova.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: AppPalette.accents.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (ctx, i) {
                    final preset = AppPalette.accents[i];
                    final selected = state.accentId == preset.id;
                    final c = AppPalette.resolveAccent(
                      accentId: preset.id,
                      isDark: nova.isDark,
                      intensity: state.accentIntensity,
                    );
                    return GestureDetector(
                      onTap: () => state.setAccentId(preset.id),
                      child: AnimatedContainer(
                        duration: MotionCurves.fast,
                        width: 40,
                        height: 40,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? c : Colors.transparent,
                            width: 2.2,
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                          ),
                          child: selected
                              ? const Icon(Icons.check_rounded, color: Colors.white, size: 17)
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: nova.bgTertiary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    _intensityPill(nova, 'کم', AccentIntensity.low, state.accentIntensity, state.setAccentIntensity),
                    _intensityPill(nova, 'متوسط', AccentIntensity.medium, state.accentIntensity, state.setAccentIntensity),
                    _intensityPill(nova, 'زیاد', AccentIntensity.high, state.accentIntensity, state.setAccentIntensity),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(
          nova,
          'انحنای گوشه پیام‌ها',
          trailing: toPersianDigits(state.messageBubbleRadius.round()),
        ),
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Text('تیز', style: TextStyle(fontSize: 12, color: nova.textSecondary)),
                  Expanded(
                    child: Slider(
                      value: state.messageBubbleRadius,
                      min: 6,
                      max: 22,
                      divisions: 16,
                      activeColor: nova.accent,
                      onChanged: (v) => state.setMessageBubbleRadius(v),
                    ),
                  ),
                  Text('گرد', style: TextStyle(fontSize: 12, color: nova.textSecondary)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(nova, 'نمای فهرست گفتگوها'),
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: _chatListModeCard(
                      nova,
                      title: 'دو خطی',
                      threeLines: false,
                      selected: !state.chatListThreeLines,
                      onTap: () => state.setChatListThreeLines(false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _chatListModeCard(
                      nova,
                      title: 'سه خطی',
                      threeLines: true,
                      selected: state.chatListThreeLines,
                      onTap: () => state.setChatListThreeLines(true),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(nova, 'رفتار گفتگو'),
        _tgIsland(
          nova,
          children: [
            _tgSwitchRow(
              nova,
              iconWidget: const TgEnterGlyphIcon(size: 18, color: Colors.white),
              iconBg: const Color(0xFF55CA47),
              iconBgBottom: const Color(0xFF27B434),
              title: 'ارسال پیام با کلید Enter',
              subtitle: 'ارسال مستقیم هنگام زدن Enter در صفحه‌کلید',
              value: state.sendByEnter,
              onChanged: (v) => state.setSendByEnter(v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _modeSegment(
    NovaColors nova, {
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: NovaTapButton(
        onPressed: onTap,
        borderRadius: BorderRadius.circular(999),
        padding: const EdgeInsets.symmetric(vertical: 9),
        color: selected ? nova.bgSecondary : Colors.transparent,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? nova.accent : nova.textSecondary),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? nova.accent : nova.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chatListModeCard(
    NovaColors nova, {
    required String title,
    required bool threeLines,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return NovaTapButton(
      onPressed: onTap,
      borderRadius: BorderRadius.circular(18),
      color: nova.bgTertiary,
      child: AnimatedContainer(
        duration: MotionCurves.fast,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? nova.accent : nova.borderPrimary,
            width: selected ? 2 : 0.8,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: nova.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: TgMainTabsUserIcon(size: 16, color: nova.accent)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 54,
                        height: 6,
                        decoration: BoxDecoration(
                          color: nova.textPrimary.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        width: double.infinity,
                        height: 5,
                        decoration: BoxDecoration(
                          color: nova.textSecondary.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      if (threeLines) ...[
                        const SizedBox(height: 4),
                        Container(
                          width: 44,
                          height: 5,
                          decoration: BoxDecoration(
                            color: nova.textSecondary.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(Icons.check_circle_rounded, size: 15, color: nova.accent),
                  const SizedBox(width: 4),
                ],
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? nova.accent : nova.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _intensityPill(
    NovaColors nova,
    String label,
    AccentIntensity val,
    AccentIntensity current,
    Future<void> Function(AccentIntensity) onSelect,
  ) {
    final active = val == current;
    return Expanded(
      child: NovaTapButton(
        onPressed: () => onSelect(val),
        borderRadius: BorderRadius.circular(999),
        padding: const EdgeInsets.symmetric(vertical: 8),
        color: active ? nova.bgSecondary : Colors.transparent,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? nova.accent : nova.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatAppearancePreviewBox extends StatelessWidget {
  final double fontSize;
  final double bubbleRadius;
  final String wallpaperId;
  final double wallpaperIntensity;
  final double wallpaperScale;
  final String wallpaperTintId;
  final bool wallpaperBlur;
  final double minHeight;

  const _ChatAppearancePreviewBox({
    required this.fontSize,
    required this.bubbleRadius,
    required this.wallpaperId,
    required this.wallpaperIntensity,
    required this.wallpaperScale,
    required this.wallpaperTintId,
    required this.wallpaperBlur,
    this.minHeight = 188,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final innerR = bubbleRadius < 10 ? bubbleRadius * 0.6 : 6.0;
    final tailR = bubbleRadius < 8 ? bubbleRadius * 0.5 : 4.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Stack(
          children: [
            Positioned.fill(
              child: ChatWallpaperLayer(
                patternId: wallpaperId,
                intensity: wallpaperIntensity,
                scale: wallpaperScale,
                tintId: wallpaperTintId,
                blur: wallpaperBlur,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: nova.isDark ? 0.52 : 0.36),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'امروز',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 260),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
                      decoration: BoxDecoration(
                        color: nova.incomingBubble,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(bubbleRadius),
                          topRight: Radius.circular(bubbleRadius),
                          bottomLeft: Radius.circular(bubbleRadius),
                          bottomRight: Radius.circular(tailR),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 5),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: nova.bgTertiary,
                              borderRadius: BorderRadius.circular(math.min(10, innerR + 4)),
                              border: Border(
                                right: BorderSide(color: nova.accent, width: 2.5),
                              ),
                            ),
                            child: Text(
                              'ظاهر جدید چطور شد؟',
                              style: TextStyle(fontSize: math.max(11, fontSize - 3), color: nova.textSecondary),
                            ),
                          ),
                          Text(
                            'خیلی نرم و زیبا شده!',
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: fontSize,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 260),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
                      decoration: BoxDecoration(
                        color: nova.accent,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(bubbleRadius),
                          topRight: Radius.circular(bubbleRadius),
                          bottomLeft: Radius.circular(tailR),
                          bottomRight: Radius.circular(bubbleRadius),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Flexible(
                            child: Text(
                              'مبارکت باشه ✨',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: fontSize,
                                height: 1.35,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '۱۹:۴۲',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(Icons.done_all_rounded, size: 14, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WallpaperPickerPage extends StatelessWidget {
  const _WallpaperPickerPage();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    return _SettingsSubScaffold(
      title: 'پس‌زمینه گفتگو',
      children: [
        _ChatAppearancePreviewBox(
          fontSize: state.messageFontSize,
          bubbleRadius: state.messageBubbleRadius,
          wallpaperId: state.wallpaperId,
          wallpaperIntensity: state.wallpaperIntensity,
          wallpaperScale: state.wallpaperScale,
          wallpaperTintId: state.wallpaperTintId,
          wallpaperBlur: state.wallpaperBlur,
          minHeight: 210,
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(nova, 'رنگ پس‌زمینه'),
        _tgIsland(
          nova,
          children: [
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                itemCount: AppPalette.wallpaperTints.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (ctx, i) {
                  final tint = AppPalette.wallpaperTints[i];
                  final selected = state.wallpaperTintId == tint.id;
                  final colors = nova.isDark ? tint.darkColors : tint.lightColors;
                  final c1 = nova.isDark ? tint.darkTop : tint.lightTop;
                  final c2 = nova.isDark ? tint.darkBottom : tint.lightBottom;

                  return _TgColorSwatch(
                    selected: selected,
                    isThemeDefault: tint.id == 'theme',
                    gradientColors: colors.length >= 4 ? colors : [c1, c2],
                    onTap: () => state.setWallpaperTintId(tint.id),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(
          nova,
          'شفافیت الگو',
          trailing: '${toPersianDigits(state.wallpaperIntensity.round())}٪',
        ),
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Text('کم', style: TextStyle(fontSize: 12, color: nova.textSecondary)),
                  Expanded(
                    child: Slider(
                      value: state.wallpaperIntensity,
                      min: 0,
                      max: 100,
                      divisions: 20,
                      activeColor: nova.accent,
                      onChanged: (v) => state.setWallpaperIntensity(v),
                    ),
                  ),
                  Text('زیاد', style: TextStyle(fontSize: 12, color: nova.textSecondary)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(nova, 'الگوی پس‌زمینه'),
        GridView.builder(
          shrinkWrap: true,
          clipBehavior: Clip.none,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.72,
          ),
          itemCount: AppPalette.wallpapers.length,
          itemBuilder: (ctx, i) {
            final wp = AppPalette.wallpapers[i];
            final selected = AppPalette.wallpaperById(state.wallpaperId).id == wp.id;
            return _TgPatternCard(
              patternId: wp.id,
              intensity: math.max(30.0, state.wallpaperIntensity),
              tintId: state.wallpaperTintId,
              selected: selected,
              onTap: () => state.setWallpaperId(wp.id),
            );
          },
        ),
      ],
    );
  }
}

class _TgPatternCard extends StatefulWidget {
  final String patternId;
  final double intensity;
  final String tintId;
  final bool selected;
  final VoidCallback onTap;

  const _TgPatternCard({
    required this.patternId,
    required this.intensity,
    required this.tintId,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_TgPatternCard> createState() => _TgPatternCardState();
}

class _TgPatternCardState extends State<_TgPatternCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 90),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _scale = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(
        parent: _pressCtrl,
        curve: Curves.easeOutCubic,
        reverseCurve: MotionCurves.easeOutBack,
      ),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    const animDur = Duration(milliseconds: 220);

    return ScaleTransition(
      scale: _scale,
      child: AnimatedContainer(
        duration: animDur,
        curve: MotionCurves.standard,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: widget.selected ? nova.accent : nova.borderSecondary,
            width: widget.selected ? 2.5 : 0.8,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ChatWallpaperLayer(
                patternId: widget.patternId,
                intensity: widget.intensity,
                scale: 72,
                tintId: widget.tintId,
              ),
              if (widget.patternId == 'none')
                AnimatedOpacity(
                  duration: animDur,
                  curve: MotionCurves.standard,
                  opacity: widget.selected ? 0.0 : 1.0,
                  child: Center(
                    child: Icon(
                      Icons.block_rounded,
                      size: 26,
                      color: nova.textTertiary.withValues(alpha: 0.55),
                    ),
                  ),
                ),
              AnimatedOpacity(
                duration: animDur,
                curve: MotionCurves.standard,
                opacity: widget.selected ? 1.0 : 0.0,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.24),
                  alignment: Alignment.center,
                  child: AnimatedScale(
                    duration: animDur,
                    curve: widget.selected ? MotionCurves.easeOutBack : MotionCurves.standard,
                    scale: widget.selected ? 1.0 : 0.45,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: nova.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_rounded, size: 20, color: Colors.white),
                    ),
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  splashColor: Colors.white.withValues(alpha: 0.22),
                  highlightColor: Colors.white.withValues(alpha: 0.10),
                  onHighlightChanged: (pressed) {
                    if (pressed) {
                      _pressCtrl.forward();
                    } else {
                      _pressCtrl.reverse();
                    }
                  },
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onTap();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TgColorSwatch extends StatefulWidget {
  final bool selected;
  final bool isThemeDefault;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  const _TgColorSwatch({
    required this.selected,
    required this.isThemeDefault,
    required this.gradientColors,
    required this.onTap,
  });

  @override
  State<_TgColorSwatch> createState() => _TgColorSwatchState();
}

class _TgColorSwatchState extends State<_TgColorSwatch> with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 90),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _scale = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(
        parent: _pressCtrl,
        curve: Curves.easeOutCubic,
        reverseCurve: MotionCurves.easeOutBack,
      ),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    const animDur = Duration(milliseconds: 220);

    return ScaleTransition(
      scale: _scale,
      child: AnimatedContainer(
        duration: animDur,
        curve: MotionCurves.standard,
        width: 44,
        height: 44,
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: widget.selected ? nova.accent : nova.borderSecondary,
            width: widget.selected ? 2.4 : 1.0,
          ),
        ),
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: widget.isThemeDefault
                      ? null
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: widget.gradientColors,
                        ),
                  color: widget.isThemeDefault ? nova.bgPrimary : null,
                ),
              ),
              AnimatedOpacity(
                duration: animDur,
                curve: MotionCurves.standard,
                opacity: widget.selected ? 1.0 : 0.0,
                child: AnimatedScale(
                  duration: animDur,
                  curve: widget.selected ? MotionCurves.easeOutBack : MotionCurves.standard,
                  scale: widget.selected ? 1.0 : 0.45,
                  child: Center(
                    child: Icon(
                      Icons.check_rounded,
                      size: 19,
                      color: nova.isDark ? Colors.white : nova.accent,
                    ),
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  splashColor: Colors.white.withValues(alpha: 0.24),
                  highlightColor: Colors.white.withValues(alpha: 0.12),
                  onHighlightChanged: (pressed) {
                    if (pressed) {
                      _pressCtrl.forward();
                    } else {
                      _pressCtrl.reverse();
                    }
                  },
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onTap();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationsPage extends StatefulWidget {
  const _NotificationsPage();

  @override
  State<_NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<_NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppScope.read(context).notifications.refreshPermissionStatus();
    });
  }

  Future<void> _handlePermissionTap(AppState state) async {
    final res = await state.notifications.requestPermission();
    if (!mounted) return;
    if (res == 'granted') {
      state.showToast('دسترسی اعلان فعال شد', type: 'success');
    } else if (!state.notifications.nativeAvailable) {
      state.showToast('برای فعال‌سازی اعلان سیستمی نسخه جدید اپ را بیلد کنید', type: 'info');
    } else {
      state.showToast('از تنظیمات دستگاه اعلان‌های نواروم را فعال کنید', type: 'info');
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final anyEnabled = state.notifyMessages || state.notifyChess || state.notifyChessOnline;
    final perm = state.notifications.permissionStatus;
    final permDenied = perm == 'denied';

    return _SettingsSubScaffold(
      title: 'اعلان‌ها و صداها',
      children: [
        _tgHeroHeader(
          nova,
          badge: const SettingsIconBadge(
            backgroundColor: Color(0xFFF45255),
            gradientBottomColor: Color(0xFFDF3955),
            size: 62,
            borderRadius: 999,
            child: TgSettingsSoundsIcon(size: 40, color: Colors.white),
          ),
          subtitle: anyEnabled
              ? 'اعلان‌های هوشمند نواروم برای پیام‌ها و بازی‌ها فعال هستند'
              : 'تمام اعلان‌ها غیرفعال هستند',
        ),
        const SizedBox(height: 8),
        _tgSectionHeader(nova, 'اعلان‌ها و صدا'),
        _tgIsland(
          nova,
          children: [
            if (permDenied)
              _tgRow(
                nova,
                title: 'اجازه اعلان دستگاه',
                subtitle: 'دسترسی اعلان در سیستم مسدود یا غیرفعال است',
                trailing: Text(
                  'فعال‌سازی',
                  style: TextStyle(
                    color: nova.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => _handlePermissionTap(state),
              ),
            _tgSwitchRow(
              nova,
              title: 'اعلان پیام‌ها',
              subtitle: 'دریافت اعلان پیام‌های جدید در گفتگوها',
              value: state.notifyMessages,
              onChanged: (v) => state.updateNotificationSettings(enabled: v),
            ),
            _tgSwitchRow(
              nova,
              title: 'اعلان شطرنج',
              subtitle: 'دریافت اعلان شروع بازی و هشدار تایمر شطرنج',
              value: state.notifyChess,
              onChanged: (v) => state.updateNotificationSettings(chess: v),
            ),
            _tgSwitchRow(
              nova,
              title: 'اعلان شطرنج آنلاین',
              subtitle: 'اطلاع‌رسانی وقتی بازیکنی در شطرنج آنلاین منتظر حریف است',
              value: state.notifyChessOnline,
              onChanged: (v) => state.updateNotificationSettings(chessOnline: v),
            ),
            _tgSwitchRow(
              nova,
              title: 'صدای اعلان',
              subtitle: 'پخش صدا و لرزش هنگام دریافت اعلان',
              value: state.notifySound,
              onChanged: anyEnabled ? (v) => state.updateNotificationSettings(sound: v) : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _PrivacyPage extends StatefulWidget {
  const _PrivacyPage();

  @override
  State<_PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<_PrivacyPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppScope.read(context).loadRecoveryStatus();
    });
  }

  void _pushSecuritySubpage(Widget page) {
    final state = AppScope.read(context);
    Navigator.of(context).push(
      novaPageRoute(
        visualEffects: state.visualEffects,
        builder: (_) => page,
      ),
    );
  }

  String _visLabel(String? v) {
    switch (v) {
      case 'friends':
        return 'دوستان';
      case 'none':
      case 'nobody':
        return 'هیچ‌کس';
      default:
        return 'همه';
    }
  }

  Future<void> _setVisibility(String field, String value) async {
    final state = AppScope.read(context);
    try {
      await state.api.patch('/profile/me/privacy', body: {field: value});
      await state.refreshProfile();
      state.showToast('تنظیمات حریم خصوصی ذخیره شد', type: 'success');
    } catch (_) {
      state.showToast('ذخیره تغییر انجام نشد', type: 'error');
    }
  }

  void _pickVisibility(String title, String field, String? current) {
    final nova = AppPalette.of(context);
    final normalizedCurrent = current == 'none' ? 'nobody' : (current ?? 'everyone');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    'چه کسانی بتوانند $title شما را ببینند؟',
                    style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 10),
                _tgIsland(
                  nova,
                  children: [
                    for (final opt in [
                      ('everyone', 'همه', 'برای تمام کاربران نواروم نمایش داده می‌شود'),
                      ('friends', 'دوستان', 'فقط کاربرانی که گفتگوی دوطرفه داشته‌اید'),
                      ('nobody', 'هیچ‌کس', 'برای هیچ کاربری نمایش داده نمی‌شود'),
                    ])
                      InkWell(
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _setVisibility(field, opt.$1);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      opt.$2,
                                      style: TextStyle(
                                        color: nova.textPrimary,
                                        fontSize: 15,
                                        fontWeight: normalizedCurrent == opt.$1 ? FontWeight.w700 : FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      opt.$3,
                                      style: TextStyle(color: nova.textSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              if (normalizedCurrent == opt.$1)
                                Icon(Icons.check_rounded, color: nova.accent, size: 22),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final user = state.currentUser;

    return _SettingsSubScaffold(
      title: 'حریم خصوصی و امنیت',
      children: [
        _tgHeroHeader(
          nova,
          badge: const SettingsIconBadge(
            backgroundColor: Color(0xFF55CA47),
            gradientBottomColor: Color(0xFF27B434),
            size: 62,
            borderRadius: 999,
            child: TgSettingsPrivacyIcon(size: 40, color: Colors.white),
          ),
          subtitle: 'کنترل امنیت حساب، کلمات بازیابی و حریم خصوصی نمایش پروفایل',
        ),
        const SizedBox(height: 8),
        _tgSectionHeader(nova, 'حریم خصوصی'),
        _tgIsland(
          nova,
          children: [
            _tgRow(
              nova,
              title: 'آخرین بازدید',
              trailing: Text(
                _visLabel(user?.lastSeenVisibility),
                style: TextStyle(color: nova.accent, fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              onTap: () => _pickVisibility('آخرین بازدید', 'lastSeenVisibility', user?.lastSeenVisibility),
            ),
            _tgRow(
              nova,
              title: 'عکس پروفایل',
              trailing: Text(
                _visLabel(user?.avatarVisibility),
                style: TextStyle(color: nova.accent, fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              onTap: () => _pickVisibility('عکس پروفایل', 'avatarVisibility', user?.avatarVisibility),
            ),
            _tgRow(
              nova,
              title: 'بیوگرافی',
              trailing: Text(
                _visLabel(user?.bioVisibility),
                style: TextStyle(color: nova.accent, fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              onTap: () => _pickVisibility('بیوگرافی', 'bioVisibility', user?.bioVisibility),
            ),
          ],
        ),
        _tgSectionFooter(
          nova,
          'در حالت «دوستان»، فقط کاربرانی که با آن‌ها گفتگوی دوطرفه داشته‌اید اطلاعات شما را می‌بینند.',
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(nova, 'امنیت'),
        _tgIsland(
          nova,
          children: [
            _tgRow(
              nova,
              iconWidget: const TgShieldKeyGlyphIcon(size: 18, color: Colors.white),
              iconBg: const Color(0xFF55CA47),
              iconBgBottom: const Color(0xFF27B434),
              title: 'تغییر رمز عبور',
              subtitle: 'به‌روزرسانی رمز عبور با ۱۲ کلمه بازیابی',
              onTap: () => _pushSecuritySubpage(
                _ChangePasswordPage(
                  initialRecoveryConfirmed: state.recoveryConfirmed == true,
                  onRecoveryConfirmed: () => state.setRecoveryConfirmed(true),
                ),
              ),
            ),
            _tgRow(
              nova,
              iconWidget: const TgKeyGlyphIcon(size: 18, color: Colors.white),
              iconBg: const Color(0xFFF09F1B),
              iconBgBottom: const Color(0xFFE18A11),
              title: 'عبارت بازیابی ۱۲ کلمه‌ای',
              subtitle: state.recoveryConfirmed == true ? 'ذخیره‌سازی تایید شده' : 'مشاهده و تایید کلمات بازیابی',
              dotColor: state.recoveryConfirmed == false ? nova.accent : null,
              onTap: () => _pushSecuritySubpage(
                _RecoveryPhrasePage(
                  initialConfirmed: state.recoveryConfirmed == true,
                  onConfirmed: () => state.setRecoveryConfirmed(true),
                ),
              ),
            ),
            _tgRow(
              nova,
              iconWidget: const TgTrashGlyphIcon(size: 18, color: Colors.white),
              iconBg: const Color(0xFFF45255),
              iconBgBottom: const Color(0xFFDF3955),
              title: 'حذف حساب کاربری',
              subtitle: user?.deletionScheduledFor != null ? 'حذف حساب در صف انتظار است' : 'حذف دائمی حساب و پیام‌ها',
              titleColor: AppPalette.danger(context),
              dotColor: user?.deletionScheduledFor != null ? AppPalette.danger(context) : null,
              onTap: () => _pushSecuritySubpage(const _DeleteAccountPage()),
            ),
          ],
        ),
      ],
    );
  }
}

class _RecoveryPhrasePage extends StatefulWidget {
  final bool initialConfirmed;
  final VoidCallback? onConfirmed;

  const _RecoveryPhrasePage({
    this.initialConfirmed = false,
    this.onConfirmed,
  });

  @override
  State<_RecoveryPhrasePage> createState() => _RecoveryPhrasePageState();
}

class _RecoveryPhrasePageState extends State<_RecoveryPhrasePage> {
  List<String>? _recoveryWords;
  bool _loading = true;
  late bool _confirmed = widget.initialConfirmed;
  bool _wordsHidden = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final state = AppScope.read(context);
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final res = await state.api.get('/e2ee/me');
      if (!mounted) return;
      if (res is Map) {
        final serverConfirmed = res['recoveryConfirmed'] == true;
        if (serverConfirmed && !_confirmed) {
          _confirmed = true;
          widget.onConfirmed?.call();
        }
        final encPhrase = res['encryptedRecoveryPhrase']?.toString();
        final words = await state.e2ee.decryptRecoveryPhraseWithPrivateKey(
          encPhrase,
          userChatId: state.currentUser?.chatId,
        );
        if (!mounted) return;
        if (words != null) {
          setState(() => _recoveryWords = words);
        } else {
          setState(() => _error = 'دریافت کلمات بازیابی از کلید این دستگاه ممکن نشد.');
        }
      } else {
        setState(() => _error = 'اطلاعات بازیابی یافت نشد.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'خطا در بارگذاری کلمات بازیابی.');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _showVerifyRecoveryDialog() async {
    final words = _recoveryWords;
    if (words == null || words.length != 12) return;
    final pool = List<int>.generate(12, (i) => i)..shuffle(math.Random());
    final indices = pool.take(3).toList()..sort();
    final ctrls = List.generate(3, (_) => TextEditingController());
    var invalid = <int>{};
    var submitting = false;

    final nova = AppPalette.of(context);
    final state = AppScope.read(context);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: Dialog(
            backgroundColor: nova.bgSecondary,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: nova.borderPrimary, width: 0.7),
            ),
            insetPadding: const EdgeInsets.symmetric(horizontal: 24),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تایید ذخیره کلمات بازیابی',
                    style: TextStyle(color: nova.textPrimary, fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'برای اطمینان از ذخیره صحیح، کلمه شماره ${toPersianDigits(indices[0] + 1)}، ${toPersianDigits(indices[1] + 1)} و ${toPersianDigits(indices[2] + 1)} را وارد کنید:',
                    style: TextStyle(color: nova.textSecondary, fontSize: 13.5, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  for (var i = 0; i < 3; i++) ...[
                    TextField(
                      controller: ctrls[i],
                      textDirection: TextDirection.ltr,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) {
                        if (invalid.contains(i)) {
                          setDialogState(() => invalid.remove(i));
                        }
                      },
                      decoration: InputDecoration(
                        prefixText: '${toPersianDigits(indices[i] + 1)}. ',
                        prefixStyle: TextStyle(color: nova.accent, fontWeight: FontWeight.w700),
                        hintText: '...',
                        filled: true,
                        fillColor: nova.inputBg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: invalid.contains(i) ? AppPalette.danger(ctx) : Colors.transparent,
                            width: 1.4,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: invalid.contains(i) ? AppPalette.danger(ctx) : nova.accent,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                    if (i < 2) const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      NovaTapButton(
                        onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Text('انصراف', style: TextStyle(color: nova.accent, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      NovaTapButton(
                        onPressed: submitting
                            ? null
                            : () async {
                                final bad = <int>{};
                                for (var i = 0; i < 3; i++) {
                                  if (ctrls[i].text.trim().toLowerCase() != words[indices[i]].trim().toLowerCase()) {
                                    bad.add(i);
                                  }
                                }
                                if (bad.isNotEmpty) {
                                  setDialogState(() => invalid = bad);
                                  return;
                                }
                                setDialogState(() => submitting = true);
                                try {
                                  await state.api.post('/e2ee/me/recovery/confirm');
                                  if (mounted) {
                                    setState(() => _confirmed = true);
                                    widget.onConfirmed?.call();
                                  }
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                  state.showToast('ذخیره کلمات بازیابی تایید شد', type: 'success');
                                } catch (_) {
                                  setDialogState(() => submitting = false);
                                  state.showToast('ثبت تاییدیه ممکن نشد', type: 'error');
                                }
                              },
                        color: nova.accent,
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        child: submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('تایید و ثبت', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final c in ctrls) {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    return _SettingsSubScaffold(
      title: 'عبارت بازیابی ۱۲ کلمه‌ای',
      children: [
        _tgHeroHeader(
          nova,
          badge: const SettingsIconBadge(
            backgroundColor: Color(0xFFF09F1B),
            gradientBottomColor: Color(0xFFE18A11),
            size: 62,
            borderRadius: 999,
            child: TgKeyGlyphIcon(size: 38, color: Colors.white),
          ),
          subtitle: 'این ۱۲ کلمه برای بازیابی پیام‌های رمزنگاری‌شده ضروری است. آن را در جای امن نگهداری کنید.',
        ),
        const SizedBox(height: 8),
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'عبارت ۱۲ کلمه‌ای شما',
                        style: TextStyle(color: nova.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      NovaTapButton(
                        onPressed: _recoveryWords == null
                            ? null
                            : () => setState(() => _wordsHidden = !_wordsHidden),
                        color: nova.bgTertiary,
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _wordsHidden ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                              size: 15,
                              color: nova.accent,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _wordsHidden ? 'نمایش' : 'مخفی',
                              style: TextStyle(color: nova.accent, fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_loading)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator(color: nova.accent)),
                    )
                  else if (_error.isNotEmpty)
                    Text(_error, style: TextStyle(color: AppPalette.danger(context), fontSize: 13))
                  else if (_recoveryWords != null)
                    GestureDetector(
                      onTap: () {
                        if (_wordsHidden) setState(() => _wordsHidden = false);
                      },
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.5,
                          ),
                          itemCount: _recoveryWords!.length,
                          itemBuilder: (ctx, i) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: nova.bgTertiary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${i + 1}. ${_wordsHidden ? '•••••' : _recoveryWords![i]}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Nunito',
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_recoveryWords != null) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: NovaTapButton(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: _recoveryWords!.join(' ')));
                              state.showToast('۱۲ کلمه بازیابی کپی شدند', type: 'success');
                            },
                            color: nova.bgTertiary,
                            borderRadius: BorderRadius.circular(999),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.copy_rounded, size: 17, color: nova.textPrimary),
                                const SizedBox(width: 6),
                                Text(
                                  'کپی کلمات',
                                  style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700, fontSize: 13.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!_confirmed) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: NovaTapButton(
                              onPressed: _showVerifyRecoveryDialog,
                              color: nova.accent,
                              borderRadius: BorderRadius.circular(999),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: const Center(
                                child: Text(
                                  'تایید ذخیره',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_confirmed) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppPalette.success(context).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle_rounded, size: 18, color: AppPalette.success(context)),
                            const SizedBox(width: 6),
                            Text(
                              'ذخیره‌سازی کلمات بازیابی تایید شده است',
                              style: TextStyle(
                                color: AppPalette.success(context),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChangePasswordPage extends StatefulWidget {
  final bool initialRecoveryConfirmed;
  final VoidCallback? onRecoveryConfirmed;

  const _ChangePasswordPage({
    this.initialRecoveryConfirmed = false,
    this.onRecoveryConfirmed,
  });

  @override
  State<_ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<_ChangePasswordPage> {
  bool _busy = false;
  String _error = '';
  late bool _recoveryConfirmed = widget.initialRecoveryConfirmed;

  final _curPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  late final List<TextEditingController> _recoveryInputCtrls =
      List.generate(12, (_) => TextEditingController());
  late final List<FocusNode> _recoveryFocusNodes =
      List.generate(12, (_) => FocusNode());

  @override
  void dispose() {
    _curPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    for (final c in _recoveryInputCtrls) {
      c.dispose();
    }
    for (final f in _recoveryFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  List<String> _parseRecoveryWords(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
  }

  bool _applyRecoveryPaste(String raw, int startIndex) {
    final parsed = _parseRecoveryWords(raw);
    if (parsed.length <= 1) return false;
    if (parsed.length >= 12) {
      for (var i = 0; i < 12; i++) {
        _recoveryInputCtrls[i].text = parsed[i];
      }
      setState(() => _error = '');
      _recoveryFocusNodes[11].requestFocus();
      return true;
    }
    for (var offset = 0; offset < parsed.length && startIndex + offset < 12; offset++) {
      _recoveryInputCtrls[startIndex + offset].text = parsed[offset];
    }
    setState(() => _error = '');
    final target = math.min(11, startIndex + parsed.length);
    _recoveryFocusNodes[target].requestFocus();
    return true;
  }

  Future<void> _pasteRecoveryFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) return;
    if (!_applyRecoveryPaste(text, 0)) {
      final parsed = _parseRecoveryWords(text);
      if (parsed.isNotEmpty) {
        _recoveryInputCtrls[0].text = parsed.first;
        setState(() => _error = '');
      }
    }
  }

  void _clearRecoveryInputs() {
    for (final c in _recoveryInputCtrls) {
      c.clear();
    }
    setState(() => _error = '');
    _recoveryFocusNodes[0].requestFocus();
  }

  Future<void> _changePassword() async {
    final cur = _curPassCtrl.text;
    final next = _newPassCtrl.text;
    final conf = _confirmPassCtrl.text;
    if (cur.isEmpty || next.length < 8) {
      setState(() => _error = 'رمز عبور جدید باید حداقل ۸ کاراکتر باشد');
      return;
    }
    if (next == cur) {
      setState(() => _error = 'رمز عبور جدید باید با رمز فعلی متفاوت باشد');
      return;
    }
    if (next != conf) {
      setState(() => _error = 'رمز جدید و تکرار آن یکسان نیستند');
      return;
    }
    final words = _recoveryInputCtrls.map((c) => c.text.trim().toLowerCase()).toList();
    final wordRe = RegExp(r'^[a-z]+$');
    if (words.any((w) => w.isEmpty || !wordRe.hasMatch(w))) {
      setState(() => _error = 'لطفاً هر ۱۲ کلمه بازیابی را به ترتیب و با املای صحیح وارد کنید');
      return;
    }
    final state = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final meRes = await state.api.get('/e2ee/me');
      if (meRes is! Map) {
        if (mounted) setState(() => _error = 'اطلاعات کلید رمزنگاری یافت نشد');
        return;
      }
      final pubKey = meRes['publicKey']?.toString();
      final recEnc = meRes['recoveryEncryptedPrivateKey']?.toString();
      final recSalt = meRes['recoverySalt']?.toString();
      final rewrapped = await state.e2ee.rewrapPrivateKeyWithRecoveryPhrase(
        words: words,
        newPassword: next,
        publicKey: pubKey,
        recoveryEncryptedPrivateKey: recEnc,
        recoverySalt: recSalt,
      );
      if (rewrapped == null) {
        if (mounted) setState(() => _error = '۱۲ کلمه بازیابی اشتباه است یا ترتیب آن‌ها درست نیست');
        return;
      }
      await state.api.post('/auth/change-password', body: {
        'currentPassword': cur,
        'newPassword': next,
        'e2ee': rewrapped.toJson(),
      });
      if (mounted) {
        state.showToast('رمز عبور با موفقیت تغییر یافت', type: 'success');
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      final msg = e.message;
      if (mounted) {
        if (msg.contains('Current password is incorrect')) {
          setState(() => _error = 'رمز عبور فعلی اشتباه است');
        } else if (msg.contains('Recovery verification')) {
          setState(() => _error = 'تایید ۱۲ کلمه بازیابی انجام نشد');
        } else {
          setState(() => _error = msg);
        }
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'تغییر رمز عبور ممکن نشد');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _pillField(NovaColors nova, String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: nova.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final hasAnyWord = _recoveryInputCtrls.any((c) => c.text.trim().isNotEmpty);

    return _SettingsSubScaffold(
      title: 'تغییر رمز عبور',
      children: [
        _tgHeroHeader(
          nova,
          badge: const SettingsIconBadge(
            backgroundColor: Color(0xFF55CA47),
            gradientBottomColor: Color(0xFF27B434),
            size: 62,
            borderRadius: 999,
            child: TgShieldKeyGlyphIcon(size: 36, color: Colors.white),
          ),
          subtitle: 'با تغییر رمز عبور، کلید رمزنگاری پیام‌های شما نیز با رمز جدید به‌روزرسانی می‌شود.',
        ),
        const SizedBox(height: 8),
        if (!_recoveryConfirmed) ...[
          _tgIsland(
            nova,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.key_rounded, size: 18, color: nova.accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ابتدا ۱۲ کلمه بازیابی خود را ذخیره کنید',
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'برای تغییر رمز عبور باید ۱۲ کلمه بازیابی حساب را به ترتیب وارد کنید. اگر هنوز آن‌ها را ندیده‌اید، از بخش عبارت بازیابی مشاهده کنید.',
                      style: TextStyle(color: nova.textSecondary, fontSize: 12.5, height: 1.5),
                    ),
                    const SizedBox(height: 12),
                    NovaTapButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          novaPageRoute(
                            visualEffects: state.visualEffects,
                            builder: (_) => _RecoveryPhrasePage(
                              initialConfirmed: _recoveryConfirmed,
                              onConfirmed: () {
                                if (mounted) setState(() => _recoveryConfirmed = true);
                                widget.onRecoveryConfirmed?.call();
                              },
                            ),
                          ),
                        );
                      },
                      color: nova.bgTertiary,
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(
                        child: Text(
                          'مشاهده ۱۲ کلمه بازیابی',
                          style: TextStyle(color: nova.accent, fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _curPassCtrl,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    onChanged: (_) {
                      if (_error.isNotEmpty) setState(() => _error = '');
                    },
                    decoration: _pillField(nova, 'رمز عبور فعلی'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _newPassCtrl,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    onChanged: (_) {
                      if (_error.isNotEmpty) setState(() => _error = '');
                    },
                    decoration: _pillField(nova, 'رمز عبور جدید (حداقل ۸ کاراکتر)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmPassCtrl,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    onChanged: (_) {
                      if (_error.isNotEmpty) setState(() => _error = '');
                    },
                    decoration: _pillField(nova, 'تکرار رمز عبور جدید'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '۱۲ کلمه بازیابی (به ترتیب ۱ تا ۱۲)',
                          style: TextStyle(
                            color: nova.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      NovaTapButton(
                        onPressed: _busy ? null : _pasteRecoveryFromClipboard,
                        color: nova.bgTertiary,
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.content_paste_rounded, size: 14, color: nova.accent),
                            const SizedBox(width: 4),
                            Text(
                              'جای‌گذاری',
                              style: TextStyle(color: nova.accent, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      if (hasAnyWord) ...[
                        const SizedBox(width: 6),
                        NovaTapButton(
                          onPressed: _busy ? null : _clearRecoveryInputs,
                          color: nova.bgTertiary,
                          borderRadius: BorderRadius.circular(999),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: Icon(Icons.close_rounded, size: 15, color: nova.textSecondary),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 2.35,
                      ),
                      itemCount: 12,
                      itemBuilder: (ctx, i) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: nova.inputBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          children: [
                            Text(
                              '${i + 1}.',
                              style: TextStyle(
                                color: nova.textTertiary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Nunito',
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: TextField(
                                controller: _recoveryInputCtrls[i],
                                focusNode: _recoveryFocusNodes[i],
                                enabled: !_busy,
                                autocorrect: false,
                                enableSuggestions: false,
                                textInputAction: i < 11 ? TextInputAction.next : TextInputAction.done,
                                style: TextStyle(
                                  color: nova.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Nunito',
                                ),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(vertical: 6),
                                  hintText: '...',
                                ),
                                onChanged: (val) {
                                  if (val.contains(RegExp(r'\s'))) {
                                    if (_applyRecoveryPaste(val, i)) return;
                                    final trimmed = val.trim().toLowerCase();
                                    _recoveryInputCtrls[i].value = TextEditingValue(
                                      text: trimmed,
                                      selection: TextSelection.collapsed(offset: trimmed.length),
                                    );
                                    if (trimmed.isNotEmpty && i < 11) {
                                      _recoveryFocusNodes[i + 1].requestFocus();
                                    }
                                  }
                                  if (_error.isNotEmpty) {
                                    setState(() => _error = '');
                                  } else {
                                    setState(() {});
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(_error, style: TextStyle(color: AppPalette.danger(context), fontSize: 12.5)),
                  ],
                  const SizedBox(height: 16),
                  NovaTapButton(
                    onPressed: _busy ? null : _changePassword,
                    color: nova.accent,
                    borderRadius: BorderRadius.circular(9999),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Center(
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('تغییر رمز عبور', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DeleteAccountPage extends StatelessWidget {
  const _DeleteAccountPage();

  String _websiteUrl(AppState state) {
    final uri = Uri.tryParse(state.api.baseUrl);
    if (uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.host != '10.0.2.2' &&
        uri.host != 'localhost') {
      return uri.hasPort ? '${uri.scheme}://${uri.host}:${uri.port}' : '${uri.scheme}://${uri.host}';
    }
    return 'https://novaroom.co';
  }

  Future<void> _openWebsite(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final webUrl = _websiteUrl(state);

    return _SettingsSubScaffold(
      title: 'حذف حساب کاربری',
      children: [
        _tgHeroHeader(
          nova,
          badge: const SettingsIconBadge(
            backgroundColor: Color(0xFFF45255),
            gradientBottomColor: Color(0xFFDF3955),
            size: 62,
            borderRadius: 999,
            child: TgTrashGlyphIcon(size: 34, color: Colors.white),
          ),
          subtitle: 'حذف حساب کاربری در نسخه موبایل امکان‌پذیر نیست و فقط از طریق وب‌سایت نواروم انجام می‌شود.',
        ),
        const SizedBox(height: 8),
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'برای حذف حساب کاربری (یا لغو حذف زمان‌بندی‌شده) از طریق وب‌سایت اقدام کنید:',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: nova.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  NovaTapButton(
                    onPressed: () => _openWebsite(webUrl),
                    color: nova.bgTertiary,
                    borderRadius: BorderRadius.circular(16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.open_in_new_rounded, size: 18, color: nova.accent),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            webUrl,
                            textDirection: TextDirection.ltr,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: nova.accent,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Nunito',
                              decoration: TextDecoration.underline,
                              decorationColor: nova.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DataStoragePage extends StatefulWidget {
  const _DataStoragePage();

  @override
  State<_DataStoragePage> createState() => _DataStoragePageState();
}

class _DataStoragePageState extends State<_DataStoragePage> {
  int _cacheBytes = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _calc());
  }

  Future<void> _calc() async {
    final size = await AppScope.read(context).files.getDiskCacheSizeBytes();
    if (mounted) {
      setState(() {
        _cacheBytes = size;
        _loading = false;
      });
    }
  }

  Future<void> _confirmClearCache() async {
    final state = AppScope.read(context);
    final ok = await _showTgConfirmDialog(
      context,
      title: 'حذف کش رسانه؟',
      message: 'فایل‌های کش‌شده محلی پاک می‌شوند و در صورت نیاز دوباره از سرور دریافت خواهند شد.',
      confirmLabel: 'پاک کردن',
      confirmColor: AppPalette.danger(context),
    );
    if (!ok) return;
    await state.files.clearAllMediaCache();
    state.e2ee.clearDecryptedTextCache();
    await _calc();
    state.showToast('حافظه پنهان پاک شد', type: 'success');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    return _SettingsSubScaffold(
      title: 'داده‌ها و ذخیره‌سازی',
      children: [
        _tgHeroHeader(
          nova,
          badge: const SettingsIconBadge(
            backgroundColor: Color(0xFF4F85F6),
            gradientBottomColor: Color(0xFF3568E8),
            size: 62,
            borderRadius: 999,
            child: TgSettingsDataIcon(size: 40, color: Colors.white),
          ),
          subtitle: 'مدیریت فضای اشغال‌شده و تنظیم دانلود خودکار رسانه‌ها در گفتگوها',
        ),
        const SizedBox(height: 8),
        _tgSectionHeader(nova, 'فضای ذخیره‌سازی'),
        _tgIsland(
          nova,
          children: [
            _tgRow(
              nova,
              title: 'استفاده از حافظه',
              subtitle: 'برای پاک‌سازی فایل‌های موقت لمس کنید',
              trailing: _loading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: nova.accent),
                    )
                  : Text(
                      formatFileSize(_cacheBytes),
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        color: nova.accent,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Nunito',
                      ),
                    ),
              onTap: _confirmClearCache,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _tgSectionHeader(nova, 'دانلود خودکار رسانه'),
        _tgIsland(
          nova,
          children: [
            _tgSwitchRow(
              nova,
              title: 'تصاویر',
              subtitle: 'دریافت خودکار عکس‌ها در گفتگوها',
              value: state.autoDownloadImages,
              onChanged: (v) => state.setAutoDownload('image', v),
            ),
            _tgSwitchRow(
              nova,
              title: 'ویدیوها',
              subtitle: 'دریافت خودکار ویدیوها در گفتگوها',
              value: state.autoDownloadVideos,
              onChanged: (v) => state.setAutoDownload('video', v),
            ),
            _tgSwitchRow(
              nova,
              title: 'آهنگ‌ها و صدا',
              subtitle: 'دریافت خودکار فایل‌های صوتی و موسیقی',
              value: state.autoDownloadAudio,
              onChanged: (v) => state.setAutoDownload('audio', v),
            ),
            _tgSwitchRow(
              nova,
              title: 'فایل‌ها و اسناد',
              subtitle: 'دریافت خودکار اسناد و فایل‌های ارسالی',
              value: state.autoDownloadFiles,
              onChanged: (v) => state.setAutoDownload('file', v),
            ),
          ],
        ),
        _tgSectionFooter(
          nova,
          'فایل‌هایی که دانلود خودکار آن‌ها غیرفعال است، هنگام لمس داخل گفتگو رمزگشایی و دریافت می‌شوند.',
        ),
      ],
    );
  }
}

(String, Color, Color) _tgDeviceIconSpec(String deviceName) {
  final lower = deviceName.toLowerCase();
  if (lower.contains('safari')) {
    return (TgAssets.deviceWebSafari, const Color(0xFFEC4899), const Color(0xFFDB2777));
  }
  if (lower.contains('edge')) {
    return (TgAssets.deviceWebEdge, const Color(0xFFEC4899), const Color(0xFFDB2777));
  }
  if (lower.contains('chrome')) {
    return (TgAssets.deviceWebChrome, const Color(0xFFEC4899), const Color(0xFFDB2777));
  }
  if (lower.contains('opera')) {
    return (TgAssets.deviceWebOpera, const Color(0xFFEC4899), const Color(0xFFDB2777));
  }
  if (lower.contains('firefox')) {
    return (TgAssets.deviceWebFirefox, const Color(0xFFEC4899), const Color(0xFFDB2777));
  }
  if (lower.contains('vivaldi') || lower.contains('browser') || lower.contains('web')) {
    return (TgAssets.deviceWebOther, const Color(0xFFEC4899), const Color(0xFFDB2777));
  }
  if (lower.contains('ipad')) {
    return (TgAssets.deviceTabletIos, const Color(0xFF1CA5ED), const Color(0xFF1488E1));
  }
  if (lower.contains('iphone') || lower.contains('ios')) {
    return (TgAssets.devicePhoneIos, const Color(0xFF1CA5ED), const Color(0xFF1488E1));
  }
  if (lower.contains('windows')) {
    return (TgAssets.deviceDesktopWin, const Color(0xFF32C0CE), const Color(0xFF1D9CC6));
  }
  if (lower.contains('mac') || lower.contains('osx')) {
    return (TgAssets.deviceDesktopOsx, const Color(0xFF32C0CE), const Color(0xFF1D9CC6));
  }
  if (lower.contains('linux') ||
      lower.contains('ubuntu') ||
      lower.contains('desktop') ||
      lower.contains('laptop') ||
      lower.contains('pc')) {
    return (TgAssets.deviceDesktopOther, const Color(0xFF32C0CE), const Color(0xFF1D9CC6));
  }
  if (lower.contains('tab')) {
    return (TgAssets.deviceTabletAndroid, const Color(0xFF55CA47), const Color(0xFF27B434));
  }
  if (lower.contains('android') ||
      lower.contains('mobile') ||
      lower.contains('phone') ||
      lower.contains('samsung') ||
      lower.contains('xiaomi') ||
      lower.contains('redmi') ||
      lower.contains('poco') ||
      lower.contains('pixel') ||
      lower.contains('huawei')) {
    return (TgAssets.devicePhoneAndroid, const Color(0xFF55CA47), const Color(0xFF27B434));
  }
  return (TgAssets.devicePhoneAndroid, const Color(0xFF8699AA), const Color(0xFF6E8397));
}

class _DevicesPage extends StatefulWidget {
  const _DevicesPage();

  @override
  State<_DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<_DevicesPage> {
  List<DeviceSession> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final state = AppScope.read(context);
    setState(() => _loading = true);
    try {
      final sessionsFuture = state.api.get('/auth/sessions');
      unawaited(state.loadLoginEvents());
      final res = await sessionsFuture;
      final rawList = res is Map ? res['sessions'] : res;
      if (mounted && rawList is List) {
        _sessions = rawList
            .whereType<Map>()
            .map((e) => DeviceSession.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _revokeSession(DeviceSession s) async {
    final state = AppScope.read(context);
    try {
      await state.api.delete('/auth/sessions/${Uri.encodeComponent(s.tokenHash)}');
      state.showToast('نشست قطع شد', type: 'success');
      await _load();
    } catch (_) {}
  }

  Future<void> _revokeOthers() async {
    final nova = AppPalette.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: nova.bgSecondary,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: nova.borderPrimary, width: 0.7),
          ),
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'پایان دادن به همه نشست‌های دیگر',
                  style: TextStyle(
                    color: nova.textPrimary,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'تمام دستگاه‌های دیگر از حساب شما خارج خواهند شد.',
                  style: TextStyle(
                    color: nova.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    NovaTapButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Text(
                        'انصراف',
                        style: TextStyle(
                          color: nova.accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    NovaTapButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      color: const Color(0xFFE53935),
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      child: const Text(
                        'خاتمه همه',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirm != true || !mounted) return;
    final state = AppScope.read(context);
    try {
      await state.api.post('/auth/sessions/revoke-others');
      state.showToast('سایر دستگاه‌ها قطع شدند', type: 'success');
      await _load();
    } catch (_) {}
  }

  void _showSessionSheet(DeviceSession s) {
    final nova = AppPalette.of(context);
    final spec = _tgDeviceIconSpec(s.deviceName);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: nova.bgSecondary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: nova.borderSecondary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SettingsIconBadge(
                    backgroundColor: spec.$2,
                    gradientBottomColor: spec.$3,
                    size: 62,
                    borderRadius: 999,
                    child: TgAssetIcon(spec.$1, size: 48, color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.deviceName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: nova.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _tgIsland(
                    nova,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('آدرس IP', style: TextStyle(color: nova.textSecondary, fontSize: 13.5)),
                            Text(
                              s.ipAddress,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(color: nova.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 0.7, thickness: 0.7, color: nova.borderPrimary),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('تاریخ ساخت', style: TextStyle(color: nova.textSecondary, fontSize: 13.5)),
                            Text(
                              s.createdAt > 0 ? formatJalaliDateTime(s.createdAt) : 'نامشخص',
                              style: TextStyle(color: nova.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 0.7, thickness: 0.7, color: nova.borderPrimary),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('آخرین استفاده', style: TextStyle(color: nova.textSecondary, fontSize: 13.5)),
                            Text(
                              s.lastUsedAt > 0 ? formatJalaliDateTime(s.lastUsedAt) : 'نامشخص',
                              style: TextStyle(color: nova.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: NovaTapButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _revokeSession(s);
                      },
                      color: const Color(0xFFE53935),
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: const Center(
                        child: Text(
                          'خاتمه نشست',
                          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final current = _sessions.where((s) => s.current).firstOrNull;
    final others = _sessions.where((s) => !s.current).toList();

    return _SettingsSubScaffold(
      title: 'دستگاه‌ها',
      trailing: Stack(
        clipBehavior: Clip.none,
        children: [
          GlassSurface(
            borderRadius: BorderRadius.circular(999),
            child: NovaTapButton(
              onPressed: () {
                state.markLoginEventsSeen();
                Navigator.of(context).push(
                  novaPageRoute(
                    visualEffects: state.visualEffects,
                    builder: (_) => const _LoginLogsPage(),
                  ),
                );
              },
              padding: const EdgeInsets.all(10),
              borderRadius: BorderRadius.circular(999),
              child: Icon(Icons.history_rounded, color: nova.textPrimary, size: 22),
            ),
          ),
          if (state.hasUnseenLoginLogs)
            Positioned(
              top: 1,
              right: 1,
              child: IgnorePointer(
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: nova.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
      children: _loading
          ? [
              const SizedBox(height: 80),
              Center(child: CircularProgressIndicator(color: nova.accent)),
            ]
          : [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(
                  children: [
                    const SettingsIconBadge(
                      backgroundColor: Color(0xFF32C0CE),
                      gradientBottomColor: Color(0xFF1D9CC6),
                      size: 62,
                      borderRadius: 999,
                      child: TgSettingsDevicesIcon(size: 42, color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'دستگاه‌های متصل به حساب نواروم شما',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        color: nova.textSecondary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (current != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Text(
                    'این دستگاه',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: nova.accent),
                  ),
                ),
                _tgIsland(
                  nova,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Builder(
                            builder: (_) {
                              final spec = _tgDeviceIconSpec(current.deviceName);
                              return SettingsIconBadge(
                                backgroundColor: spec.$2,
                                gradientBottomColor: spec.$3,
                                size: 38,
                                borderRadius: 999,
                                child: TgAssetIcon(spec.$1, size: 31, color: Colors.white),
                              );
                            },
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  current.deviceName,
                                  style: TextStyle(
                                    color: nova.textPrimary,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  current.ipAddress,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    color: nova.textSecondary,
                                    fontSize: 12.5,
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  current.lastUsedAt > 0
                                      ? 'آخرین استفاده: ${formatJalaliDateTime(current.lastUsedAt)}'
                                      : 'آخرین استفاده: هم‌اکنون',
                                  style: TextStyle(color: nova.textTertiary, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'آنلاین',
                            style: TextStyle(
                              color: nova.accent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (others.isNotEmpty) ...[
                      _tgDivider(nova),
                      InkWell(
                        onTap: _revokeOthers,
                        splashColor: const Color(0xFFE53935).withValues(alpha: 0.16),
                        highlightColor: const Color(0xFFE53935).withValues(alpha: 0.08),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          child: Row(
                            children: [
                              const SizedBox(
                                width: 38,
                                child: Center(
                                  child: Icon(Icons.pan_tool_rounded, color: Color(0xFFE53935), size: 22),
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Text(
                                'پایان دادن به همه نشست‌های دیگر',
                                style: TextStyle(
                                  color: Color(0xFFE53935),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (others.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Text(
                    'نشست‌های فعال',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: nova.accent),
                  ),
                ),
                _tgIsland(
                  nova,
                  children: [
                    for (var i = 0; i < others.length; i++) ...[
                      if (i > 0) _tgDivider(nova),
                      InkWell(
                        onTap: () => _showSessionSheet(others[i]),
                        splashColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.12 : 0.07),
                        highlightColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.06 : 0.04),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Builder(
                                builder: (_) {
                                  final spec = _tgDeviceIconSpec(others[i].deviceName);
                                  return SettingsIconBadge(
                                    backgroundColor: spec.$2,
                                    gradientBottomColor: spec.$3,
                                    size: 38,
                                    borderRadius: 999,
                                    child: TgAssetIcon(spec.$1, size: 31, color: Colors.white),
                                  );
                                },
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      others[i].deviceName,
                                      style: TextStyle(
                                        color: nova.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      others[i].ipAddress,
                                      textDirection: TextDirection.ltr,
                                      style: TextStyle(
                                        color: nova.textSecondary,
                                        fontSize: 12.5,
                                        fontFamily: 'Nunito',
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      others[i].lastUsedAt > 0
                                          ? 'آخرین استفاده: ${formatJalaliDateTime(others[i].lastUsedAt)}'
                                          : 'آخرین استفاده: نامشخص',
                                      style: TextStyle(color: nova.textTertiary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(
                    'هیچ نشست فعال دیگری وجود ندارد.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: nova.textTertiary, fontSize: 12.5),
                  ),
                ),
            ],
    );
  }
}

class _LoginLogsPage extends StatelessWidget {
  const _LoginLogsPage();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    return _SettingsSubScaffold(
      title: 'گزارش ورودهای اخیر',
      children: state.loginEvents.isEmpty
          ? [
              const SizedBox(height: 80),
              Center(
                child: Text(
                  'گزارشی ثبت نشده است.',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: nova.textSecondary),
                ),
              ),
            ]
          : [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(
                  children: [
                    const SettingsIconBadge(
                      icon: Icons.history_rounded,
                      backgroundColor: Color(0xFF1CA5ED),
                      gradientBottomColor: Color(0xFF1488E1),
                      size: 56,
                      borderRadius: 999,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'تاریخچه ورود دستگاه‌های اخیر به حساب شما',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: nova.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _tgIsland(
                nova,
                children: [
                  for (var i = 0; i < state.loginEvents.length; i++) ...[
                    if (i > 0) _tgDivider(nova),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Builder(
                            builder: (_) {
                              final spec = _tgDeviceIconSpec(state.loginEvents[i].deviceName);
                              return SettingsIconBadge(
                                backgroundColor: spec.$2,
                                gradientBottomColor: spec.$3,
                                size: 38,
                                borderRadius: 999,
                                child: TgAssetIcon(spec.$1, size: 31, color: Colors.white),
                              );
                            },
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        state.loginEvents[i].deviceName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: nova.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (state.loginEvents[i].isCurrentDevice) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: nova.accentSoft,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'این دستگاه',
                                          style: TextStyle(
                                            color: nova.accent,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  state.loginEvents[i].ipAddress,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    color: nova.textSecondary,
                                    fontSize: 12.5,
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'تاریخ ورود: ${formatJalaliDateTime(state.loginEvents[i].createdAt)}',
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(color: nova.textTertiary, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          if (state.loginEvents[i].unseenForCurrent)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: nova.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
    );
  }
}
