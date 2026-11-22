import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';

enum _AuthMode { login, register, resetPassword }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  _AuthMode _mode = _AuthMode.login;

  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _loading = false;
  String _error = '';

  final _regTokenCtrl = TextEditingController();
  final _regNameCtrl = TextEditingController();
  final _regUsernameCtrl = TextEditingController();
  final _regPasswordCtrl = TextEditingController();
  final _regConfirmCtrl = TextEditingController();
  bool? _regTokenValid;
  bool _regTokenChecking = false;
  String _usernameStatus = '';
  String _usernameHint = '';
  Timer? _usernameTimer;

  final _resetTokenCtrl = TextEditingController();
  final _resetPasswordCtrl = TextEditingController();
  final _resetConfirmCtrl = TextEditingController();
  bool? _resetTokenValid;
  String _resetUsername = '';
  String _resetTargetChatId = '';
  bool _resetDone = false;

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    _regTokenCtrl.dispose();
    _regNameCtrl.dispose();
    _regUsernameCtrl.dispose();
    _regPasswordCtrl.dispose();
    _regConfirmCtrl.dispose();
    _resetTokenCtrl.dispose();
    _resetPasswordCtrl.dispose();
    _resetConfirmCtrl.dispose();
    _usernameTimer?.cancel();
    super.dispose();
  }

  String _extractToken(String raw, String segment) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final re = RegExp('/$segment/([A-Za-z0-9_-]+)');
    final m = re.firstMatch(trimmed);
    if (m != null && m.group(1) != null) return m.group(1)!;
    return trimmed;
  }

  Future<void> _submitLogin() async {
    final id = _identifierCtrl.text.trim();
    final pass = _passwordCtrl.text;
    if (id.isEmpty) {
      setState(() => _error = 'لطفاً نام کاربری یا ایمیل خود را وارد کنید');
      return;
    }
    if (pass.isEmpty) {
      setState(() => _error = 'لطفاً رمز عبور خود را وارد کنید');
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    final state = AppScope.read(context);
    final err = await state.login(id, pass);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err ?? '';
    });
  }

  Future<void> _verifyRegisterToken() async {
    final token = _extractToken(_regTokenCtrl.text, 'register');
    if (token.isEmpty) return;
    setState(() {
      _regTokenChecking = true;
      _regTokenValid = null;
      _error = '';
    });
    final state = AppScope.read(context);
    try {
      final res = await state.api.get('/auth/register-link/${Uri.encodeComponent(token)}', includeAuth: false);
      if (!mounted) return;
      setState(() {
        _regTokenValid = res is Map && res['valid'] == true;
        if (_regTokenValid == false) {
          _error = 'لینک ثبت‌نام نامعتبر یا منقضی شده است';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _regTokenValid = false;
        _error = 'بررسی لینک ثبت‌نام ناموفق بود';
      });
    } finally {
      if (mounted) setState(() => _regTokenChecking = false);
    }
  }

  void _onRegUsernameChanged(String value) {
    final trimmed = value.trim();
    _usernameTimer?.cancel();
    if (trimmed.isEmpty) {
      setState(() {
        _usernameStatus = '';
        _usernameHint = '';
      });
      return;
    }
    if (trimmed.length < 3) {
      setState(() {
        _usernameStatus = 'invalid';
        _usernameHint = 'حداقل ۳ کاراکتر';
      });
      return;
    }
    if (trimmed.length > 32 || !RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(trimmed)) {
      setState(() {
        _usernameStatus = 'invalid';
        _usernameHint = 'فقط حروف لاتین، اعداد و _';
      });
      return;
    }
    setState(() {
      _usernameStatus = 'checking';
      _usernameHint = 'در حال بررسی...';
    });
    _usernameTimer = Timer(const Duration(milliseconds: 350), () async {
      final state = AppScope.read(context);
      try {
        final res = await state.api.get(
          '/auth/username-available?username=${Uri.encodeQueryComponent(trimmed)}',
          includeAuth: false,
        );
        if (!mounted) return;
        setState(() {
          if (res is Map && res['available'] == true) {
            _usernameStatus = 'available';
            _usernameHint = 'نام کاربری قابل استفاده است';
          } else {
            _usernameStatus = 'taken';
            _usernameHint = 'این نام کاربری قبلاً گرفته شده';
          }
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _usernameStatus = 'invalid';
          _usernameHint = 'بررسی نام کاربری ممکن نشد';
        });
      }
    });
  }

  Future<void> _submitRegister() async {
    final token = _extractToken(_regTokenCtrl.text, 'register');
    final name = _regNameCtrl.text.trim();
    final username = _regUsernameCtrl.text.trim();
    final pass = _regPasswordCtrl.text;
    final confirm = _regConfirmCtrl.text;

    if (token.isEmpty) {
      setState(() => _error = 'لینک یا توکن دعوت را وارد کنید');
      return;
    }
    if (name.length < 2) {
      setState(() => _error = 'نام باید حداقل ۲ کاراکتر باشد');
      return;
    }
    if (_usernameStatus != 'available') {
      setState(() => _error = 'نام کاربری معتبر و آزاد انتخاب کنید');
      return;
    }
    if (pass.length < 8) {
      setState(() => _error = 'رمز عبور باید حداقل ۸ کاراکتر باشد');
      return;
    }
    if (pass != confirm) {
      setState(() => _error = 'رمز عبور و تکرار آن یکسان نیستند');
      return;
    }

    setState(() {
      _loading = true;
      _error = '';
    });
    final state = AppScope.read(context);
    final err = await state.registerWithLink(
      registerToken: token,
      name: name,
      username: username,
      password: pass,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err ?? '';
    });
  }

  Future<void> _verifyResetToken() async {
    final token = _extractToken(_resetTokenCtrl.text, 'reset-password');
    if (token.isEmpty) return;
    setState(() {
      _loading = true;
      _error = '';
      _resetTokenValid = null;
    });
    final state = AppScope.read(context);
    try {
      final res = await state.api.get('/auth/password-link/${Uri.encodeComponent(token)}', includeAuth: false);
      if (!mounted) return;
      if (res is Map && res['valid'] == true) {
        setState(() {
          _resetTokenValid = true;
          _resetUsername = (res['username'] ?? '').toString();
          _resetTargetChatId = (res['chatId'] ?? '').toString();
        });
      } else {
        setState(() {
          _resetTokenValid = false;
          _error = 'لینک تغییر رمز نامعتبر یا منقضی شده است';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _resetTokenValid = false;
        _error = 'بررسی لینک ممکن نشد';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitResetPassword() async {
    final token = _extractToken(_resetTokenCtrl.text, 'reset-password');
    final pass = _resetPasswordCtrl.text;
    final confirm = _resetConfirmCtrl.text;
    if (token.isEmpty) {
      setState(() => _error = 'لینک یا توکن تغییر رمز را وارد کنید');
      return;
    }
    if (pass.length < 8) {
      setState(() => _error = 'رمز عبور باید حداقل ۸ کاراکتر باشد');
      return;
    }
    if (pass != confirm) {
      setState(() => _error = 'رمز عبور و تکرار آن یکسان نیستند');
      return;
    }

    setState(() {
      _loading = true;
      _error = '';
    });
    final state = AppScope.read(context);
    try {
      final rewrapped = await state.e2ee.rewrapPrivateKeyWithNewPassword(
        pass,
        userChatId: _resetTargetChatId,
      );
      final e2eeBundle = rewrapped ?? (await state.e2ee.generateUserE2EEBundle(pass)).bundle;
      await state.api.post(
        '/auth/password-link/consume',
        includeAuth: false,
        body: {
          'token': token,
          'newPassword': pass,
          'e2ee': e2eeBundle.toJson(),
        },
      );
      if (!mounted) return;
      setState(() => _resetDone = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showServerSettingsDialog() {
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
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () async {
              final url = ctrl.text.trim();
              if (url.isNotEmpty) {
                await state.setServerBaseUrl(url);
                state.showToast('آدرس سرور به‌روزرسانی شد', type: 'success');
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
  }

  void _cycleThemeMode(BuildContext btnCtx) {
    final state = AppScope.read(context);
    final next = switch (state.themeMode) {
      AppThemeMode.system => AppThemeMode.light,
      AppThemeMode.light => AppThemeMode.dark,
      AppThemeMode.dark => AppThemeMode.system,
    };
    final box = btnCtx.findRenderObject() as RenderBox?;
    final origin = box?.localToGlobal(Offset(box.size.width / 2, box.size.height / 2));
    ThemeRevealHost.switchThemeWithReveal(
      btnCtx,
      nextMode: next,
      origin: origin,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);

    final bgColors = nova.isDark
        ? const [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF0B0F19)]
        : [
            nova.accent.withValues(alpha: 0.14),
            nova.accent.withValues(alpha: 0.24),
            nova.bgPrimary,
          ];

    final themeIcon = switch (state.themeMode) {
      AppThemeMode.system => Icons.brightness_auto_outlined,
      AppThemeMode.light => Icons.light_mode_outlined,
      AppThemeMode.dark => Icons.dark_mode_outlined,
    };

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: bgColors,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(28),
                  padding: const EdgeInsets.fromLTRB(26, 20, 26, 28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: nova.isDark ? 0.5 : 0.12),
                      blurRadius: 32,
                      offset: const Offset(0, 14),
                    ),
                  ],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (!kReleaseMode)
                            NovaTapButton(
                              onPressed: _showServerSettingsDialog,
                              padding: const EdgeInsets.all(9),
                              borderRadius: BorderRadius.circular(999),
                              color: nova.bgTertiary.withValues(alpha: 0.7),
                              child: Icon(Icons.dns_rounded, size: 19, color: nova.textSecondary),
                            )
                          else
                            const SizedBox.shrink(),
                          Builder(
                            builder: (btnCtx) => NovaTapButton(
                              onPressed: () => _cycleThemeMode(btnCtx),
                              padding: const EdgeInsets.all(9),
                              borderRadius: BorderRadius.circular(999),
                              color: nova.bgTertiary.withValues(alpha: 0.7),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                child: Icon(
                                  themeIcon,
                                  key: ValueKey(state.themeMode),
                                  size: 19,
                                  color: nova.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: NovaLogoIcon(size: 56, color: nova.textPrimary),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'نواروم',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: nova.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        switch (_mode) {
                          _AuthMode.login => 'برای ادامه وارد شوید',
                          _AuthMode.register => 'ساخت حساب کاربری جدید',
                          _AuthMode.resetPassword => 'بازیابی رمز عبور',
                        },
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: nova.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 22),
                      AnimatedSize(
                        duration: MotionCurves.standardDuration,
                        curve: MotionCurves.standard,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: _error.isEmpty
                              ? const SizedBox.shrink()
                              : Padding(
                                  key: ValueKey(_error),
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: AppPalette.danger(context).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppPalette.danger(context).withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Text(
                                      _error,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AppPalette.danger(context),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        switchInCurve: MotionCurves.standard,
                        child: switch (_mode) {
                          _AuthMode.login => _buildLoginForm(nova),
                          _AuthMode.register => _buildRegisterForm(nova),
                          _AuthMode.resetPassword => _buildResetForm(nova),
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _pillDecoration(NovaColors nova, String hint, {Widget? suffix, TextDirection? hintDir}) {
    return InputDecoration(
      hintText: hint,
      hintTextDirection: hintDir,
      hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14),
      filled: true,
      fillColor: nova.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      suffixIcon: suffix,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9999),
        borderSide: BorderSide(color: nova.borderSecondary, width: 0.8),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9999),
        borderSide: BorderSide(color: nova.borderPrimary, width: 0.8),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9999),
        borderSide: BorderSide(color: nova.accent, width: 1.5),
      ),
    );
  }

  Widget _primaryPillButton({
    required NovaColors nova,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return NovaTapButton(
      onPressed: _loading ? null : onPressed,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9999),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [nova.accent, AppPalette.darken(nova.accent, 0.1)],
          ),
          boxShadow: [
            BoxShadow(
              color: nova.accent.withValues(alpha: 0.34),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: _loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
              )
            : Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }

  Widget _buildLoginForm(NovaColors nova) {
    return Column(
      key: const ValueKey('login'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _identifierCtrl,
          textDirection: TextDirection.ltr,
          textInputAction: TextInputAction.next,
          decoration: _pillDecoration(nova, 'نام کاربری یا ایمیل'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordCtrl,
          obscureText: _obscurePassword,
          textDirection: TextDirection.ltr,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submitLogin(),
          decoration: _pillDecoration(
            nova,
            'رمز عبور',
            suffix: IconButton(
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                color: nova.textSecondary,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _primaryPillButton(nova: nova, label: 'ورود', onPressed: _submitLogin),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => setState(() {
                _mode = _AuthMode.register;
                _error = '';
              }),
              child: Text('ثبت‌نام با لینک دعوت', style: TextStyle(color: nova.accent, fontSize: 13)),
            ),
            Text('•', style: TextStyle(color: nova.textTertiary)),
            TextButton(
              onPressed: () => setState(() {
                _mode = _AuthMode.resetPassword;
                _error = '';
              }),
              child: Text('تغییر رمز با لینک', style: TextStyle(color: nova.textSecondary, fontSize: 13)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRegisterForm(NovaColors nova) {
    return Column(
      key: const ValueKey('register'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _regTokenCtrl,
                textDirection: TextDirection.ltr,
                decoration: _pillDecoration(nova, 'لینک یا توکن دعوت'),
              ),
            ),
            const SizedBox(width: 8),
            NovaTapButton(
              onPressed: _regTokenChecking ? null : _verifyRegisterToken,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              borderRadius: BorderRadius.circular(9999),
              color: nova.accentSoft,
              child: _regTokenChecking
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: nova.accent),
                    )
                  : Text(
                      'بررسی',
                      style: TextStyle(color: nova.accent, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
            ),
          ],
        ),
        if (_regTokenValid == true)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 12),
            child: Text(
              'لینک دعوت معتبر است',
              style: TextStyle(color: AppPalette.success(context), fontSize: 12),
            ),
          ),
        const SizedBox(height: 10),
        TextField(
          controller: _regNameCtrl,
          decoration: _pillDecoration(nova, 'نام نمایشی'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _regUsernameCtrl,
          textDirection: TextDirection.ltr,
          onChanged: _onRegUsernameChanged,
          decoration: _pillDecoration(nova, 'نام کاربری (انگلیسی)'),
        ),
        if (_usernameHint.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 12),
            child: Text(
              _usernameHint,
              style: TextStyle(
                fontSize: 12,
                color: _usernameStatus == 'available'
                    ? AppPalette.success(context)
                    : (_usernameStatus == 'checking' ? nova.textSecondary : AppPalette.danger(context)),
              ),
            ),
          ),
        const SizedBox(height: 10),
        TextField(
          controller: _regPasswordCtrl,
          obscureText: true,
          textDirection: TextDirection.ltr,
          decoration: _pillDecoration(nova, 'رمز عبور (حداقل ۸ کاراکتر)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _regConfirmCtrl,
          obscureText: true,
          textDirection: TextDirection.ltr,
          decoration: _pillDecoration(nova, 'تکرار رمز عبور'),
        ),
        const SizedBox(height: 16),
        _primaryPillButton(nova: nova, label: 'ثبت‌نام', onPressed: _submitRegister),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => setState(() {
            _mode = _AuthMode.login;
            _error = '';
          }),
          child: Text('بازگشت به صفحه ورود', style: TextStyle(color: nova.textSecondary, fontSize: 13)),
        ),
      ],
    );
  }

  Widget _buildResetForm(NovaColors nova) {
    if (_resetDone) {
      return Column(
        key: const ValueKey('reset-done'),
        children: [
          Icon(Icons.check_circle_rounded, color: AppPalette.success(context), size: 52),
          const SizedBox(height: 12),
          Text(
            'رمز عبور با موفقیت تغییر یافت.',
            style: TextStyle(color: nova.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          _primaryPillButton(
            nova: nova,
            label: 'ورود به حساب',
            onPressed: () => setState(() {
              _mode = _AuthMode.login;
              _resetDone = false;
              _error = '';
            }),
          ),
        ],
      );
    }

    return Column(
      key: const ValueKey('reset'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _resetTokenCtrl,
                textDirection: TextDirection.ltr,
                decoration: _pillDecoration(nova, 'لینک یا توکن تغییر رمز'),
              ),
            ),
            const SizedBox(width: 8),
            NovaTapButton(
              onPressed: _loading ? null : _verifyResetToken,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              borderRadius: BorderRadius.circular(9999),
              color: nova.accentSoft,
              child: Text(
                'بررسی',
                style: TextStyle(color: nova.accent, fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        if (_resetTokenValid == true && _resetUsername.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 12),
            child: Text(
              'حساب: @$_resetUsername',
              style: TextStyle(color: AppPalette.success(context), fontSize: 12),
            ),
          ),
        const SizedBox(height: 10),
        TextField(
          controller: _resetPasswordCtrl,
          obscureText: true,
          textDirection: TextDirection.ltr,
          decoration: _pillDecoration(nova, 'رمز عبور جدید'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _resetConfirmCtrl,
          obscureText: true,
          textDirection: TextDirection.ltr,
          decoration: _pillDecoration(nova, 'تکرار رمز عبور جدید'),
        ),
        const SizedBox(height: 16),
        _primaryPillButton(nova: nova, label: 'ذخیره رمز جدید', onPressed: _submitResetPassword),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => setState(() {
            _mode = _AuthMode.login;
            _error = '';
          }),
          child: Text('بازگشت به صفحه ورود', style: TextStyle(color: nova.textSecondary, fontSize: 13)),
        ),
      ],
    );
  }
}
