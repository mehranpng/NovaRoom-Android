import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/screen_transition.dart';

enum _SettingsPage {
  menu,
  theme,
  notifications,
  privacy,
  dataStorage,
  devices,
  loginLogs,
  adminMenu,
  adminLinks,
  adminPanel,
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  _SettingsPage _page = _SettingsPage.menu;
  Timer? _countdownTimer;
  int _nowMs = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final user = mounted ? AppScope.read(context).currentUser : null;
      if (mounted && user?.deletionScheduledFor != null) {
        setState(() => _nowMs = DateTime.now().millisecondsSinceEpoch);
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    switch (_page) {
      case _SettingsPage.theme:
        return _ThemeSettingsPage(onBack: () => setState(() => _page = _SettingsPage.menu));
      case _SettingsPage.notifications:
        return _NotificationsPage(onBack: () => setState(() => _page = _SettingsPage.menu));
      case _SettingsPage.privacy:
        return _PrivacyPage(onBack: () => setState(() => _page = _SettingsPage.menu));
      case _SettingsPage.dataStorage:
        return _DataStoragePage(onBack: () => setState(() => _page = _SettingsPage.menu));
      case _SettingsPage.devices:
        return _DevicesPage(
          onBack: () => setState(() => _page = _SettingsPage.menu),
          onOpenLogs: () => setState(() => _page = _SettingsPage.loginLogs),
        );
      case _SettingsPage.loginLogs:
        return _LoginLogsPage(onBack: () => setState(() => _page = _SettingsPage.devices));
      case _SettingsPage.adminMenu:
        return _AdminMenuPage(
          onBack: () => setState(() => _page = _SettingsPage.menu),
          onOpenLinks: () => setState(() => _page = _SettingsPage.adminLinks),
          onOpenPanel: () => setState(() => _page = _SettingsPage.adminPanel),
        );
      case _SettingsPage.adminLinks:
        return _AdminLinksPage(onBack: () => setState(() => _page = _SettingsPage.adminMenu));
      case _SettingsPage.adminPanel:
        return _AdminPanelPage(onBack: () => setState(() => _page = _SettingsPage.adminMenu));
      case _SettingsPage.menu:
        break;
    }

    final user = state.currentUser;
    final deletionScheduledFor = user?.deletionScheduledFor;

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        middle: const Text('تنظیمات', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('settings_menu'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
            children: [
              if (user?.adminLevel != null) ...[
                _settingsIsland(context, [
                  _SettingsRowData(
                    icon: CupertinoIcons.shield_lefthalf_fill,
                    iconBg: const Color(0xFF5856D6),
                    title: 'داشبورد ادمین',
                    subtitle: 'مدیریت کاربران، سیستم و لینک‌های ثبت‌نام',
                    onTap: () => setState(() => _page = _SettingsPage.adminMenu),
                  ),
                ]),
                const SizedBox(height: 14),
              ],
              _settingsIsland(context, [
                _SettingsRowData(
                  icon: CupertinoIcons.paintbrush_fill,
                  iconBg: const Color(0xFFFF9500),
                  title: 'تم و شخصی‌سازی',
                  subtitle: 'حالت تاریک، رنگ‌بندی و پس‌زمینه گفتگو',
                  onTap: () => setState(() => _page = _SettingsPage.theme),
                ),
                _SettingsRowData(
                  icon: CupertinoIcons.bell_fill,
                  iconBg: const Color(0xFFFF3B30),
                  title: 'اعلان‌ها',
                  subtitle: 'تنظیمات اعلان پیام‌ها و بازی‌ها',
                  onTap: () => setState(() => _page = _SettingsPage.notifications),
                ),
                _SettingsRowData(
                  icon: CupertinoIcons.lock_fill,
                  iconBg: const Color(0xFF8E8E93),
                  title: 'حریم خصوصی و امنیت',
                  subtitle: deletionScheduledFor != null
                      ? 'حذف حساب در ${formatDeletionRemaining(deletionScheduledFor, _nowMs)}'
                      : 'تغییر رمز عبور، حریم خصوصی و مدیریت حساب',
                  dotColor: deletionScheduledFor != null ? AppPalette.danger(context) : null,
                  onTap: () => setState(() => _page = _SettingsPage.privacy),
                ),
                _SettingsRowData(
                  icon: CupertinoIcons.chart_pie_fill,
                  iconBg: const Color(0xFF34C759),
                  title: 'داده‌ها و ذخیره‌سازی',
                  subtitle: 'مدیریت حافظه پنهان و فایل‌ها',
                  onTap: () => setState(() => _page = _SettingsPage.dataStorage),
                ),
                _SettingsRowData(
                  icon: CupertinoIcons.device_phone_portrait,
                  iconBg: const Color(0xFF007AFF),
                  title: 'دستگاه‌ها',
                  subtitle: 'نشست‌های فعال و گزارش ورود',
                  dotColor: state.hasUnseenLoginLogs ? accent : null,
                  onTap: () => setState(() => _page = _SettingsPage.devices),
                ),
              ]),
              const SizedBox(height: 14),
              _settingsIsland(context, [
                _SettingsRowData(
                  icon: CupertinoIcons.globe,
                  iconBg: const Color(0xFF32ADE6),
                  title: 'آدرس سرور',
                  subtitle: state.api.baseUrl,
                  onTap: () => _showServerDialog(context, state),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  void _showServerDialog(BuildContext context, dynamic state) {
    final ctrl = TextEditingController(text: state.api.baseUrl);
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('آدرس سرور بک‌اند'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: ctrl,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.url,
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
          CupertinoDialogAction(
            isDefaultAction: true,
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
}

class _SettingsRowData {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final Color? dotColor;
  final VoidCallback onTap;

  const _SettingsRowData({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    this.dotColor,
    required this.onTap,
  });
}

Widget _settingsIsland(BuildContext context, List<_SettingsRowData> rows) {
  return Container(
    decoration: BoxDecoration(
      color: AppPalette.bgSecondary(context),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppPalette.border(context), width: 0.5),
    ),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            Container(
              height: 0.5,
              margin: const EdgeInsets.only(right: 58),
              color: AppPalette.border(context),
            ),
          IosTapButton(
            onPressed: rows[i].onTap,
            borderRadius: BorderRadius.circular(16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: rows[i].iconBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(rows[i].icon, size: 18, color: CupertinoColors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rows[i].title,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppPalette.textPrimary(context)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        rows[i].subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(context)),
                      ),
                    ],
                  ),
                ),
                if (rows[i].dotColor != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: rows[i].dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                ],
                Icon(CupertinoIcons.chevron_back, size: 17, color: AppPalette.textTertiary(context)),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

CupertinoNavigationBar _subNav(BuildContext context, String title, VoidCallback onBack, Color accent) {
  return CupertinoNavigationBar(
    backgroundColor: AppPalette.glassBar(context),
    middle: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    leading: IosTapButton(
      onPressed: onBack,
      padding: const EdgeInsets.all(6),
      child: Icon(CupertinoIcons.chevron_right, color: accent, size: 22),
    ),
  );
}

class _ThemeSettingsPage extends StatelessWidget {
  final VoidCallback onBack;
  const _ThemeSettingsPage({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'تم و شخصی‌سازی', onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('theme_settings'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              Text('حالت نمایش', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppPalette.textSecondary(context))),
              const SizedBox(height: 8),
              CupertinoSlidingSegmentedControl<AppThemeMode>(
                groupValue: state.themeMode,
                children: const {
                  AppThemeMode.system: Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Text('سیستم', style: TextStyle(fontSize: 13))),
                  AppThemeMode.light: Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Text('روشن', style: TextStyle(fontSize: 13))),
                  AppThemeMode.dark: Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Text('تاریک', style: TextStyle(fontSize: 13))),
                },
                onValueChanged: (m) {
                  if (m != null) state.setThemeMode(m);
                },
              ),
              const SizedBox(height: 20),
              Text('رنگ اصلی برنامه', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppPalette.textSecondary(context))),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppPalette.bgSecondary(context),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: AppPalette.accents.map((preset) {
                    final selected = state.accentId == preset.id;
                    return IosTapButton(
                      onPressed: () => state.setAccentId(preset.id),
                      padding: const EdgeInsets.all(4),
                      borderRadius: BorderRadius.circular(24),
                      border: selected ? Border.all(color: preset.color, width: 2) : null,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: preset.color, shape: BoxShape.circle),
                        child: selected ? const Icon(CupertinoIcons.checkmark_alt, color: CupertinoColors.white, size: 18) : null,
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 20),
              Text('پس‌زمینه صفحه گفتگو', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppPalette.textSecondary(context))),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppPalette.bgSecondary(context),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: AppPalette.wallpapers.map((wp) {
                    final selected = state.wallpaperId == wp.id;
                    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
                    return IosTapButton(
                      onPressed: () => state.setWallpaperId(wp.id),
                      padding: const EdgeInsets.all(4),
                      borderRadius: BorderRadius.circular(14),
                      border: selected ? Border.all(color: accent, width: 2) : Border.all(color: AppPalette.border(context), width: 0.5),
                      child: Column(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              gradient: LinearGradient(
                                colors: isDark ? wp.darkColors : wp.lightColors,
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(wp.label, style: TextStyle(fontSize: 11.5, color: AppPalette.textPrimary(context))),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'اندازه متن پیام‌ها (${toPersianDigits(state.messageFontSize.round())})',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppPalette.textSecondary(context)),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppPalette.bgSecondary(context),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: CupertinoSlider(
                  value: state.messageFontSize,
                  min: 12,
                  max: 22,
                  divisions: 10,
                  onChanged: (v) => state.setMessageFontSize(v),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationsPage extends StatelessWidget {
  final VoidCallback onBack;
  const _NotificationsPage({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'اعلان‌ها', onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('notify_settings'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppPalette.bgSecondary(context),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppPalette.border(context), width: 0.5),
                ),
                child: Column(
                  children: [
                    _switchRow(
                      context,
                      title: 'اعلان پیام‌ها و گروه‌ها',
                      value: state.notifyMessages,
                      onChanged: (v) => state.updateNotificationSettings(enabled: v),
                    ),
                    Container(height: 0.5, margin: const EdgeInsets.symmetric(vertical: 8), color: AppPalette.border(context)),
                    _switchRow(
                      context,
                      title: 'اعلان دعوت‌ها و حرکات شطرنج',
                      value: state.notifyChess,
                      onChanged: (v) => state.updateNotificationSettings(chess: v),
                    ),
                    Container(height: 0.5, margin: const EdgeInsets.symmetric(vertical: 8), color: AppPalette.border(context)),
                    _switchRow(
                      context,
                      title: 'اعلان پیدا شدن حریف آنلاین',
                      value: state.notifyChessOnline,
                      onChanged: (v) => state.updateNotificationSettings(chessOnline: v),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _switchRow(BuildContext context, {required String title, required bool value, required ValueChanged<bool> onChanged}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(title, style: TextStyle(fontSize: 14.5, color: AppPalette.textPrimary(context)))),
        CupertinoSwitch(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _PrivacyPage extends StatefulWidget {
  final VoidCallback onBack;
  const _PrivacyPage({required this.onBack});

  @override
  State<_PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<_PrivacyPage> {
  String _subView = 'main';
  final _curPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  final _delPassCtrl = TextEditingController();
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _curPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    _delPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _updatePrivacy(String field, String value) async {
    final state = AppScope.read(context);
    try {
      await state.api.patch('/profile/me/privacy', body: {field: value});
      await state.refreshProfile();
      state.showToast('تنظیمات حریم خصوصی ذخیره شد', type: 'success');
    } catch (_) {
      state.showToast('ذخیره تغییر انجام نشد', type: 'error');
    }
  }

  void _pickVisibility(String field, String title, String currentVal) {
    const opts = [
      ('everyone', 'نمایش همه'),
      ('friends', 'نمایش دوستان'),
      ('nobody', 'بسته'),
    ];
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(title),
        actions: opts.map((o) {
          return CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _updatePrivacy(field, o.$1);
            },
            child: Text(o.$1 == currentVal ? '✓ ${o.$2}' : o.$2),
          );
        }).toList(),
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
      ),
    );
  }

  Future<void> _changePassword() async {
    final cur = _curPassCtrl.text;
    final next = _newPassCtrl.text;
    final conf = _confirmPassCtrl.text;
    if (cur.isEmpty || next.length < 8) {
      setState(() => _error = 'رمز جدید باید حداقل ۸ کاراکتر باشد');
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
      setState(() => _error = 'رمز عبور خود را وارد کنید');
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
      if (mounted) setState(() => _error = 'ثبت درخواست ناموفق بود');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelDeletion() async {
    final state = AppScope.read(context);
    try {
      await state.api.post('/account/deletion/cancel');
      await state.refreshProfile();
      state.showToast('حذف حساب لغو شد', type: 'success');
    } catch (_) {}
  }

  String _visLabel(String? v) {
    if (v == 'friends') return 'دوستان';
    if (v == 'nobody') return 'بسته';
    return 'همه';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.currentUser;
    final accent = state.accentColorFor(context);

    if (_subView == 'password') {
      return CupertinoPageScaffold(
        backgroundColor: AppPalette.bgPrimary(context),
        navigationBar: _subNav(context, 'تغییر رمز عبور', () => setState(() => _subView = 'main'), accent),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              CupertinoTextField(controller: _curPassCtrl, obscureText: true, textDirection: TextDirection.ltr, placeholder: 'رمز فعلی', padding: const EdgeInsets.all(12)),
              const SizedBox(height: 12),
              CupertinoTextField(controller: _newPassCtrl, obscureText: true, textDirection: TextDirection.ltr, placeholder: 'رمز جدید (حداقل ۸ کاراکتر)', padding: const EdgeInsets.all(12)),
              const SizedBox(height: 12),
              CupertinoTextField(controller: _confirmPassCtrl, obscureText: true, textDirection: TextDirection.ltr, placeholder: 'تکرار رمز جدید', padding: const EdgeInsets.all(12)),
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(_error, style: TextStyle(color: AppPalette.danger(context), fontSize: 13)),
              ],
              const SizedBox(height: 16),
              IosTapButton(
                onPressed: _busy ? null : _changePassword,
                disabled: _busy,
                backgroundColor: accent,
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Center(
                  child: _busy
                      ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                      : const Text('تغییر رمز عبور', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_subView == 'delete') {
      return CupertinoPageScaffold(
        backgroundColor: AppPalette.bgPrimary(context),
        navigationBar: _subNav(context, 'حذف حساب کاربری', () => setState(() => _subView = 'main'), accent),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'با ثبت درخواست حذف حساب، حساب شما پس از مهلت ۲۴ ساعته به‌صورت کامل پاک خواهد شد. در این بازه می‌توانید درخواست را لغو کنید.',
                style: TextStyle(fontSize: 13.5, color: AppPalette.textSecondary(context), height: 1.5),
              ),
              const SizedBox(height: 14),
              CupertinoTextField(controller: _delPassCtrl, obscureText: true, textDirection: TextDirection.ltr, placeholder: 'رمز عبور فعلی جهت تایید', padding: const EdgeInsets.all(12)),
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(_error, style: TextStyle(color: AppPalette.danger(context), fontSize: 13)),
              ],
              const SizedBox(height: 16),
              IosTapButton(
                onPressed: _busy ? null : _scheduleDeletion,
                disabled: _busy,
                backgroundColor: AppPalette.danger(context),
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: const Center(
                  child: Text('ثبت درخواست حذف حساب', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'حریم خصوصی و امنیت', widget.onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('privacy_main'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              _settingsIsland(context, [
                _SettingsRowData(
                  icon: CupertinoIcons.clock,
                  iconBg: const Color(0xFF007AFF),
                  title: 'آخرین بازدید',
                  subtitle: _visLabel(user?.lastSeenVisibility),
                  onTap: () => _pickVisibility('lastSeenVisibility', 'نمایش آخرین بازدید', user?.lastSeenVisibility ?? 'everyone'),
                ),
                _SettingsRowData(
                  icon: CupertinoIcons.photo,
                  iconBg: const Color(0xFF34C759),
                  title: 'عکس پروفایل',
                  subtitle: _visLabel(user?.avatarVisibility),
                  onTap: () => _pickVisibility('avatarVisibility', 'نمایش عکس پروفایل', user?.avatarVisibility ?? 'everyone'),
                ),
                _SettingsRowData(
                  icon: CupertinoIcons.doc_text,
                  iconBg: const Color(0xFFFF9500),
                  title: 'بیوگرافی',
                  subtitle: _visLabel(user?.bioVisibility),
                  onTap: () => _pickVisibility('bioVisibility', 'نمایش بیوگرافی', user?.bioVisibility ?? 'everyone'),
                ),
              ]),
              const SizedBox(height: 14),
              _settingsIsland(context, [
                _SettingsRowData(
                  icon: CupertinoIcons.lock_rotation,
                  iconBg: const Color(0xFF5856D6),
                  title: 'تغییر رمز عبور',
                  subtitle: 'تغییر رمز ورود و به‌روزرسانی کلید E2EE',
                  onTap: () => setState(() {
                    _error = '';
                    _subView = 'password';
                  }),
                ),
                if (user?.deletionScheduledFor != null)
                  _SettingsRowData(
                    icon: CupertinoIcons.arrow_uturn_left,
                    iconBg: const Color(0xFF34C759),
                    title: 'لغو حذف حساب کاربری',
                    subtitle: 'زمان باقی‌مانده: ${formatDeletionRemaining(user!.deletionScheduledFor!, DateTime.now().millisecondsSinceEpoch)}',
                    onTap: _cancelDeletion,
                  )
                else
                  _SettingsRowData(
                    icon: CupertinoIcons.trash,
                    iconBg: const Color(0xFFFF3B30),
                    title: 'حذف حساب کاربری',
                    subtitle: 'زمان‌بندی حذف دائمی حساب',
                    onTap: () => setState(() {
                      _error = '';
                      _subView = 'delete';
                    }),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _DataStoragePage extends StatefulWidget {
  final VoidCallback onBack;
  const _DataStoragePage({required this.onBack});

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
    final accent = state.accentColorFor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'داده‌ها و ذخیره‌سازی', widget.onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('data_storage'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppPalette.bgSecondary(context),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('حجم حافظه پنهان فایل‌ها و رسانه‌ها', style: TextStyle(color: AppPalette.textSecondary(context), fontSize: 13)),
                    const SizedBox(height: 6),
                    _loading
                        ? const CupertinoActivityIndicator()
                        : Text(formatFileSize(_cacheBytes), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(context))),
                    const SizedBox(height: 14),
                    IosTapButton(
                      onPressed: () async {
                        await state.files.clearAllMediaCache();
                        state.e2ee.clearDecryptedTextCache();
                        await _calc();
                        state.showToast('حافظه پنهان پاک شد', type: 'success');
                      },
                      backgroundColor: AppPalette.danger(context).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: Text('پاک کردن حافظه پنهان', style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DevicesPage extends StatefulWidget {
  final VoidCallback onBack;
  final VoidCallback onOpenLogs;
  const _DevicesPage({required this.onBack, required this.onOpenLogs});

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
      if (mounted && res is Map && res['sessions'] is List) {
        _sessions = (res['sessions'] as List)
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
      setState(() => _sessions.removeWhere((x) => x.tokenHash == s.tokenHash));
      state.showToast('نشست قطع شد', type: 'success');
    } catch (_) {}
  }

  Future<void> _revokeOthers() async {
    final state = AppScope.read(context);
    try {
      await state.api.post('/auth/sessions/revoke-others');
      setState(() => _sessions.removeWhere((x) => !x.current));
      state.showToast('سایر دستگاه‌ها قطع شدند', type: 'success');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);
    final others = _sessions.where((s) => !s.current).toList();

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'دستگاه‌ها', widget.onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('devices'),
          child: _loading
              ? const Center(child: CupertinoActivityIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                  children: [
                    _settingsIsland(context, [
                      _SettingsRowData(
                        icon: CupertinoIcons.doc_plaintext,
                        iconBg: const Color(0xFF5856D6),
                        title: 'لاگ ورود',
                        subtitle: 'مشاهده آخرین ورودها و آی‌پی‌ها',
                        dotColor: state.hasUnseenLoginLogs ? accent : null,
                        onTap: () {
                          state.markLoginEventsSeen();
                          widget.onOpenLogs();
                        },
                      ),
                    ]),
                    const SizedBox(height: 16),
                    if (others.isNotEmpty) ...[
                      IosTapButton(
                        onPressed: _revokeOthers,
                        backgroundColor: AppPalette.danger(context).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: Text('قطع دسترسی سایر دستگاه‌ها', style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    ..._sessions.map((s) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppPalette.bgSecondary(context),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: s.current ? accent : AppPalette.border(context), width: s.current ? 1.2 : 0.5),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${s.deviceName}${s.current ? ' (دستگاه فعلی)' : ''}',
                                    style: TextStyle(fontWeight: FontWeight.w600, color: AppPalette.textPrimary(context)),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'IP: ${toPersianDigits(s.ipAddress)} • ${formatJalaliDateTime(s.lastUsedAt)}',
                                    style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary(context)),
                                  ),
                                ],
                              ),
                            ),
                            if (!s.current)
                              IosTapButton(
                                onPressed: () => _revokeSession(s),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                backgroundColor: AppPalette.danger(context).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                                child: Text('قطع', style: TextStyle(color: AppPalette.danger(context), fontSize: 12)),
                              ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
        ),
      ),
    );
  }
}

class _LoginLogsPage extends StatelessWidget {
  final VoidCallback onBack;
  const _LoginLogsPage({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'لاگ ورود', onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('login_logs'),
          child: state.loginEvents.isEmpty
              ? Center(child: Text('گزارشی یافت نشد', style: TextStyle(color: AppPalette.textSecondary(context))))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                  itemCount: state.loginEvents.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final ev = state.loginEvents[i];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppPalette.bgSecondary(ctx),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${ev.deviceName}${ev.isCurrentDevice ? ' (این دستگاه)' : ''}',
                            style: TextStyle(fontWeight: FontWeight.w600, color: AppPalette.textPrimary(ctx)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'آی‌پی ${toPersianDigits(ev.ipAddress)} • ${formatJalaliDateTime(ev.createdAt)}',
                            style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(ctx)),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _AdminMenuPage extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback onOpenLinks;
  final VoidCallback onOpenPanel;

  const _AdminMenuPage({
    required this.onBack,
    required this.onOpenLinks,
    required this.onOpenPanel,
  });

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);
    final isOwner = state.currentUser?.adminLevel == 'admin0';

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'داشبورد ادمین', onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('admin_menu'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              _settingsIsland(context, [
                if (isOwner)
                  _SettingsRowData(
                    icon: CupertinoIcons.slider_horizontal_3,
                    iconBg: const Color(0xFF007AFF),
                    title: 'پنل ادمین',
                    subtitle: 'مدیریت سیستم، کاربران و تنظیمات AI',
                    onTap: onOpenPanel,
                  ),
                _SettingsRowData(
                  icon: CupertinoIcons.link,
                  iconBg: const Color(0xFF34C759),
                  title: 'ساخت لینک ثبت‌نام',
                  subtitle: 'ایجاد و مدیریت لینک‌های دعوت کاربران جدید',
                  onTap: onOpenLinks,
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminLinksPage extends StatefulWidget {
  final VoidCallback onBack;
  const _AdminLinksPage({required this.onBack});

  @override
  State<_AdminLinksPage> createState() => _AdminLinksPageState();
}

class _AdminLinksPageState extends State<_AdminLinksPage> {
  List<RegisterLinkItem> _links = [];
  bool _loading = true;
  bool _creating = false;
  int _expiresInMinutes = 30;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final state = AppScope.read(context);
    setState(() => _loading = true);
    try {
      final res = await state.api.get('/admin/register-links');
      if (mounted && res is Map && res['items'] is List) {
        _links = (res['items'] as List)
            .whereType<Map>()
            .map((e) => RegisterLinkItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createLink() async {
    final state = AppScope.read(context);
    setState(() => _creating = true);
    try {
      await state.api.post('/admin/register-links', body: {'expiresInMinutes': _expiresInMinutes});
      await _load();
      state.showToast('لینک ثبت‌نام ساخته شد', type: 'success');
    } on ApiException catch (e) {
      state.showToast(e.message, type: 'error');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _deleteLink(String id) async {
    final state = AppScope.read(context);
    try {
      await state.api.delete('/admin/register-links/${Uri.encodeComponent(id)}');
      setState(() => _links.removeWhere((l) => l.id == id));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'لینک‌های ثبت‌نام', widget.onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('admin_links'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppPalette.bgSecondary(context),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('مدت اعتبار لینک', style: TextStyle(fontSize: 13, color: AppPalette.textSecondary(context))),
                    const SizedBox(height: 8),
                    CupertinoSlidingSegmentedControl<int>(
                      groupValue: _expiresInMinutes,
                      children: const {
                        30: Text('۳۰د', style: TextStyle(fontSize: 12)),
                        60: Text('۱س', style: TextStyle(fontSize: 12)),
                        360: Text('۶س', style: TextStyle(fontSize: 12)),
                        1440: Text('۲۴س', style: TextStyle(fontSize: 12)),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _expiresInMinutes = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    IosTapButton(
                      onPressed: _creating ? null : _createLink,
                      disabled: _creating,
                      backgroundColor: accent,
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: _creating
                            ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                            : const Text('ساخت لینک جدید', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_loading)
                const Center(child: CupertinoActivityIndicator())
              else
                ..._links.map((link) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppPalette.bgSecondary(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            link.path,
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: AppPalette.textPrimary(context)),
                          ),
                        ),
                        IosTapButton(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: link.path));
                            state.showToast('مسیر لینک کپی شد', type: 'success');
                          },
                          padding: const EdgeInsets.all(6),
                          child: Icon(CupertinoIcons.doc_on_doc, size: 17, color: accent),
                        ),
                        IosTapButton(
                          onPressed: () => _deleteLink(link.id),
                          padding: const EdgeInsets.all(6),
                          child: Icon(CupertinoIcons.trash, size: 17, color: AppPalette.danger(context)),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminPanelPage extends StatefulWidget {
  final VoidCallback onBack;
  const _AdminPanelPage({required this.onBack});

  @override
  State<_AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends State<_AdminPanelPage> {
  String _tab = 'settings';
  bool _loading = true;
  bool _regOpen = true;
  bool _aiEnabled = true;
  final _tokenLimitCtrl = TextEditingController();
  final _searchLimitCtrl = TextEditingController();
  final _fileLimitCtrl = TextEditingController();
  final _disabledMsgCtrl = TextEditingController();

  String _userFilter = 'all';
  final _userSearchCtrl = TextEditingController();
  List<AdminUserItem> _users = [];
  bool _loadingUsers = false;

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
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text('${u.name} (@${u.username})'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await state.api.post('/admin/users/${Uri.encodeComponent(u.chatId)}/verify', body: {'verified': !u.verified});
              await _loadUsers();
            },
            child: Text(u.verified ? 'برداشتن تیک تایید' : 'تایید حساب (Verified)'),
          ),
          if (u.adminLevel != 'admin0')
            CupertinoActionSheetAction(
              onPressed: () async {
                Navigator.of(ctx).pop();
                final nextLevel = u.adminLevel == 'admin1' ? null : 'admin1';
                await state.api.post('/admin/users/${Uri.encodeComponent(u.chatId)}/admin-level', body: {'adminLevel': nextLevel});
                await _loadUsers();
              },
              child: Text(u.adminLevel == 'admin1' ? 'عزل از ادمین ۱' : 'ارتقا به ادمین ۱'),
            ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final res = await state.api.post('/admin/users/${Uri.encodeComponent(u.chatId)}/password-link', body: {'expiresInMinutes': 30});
              if (res is Map && res['path'] != null) {
                Clipboard.setData(ClipboardData(text: res['path'].toString()));
                state.showToast('لینک تغییر رمز کپی شد: ${res['path']}', type: 'success');
              }
            },
            child: const Text('ساخت لینک تغییر رمز'),
          ),
          if (u.adminLevel != 'admin0')
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () async {
                Navigator.of(ctx).pop();
                await state.api.post('/admin/users/${Uri.encodeComponent(u.chatId)}/delete');
                await _loadUsers();
              },
              child: const Text('حذف کاربر'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: _subNav(context, 'پنل ادمین', widget.onBack, accent),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: const ValueKey('admin_panel'),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<String>(
                    groupValue: _tab,
                    children: const {
                      'settings': Text('تنظیمات سیستم', style: TextStyle(fontSize: 13)),
                      'users': Text('کاربران', style: TextStyle(fontSize: 13)),
                    },
                    onValueChanged: (v) {
                      if (v != null) setState(() => _tab = v);
                    },
                  ),
                ),
              ),
              Expanded(
                child: _tab == 'settings'
                    ? (_loading
                        ? const Center(child: CupertinoActivityIndicator())
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppPalette.bgSecondary(context),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('ثبت‌نام کاربران جدید', style: TextStyle(color: AppPalette.textPrimary(context))),
                                        CupertinoSwitch(
                                          value: _regOpen,
                                          onChanged: (v) async {
                                            setState(() => _regOpen = v);
                                            await state.api.put('/admin/registration', body: {'open': v});
                                          },
                                        ),
                                      ],
                                    ),
                                    Container(height: 0.5, margin: const EdgeInsets.symmetric(vertical: 8), color: AppPalette.border(context)),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('سرویس Nova AI فعال', style: TextStyle(color: AppPalette.textPrimary(context))),
                                        CupertinoSwitch(
                                          value: _aiEnabled,
                                          onChanged: (v) => setState(() => _aiEnabled = v),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    CupertinoTextField(controller: _tokenLimitCtrl, placeholder: 'سقف توکن روزانه', keyboardType: TextInputType.number),
                                    const SizedBox(height: 8),
                                    CupertinoTextField(controller: _searchLimitCtrl, placeholder: 'سقف جستجوی وب', keyboardType: TextInputType.number),
                                    const SizedBox(height: 8),
                                    CupertinoTextField(controller: _fileLimitCtrl, placeholder: 'سقف آپلود فایل AI', keyboardType: TextInputType.number),
                                    const SizedBox(height: 8),
                                    CupertinoTextField(controller: _disabledMsgCtrl, placeholder: 'پیام غیرفعالی AI'),
                                    const SizedBox(height: 12),
                                    IosTapButton(
                                      onPressed: _saveAiSettings,
                                      backgroundColor: accent,
                                      borderRadius: BorderRadius.circular(12),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      child: const Center(
                                        child: Text('ذخیره تنظیمات AI', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    IosTapButton(
                                      onPressed: () async {
                                        await state.api.post('/admin/ai/reset-usage', body: {
                                          'tokens': true,
                                          'search': true,
                                          'files': true,
                                        });
                                        state.showToast('مصرف روزانه همه کاربران ریست شد', type: 'success');
                                      },
                                      backgroundColor: AppPalette.danger(context).withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      child: Center(
                                        child: Text('ریست مصرف AI همه کاربران', style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ))
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            child: CupertinoSearchTextField(
                              controller: _userSearchCtrl,
                              placeholder: 'جستجوی کاربر...',
                              onSubmitted: (_) => _loadUsers(),
                              onChanged: (_) => _loadUsers(),
                            ),
                          ),
                          SizedBox(
                            height: 36,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              children: [
                                ('all', 'همه'),
                                ('online', 'آنلاین'),
                                ('verified', 'تایید شده'),
                                ('admins', 'ادمین‌ها'),
                              ].map((f) {
                                final active = _userFilter == f.$1;
                                return Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: IosTapButton(
                                    onPressed: () {
                                      setState(() => _userFilter = f.$1);
                                      _loadUsers();
                                    },
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    backgroundColor: active ? accent : AppPalette.bgSecondary(context),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Text(
                                      f.$2,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: active ? CupertinoColors.white : AppPalette.textPrimary(context),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          Expanded(
                            child: _loadingUsers
                                ? const Center(child: CupertinoActivityIndicator())
                                : ListView.separated(
                                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
                                    itemCount: _users.length,
                                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                                    itemBuilder: (ctx, i) {
                                      final u = _users[i];
                                      return IosTapButton(
                                        onPressed: () => _openUserActions(u),
                                        padding: const EdgeInsets.all(10),
                                        backgroundColor: AppPalette.bgSecondary(ctx),
                                        borderRadius: BorderRadius.circular(14),
                                        child: Row(
                                          children: [
                                            EncryptedAvatar(avatar: u.avatar, name: u.name, size: 40, online: u.online, showOnlineDot: true),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Text(u.name, style: TextStyle(fontWeight: FontWeight.w600, color: AppPalette.textPrimary(ctx))),
                                                      if (u.verified) ...[
                                                        const SizedBox(width: 4),
                                                        const VerifiedBadgeIcon(size: 14),
                                                      ],
                                                    ],
                                                  ),
                                                  Text('@${u.username}', style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(ctx))),
                                                ],
                                              ),
                                            ),
                                            Icon(CupertinoIcons.ellipsis, color: AppPalette.textTertiary(ctx)),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
