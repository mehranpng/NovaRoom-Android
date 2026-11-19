import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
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
                    title: 'تم و شخصی‌سازی',
                    subtitle: 'رنگ‌بندی، پس‌زمینه و ظاهر برنامه',
                    onTap: () => _pushSubPage(const _ThemeSettingsPage()),
                  ),
                  _tgDivider(nova),
                  _tgRow(
                    nova,
                    iconWidget: const TgSettingsSoundsIcon(size: 24, color: Colors.white),
                    iconBg: const Color(0xFFF45255),
                    iconBgBottom: const Color(0xFFDF3955),
                    title: 'اعلان‌ها',
                    subtitle: 'صداها، پیام‌ها و هشدارهای بازی',
                    onTap: () => _pushSubPage(const _NotificationsPage()),
                  ),
                  _tgDivider(nova),
                  _tgRow(
                    nova,
                    iconWidget: const TgSettingsPrivacyIcon(size: 24, color: Colors.white),
                    iconBg: const Color(0xFF55CA47),
                    iconBgBottom: const Color(0xFF27B434),
                    title: 'حریم خصوصی و امنیت',
                    subtitle: 'تغییر رمز عبور و مدیریت حساب',
                    dotColor: hasDeletion ? const Color(0xFFEF4444) : null,
                    onTap: () => _pushSubPage(const _PrivacyPage()),
                  ),
                  _tgDivider(nova),
                  _tgRow(
                    nova,
                    iconWidget: const TgSettingsDataIcon(size: 24, color: Colors.white),
                    iconBg: const Color(0xFF4F85F6),
                    iconBgBottom: const Color(0xFF3568E8),
                    title: 'داده‌ها و ذخیره‌سازی',
                    subtitle: 'مدیریت حافظه پنهان و فایل‌ها',
                    onTap: () => _pushSubPage(const _DataStoragePage()),
                  ),
                  _tgDivider(nova),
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

