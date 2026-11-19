import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/media_viewers.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';

class ProfileScreen extends StatefulWidget {
  final ValueChanged<bool>? onEditingChanged;

  const ProfileScreen({super.key, this.onEditingChanged});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isEditing = false;
  bool _saving = false;
  bool _updatingAvatar = false;

  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();

  String _usernameStatus = 'available';
  String _usernameHint = '';
  Timer? _usernameTimer;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _bioCtrl.dispose();
    _usernameTimer?.cancel();
    super.dispose();
  }

  void _setEditing(bool editing) {
    setState(() => _isEditing = editing);
    widget.onEditingChanged?.call(editing);
  }

  void _enterEditMode() {
    final user = AppScope.read(context).currentUser;
    if (user == null) return;
    _nameCtrl.text = user.name;
    _usernameCtrl.text = user.username;
    _bioCtrl.text = user.bio;
    _usernameStatus = 'available';
    _usernameHint = '';
    _setEditing(true);
  }

  void _onUsernameChanged(String val) {
    final user = AppScope.read(context).currentUser;
    final trimmed = val.trim();
    _usernameTimer?.cancel();
    if (trimmed.isEmpty) {
      setState(() {
        _usernameStatus = 'invalid';
        _usernameHint = 'نام کاربری الزامی است';
      });
      return;
    }
    if (trimmed.length < 3) {
      setState(() {
        _usernameStatus = 'invalid';
        _usernameHint = 'نام کاربری باید حداقل ۳ کاراکتر باشد';
      });
      return;
    }
    if (trimmed.length > 32 || !RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(trimmed)) {
      setState(() {
        _usernameStatus = 'invalid';
        _usernameHint = 'فقط حروف لاتین، اعداد و _ مجاز است';
      });
      return;
    }
    if (user != null && trimmed.toLowerCase() == user.username.toLowerCase()) {
      setState(() {
        _usernameStatus = 'available';
        _usernameHint = '';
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
        final res = await state.api.get('/users/username-available?username=${Uri.encodeQueryComponent(trimmed)}');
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
        if (mounted) {
          setState(() {
            _usernameStatus = 'invalid';
            _usernameHint = 'بررسی نام کاربری ممکن نشد';
          });
        }
      }
    });
  }

  Future<void> _saveProfile() async {
    final name = _nameCtrl.text.trim();
    final username = _usernameCtrl.text.trim();
    if (name.isEmpty || username.isEmpty || _usernameStatus != 'available') return;
    final state = AppScope.read(context);
    setState(() => _saving = true);
    try {
      await state.updateProfile(
        name: name,
        username: username,
        bio: _bioCtrl.text.trim(),
      );
      if (mounted) {
        _setEditing(false);
        state.showToast('تغییرات پروفایل ذخیره شد', type: 'success');
      }
    } catch (_) {
      state.showToast('ذخیره تغییرات انجام نشد', type: 'error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAndUploadAvatar() async {
    final state = AppScope.read(context);
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1024, imageQuality: 85);
    if (xfile == null || !mounted) return;
    final rawBytes = await xfile.readAsBytes();
    if (!mounted) return;
    final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List?>(
      novaPageRoute(
        fromBottom: true,
        visualEffects: state.visualEffects,
        builder: (_) => DrawingCanvasScreen(initialImageBytes: rawBytes),
      ),
    );
    final bytes = edited ?? rawBytes;
    if (!mounted) return;
    if (bytes.length > 3 * 1024 * 1024) {
      state.showToast('حجم تصویر پروفایل نباید بیشتر از ۳ مگابایت باشد', type: 'error');
      return;
    }
    setState(() => _updatingAvatar = true);
    try {
      final uploaded = await state.files.uploadAvatarBytes(plainBytes: bytes, fileName: xfile.name);
      await state.updateProfile(avatar: uploaded.fileId);
      state.showToast('تصویر پروفایل به‌روزرسانی شد', type: 'success');
    } catch (_) {
      state.showToast('آپلود تصویر پروفایل ناموفق بود', type: 'error');
    } finally {
      if (mounted) setState(() => _updatingAvatar = false);
    }
  }

  Future<void> _removeAvatar() async {
    final state = AppScope.read(context);
    setState(() => _updatingAvatar = true);
    try {
      await state.updateProfile(avatar: '');
      state.showToast('تصویر پروفایل حذف شد', type: 'info');
    } catch (_) {
    } finally {
      if (mounted) setState(() => _updatingAvatar = false);
    }
  }

  Future<void> _openAvatarViewer() async {
    final state = AppScope.read(context);
    final user = state.currentUser;
    if (user == null || user.avatar.isEmpty) return;
    final Uint8List? bytes = await state.files.fetchAndDecryptAvatar(user.avatar);
    if (!mounted || bytes == null) return;
    await Navigator.of(context, rootNavigator: true).push(
      novaPageRoute(
        fromBottom: true,
        visualEffects: state.visualEffects,
        builder: (_) => ImageMediaViewerScreen(bytes: bytes, title: user.name),
      ),
    );
  }

  void _confirmLogout() {
    final state = AppScope.read(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('خروج از حساب کاربری'),
        content: const Text('آیا مطمئن هستید که می‌خواهید از حساب خود خارج شوید؟'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger(context)),
            onPressed: () {
              Navigator.of(ctx).pop();
              state.logout();
            },
            child: const Text('خروج'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.currentUser;
    if (user == null) return const SizedBox.shrink();

    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;
    final headerTop = pad.top + (hasMusic ? 60.0 : 8.0);
    final isChamp = state.chessChampion?.chatId == user.chatId;

    return PopScope(
      canPop: !_isEditing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isEditing) {
          _setEditing(false);
        }
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        body: Stack(
          children: [
            ListView(
              padding: EdgeInsets.fromLTRB(16, headerTop + 66, 16, 108 + pad.bottom),
              children: [
                _buildHeroCard(nova, user, isChamp),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: MotionCurves.standard,
                  child: _isEditing
                      ? _buildEditForm(nova)
                      : _buildViewCards(context, state, nova, user),
                ),
              ],
            ),
            Positioned(
              top: headerTop,
              left: 12,
              right: 12,
              child: _isEditing
                  ? Row(
                      children: [
                        GlassSurface(
                          borderRadius: BorderRadius.circular(999),
                          child: NovaTapButton(
                            onPressed: () => _setEditing(false),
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
                                'ویرایش پروفایل',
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
                        GlassSurface(
                          borderRadius: BorderRadius.circular(999),
                          child: NovaTapButton(
                            onPressed: _saving ? null : _saveProfile,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            borderRadius: BorderRadius.circular(999),
                            color: nova.accent,
                            child: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Text(
                                    'ذخیره',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    )
                  : GlassSurface(
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                      child: Center(
                        child: Text(
                          'پروفایل',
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
      ),
    );
  }

  Widget _buildHeroCard(NovaColors nova, dynamic user, bool isChamp) {
    final orbColor = isChamp ? const Color(0xFFF59E0B) : nova.accent;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isChamp ? const Color(0x66F59E0B) : nova.borderPrimary,
          width: 0.8,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -55,
            right: -35,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [orbColor.withValues(alpha: 0.26), orbColor.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -65,
            left: -45,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [orbColor.withValues(alpha: 0.16), orbColor.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _isEditing ? _pickAndUploadAvatar : _openAvatarViewer,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      EncryptedAvatar(
                        avatar: user.avatar,
                        name: user.name,
                        size: 88,
                        isChessChampion: isChamp,
                      ),
                      if (_updatingAvatar)
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          color: nova.textPrimary,
                        ),
                      ),
                    ),
                    if (user.verified) ...[
                      const SizedBox(width: 6),
                      const VerifiedBadge(size: 20),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '@${user.username}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 14,
                    color: nova.textSecondary,
                    fontFamily: 'Nunito',
                  ),
                ),
                if (_isEditing) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      NovaTapButton(
                        onPressed: _updatingAvatar ? null : _pickAndUploadAvatar,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        borderRadius: BorderRadius.circular(999),
                        color: nova.accentSoft,
                        child: Row(
                          children: [
                            Icon(Icons.photo_camera_outlined, size: 16, color: nova.accent),
                            const SizedBox(width: 6),
                            Text(
                              'آپلود تصویر',
                              style: TextStyle(color: nova.accent, fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      if (user.avatar.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        NovaTapButton(
                          onPressed: _updatingAvatar ? null : _removeAvatar,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          borderRadius: BorderRadius.circular(999),
                          color: AppPalette.danger(context).withValues(alpha: 0.12),
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded, size: 16, color: AppPalette.danger(context)),
                              const SizedBox(width: 6),
                              Text(
                                'حذف تصویر',
                                style: TextStyle(
                                  color: AppPalette.danger(context),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewCards(BuildContext context, dynamic state, NovaColors nova, dynamic user) {
    return Column(
      key: const ValueKey('view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NovaTapButton(
          onPressed: _enterEditMode,
          haptic: true,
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
                  color: nova.accent.withValues(alpha: 0.3),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.edit_outlined, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text(
                  'ویرایش پروفایل',
                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: nova.borderPrimary, width: 0.7),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'اطلاعات حساب',
                style: TextStyle(color: nova.accent, fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              _infoRow(nova, title: 'نام', value: user.name),
              Divider(height: 18, thickness: 0.7, color: nova.borderPrimary),
              _infoRow(
                nova,
                title: 'نام کاربری',
                value: '@${user.username}',
                ltr: true,
                onCopy: () {
                  Clipboard.setData(ClipboardData(text: '@${user.username}'));
                  state.showToast('نام کاربری کپی شد', type: 'success');
                },
              ),
              Divider(height: 18, thickness: 0.7, color: nova.borderPrimary),
              _infoRow(
                nova,
                title: 'شناسه چت',
                value: user.chatId,
                ltr: true,
                onCopy: () {
                  Clipboard.setData(ClipboardData(text: user.chatId));
                  state.showToast('شناسه کپی شد', type: 'success');
                },
              ),
              if (user.registrationDate != null && user.registrationDate!.isNotEmpty) ...[
                Divider(height: 18, thickness: 0.7, color: nova.borderPrimary),
                _infoRow(
                  nova,
                  title: 'تاریخ عضویت',
                  value: toPersianDigits(user.registrationDate!),
                ),
              ],
            ],
          ),
        ),
        if (user.bio.trim().isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: nova.bgSecondary,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: nova.borderPrimary, width: 0.7),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'بیوگرافی',
                  style: TextStyle(color: nova.accent, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  user.bio.trim(),
                  textDirection: isLtrText(user.bio) ? TextDirection.ltr : TextDirection.rtl,
                  style: TextStyle(color: nova.textPrimary, fontSize: 14.5, height: 1.5),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        NovaTapButton(
          onPressed: _confirmLogout,
          haptic: true,
          color: AppPalette.danger(context).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.logout_rounded, color: AppPalette.danger(context), size: 20),
                const SizedBox(width: 8),
                Text(
                  'خروج از حساب کاربری',
                  style: TextStyle(
                    color: AppPalette.danger(context),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditForm(NovaColors nova) {
    return Container(
      key: const ValueKey('edit'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: nova.borderPrimary, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('نام نمایشی', style: TextStyle(fontSize: 12.5, color: nova.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _nameCtrl,
            maxLength: 50,
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: nova.inputBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9999),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('نام کاربری', style: TextStyle(fontSize: 12.5, color: nova.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _usernameCtrl,
            textDirection: TextDirection.ltr,
            maxLength: 32,
            onChanged: _onUsernameChanged,
            decoration: InputDecoration(
              counterText: '',
              prefixText: '@',
              filled: true,
              fillColor: nova.inputBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9999),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_usernameHint.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5, right: 8),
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
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('بیوگرافی', style: TextStyle(fontSize: 12.5, color: nova.textSecondary, fontWeight: FontWeight.w600)),
              Text(
                '${toPersianDigits(_bioCtrl.text.length)}/۱۵۰',
                style: TextStyle(fontSize: 11.5, color: nova.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _bioCtrl,
            maxLength: 150,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'چند خط درباره خودتان بنویسید...',
              hintStyle: TextStyle(color: nova.textTertiary, fontSize: 13.5),
              filled: true,
              fillColor: nova.inputBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(
    NovaColors nova, {
    required String title,
    required String value,
    bool ltr = false,
    VoidCallback? onCopy,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 11.5, color: nova.textSecondary)),
              const SizedBox(height: 2),
              Text(
                value,
                textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: nova.textPrimary,
                  fontFamily: ltr ? 'Nunito' : 'Vazir',
                ),
              ),
            ],
          ),
        ),
        if (onCopy != null)
          NovaTapButton(
            onPressed: onCopy,
            padding: const EdgeInsets.all(8),
            borderRadius: BorderRadius.circular(10),
            color: nova.bgTertiary.withValues(alpha: 0.7),
            child: Icon(Icons.copy_rounded, size: 16, color: nova.textSecondary),
          ),
      ],
    );
  }
}
