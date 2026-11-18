import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../theme/app_theme.dart';
import '../widgets/ios_tap_button.dart';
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
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('آدرس سرور بک‌اند'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            children: [
              const Text(
                'آدرس سرور خود را وارد کنید (مثلاً https://domain.com/api یا http://10.0.2.2:8000)',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              CupertinoTextField(
                controller: ctrl,
                textDirection: TextDirection.ltr,
                placeholder: 'https://...',
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  IosTapButton(
                    onPressed: () => ctrl.text = 'http://10.0.2.2:8000',
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    backgroundColor: AppPalette.bgTertiary(ctx),
                    borderRadius: BorderRadius.circular(8),
                    child: const Text('Emulator 10.0.2.2', style: TextStyle(fontSize: 11)),
                  ),
                  IosTapButton(
                    onPressed: () => ctrl.text = 'http://127.0.0.1:8000',
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    backgroundColor: AppPalette.bgTertiary(ctx),
                    borderRadius: BorderRadius.circular(8),
                    child: const Text('127.0.0.1:8000', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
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

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      child: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: ScreenTransitionWrapper(
                    key: ValueKey(_mode),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            CupertinoIcons.chat_bubble_2_fill,
                            size: 36,
                            color: accent,
                          ),
                        ),
                        Text(
                          'نواروم',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: AppPalette.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _mode == _AuthMode.login
                              ? 'برای ادامه وارد حساب کاربری خود شوید'
                              : (_mode == _AuthMode.register
                                  ? 'ثبت‌نام با لینک دعوت اختصاصی'
                                  : 'تغییر رمز عبور با لینک بازیابی'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppPalette.textSecondary(context),
                          ),
                        ),
                        const SizedBox(height: 20),
                        CupertinoSlidingSegmentedControl<_AuthMode>(
                          groupValue: _mode,
                          children: const {
                            _AuthMode.login: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Text('ورود', style: TextStyle(fontSize: 13)),
                            ),
                            _AuthMode.register: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Text('ثبت‌نام', style: TextStyle(fontSize: 13)),
                            ),
                            _AuthMode.resetPassword: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Text('بازیابی رمز', style: TextStyle(fontSize: 13)),
                            ),
                          },
                          onValueChanged: (val) {
                            if (val == null) return;
                            setState(() {
                              _mode = val;
                              _error = '';
                              _resetDone = false;
                            });
                          },
                        ),
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: AppPalette.bgSecondary(context),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppPalette.border(context), width: 0.5),
                          ),
                          child: _mode == _AuthMode.login
                              ? _buildLoginForm(context, accent)
                              : (_mode == _AuthMode.register
                                  ? _buildRegisterForm(context, accent)
                                  : _buildResetForm(context, accent)),
                        ),
                        const SizedBox(height: 16),
                        IosTapButton(
                          onPressed: _showServerSettingsDialog,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          backgroundColor: AppPalette.bgSecondary(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppPalette.border(context), width: 0.5),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(CupertinoIcons.globe, size: 16, color: accent),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'سرور: ${state.api.baseUrl}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppPalette.textSecondary(context),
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
              ),
            ),
            Positioned(
              top: 12,
              left: 16,
              child: IosTapButton(
                onPressed: () {
                  final next = state.themeMode == AppThemeMode.dark
                      ? AppThemeMode.light
                      : (state.themeMode == AppThemeMode.light
                          ? AppThemeMode.system
                          : AppThemeMode.dark);
                  state.setThemeMode(next);
                },
                padding: const EdgeInsets.all(10),
                backgroundColor: AppPalette.bgSecondary(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppPalette.border(context), width: 0.5),
                child: Icon(
                  state.themeMode == AppThemeMode.dark
                      ? CupertinoIcons.moon_fill
                      : (state.themeMode == AppThemeMode.light
                          ? CupertinoIcons.sun_max_fill
                          : CupertinoIcons.circle_lefthalf_fill),
                  size: 18,
                  color: AppPalette.textPrimary(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginForm(BuildContext context, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel(context, 'نام کاربری یا ایمیل'),
        CupertinoTextField(
          controller: _identifierCtrl,
          placeholder: 'username',
          textDirection: TextDirection.ltr,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          prefix: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Icon(CupertinoIcons.person, size: 18, color: AppPalette.textSecondary(context)),
          ),
          decoration: _inputDecoration(context),
          onChanged: (_) => setState(() => _error = ''),
        ),
        const SizedBox(height: 14),
        _fieldLabel(context, 'رمز عبور'),
        CupertinoTextField(
          controller: _passwordCtrl,
          placeholder: '••••••••',
          obscureText: _obscurePassword,
          textDirection: TextDirection.ltr,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          prefix: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Icon(CupertinoIcons.lock, size: 18, color: AppPalette.textSecondary(context)),
          ),
          suffix: IosTapButton(
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Icon(
              _obscurePassword ? CupertinoIcons.eye : CupertinoIcons.eye_slash,
              size: 18,
              color: AppPalette.textSecondary(context),
            ),
          ),
          decoration: _inputDecoration(context),
          onChanged: (_) => setState(() => _error = ''),
          onSubmitted: (_) => _submitLogin(),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 12),
          _errorBox(context, _error),
        ],
        const SizedBox(height: 18),
        IosTapButton(
          onPressed: _loading ? null : _submitLogin,
          disabled: _loading,
          backgroundColor: accent,
          borderRadius: BorderRadius.circular(14),
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Center(
            child: _loading
                ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                : const Text(
                    'ورود به حساب',
                    style: TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterForm(BuildContext context, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel(context, 'لینک یا کد دعوت'),
        Row(
          children: [
            Expanded(
              child: CupertinoTextField(
                controller: _regTokenCtrl,
                placeholder: 'https://.../register/...',
                textDirection: TextDirection.ltr,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: _inputDecoration(context),
              ),
            ),
            const SizedBox(width: 8),
            IosTapButton(
              onPressed: _regTokenChecking ? null : _verifyRegisterToken,
              backgroundColor: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: _regTokenChecking
                  ? CupertinoActivityIndicator(radius: 9, color: accent)
                  : Text('بررسی', style: TextStyle(color: accent, fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          ],
        ),
        if (_regTokenValid == true)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('لینک معتبر است', style: TextStyle(color: AppPalette.success(context), fontSize: 12)),
          ),
        const SizedBox(height: 12),
        _fieldLabel(context, 'نام نمایشی'),
        CupertinoTextField(
          controller: _regNameCtrl,
          placeholder: 'نام شما',
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: _inputDecoration(context),
        ),
        const SizedBox(height: 12),
        _fieldLabel(context, 'نام کاربری'),
        CupertinoTextField(
          controller: _regUsernameCtrl,
          placeholder: 'username',
          textDirection: TextDirection.ltr,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: _inputDecoration(context),
          onChanged: _onRegUsernameChanged,
        ),
        if (_usernameHint.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _usernameHint,
              style: TextStyle(
                fontSize: 11,
                color: _usernameStatus == 'available'
                    ? AppPalette.success(context)
                    : (_usernameStatus == 'checking'
                        ? AppPalette.textSecondary(context)
                        : AppPalette.danger(context)),
              ),
            ),
          ),
        const SizedBox(height: 12),
        _fieldLabel(context, 'رمز عبور (حداقل ۸ کاراکتر)'),
        CupertinoTextField(
          controller: _regPasswordCtrl,
          obscureText: true,
          textDirection: TextDirection.ltr,
          placeholder: '••••••••',
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: _inputDecoration(context),
        ),
        const SizedBox(height: 12),
        _fieldLabel(context, 'تکرار رمز عبور'),
        CupertinoTextField(
          controller: _regConfirmCtrl,
          obscureText: true,
          textDirection: TextDirection.ltr,
          placeholder: '••••••••',
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: _inputDecoration(context),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 12),
          _errorBox(context, _error),
        ],
        const SizedBox(height: 16),
        IosTapButton(
          onPressed: _loading ? null : _submitRegister,
          disabled: _loading,
          backgroundColor: accent,
          borderRadius: BorderRadius.circular(14),
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Center(
            child: _loading
                ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                : const Text(
                    'ساخت حساب کاربری',
                    style: TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildResetForm(BuildContext context, Color accent) {
    if (_resetDone) {
      return Column(
        children: [
          Icon(CupertinoIcons.checkmark_circle_fill, size: 48, color: AppPalette.success(context)),
          const SizedBox(height: 10),
          Text(
            'رمز عبور با موفقیت تغییر کرد',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppPalette.textPrimary(context)),
          ),
          const SizedBox(height: 14),
          IosTapButton(
            onPressed: () => setState(() {
              _mode = _AuthMode.login;
              _resetDone = false;
            }),
            backgroundColor: accent,
            borderRadius: BorderRadius.circular(14),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
            child: const Text('بازگشت به ورود', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel(context, 'لینک یا توکن تغییر رمز'),
        Row(
          children: [
            Expanded(
              child: CupertinoTextField(
                controller: _resetTokenCtrl,
                placeholder: 'https://.../reset-password/...',
                textDirection: TextDirection.ltr,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: _inputDecoration(context),
              ),
            ),
            const SizedBox(width: 8),
            IosTapButton(
              onPressed: _loading ? null : _verifyResetToken,
              backgroundColor: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Text('بررسی', style: TextStyle(color: accent, fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          ],
        ),
        if (_resetTokenValid == true && _resetUsername.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('تغییر رمز برای @$_resetUsername', style: TextStyle(color: accent, fontSize: 12)),
          ),
        const SizedBox(height: 12),
        _fieldLabel(context, 'رمز عبور جدید'),
        CupertinoTextField(
          controller: _resetPasswordCtrl,
          obscureText: true,
          textDirection: TextDirection.ltr,
          placeholder: '••••••••',
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: _inputDecoration(context),
        ),
        const SizedBox(height: 12),
        _fieldLabel(context, 'تکرار رمز عبور جدید'),
        CupertinoTextField(
          controller: _resetConfirmCtrl,
          obscureText: true,
          textDirection: TextDirection.ltr,
          placeholder: '••••••••',
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: _inputDecoration(context),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 12),
          _errorBox(context, _error),
        ],
        const SizedBox(height: 16),
        IosTapButton(
          onPressed: _loading ? null : _submitResetPassword,
          disabled: _loading,
          backgroundColor: accent,
          borderRadius: BorderRadius.circular(14),
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Center(
            child: _loading
                ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                : const Text(
                    'ذخیره رمز جدید',
                    style: TextStyle(color: CupertinoColors.white, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _fieldLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppPalette.textSecondary(context),
        ),
      ),
    );
  }

  BoxDecoration _inputDecoration(BuildContext context) {
    return BoxDecoration(
      color: AppPalette.bgPrimary(context),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppPalette.border(context), width: 0.7),
    );
  }

  Widget _errorBox(BuildContext context, String msg) {
    final danger = AppPalette.danger(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        msg,
        style: TextStyle(color: danger, fontSize: 13),
        textAlign: TextAlign.center,
      ),
    );
  }
}
