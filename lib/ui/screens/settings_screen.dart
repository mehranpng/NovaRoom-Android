import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/chat_wallpaper_layer.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';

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
    final hasAdmin = user?.adminLevel == 'admin0' || user?.adminLevel == 'admin1';
    final hasDeletion = user?.deletionScheduledFor != null;

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(16, headerTop + 66, 16, 108 + pad.bottom),
            children: [
              if (hasAdmin) ...[
                _tgIsland(
                  nova,
                  children: [
                    _tgRow(
                      nova,
                      icon: Icons.admin_panel_settings_rounded,
                      iconBg: const Color(0xFF8B5CF6),
                      title: 'داشبورد ادمین',
                      subtitle: 'مدیریت کاربران، تنظیمات و لینک‌ها',
                      onTap: () => _pushSubPage(const _AdminMenuPage()),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              _tgIsland(
                nova,
                children: [
                  _tgRow(
                    nova,
                    icon: Icons.palette_rounded,
                    iconBg: const Color(0xFFF97316),
                    title: 'تم و شخصی‌سازی',
                    subtitle: 'رنگ‌بندی، پس‌زمینه و ظاهر برنامه',
                    onTap: () => _pushSubPage(const _ThemeSettingsPage()),
                  ),
                  _tgDivider(nova),
                  _tgRow(
                    nova,
                    icon: Icons.notifications_rounded,
                    iconBg: const Color(0xFFEF4444),
                    title: 'اعلان‌ها',
                    subtitle: 'صداها، پیام‌ها و هشدارهای بازی',
                    onTap: () => _pushSubPage(const _NotificationsPage()),
                  ),
                  _tgDivider(nova),
                  _tgRow(
                    nova,
                    icon: Icons.lock_rounded,
                    iconBg: const Color(0xFF6B7280),
                    title: 'حریم خصوصی و امنیت',
                    subtitle: 'تغییر رمز عبور و مدیریت حساب',
                    dotColor: hasDeletion ? const Color(0xFFEF4444) : null,
                    onTap: () => _pushSubPage(const _PrivacyPage()),
                  ),
                  _tgDivider(nova),
                  _tgRow(
                    nova,
                    icon: Icons.pie_chart_rounded,
                    iconBg: const Color(0xFF22C55E),
                    title: 'داده‌ها و ذخیره‌سازی',
                    subtitle: 'مدیریت حافظه پنهان و فایل‌ها',
                    onTap: () => _pushSubPage(const _DataStoragePage()),
                  ),
                  _tgDivider(nova),
                  _tgRow(
                    nova,
                    icon: Icons.devices_rounded,
                    iconBg: const Color(0xFF3B82F6),
                    title: 'دستگاه‌ها',
                    subtitle: 'نشست‌های فعال و گزارش ورود',
                    dotColor: state.hasUnseenLoginLogs ? nova.accent : null,
                    onTap: () => _pushSubPage(const _DevicesPage()),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _tgIsland(
                nova,
                children: [
                  _tgRow(
                    nova,
                    icon: Icons.dns_rounded,
                    iconBg: const Color(0xFF0EA5E9),
                    title: 'آدرس سرور',
                    subtitle: state.api.baseUrl,
                    onTap: _showServerUrlDialog,
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            top: headerTop,
            left: 12,
            right: 12,
            child: GlassSurface(
              borderRadius: BorderRadius.circular(999),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Center(
                child: Text(
                  'تنظیمات',
                  style: TextStyle(
                    color: nova.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _tgIsland(NovaColors nova, {required List<Widget> children}) {
  return Container(
    decoration: BoxDecoration(
      color: nova.bgSecondary,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: nova.borderPrimary, width: 0.7),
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
  required IconData icon,
  required Color iconBg,
  required String title,
  String? subtitle,
  Color? dotColor,
  Color? titleColor,
  Widget? trailing,
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    splashColor: nova.accent.withValues(alpha: 0.08),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SettingsIconBadge(icon: icon, backgroundColor: iconBg, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: titleColor ?? nova.textPrimary,
                  ),
                ),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: nova.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          trailing ?? Icon(Icons.chevron_left_rounded, size: 20, color: nova.textTertiary),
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
                child: Row(
                  children: [
                    GlassSurface(
                      borderRadius: BorderRadius.circular(999),
                      child: NovaTapButton(
                        onPressed: () => Navigator.of(context).pop(),
                        padding: const EdgeInsets.all(10),
                        borderRadius: BorderRadius.circular(999),
                        child: Icon(Icons.chevron_right_rounded, color: nova.textPrimary, size: 22),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassSurface(
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Center(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    trailing ?? const SizedBox(width: 44),
                  ],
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
            borderRadius: BorderRadius.circular(18),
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
      final res = await state.api.get('/auth/sessions');
      if (mounted && res is List) {
        _sessions = res.whereType<Map>().map((e) => DeviceSession.fromJson(Map<String, dynamic>.from(e))).toList();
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
    final state = AppScope.read(context);
    try {
      await state.api.post('/auth/sessions/revoke-others');
      state.showToast('سایر دستگاه‌ها قطع شدند', type: 'success');
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final current = _sessions.where((s) => s.current).firstOrNull;
    final others = _sessions.where((s) => !s.current).toList();

    return _SettingsSubScaffold(
      title: 'دستگاه‌ها',
      trailing: GlassSurface(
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          borderRadius: BorderRadius.circular(999),
          child: Row(
            children: [
              Text('لاگ', style: TextStyle(color: nova.accent, fontSize: 13, fontWeight: FontWeight.w700)),
              if (state.hasUnseenLoginLogs) ...[
                const SizedBox(width: 5),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: nova.accent, shape: BoxShape.circle),
                ),
              ],
            ],
          ),
        ),
      ),
      children: _loading
          ? [
              const SizedBox(height: 80),
              Center(child: CircularProgressIndicator(color: nova.accent)),
            ]
          : [
              if (current != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Text('این دستگاه', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary)),
                ),
                _tgIsland(
                  nova,
                  children: [
                    ListTile(
                      leading: SettingsIconBadge(icon: Icons.smartphone_rounded, backgroundColor: nova.accent, size: 36),
                      title: Text(current.deviceName, style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700)),
                      subtitle: Text('IP: ${current.ipAddress}', style: TextStyle(color: nova.textSecondary, fontSize: 12)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              if (others.isNotEmpty) ...[
                NovaTapButton(
                  onPressed: _revokeOthers,
                  color: AppPalette.danger(context).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9999),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Center(
                    child: Text(
                      'قطع دسترسی دیگر دستگاه‌ها',
                      style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Text('نشست‌های فعال دیگر', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary)),
                ),
                _tgIsland(
                  nova,
                  children: [
                    for (var i = 0; i < others.length; i++) ...[
                      if (i > 0) _tgDivider(nova),
                      ListTile(
                        leading: const SettingsIconBadge(icon: Icons.devices_other_rounded, backgroundColor: Color(0xFF6B7280), size: 34),
                        title: Text(others[i].deviceName, style: TextStyle(color: nova.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                        subtitle: Text('IP: ${others[i].ipAddress}', style: TextStyle(color: nova.textSecondary, fontSize: 12)),
                        trailing: TextButton(
                          onPressed: () => _revokeSession(others[i]),
                          child: Text('قطع', style: TextStyle(color: AppPalette.danger(context))),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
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
              Center(child: Text('گزارشی ثبت نشده است', style: TextStyle(color: nova.textSecondary))),
            ]
          : [
              _tgIsland(
                nova,
                children: [
                  for (var i = 0; i < state.loginEvents.length; i++) ...[
                    if (i > 0) _tgDivider(nova),
                    ListTile(
                      leading: SettingsIconBadge(
                        icon: Icons.login_rounded,
                        backgroundColor: state.loginEvents[i].isCurrentDevice ? nova.accent : const Color(0xFF6B7280),
                        size: 34,
                      ),
                      title: Text(
                        state.loginEvents[i].isCurrentDevice
                            ? '${state.loginEvents[i].deviceName} (این دستگاه)'
                            : state.loginEvents[i].deviceName,
                        style: TextStyle(color: nova.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'IP: ${state.loginEvents[i].ipAddress} • ${formatJalaliDateTime(state.loginEvents[i].createdAt)}',
                        style: TextStyle(color: nova.textSecondary, fontSize: 12),
                      ),
                    ),
                  ],
                ],
              ),
            ],
    );
  }
}

class _AdminMenuPage extends StatelessWidget {
  const _AdminMenuPage();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final isOwner = state.currentUser?.adminLevel == 'admin0';

    return _SettingsSubScaffold(
      title: 'داشبورد ادمین',
      children: [
        _tgIsland(
          nova,
          children: [
            if (isOwner) ...[
              _tgRow(
                nova,
                icon: Icons.shield_rounded,
                iconBg: const Color(0xFF3B82F6),
                title: 'پنل ادمین',
                subtitle: 'تنظیمات سیستم و مدیریت کاربران',
                onTap: () => Navigator.of(context).push(
                  novaPageRoute(visualEffects: state.visualEffects, builder: (_) => const _AdminPanelPage()),
                ),
              ),
              _tgDivider(nova),
            ],
            _tgRow(
              nova,
              icon: Icons.link_rounded,
              iconBg: const Color(0xFF22C55E),
              title: 'ساخت لینک ثبت‌نام',
              subtitle: 'ایجاد و مدیریت لینک‌های دعوت یک‌بارمصرف',
              onTap: () => Navigator.of(context).push(
                novaPageRoute(visualEffects: state.visualEffects, builder: (_) => const _AdminLinksPage()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AdminLinksPage extends StatefulWidget {
  const _AdminLinksPage();

  @override
  State<_AdminLinksPage> createState() => _AdminLinksPageState();
}

class _AdminLinksPageState extends State<_AdminLinksPage> {
  List<Map<String, dynamic>> _links = [];
  bool _loading = true;
  int _expiresInMinutes = 60;
  Timer? _ticker;

  static const _expiries = [
    (30, '۳۰ دقیقه'),
    (60, '۱ ساعت'),
    (180, '۳ ساعت'),
    (360, '۶ ساعت'),
    (720, '۱۲ ساعت'),
    (1440, '۲۴ ساعت'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final state = AppScope.read(context);
    setState(() => _loading = true);
    try {
      final res = await state.api.get('/admin/register-links');
      if (mounted && res is List) {
        _links = res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    final state = AppScope.read(context);
    try {
      await state.api.post('/admin/register-links', body: {'expiresInMinutes': _expiresInMinutes});
      state.showToast('لینک ثبت‌نام ساخته شد', type: 'success');
      await _load();
    } on ApiException catch (e) {
      state.showToast(e.message, type: 'error');
    }
  }

  Future<void> _revoke(String id) async {
    final state = AppScope.read(context);
    try {
      await state.api.delete('/admin/register-links/${Uri.encodeComponent(id)}');
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    return _SettingsSubScaffold(
      title: 'ساخت لینک ثبت‌نام',
      children: [
        _tgIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('مدت اعتبار لینک', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nova.textSecondary)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _expiries.map((e) {
                      final active = _expiresInMinutes == e.$1;
                      return NovaTapButton(
                        onPressed: () => setState(() => _expiresInMinutes = e.$1),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        borderRadius: BorderRadius.circular(999),
                        color: active ? nova.accent : nova.bgTertiary,
                        child: Text(
                          e.$2,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : nova.textPrimary,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  NovaTapButton(
                    onPressed: _create,
                    color: nova.accent,
                    borderRadius: BorderRadius.circular(9999),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: const Center(
                      child: Text('ساخت لینک جدید', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          Center(child: CircularProgressIndicator(color: nova.accent))
        else if (_links.isNotEmpty)
          _tgIsland(
            nova,
            children: [
              for (var i = 0; i < _links.length; i++) ...[
                if (i > 0) _tgDivider(nova),
                ListTile(
                  title: Text(
                    (_links[i]['path'] ?? _links[i]['token'] ?? '').toString(),
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: nova.textPrimary, fontSize: 13.5, fontFamily: 'Nunito'),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.copy_rounded, size: 18, color: nova.accent),
                        onPressed: () {
                          final p = (_links[i]['path'] ?? _links[i]['token'] ?? '').toString();
                          Clipboard.setData(ClipboardData(text: p));
                          state.showToast('مسیر لینک کپی شد', type: 'success');
                        },
                      ),
                      IconButton(
                        icon: Icon(Icons.delete_outline_rounded, size: 19, color: AppPalette.danger(context)),
                        onPressed: () => _revoke((_links[i]['id'] ?? _links[i]['token'] ?? '').toString()),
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

class _AdminPanelPage extends StatefulWidget {
  const _AdminPanelPage();

  @override
  State<_AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends State<_AdminPanelPage> {
  String _section = 'settings';
  bool _regOpen = false;
  bool _aiEnabled = true;
  bool _loading = true;
  bool _loadingUsers = true;
  String _userFilter = 'all';

  final _tokenLimitCtrl = TextEditingController();
  final _searchLimitCtrl = TextEditingController();
  final _fileLimitCtrl = TextEditingController();
  final _disabledMsgCtrl = TextEditingController();
  final _userSearchCtrl = TextEditingController();

  List<AdminUserItem> _users = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSettings();
      _loadUsers();
    });
  }

  @override
  void dispose() {
    _tokenLimitCtrl.dispose();
    _searchLimitCtrl.dispose();
    _fileLimitCtrl.dispose();
    _disabledMsgCtrl.dispose();
    _userSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final state = AppScope.read(context);
    setState(() => _loading = true);
    try {
      final data = await state.api.get('/admin/me');
      if (mounted && data is Map) {
        _regOpen = data['registrationOpen'] == true;
        final ai = data['aiSettings'] is Map ? Map<String, dynamic>.from(data['aiSettings']) : {};
        _aiEnabled = ai['enabled'] != false;
        _tokenLimitCtrl.text = (ai['dailyTokenLimit'] ?? 20000).toString();
        _searchLimitCtrl.text = (ai['dailySearchLimit'] ?? 3).toString();
        _fileLimitCtrl.text = (ai['dailyFileLimit'] ?? 5).toString();
        _disabledMsgCtrl.text = (ai['disabledMessage'] ?? '').toString();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadUsers() async {
    final state = AppScope.read(context);
    setState(() => _loadingUsers = true);
    try {
      final q = _userSearchCtrl.text.trim();
      final queryParam = q.isNotEmpty ? '&q=${Uri.encodeQueryComponent(q)}' : '';
      final res = await state.api.get('/admin/users?limit=40&filter=$_userFilter$queryParam');
      if (mounted && res is Map && res['items'] is List) {
        _users = (res['items'] as List)
            .whereType<Map>()
            .map((e) => AdminUserItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingUsers = false);
    }
  }

  Future<void> _saveAiSettings() async {
    final state = AppScope.read(context);
    try {
      await state.api.put('/admin/ai/settings', body: {
        'enabled': _aiEnabled,
        'dailyTokenLimit': int.tryParse(_tokenLimitCtrl.text) ?? 20000,
        'dailySearchLimit': int.tryParse(_searchLimitCtrl.text) ?? 3,
        'dailyFileLimit': int.tryParse(_fileLimitCtrl.text) ?? 5,
        'disabledMessage': _disabledMsgCtrl.text.trim(),
      });
      state.showToast('تنظیمات AI ذخیره شد', type: 'success');
    } catch (_) {
      state.showToast('ذخیره تنظیمات AI انجام نشد', type: 'error');
    }
  }

  void _openUserActions(AdminUserItem u) {
    final state = AppScope.read(context);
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
              Text('${u.name} (@${u.username})', style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w700)),
              const Divider(),
              ListTile(
                title: Text(u.verified ? 'لغو تایید حساب' : 'تایید حساب (Verified)'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await state.api.post('/admin/users/${Uri.encodeComponent(u.chatId)}/verify', body: {'verified': !u.verified});
                  await _loadUsers();
                },
              ),
              if (u.adminLevel != 'admin0')
                ListTile(
                  title: Text(u.adminLevel == 'admin1' ? 'حذف دسترسی ادمین' : 'ارتقا به ادمین ۱'),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final nextLevel = u.adminLevel == 'admin1' ? null : 'admin1';
                    await state.api.post('/admin/users/${Uri.encodeComponent(u.chatId)}/admin-level', body: {'adminLevel': nextLevel});
                    await _loadUsers();
                  },
                ),
              ListTile(
                title: const Text('ساخت لینک تغییر رمز'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final res = await state.api.post('/admin/users/${Uri.encodeComponent(u.chatId)}/password-link', body: {'expiresInMinutes': 30});
                  if (res is Map && res['path'] != null) {
                    Clipboard.setData(ClipboardData(text: res['path'].toString()));
                    state.showToast('لینک تغییر رمز کپی شد: ${res['path']}', type: 'success');
                  }
                },
              ),
              if (u.adminLevel != 'admin0')
                ListTile(
                  title: Text('حذف حساب کاربر', style: TextStyle(color: AppPalette.danger(context))),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await state.api.post('/admin/users/${Uri.encodeComponent(u.chatId)}/delete');
                    await _loadUsers();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    return _SettingsSubScaffold(
      title: _section == 'settings' ? 'پنل ادمین • تنظیمات' : 'پنل ادمین • کاربران',
      trailing: GlassSurface(
        borderRadius: BorderRadius.circular(999),
        child: PopupMenuButton<String>(
          icon: Icon(Icons.menu_rounded, color: nova.textPrimary, size: 20),
          onSelected: (v) => setState(() => _section = v),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'settings', child: Text('تنظیمات')),
            PopupMenuItem(value: 'users', child: Text('کاربران')),
          ],
        ),
      ),
      children: _section == 'settings'
          ? (_loading
              ? [Center(child: CircularProgressIndicator(color: nova.accent))]
              : [
                  _tgIsland(
                    nova,
                    children: [
                      SwitchListTile.adaptive(
                        title: Text('ثبت‌نام ادمین‌ها / عمومی', style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
                        value: _regOpen,
                        activeTrackColor: nova.accent,
                        onChanged: (v) async {
                          setState(() => _regOpen = v);
                          await state.api.put('/admin/registration', body: {'open': v});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _tgIsland(
                    nova,
                    children: [
                      SwitchListTile.adaptive(
                        title: Text('وضعیت Nova AI', style: TextStyle(color: nova.textPrimary, fontSize: 14.5)),
                        value: _aiEnabled,
                        activeTrackColor: nova.accent,
                        onChanged: (v) => setState(() => _aiEnabled = v),
                      ),
                      _tgDivider(nova),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _tokenLimitCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(labelText: 'سقف توکن روزانه', filled: true, fillColor: nova.inputBg),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _searchLimitCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(labelText: 'سقف جستجو', filled: true, fillColor: nova.inputBg),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _fileLimitCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(labelText: 'سقف فایل', filled: true, fillColor: nova.inputBg),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _disabledMsgCtrl,
                              decoration: InputDecoration(labelText: 'پیام غیرفعال بودن AI', filled: true, fillColor: nova.inputBg),
                            ),
                            const SizedBox(height: 12),
                            NovaTapButton(
                              onPressed: _saveAiSettings,
                              color: nova.accent,
                              borderRadius: BorderRadius.circular(9999),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: const Center(
                                child: Text('ذخیره تنظیمات AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                              ),
                            ),
                            const SizedBox(height: 8),
                            NovaTapButton(
                              onPressed: () async {
                                await state.api.post('/admin/ai/reset-usage', body: {
                                  'tokens': true,
                                  'search': true,
                                  'files': true,
                                });
                                state.showToast('مصرف روزانه همه کاربران ریست شد', type: 'success');
                              },
                              color: AppPalette.danger(context).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9999),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Center(
                                child: Text(
                                  'ریست محدودیت‌ها برای همه',
                                  style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ])
          : [
              TextField(
                controller: _userSearchCtrl,
                onSubmitted: (_) => _loadUsers(),
                decoration: InputDecoration(
                  hintText: 'جستجو با آیدی چت یا نام کاربری',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: nova.inputBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(9999), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in [
                      ('all', 'همه'),
                      ('newest', 'جدیدترین'),
                      ('verified', 'تایید شده'),
                      ('unverified', 'تایید نشده'),
                      ('admins', 'ادمین‌ها'),
                      ('online', 'آنلاین'),
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text(f.$2),
                          selected: _userFilter == f.$1,
                          onSelected: (_) {
                            setState(() => _userFilter = f.$1);
                            _loadUsers();
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (_loadingUsers)
                Center(child: CircularProgressIndicator(color: nova.accent))
              else
                _tgIsland(
                  nova,
                  children: [
                    for (var i = 0; i < _users.length; i++) ...[
                      if (i > 0) _tgDivider(nova),
                      ListTile(
                        leading: EncryptedAvatar(
                          avatar: _users[i].avatar,
                          name: _users[i].name,
                          size: 40,
                          online: _users[i].online,
                          showOnlineDot: true,
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(_users[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            if (_users[i].verified) ...[
                              const SizedBox(width: 4),
                              const VerifiedBadge(size: 13),
                            ],
                          ],
                        ),
                        subtitle: Text('@${_users[i].username} • ${_users[i].chatId}', textDirection: TextDirection.ltr),
                        onTap: () => _openUserActions(_users[i]),
                      ),
                    ],
                  ],
                ),
            ],
    );
  }
}