Widget _tgRow(
  NovaColors nova, {
  IconData? icon,
  Widget? iconWidget,
  required Color iconBg,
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
          SettingsIconBadge(
            icon: icon,
            backgroundColor: iconBg,
            gradientBottomColor: iconBgBottom,
            size: 28,
            borderRadius: 10,
            child: iconWidget,
          ),
          const SizedBox(width: 16),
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

class _ThemeSettingsPage extends StatelessWidget {
  const _ThemeSettingsPage();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final effectiveDark = Theme.of(context).brightness == Brightness.dark;

    return _SettingsSubScaffold(
      title: 'تم و شخصی‌سازی',
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(
            'حالت نمایش',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary),
          ),
        ),
        _tgIsland(
          nova,
          children: [
            _modeTile(nova, 'سیستم (خودکار)', Icons.brightness_auto_rounded, state.themeMode == AppThemeMode.system,
                () => state.setThemeMode(AppThemeMode.system)),
            _tgDivider(nova),
            _modeTile(nova, 'حالت روشن', Icons.light_mode_rounded, state.themeMode == AppThemeMode.light,
                () => state.setThemeMode(AppThemeMode.light)),
            _tgDivider(nova),
            _modeTile(nova, 'حالت تاریک', Icons.dark_mode_rounded, state.themeMode == AppThemeMode.dark,
                () => state.setThemeMode(AppThemeMode.dark)),
          ],
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(
            'افکت‌ها و روشنایی',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary),
          ),
        ),
        _tgIsland(
          nova,
          children: [
            if (effectiveDark) ...[
              SwitchListTile.adaptive(
                title: Text('حالت فوق تاریک (Ultra Dark)', style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
                subtitle: Text('پس‌زمینه کاملاً مشکی AMOLED', style: TextStyle(color: nova.textSecondary, fontSize: 12)),
                value: state.ultraDarkMode,
                activeTrackColor: nova.accent,
                onChanged: (v) => state.setUltraDarkMode(v),
              ),
              _tgDivider(nova),
            ],
            SwitchListTile.adaptive(
              title: Text('افکت Blur', style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
              subtitle: Text('شفافیت شیشه‌ای نوارها', style: TextStyle(color: nova.textSecondary, fontSize: 12)),
              value: state.blurEffect,
              activeTrackColor: nova.accent,
              onChanged: (v) => state.setBlurEffect(v),
            ),
            _tgDivider(nova),
            SwitchListTile.adaptive(
              title: Text('افکت‌ها و انیمیشن‌ها', style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
              subtitle: Text('انیمیشن صفحات و جلوه‌های بصری', style: TextStyle(color: nova.textSecondary, fontSize: 12)),
              value: state.visualEffects,
              activeTrackColor: nova.accent,
              onChanged: (v) => state.setVisualEffects(v),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(
            'شدت رنگ اصلی',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: nova.borderPrimary, width: 0.7),
          ),
          child: Row(
            children: [
              _intensityPill(nova, 'کم', AccentIntensity.low, state.accentIntensity, state.setAccentIntensity),
              _intensityPill(nova, 'متوسط', AccentIntensity.medium, state.accentIntensity, state.setAccentIntensity),
              _intensityPill(nova, 'زیاد', AccentIntensity.high, state.accentIntensity, state.setAccentIntensity),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(
            'رنگ اصلی (۱۰ پالت)',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary),
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.1,
          ),
          itemCount: AppPalette.accents.length,
          itemBuilder: (ctx, i) {
            final preset = AppPalette.accents[i];
            final selected = state.accentId == preset.id;
            final c = AppPalette.resolveAccent(
              accentId: preset.id,
              isDark: nova.isDark,
              intensity: state.accentIntensity,
            );
            return NovaTapButton(
              onPressed: () => state.setAccentId(preset.id),
              borderRadius: BorderRadius.circular(16),
              color: nova.bgSecondary,
              child: AnimatedContainer(
                duration: MotionCurves.fast,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected ? c : nova.borderPrimary,
                    width: selected ? 1.8 : 0.7,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                      child: selected ? const Icon(Icons.check_rounded, color: Colors.white, size: 14) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        preset.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: nova.textPrimary,
                          fontSize: 13,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(
            'اندازه متن پیام‌ها (${toPersianDigits(state.messageFontSize.round())})',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: nova.borderPrimary, width: 0.7),
          ),
          child: Column(
            children: [
              Slider(
                value: state.messageFontSize,
                min: 12,
                max: 20,
                divisions: 8,
                activeColor: nova.accent,
                onChanged: (v) => state.setMessageFontSize(v),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(9, (i) {
                  final sz = 12 + i;
                  final active = state.messageFontSize.round() == sz;
                  return NovaTapButton(
                    onPressed: () => state.setMessageFontSize(sz.toDouble()),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    borderRadius: BorderRadius.circular(999),
                    color: active ? nova.accent : nova.bgTertiary,
                    child: Text(
                      toPersianDigits(sz),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : nova.textPrimary,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 150,
                  child: Stack(
                    children: [
                      ChatWallpaperLayer(
                        patternId: state.wallpaperId,
                        intensity: state.wallpaperIntensity,
                        scale: state.wallpaperScale,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: nova.incomingBubble,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  'سلام! حال شما چطوره؟',
                                  style: TextStyle(
                                    color: nova.textPrimary,
                                    fontSize: state.messageFontSize,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: nova.accent,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  'عالی! ظاهر جدید فوق‌العاده شده ✨',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: state.messageFontSize,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(
            'الگوی پس‌زمینه گفتگو',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: nova.borderPrimary, width: 0.7),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('شدت طرح', style: TextStyle(fontSize: 12.5, color: nova.textSecondary)),
                  Text(
                    '${toPersianDigits(state.wallpaperIntensity.round())}%',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: nova.accent),
                  ),
                ],
              ),
              Slider(
                value: state.wallpaperIntensity,
                min: 0,
                max: 100,
                divisions: 20,
                activeColor: nova.accent,
                onChanged: (v) => state.setWallpaperIntensity(v),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('مقیاس طرح', style: TextStyle(fontSize: 12.5, color: nova.textSecondary)),
                  Text(
                    '${toPersianDigits(state.wallpaperScale.round())}%',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: nova.accent),
                  ),
                ],
              ),
              Slider(
                value: state.wallpaperScale,
                min: 50,
                max: 200,
                divisions: 30,
                activeColor: nova.accent,
                onChanged: (v) => state.setWallpaperScale(v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.8,
          ),
          itemCount: AppPalette.wallpapers.length,
          itemBuilder: (ctx, i) {
            final wp = AppPalette.wallpapers[i];
            final selected = AppPalette.wallpaperById(state.wallpaperId).id == wp.id;
            return NovaTapButton(
              onPressed: () => state.setWallpaperId(wp.id),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected ? nova.accent : nova.borderSecondary,
                    width: selected ? 2.2 : 0.7,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ChatWallpaperLayer(
                      patternId: wp.id,
                      intensity: 65,
                      scale: 70,
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        color: nova.bgSecondary.withValues(alpha: 0.82),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                wp.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: nova.textPrimary,
                                ),
                              ),
                            ),
                            if (selected)
                              Icon(Icons.check_circle_rounded, size: 16, color: nova.accent),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _modeTile(NovaColors nova, String label, IconData icon, bool selected, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: selected ? nova.accent : nova.textSecondary),
      title: Text(label, style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
      trailing: selected ? Icon(Icons.check_rounded, color: nova.accent) : null,
      onTap: onTap,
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
        borderRadius: BorderRadius.circular(13),
        padding: const EdgeInsets.symmetric(vertical: 9),
        color: active ? nova.accentSoft : Colors.transparent,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? nova.accent : nova.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationsPage extends StatelessWidget {
  const _NotificationsPage();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    return _SettingsSubScaffold(
      title: 'اعلان‌ها',
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppPalette.success(context).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppPalette.success(context).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(Icons.notifications_active_rounded, color: AppPalette.success(context)),
              const SizedBox(width: 10),
              Text(
                'اعلان‌ها فعال هستند',
                style: TextStyle(
                  color: AppPalette.success(context),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _tgIsland(
          nova,
          children: [
            SwitchListTile.adaptive(
              title: Text('اعلان پیام‌ها', style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
              value: state.notifyMessages,
              activeTrackColor: nova.accent,
              onChanged: (v) => state.updateNotificationSettings(enabled: v),
            ),
            _tgDivider(nova),
            SwitchListTile.adaptive(
              title: Text('اعلان شطرنج', style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
              value: state.notifyChess,
              activeTrackColor: nova.accent,
              onChanged: (v) => state.updateNotificationSettings(chess: v),
            ),
            _tgDivider(nova),
            SwitchListTile.adaptive(
              title: Text('اعلان شطرنج آنلاین', style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
              value: state.notifyChessOnline,
              activeTrackColor: nova.accent,
              onChanged: (v) => state.updateNotificationSettings(chessOnline: v),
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
  String _subView = 'main';
  bool _busy = false;
  String _error = '';

  final _curPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  final _delPassCtrl = TextEditingController();

  @override
  void dispose() {
    _curPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    _delPassCtrl.dispose();
    super.dispose();
  }

  String _visLabel(String? v) {
    switch (v) {
      case 'friends':
        return 'نمایش دوستان';
      case 'none':
        return 'بسته';
      default:
        return 'نمایش همه';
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
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              for (final opt in [
                ('everyone', 'نمایش همه'),
                ('friends', 'نمایش دوستان'),
                ('none', 'بسته'),
              ])
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  title: Text(opt.$2),
                  trailing: (current ?? 'everyone') == opt.$1 ? Icon(Icons.check_rounded, color: nova.accent) : null,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _setVisibility(field, opt.$1);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _changePassword() async {
    final cur = _curPassCtrl.text;
    final next = _newPassCtrl.text;
    final conf = _confirmPassCtrl.text;
    if (cur.isEmpty || next.length < 8) {
      setState(() => _error = 'رمز عبور جدید باید حداقل ۸ کاراکتر باشد');
      return;
    }
    if (next != conf) {
      setState(() => _error = 'رمز جدید و تکرار آن یکسان نیستند');
      return;
    }
    final state = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final rewrapped = await state.e2ee.rewrapPrivateKeyWithNewPassword(
        next,
        userChatId: state.currentUser?.chatId,
      );
      final bundle = rewrapped ?? (await state.e2ee.generateUserE2EEBundle(next)).bundle;
      await state.api.post('/auth/change-password', body: {
        'currentPassword': cur,
        'newPassword': next,
        'e2ee': bundle.toJson(),
      });
      _curPassCtrl.clear();
      _newPassCtrl.clear();
      _confirmPassCtrl.clear();
      if (mounted) {
        setState(() => _subView = 'main');
        state.showToast('رمز عبور با موفقیت تغییر یافت', type: 'success');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تغییر رمز عبور ممکن نشد');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scheduleDeletion() async {
    final pass = _delPassCtrl.text;
    if (pass.isEmpty) {
      setState(() => _error = 'رمز عبور را وارد کنید');
      return;
    }
    final state = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await state.api.post('/account/deletion', body: {'password': pass});
      _delPassCtrl.clear();
      await state.refreshProfile();
      if (mounted) {
        setState(() => _subView = 'main');
        state.showToast('درخواست حذف حساب ثبت شد', type: 'info');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'عملیات انجام نشد');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelDeletion() async {
    final state = AppScope.read(context);
    setState(() => _busy = true);
    try {
      await state.api.post('/account/deletion/cancel');
      await state.refreshProfile();
      state.showToast('حذف حساب لغو شد', type: 'success');
    } catch (_) {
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
        borderRadius: BorderRadius.circular(9999),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final user = state.currentUser;

    if (_subView == 'password') {
      return _SettingsSubScaffold(
        title: 'تغییر رمز عبور',
        children: [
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
                      decoration: _pillField(nova, 'رمز عبور فعلی'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _newPassCtrl,
                      obscureText: true,
                      textDirection: TextDirection.ltr,
                      decoration: _pillField(nova, 'رمز عبور جدید (حداقل ۸ کاراکتر)'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _confirmPassCtrl,
                      obscureText: true,
                      textDirection: TextDirection.ltr,
                      decoration: _pillField(nova, 'تکرار رمز عبور جدید'),
                    ),
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(_error, style: TextStyle(color: AppPalette.danger(context), fontSize: 12.5)),
                    ],
                    const SizedBox(height: 14),
                    NovaTapButton(
                      onPressed: _busy ? null : _changePassword,
                      color: nova.accent,
                      borderRadius: BorderRadius.circular(9999),
                      padding: const EdgeInsets.symmetric(vertical: 13),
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
                    TextButton(
                      onPressed: () => setState(() {
                        _subView = 'main';
                        _error = '';
                      }),
                      child: const Text('بازگشت'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    if (_subView == 'deleteAccount') {
      final scheduled = user?.deletionScheduledFor != null;
      return _SettingsSubScaffold(
        title: 'حذف حساب کاربری',
        children: [
          _tgIsland(
            nova,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: scheduled
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'حساب شما در صف حذف خودکار (۲۴ ساعته) قرار دارد.',
                            style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 14),
                          NovaTapButton(
                            onPressed: _busy ? null : _cancelDeletion,
                            color: nova.accent,
                            borderRadius: BorderRadius.circular(9999),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            child: const Center(
                              child: Text('لغو حذف حساب', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _subView = 'main'),
                            child: const Text('بازگشت'),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'حذف حساب تمام پیام‌ها و داده‌های شما را برای همیشه پاک می‌کند.',
                            style: TextStyle(color: nova.textSecondary, fontSize: 13.5),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _delPassCtrl,
                            obscureText: true,
                            textDirection: TextDirection.ltr,
                            decoration: _pillField(nova, 'رمز عبور فعلی جهت تایید'),
                          ),
                          if (_error.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(_error, style: TextStyle(color: AppPalette.danger(context), fontSize: 12.5)),
                          ],
                          const SizedBox(height: 14),
                          NovaTapButton(
                            onPressed: _busy ? null : _scheduleDeletion,
                            color: AppPalette.danger(context),
                            borderRadius: BorderRadius.circular(9999),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            child: Center(
                              child: _busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Text('زمان‌بندی حذف حساب', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              _subView = 'main';
                              _error = '';
                            }),
                            child: const Text('انصراف'),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ],
      );
    }

    return _SettingsSubScaffold(
      title: 'حریم خصوصی و امنیت',
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text('امنیت', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary)),
        ),
        _tgIsland(
          nova,
          children: [
            _tgRow(
              nova,
              icon: Icons.key_rounded,
              iconBg: const Color(0xFF22C55E),
              title: 'تغییر رمز عبور',
              onTap: () => setState(() {
                _subView = 'password';
                _error = '';
              }),
            ),
            _tgDivider(nova),
            _tgRow(
              nova,
              icon: Icons.delete_forever_rounded,
              iconBg: const Color(0xFFEF4444),
              title: 'حذف حساب کاربری',
              titleColor: AppPalette.danger(context),
              dotColor: user?.deletionScheduledFor != null ? AppPalette.danger(context) : null,
              onTap: () => setState(() {
                _subView = 'deleteAccount';
                _error = '';
              }),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text('حریم خصوصی', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary)),
        ),
        _tgIsland(
          nova,
          children: [
            _tgRow(
              nova,
              icon: Icons.access_time_rounded,
              iconBg: const Color(0xFF3B82F6),
              title: 'آخرین بازدید',
              trailing: Text(_visLabel(user?.lastSeenVisibility), style: TextStyle(color: nova.accent, fontSize: 13)),
              onTap: () => _pickVisibility('آخرین بازدید', 'lastSeenVisibility', user?.lastSeenVisibility),
            ),
            _tgDivider(nova),
            _tgRow(
              nova,
              icon: Icons.account_circle_rounded,
              iconBg: const Color(0xFF8B5CF6),
              title: 'عکس پروفایل',
              trailing: Text(_visLabel(user?.avatarVisibility), style: TextStyle(color: nova.accent, fontSize: 13)),
              onTap: () => _pickVisibility('عکس پروفایل', 'avatarVisibility', user?.avatarVisibility),
            ),
            _tgDivider(nova),
            _tgRow(
              nova,
              icon: Icons.info_outline_rounded,
              iconBg: const Color(0xFFF97316),
              title: 'بیوگرافی',
              trailing: Text(_visLabel(user?.bioVisibility), style: TextStyle(color: nova.accent, fontSize: 13)),
              onTap: () => _pickVisibility('بیوگرافی', 'bioVisibility', user?.bioVisibility),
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

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    return _SettingsSubScaffold(
      title: 'داده‌ها و ذخیره‌سازی',
      children: [
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'رسانه‌های کش شده',
                    style: TextStyle(color: nova.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  _loading
                      ? Center(child: CircularProgressIndicator(color: nova.accent))
                      : Text(
                          formatFileSize(_cacheBytes),
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: nova.textPrimary),
                        ),
                  const SizedBox(height: 14),
                  NovaTapButton(
                    onPressed: () {
                      showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('حذف کش رسانه؟'),
                          content: const Text('فایل‌های کش‌شده محلی پاک می‌شوند و در صورت نیاز دوباره دریافت خواهند شد.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: AppPalette.danger(context)),
                              onPressed: () async {
                                Navigator.of(ctx).pop();
                                await state.files.clearAllMediaCache();
                                state.e2ee.clearDecryptedTextCache();
                                await _calc();
                                state.showToast('حافظه پنهان پاک شد', type: 'success');
                              },
                              child: const Text('پاک کردن'),
                            ),
                          ],
                        ),
                      );
                    },
                    color: AppPalette.danger(context).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9999),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Center(
                      child: Text(
                        'پاک‌سازی حافظه پنهان',
                        style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                      ),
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
                      'دستگاه‌های متصل به حساب نوواروم شما',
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

