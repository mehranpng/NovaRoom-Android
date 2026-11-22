import 'dart:async';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/media_viewers.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import '../widgets/telegram_icons.dart';
import '../widgets/telegram_profile_scaffold.dart';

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

  final _nameFocus = FocusNode();
  final _usernameFocus = FocusNode();
  final _bioFocus = FocusNode();

  String _usernameStatus = 'available';
  String _usernameHint = '';
  Timer? _usernameTimer;

  String? _copiedField;
  Timer? _copyTimer;
  String _resolvedRegDate = '';
  final _moreMenuKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveRegistrationDate());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _bioCtrl.dispose();
    _nameFocus.dispose();
    _usernameFocus.dispose();
    _bioFocus.dispose();
    _usernameTimer?.cancel();
    _copyTimer?.cancel();
    super.dispose();
  }

  Future<void> _resolveRegistrationDate() async {
    if (!mounted) return;
    final state = AppScope.read(context);
    final user = state.currentUser;
    if (user == null) return;
    final existing = (user.registrationDate ?? '').trim();
    if (existing.isNotEmpty) {
      if (_resolvedRegDate != existing) {
        setState(() => _resolvedRegDate = existing);
      }
      return;
    }
    try {
      final res = await state.api.get('/profile/me');
      if (!mounted) return;
      if (res is Map && res['registrationDate'] != null) {
        final d = res['registrationDate'].toString().trim();
        if (d.isNotEmpty) {
          setState(() => _resolvedRegDate = d);
        }
      }
    } catch (_) {}
  }

  void _setEditing(bool editing) {
    setState(() => _isEditing = editing);
    widget.onEditingChanged?.call(editing);
  }

  void _enterEditMode({String? focusField}) {
    final user = AppScope.read(context).currentUser;
    if (user == null) return;
    _nameCtrl.text = user.name;
    _usernameCtrl.text = user.username;
    _bioCtrl.text = user.bio;
    _usernameStatus = 'available';
    _usernameHint = '';
    _setEditing(true);
    if (focusField != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (focusField == 'name') _nameFocus.requestFocus();
        if (focusField == 'username') _usernameFocus.requestFocus();
        if (focusField == 'bio') _bioFocus.requestFocus();
      });
    }
  }

  void _cancelEdit() {
    final user = AppScope.read(context).currentUser;
    if (user != null) {
      _nameCtrl.text = user.name;
      _usernameCtrl.text = user.username;
      _bioCtrl.text = user.bio;
    }
    _usernameTimer?.cancel();
    _usernameStatus = 'available';
    _usernameHint = '';
    _setEditing(false);
  }

  bool get _canSave {
    return _isEditing &&
        _nameCtrl.text.trim().isNotEmpty &&
        _usernameCtrl.text.trim().isNotEmpty &&
        _usernameStatus == 'available' &&
        !_saving;
  }

  void _copyField(String field, String text, String toastText) {
    Clipboard.setData(ClipboardData(text: text));
    AppScope.read(context).showToast(toastText, type: 'success');
    _copyTimer?.cancel();
    setState(() => _copiedField = field);
    _copyTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedField = null);
    });
  }

  void _onUsernameChanged(String val) {
    final user = AppScope.read(context).currentUser;
    final trimmed = val.trim();
    _usernameTimer?.cancel();
    if (trimmed.isEmpty) {
      setState(() {
        _usernameStatus = 'invalid';
        _usernameHint = 'نام کاربری الزامی است.';
      });
      return;
    }
    if (trimmed.length < 3) {
      setState(() {
        _usernameStatus = 'invalid';
        _usernameHint = 'نام کاربری باید حداقل ۳ کاراکتر باشد.';
      });
      return;
    }
    if (trimmed.length > 32 || !RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(trimmed)) {
      setState(() {
        _usernameStatus = 'invalid';
        _usernameHint = 'فقط حروف لاتین، اعداد و آندرلاین.';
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
        final res = await state.api.get(
          '/users/username-available?username=${Uri.encodeQueryComponent(trimmed)}',
        );
        if (!mounted) return;
        setState(() {
          if (res is Map && res['available'] == true) {
            _usernameStatus = 'available';
            _usernameHint = 'نام کاربری قابل استفاده است.';
          } else {
            _usernameStatus = 'taken';
            _usernameHint = 'این نام کاربری قبلاً گرفته شده.';
          }
        });
      } catch (_) {
        if (mounted) {
          setState(() {
            _usernameStatus = 'invalid';
            _usernameHint = 'بررسی نام کاربری ممکن نشد.';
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
      state.showToast('ذخیره تغییرات پروفایل انجام نشد.', type: 'error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _isGifBytes(Uint8List bytes, String fileName) {
    if (fileName.toLowerCase().endsWith('.gif')) return true;
    if (bytes.length >= 4 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return true;
    }
    return false;
  }

  Future<void> _pickAndUploadAvatar() async {
    final state = AppScope.read(context);
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (xfile == null || !mounted) return;
    final rawBytes = await xfile.readAsBytes();
    if (!mounted) return;
    if (_isGifBytes(rawBytes, xfile.name)) {
      state.showToast(
        'فرمت GIF برای عکس پروفایل پشتیبانی نمی‌شود. لطفاً یک تصویر ثابت انتخاب کنید.',
        type: 'error',
      );
      return;
    }
    final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List?>(
      novaPageRoute(
        fromBottom: true,
        visualEffects: state.visualEffects,
        builder: (_) => DrawingCanvasScreen(
          initialImageBytes: rawBytes,
          squareCrop: true,
        ),
      ),
    );
    if (edited == null || !mounted) return;
    if (edited.length > 3 * 1024 * 1024) {
      state.showToast('حجم تصویر پروفایل نباید بیشتر از ۳ مگابایت باشد', type: 'error');
      return;
    }
    setState(() => _updatingAvatar = true);
    String? uploadedFileId;
    try {
      final uploaded = await state.files.uploadAvatarBytes(
        plainBytes: edited,
        fileName: xfile.name,
      );
      uploadedFileId = uploaded.fileId;
      await state.updateProfile(avatar: uploaded.fileId);
      state.showToast('تصویر پروفایل به‌روزرسانی شد', type: 'success');
    } catch (_) {
      if (uploadedFileId != null && uploadedFileId.isNotEmpty) {
        await state.files.deleteUploadedFileQuietly(uploadedFileId);
      }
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
      state.showToast('حذف تصویر انجام نشد', type: 'error');
    } finally {
      if (mounted) setState(() => _updatingAvatar = false);
    }
  }

  Future<void> _openAvatarViewerWithBytes(Uint8List bytes, String title) async {
    final state = AppScope.read(context);
    await Navigator.of(context, rootNavigator: true).push(
      novaPageRoute(
        fromBottom: true,
        visualEffects: state.visualEffects,
        builder: (_) => ImageMediaViewerScreen(bytes: bytes, title: title),
      ),
    );
  }

  Future<void> _openAvatarViewer() async {
    final state = AppScope.read(context);
    final user = state.currentUser;
    if (user == null || user.avatar.isEmpty) return;
    final bytes = await state.files.fetchAndDecryptAvatar(user.avatar);
    if (!mounted || bytes == null) return;
    await _openAvatarViewerWithBytes(bytes, user.name);
  }

  void _showAvatarOptionsSheet(bool hasAvatar) {
    if (!hasAvatar) {
      _pickAndUploadAvatar();
      return;
    }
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
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: Icon(Icons.photo_camera_outlined, color: nova.accent),
                title: Text(
                  'انتخاب تصویر جدید',
                  style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndUploadAvatar();
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: Icon(Icons.visibility_outlined, color: nova.textPrimary),
                title: Text(
                  'مشاهده تصویر',
                  style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openAvatarViewer();
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: Icon(Icons.delete_outline_rounded, color: AppPalette.danger(context)),
                title: Text(
                  'حذف تصویر',
                  style: TextStyle(
                    color: AppPalette.danger(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _removeAvatar();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openMoreMenu(AppState state, AppUser user) async {
    final selected = await showTelegramBlurredMenu<String>(
      context,
      anchorKey: _moreMenuKey,
      items: [
        const TelegramBlurredMenuItem(
          value: 'edit',
          icon: TgProfileEditIcon(size: 20),
          label: 'ویرایش اطلاعات',
        ),
        const TelegramBlurredMenuItem(
          value: 'avatar',
          icon: TgProfilePhotoIcon(size: 20),
          label: 'تغییر تصویر پروفایل',
        ),
        const TelegramBlurredMenuItem(
          value: 'copy_username',
          icon: TgChatlistMentionIcon(size: 20),
          label: 'کپی نام کاربری',
        ),
        const TelegramBlurredMenuItem(
          value: 'copy_id',
          icon: Icon(Icons.tag_rounded, size: 20),
          label: 'کپی شناسه چت',
        ),
        const TelegramBlurredMenuItem(
          value: 'logout',
          icon: TgProfileLeaveIcon(size: 20),
          label: 'خروج از حساب کاربری',
          isDanger: true,
        ),
      ],
    );
    if (!mounted || selected == null) return;
    switch (selected) {
      case 'edit':
        _enterEditMode();
        break;
      case 'avatar':
        _showAvatarOptionsSheet(user.avatar.isNotEmpty);
        break;
      case 'copy_username':
        _copyField('username', '@${user.username}', 'نام کاربری کپی شد');
        break;
      case 'copy_id':
        _copyField('chatId', user.chatId, 'شناسه کپی شد');
        break;
      case 'logout':
        _confirmLogout();
        break;
    }
  }

  void _confirmLogout() {
    final state = AppScope.read(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('خروج از حساب کاربری؟'),
        content: const Text(
          'با خروج از حساب، برای ورود مجدد باید ایمیل و رمز عبور خود را وارد کنید.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('لغو'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.danger(context),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              state.logout();
            },
            child: const Text('خروج از حساب'),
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
    final hasMusic = state.playingAudioFile != null;
    final isChamp = state.chessChampion?.chatId == user.chatId;
    final regDate = (user.registrationDate ?? '').trim().isNotEmpty
        ? user.registrationDate!.trim()
        : _resolvedRegDate;

    return PopScope(
      canPop: !_isEditing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isEditing) {
          _cancelEdit();
        }
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        body: AnimatedSwitcher(
          duration: state.visualEffects
              ? const Duration(milliseconds: 260)
              : Duration.zero,
          switchInCurve: MotionCurves.standard,
          switchOutCurve: MotionCurves.standard,
          child: _isEditing
              ? _buildEditScaffold(context, state, nova, user, isChamp, hasMusic)
              : _buildViewScaffold(
                  context,
                  state,
                  nova,
                  user,
                  isChamp,
                  hasMusic,
                  regDate,
                ),
        ),
      ),
    );
  }

  Widget _buildViewScaffold(
    BuildContext context,
    AppState state,
    NovaColors nova,
    AppUser user,
    bool isChamp,
    bool hasMusic,
    String regDate,
  ) {
    final bioText = user.bio.trim();
    return TelegramProfileScaffold(
      key: const ValueKey('profile-view'),
      avatar: user.avatar,
      name: user.name,
      verified: user.verified,
      isChessChampion: isChamp,
      subtitle: 'آنلاین',
      subtitleIsAccent: true,
      secondarySubtitle: user.username.isNotEmpty ? '@${user.username}' : null,
      showBack: false,
      showCameraBadge: true,
      updatingAvatar: _updatingAvatar,
      extraTopOffset: hasMusic ? 56.0 : 0.0,
      bottomPadding: 108.0,
      onCameraTap: () => _showAvatarOptionsSheet(user.avatar.isNotEmpty),
      onEmptyAvatarTap: _pickAndUploadAvatar,
      onOpenFullScreenAvatar: (bytes) => _openAvatarViewerWithBytes(bytes, user.name),
      trailingActions: [
        Container(
          key: _moreMenuKey,
          child: NovaTapButton(
            onPressed: () => _openMoreMenu(state, user),
            borderRadius: BorderRadius.circular(999),
            haptic: true,
            child: const Center(child: Icon(Icons.more_vert_rounded, size: 20)),
          ),
        ),
        NovaTapButton(
          onPressed: () => _enterEditMode(),
          borderRadius: BorderRadius.circular(999),
          haptic: true,
          child: Center(
            child: Builder(
              builder: (ctx) => TgProfileEditIcon(
                size: 20,
                color: IconTheme.of(ctx).color,
              ),
            ),
          ),
        ),
      ],
      actionItems: [
        TelegramProfileActionItem(
          iconBuilder: (color, filled) =>
              TgProfilePhotoIcon(size: 22, color: color, filled: filled),
          label: 'تغییر تصویر',
          onTap: () => _showAvatarOptionsSheet(user.avatar.isNotEmpty),
        ),
        TelegramProfileActionItem(
          iconBuilder: (color, filled) =>
              TgProfileEditIcon(size: 22, color: color, filled: filled),
          label: 'ویرایش',
          onTap: () => _enterEditMode(),
        ),
        TelegramProfileActionItem(
          iconBuilder: (color, _) => TgChatlistMentionIcon(size: 21, color: color),
          label: 'نام کاربری',
          onTap: () => _enterEditMode(focusField: 'username'),
        ),
        TelegramProfileActionItem(
          iconBuilder: (color, _) => TgProfileLeaveIcon(size: 22, color: color),
          label: 'خروج',
          isDanger: true,
          onTap: _confirmLogout,
        ),
      ],
      children: [
        buildTelegramProfileSectionHeader(nova, 'اطلاعات حساب'),
        buildTelegramProfileIsland(
          nova,
          children: [
            buildTelegramDetailCell(
              nova,
              icon: Icons.person_outline_rounded,
              value: user.name,
              label: 'نام',
              onTap: () => _enterEditMode(focusField: 'name'),
            ),
            telegramProfileDivider(nova),
            buildTelegramDetailCell(
              nova,
              icon: Icons.alternate_email_rounded,
              value: '@${user.username}',
              label: 'نام کاربری',
              valueLtr: true,
              isCopied: _copiedField == 'username',
              onTap: () => _copyField('username', '@${user.username}', 'نام کاربری کپی شد'),
              onCopy: () => _copyField('username', '@${user.username}', 'نام کاربری کپی شد'),
            ),
            telegramProfileDivider(nova),
            buildTelegramDetailCell(
              nova,
              icon: Icons.info_outline_rounded,
              value: bioText.isNotEmpty ? bioText : 'هنوز بیوگرافی اضافه نکرده‌اید.',
              label: 'بیوگرافی',
              isPlaceholder: bioText.isEmpty,
              valueLtr: bioText.isNotEmpty && isLtrText(bioText),
              isCopied: _copiedField == 'bio',
              onTap: bioText.isEmpty
                  ? () => _enterEditMode(focusField: 'bio')
                  : () => _copyField('bio', bioText, 'بیوگرافی کپی شد'),
            ),
            telegramProfileDivider(nova),
            buildTelegramDetailCell(
              nova,
              icon: Icons.tag_rounded,
              value: user.chatId,
              label: 'شناسه چت',
              valueLtr: true,
              valueMono: true,
              isCopied: _copiedField == 'chatId',
              onTap: () => _copyField('chatId', user.chatId, 'شناسه کپی شد'),
              onCopy: () => _copyField('chatId', user.chatId, 'شناسه کپی شد'),
            ),
            if (regDate.isNotEmpty) ...[
              telegramProfileDivider(nova),
              buildTelegramDetailCell(
                nova,
                icon: Icons.calendar_today_outlined,
                value: toPersianDigits(regDate),
                label: 'تاریخ عضویت',
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        buildTelegramProfileIsland(
          nova,
          children: [
            NovaTapButton(
              onPressed: _confirmLogout,
              haptic: true,
              borderRadius: BorderRadius.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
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
        ),
      ],
    );
  }

  Widget _buildEditScaffold(
    BuildContext context,
    AppState state,
    NovaColors nova,
    AppUser user,
    bool isChamp,
    bool hasMusic,
  ) {
    final pad = MediaQuery.paddingOf(context);
    final bioIsLtr = _bioCtrl.text.isNotEmpty && isLtrText(_bioCtrl.text);

    return NovaSimpleHeaderScaffold(
      key: const ValueKey('profile-edit'),
      title: 'ویرایش پروفایل',
      showBack: true,
      onBack: _cancelEdit,
      extraTopOffset: hasMusic ? 56.0 : 0.0,
      trailing: NovaHeaderPillButton(
        onPressed: _canSave ? _saveProfile : null,
        color: _canSave ? nova.accent : nova.bgTertiary,
        child: _saving
            ? const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  ),
                  SizedBox(width: 6),
                  Text(
                    'در حال ذخیره',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_rounded,
                    size: 17,
                    color: _canSave ? Colors.white : nova.textTertiary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'ذخیره',
                    style: TextStyle(
                      color: _canSave ? Colors.white : nova.textTertiary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
      bodyBuilder: (context, topPadding) => ListView(
        padding: EdgeInsets.fromLTRB(16, topPadding + 6, 16, 40 + pad.bottom),
        children: [
          Center(
            child: Column(
              children: [
                GestureDetector(
                  onTap: _updatingAvatar ? null : _pickAndUploadAvatar,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      EncryptedAvatar(
                        avatar: user.avatar,
                        name: user.name,
                        size: 94,
                        isChessChampion: isChamp,
                      ),
                      if (_updatingAvatar)
                        Container(
                          width: 94,
                          height: 94,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          ),
                        ),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: nova.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: nova.bgPrimary, width: 2.2),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      NovaTapButton(
                        onPressed: _updatingAvatar ? null : _pickAndUploadAvatar,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                        borderRadius: BorderRadius.circular(999),
                        color: nova.accentSoft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TgProfilePhotoIcon(size: 16, color: nova.accent),
                            const SizedBox(width: 6),
                            Text(
                              _updatingAvatar ? 'در حال آپلود...' : 'آپلود تصویر',
                              style: TextStyle(
                                color: nova.accent,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (user.avatar.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        NovaTapButton(
                          onPressed: _updatingAvatar ? null : _removeAvatar,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          borderRadius: BorderRadius.circular(999),
                          color: AppPalette.danger(context).withValues(alpha: 0.12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                                color: AppPalette.danger(context),
                              ),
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
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: buildTelegramProfileSectionHeader(nova, 'نام نمایشی')),
              if (isChamp) const ChessChampionBadge(size: 16),
            ],
          ),
          buildTelegramProfileIsland(
            nova,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: TextField(
                  controller: _nameCtrl,
                  focusNode: _nameFocus,
                  maxLength: 50,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: nova.textPrimary, fontSize: 15.5),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'نام شما',
                    hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14.5),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          buildTelegramProfileSectionHeader(
            nova,
            'بیوگرافی',
            trailing: '${toPersianDigits(_bioCtrl.text.length)}/${toPersianDigits(150)}',
          ),
          buildTelegramProfileIsland(
            nova,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: TextField(
                  controller: _bioCtrl,
                  focusNode: _bioFocus,
                  maxLength: 150,
                  minLines: 2,
                  maxLines: 5,
                  textDirection: bioIsLtr ? TextDirection.ltr : TextDirection.rtl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    color: nova.textPrimary,
                    fontSize: 15,
                    height: 1.5,
                    fontFamily: bioIsLtr ? 'Nunito' : 'Vazir',
                    fontFamilyFallback: const ['Vazir', 'Nunito', 'sans-serif'],
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'درباره خود چیزی بنویسید...',
                    hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ],
          ),
          buildTelegramProfileSectionFooter(
            nova,
            'می‌توانید چند خط درباره خودتان بنویسید.',
          ),
          const SizedBox(height: 14),
          buildTelegramProfileSectionHeader(nova, 'نام کاربری'),
          buildTelegramProfileIsland(
            nova,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: TextField(
                  controller: _usernameCtrl,
                  focusNode: _usernameFocus,
                  textDirection: TextDirection.ltr,
                  maxLength: 32,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9_]')),
                  ],
                  onChanged: _onUsernameChanged,
                  style: TextStyle(
                    color: nova.textPrimary,
                    fontSize: 15.5,
                    fontFamily: 'Nunito',
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    prefixText: '@',
                    prefixStyle: TextStyle(
                      color: nova.accent,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Nunito',
                    ),
                    hintText: 'username',
                    hintStyle: TextStyle(
                      color: nova.textTertiary,
                      fontSize: 14.5,
                      fontFamily: 'Nunito',
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (_usernameHint.isNotEmpty) ...[
                telegramProfileDivider(nova, indent: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      if (_usernameStatus == 'checking')
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: nova.textSecondary,
                          ),
                        )
                      else
                        Icon(
                          _usernameStatus == 'available'
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          size: 16,
                          color: _usernameStatus == 'available'
                              ? AppPalette.success(context)
                              : AppPalette.danger(context),
                        ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _usernameHint,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _usernameStatus == 'available'
                                ? AppPalette.success(context)
                                : (_usernameStatus == 'checking'
                                    ? nova.textSecondary
                                    : AppPalette.danger(context)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          buildTelegramProfileSectionFooter(
            nova,
            'افراد دیگر می‌توانند با این نام کاربری شما را پیدا کنند. حداقل ۳ کاراکتر از حروف لاتین، اعداد و _ مجاز است.',
          ),
        ],
      ),
    );
  }
}
