import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/media_viewers.dart';
import '../widgets/screen_transition.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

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

  void _enterEditMode() {
    final user = AppScope.read(context).currentUser;
    if (user == null) return;
    _nameCtrl.text = user.name;
    _usernameCtrl.text = user.username;
    _bioCtrl.text = user.bio;
    setState(() {
      _isEditing = true;
      _usernameStatus = 'available';
      _usernameHint = '';
    });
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
        setState(() => _isEditing = false);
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
    final bytes = await xfile.readAsBytes();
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
    await Navigator.of(context).push(
      CupertinoPageRoute(
        fullscreenDialog: true,
        builder: (_) => ImageMediaViewerScreen(bytes: bytes, title: user.name),
      ),
    );
  }

  void _confirmLogout() {
    final state = AppScope.read(context);
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('خروج از حساب'),
        content: const Text('آیا می‌خواهید از حساب کاربری خود خارج شوید؟'),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
          CupertinoDialogAction(
            isDestructiveAction: true,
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
    final accent = state.accentColorFor(context);
    final isChamp = user.isChessChampion || state.chessChampion?.chatId == user.chatId;

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        middle: Text(_isEditing ? 'ویرایش پروفایل' : 'پروفایل', style: const TextStyle(fontWeight: FontWeight.w700)),
        leading: _isEditing
            ? IosTapButton(
                onPressed: () => setState(() => _isEditing = false),
                padding: const EdgeInsets.all(6),
                child: Text('لغو', style: TextStyle(color: AppPalette.textSecondary(context), fontSize: 15)),
              )
            : null,
        trailing: _isEditing
            ? IosTapButton(
                onPressed: _saving ? null : _saveProfile,
                padding: const EdgeInsets.all(6),
                child: _saving
                    ? CupertinoActivityIndicator(color: accent)
                    : Text('ذخیره', style: TextStyle(color: accent, fontSize: 15, fontWeight: FontWeight.w600)),
              )
            : IosTapButton(
                onPressed: _enterEditMode,
                padding: const EdgeInsets.all(6),
                child: Icon(CupertinoIcons.pencil, size: 20, color: accent),
              ),
      ),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          key: ValueKey(_isEditing),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 100),
            children: [
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _isEditing ? _pickAndUploadAvatar : _openAvatarViewer,
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          EncryptedAvatar(
                            avatar: user.avatar,
                            name: user.name,
                            size: 96,
                            isChessChampion: isChamp,
                          ),
                          if (_updatingAvatar)
                            const Positioned.fill(
                              child: Center(child: CupertinoActivityIndicator()),
                            ),
                          if (_isEditing)
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppPalette.bgPrimary(context), width: 2),
                              ),
                              child: const Icon(CupertinoIcons.camera_fill, size: 15, color: CupertinoColors.white),
                            ),
                        ],
                      ),
                    ),
                    if (_isEditing && user.avatar.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      IosTapButton(
                        onPressed: _updatingAvatar ? null : _removeAvatar,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        backgroundColor: AppPalette.danger(context).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        child: Text('حذف تصویر پروفایل', style: TextStyle(color: AppPalette.danger(context), fontSize: 12.5)),
                      ),
                    ],
                    if (!_isEditing) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            user.name,
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(context)),
                          ),
                          if (user.verified) ...[
                            const SizedBox(width: 6),
                            const VerifiedBadgeIcon(size: 19),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '@${user.username}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 14, color: accent),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (_isEditing)
                _card(
                  context,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('نام نمایشی', style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary(context))),
                      const SizedBox(height: 6),
                      CupertinoTextField(controller: _nameCtrl, padding: const EdgeInsets.all(11)),
                      const SizedBox(height: 12),
                      Text('نام کاربری', style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary(context))),
                      const SizedBox(height: 6),
                      CupertinoTextField(
                        controller: _usernameCtrl,
                        textDirection: TextDirection.ltr,
                        padding: const EdgeInsets.all(11),
                        onChanged: _onUsernameChanged,
                      ),
                      if (_usernameHint.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _usernameHint,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _usernameStatus == 'available'
                                  ? AppPalette.success(context)
                                  : (_usernameStatus == 'checking'
                                      ? AppPalette.textSecondary(context)
                                      : AppPalette.danger(context)),
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Text('بیوگرافی (رمزنگاری شده)', style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary(context))),
                      const SizedBox(height: 6),
                      CupertinoTextField(
                        controller: _bioCtrl,
                        minLines: 2,
                        maxLines: 4,
                        padding: const EdgeInsets.all(11),
                      ),
                    ],
                  ),
                )
              else ...[
                _card(
                  context,
                  Column(
                    children: [
                      _infoRow(
                        context,
                        icon: CupertinoIcons.at,
                        title: 'نام کاربری',
                        value: '@${user.username}',
                        ltr: true,
                        onCopy: () {
                          Clipboard.setData(ClipboardData(text: '@${user.username}'));
                          state.showToast('نام کاربری کپی شد', type: 'success');
                        },
                      ),
                      if (user.bio.trim().isNotEmpty) ...[
                        _divider(context),
                        _infoRow(
                          context,
                          icon: CupertinoIcons.doc_text,
                          title: 'بیوگرافی',
                          value: user.bio.trim(),
                          ltr: isLtrText(user.bio),
                        ),
                      ],
                      _divider(context),
                      _infoRow(
                        context,
                        icon: CupertinoIcons.number,
                        title: 'شناسه کاربری',
                        value: user.chatId,
                        ltr: true,
                        onCopy: () {
                          Clipboard.setData(ClipboardData(text: user.chatId));
                          state.showToast('شناسه کپی شد', type: 'success');
                        },
                      ),
                      if (user.registrationDate != null && user.registrationDate!.isNotEmpty) ...[
                        _divider(context),
                        _infoRow(
                          context,
                          icon: CupertinoIcons.calendar,
                          title: 'تاریخ عضویت',
                          value: toPersianDigits(user.registrationDate!),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                IosTapButton(
                  onPressed: _confirmLogout,
                  backgroundColor: AppPalette.danger(context).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.square_arrow_left, color: AppPalette.danger(context), size: 19),
                      const SizedBox(width: 8),
                      Text(
                        'خروج از حساب کاربری',
                        style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Widget child) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.bgSecondary(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.border(context), width: 0.5),
      ),
      child: child,
    );
  }

  Widget _divider(BuildContext context) {
    return Container(
      height: 0.5,
      margin: const EdgeInsets.symmetric(vertical: 8),
      color: AppPalette.border(context),
    );
  }

  Widget _infoRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    bool ltr = false,
    VoidCallback? onCopy,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppPalette.textSecondary(context)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary(context))),
              const SizedBox(height: 2),
              Text(
                value,
                textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
                style: TextStyle(fontSize: 14, color: AppPalette.textPrimary(context)),
              ),
            ],
          ),
        ),
        if (onCopy != null)
          IosTapButton(
            onPressed: onCopy,
            padding: const EdgeInsets.all(6),
            child: Icon(CupertinoIcons.doc_on_doc, size: 16, color: AppPalette.textSecondary(context)),
          ),
      ],
    );
  }
}
