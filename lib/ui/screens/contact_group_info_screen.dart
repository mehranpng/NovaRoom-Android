import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/media_viewers.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';

class ContactGroupInfoScreen extends StatefulWidget {
  final AppUser user;
  final String? chatId;
  final bool membershipClosed;
  final void Function(String chatId)? onOpenChat;
  final VoidCallback? onLeftGroup;

  const ContactGroupInfoScreen({
    super.key,
    required this.user,
    this.chatId,
    this.membershipClosed = false,
    this.onOpenChat,
    this.onLeftGroup,
  });

  @override
  State<ContactGroupInfoScreen> createState() => _ContactGroupInfoScreenState();
}

class _ContactGroupInfoScreenState extends State<ContactGroupInfoScreen> {
  bool _loadingMembers = false;
  bool _canManageGroup = false;
  bool _editingGroup = false;
  bool _savingGroup = false;
  bool _membershipClosed = false;
  final _groupNameCtrl = TextEditingController();
  String _groupAvatar = '';

  List<AppUser> _members = [];
  List<AppUser> _bannedUsers = [];
  int _totalMembers = 0;
  int _onlineMembers = 0;
  String _memberSearch = '';
  String _registrationDate = '';

  bool get _isGroup =>
      widget.user.isGroup ||
      widget.user.chatId.startsWith('grp_') ||
      (widget.chatId?.startsWith('grp_') ?? false);

  @override
  void initState() {
    super.initState();
    _membershipClosed = widget.membershipClosed;
    _groupNameCtrl.text = widget.user.name;
    _groupAvatar = widget.user.avatar;
    _registrationDate = widget.user.registrationDate ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetails());
  }

  @override
  void dispose() {
    _groupNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? widget.user.chatId;

    if (_isGroup) {
      setState(() => _loadingMembers = true);
      try {
        final results = await Future.wait([
          state.api.get('/chats/${Uri.encodeComponent(cid)}/members'),
          state.api.get('/chats/${Uri.encodeComponent(cid)}/stats'),
        ]);

        if (!mounted) return;
        final mRes = results[0];
        if (mRes is Map) {
          _canManageGroup =
              mRes['canManage'] == true || mRes['isCreator'] == true || state.currentUser?.adminLevel == 'admin0';
          final rawMembers = mRes['members'];
          final list = <AppUser>[];
          if (rawMembers is Map) {
            rawMembers.forEach((k, v) {
              if (v is Map) {
                list.add(AppUser.fromJson(Map<String, dynamic>.from(v)));
              }
            });
          } else if (rawMembers is List) {
            for (final v in rawMembers) {
              if (v is Map) {
                list.add(AppUser.fromJson(Map<String, dynamic>.from(v)));
              }
            }
          }
          _members = list;
        }
        final sRes = results[1];
        if (sRes is Map) {
          _totalMembers = (sRes['totalMembers'] is num) ? (sRes['totalMembers'] as num).toInt() : _members.length;
          _onlineMembers = (sRes['onlineMembers'] is num) ? (sRes['onlineMembers'] as num).toInt() : 0;
        }
        if (_canManageGroup) {
          try {
            final bRes = await state.api.get('/groups/${Uri.encodeComponent(cid)}/bans');
            if (mounted && bRes is Map && bRes['bans'] is List) {
              _bannedUsers = (bRes['bans'] as List)
                  .whereType<Map>()
                  .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
                  .toList();
            }
          } catch (_) {}
        }
      } catch (_) {
      } finally {
        if (mounted) setState(() => _loadingMembers = false);
      }
    } else if (_registrationDate.isEmpty && widget.user.username.isNotEmpty) {
      try {
        final uRes = await state.api.get('/users/by-username/${Uri.encodeComponent(widget.user.username)}');
        if (mounted && uRes is Map && uRes['registrationDate'] != null) {
          setState(() => _registrationDate = uRes['registrationDate'].toString());
        }
      } catch (_) {}
    }
  }

  Future<void> _pickGroupAvatar() async {
    final state = AppScope.read(context);
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1024, imageQuality: 85);
    if (xfile == null || !mounted) return;
    final rawBytes = await xfile.readAsBytes();
    if (!mounted) return;
    final edited = await Navigator.of(context).push<Uint8List?>(
      novaPageRoute(
        builder: (_) => DrawingCanvasScreen(initialImageBytes: rawBytes),
        fromBottom: true,
        visualEffects: state.visualEffects,
      ),
    );
    final bytes = edited ?? rawBytes;
    if (!mounted) return;
    if (bytes.length > 3 * 1024 * 1024) {
      state.showToast('حجم تصویر پروفایل نباید بیشتر از ۳ مگابایت باشد', type: 'error');
      return;
    }
    setState(() => _savingGroup = true);
    try {
      final uploaded = await state.files.uploadAvatarBytes(plainBytes: bytes, fileName: xfile.name);
      if (mounted) setState(() => _groupAvatar = uploaded.fileId);
    } catch (_) {
      state.showToast('آپلود تصویر ناموفق بود', type: 'error');
    } finally {
      if (mounted) setState(() => _savingGroup = false);
    }
  }

  Future<void> _saveGroupEdit() async {
    final name = _groupNameCtrl.text.trim();
    if (name.length < 3) {
      AppScope.read(context).showToast('نام گروه باید حداقل ۳ کاراکتر باشد', type: 'error');
      return;
    }
    final state = AppScope.read(context);
    final cid = widget.chatId ?? widget.user.chatId;
    setState(() => _savingGroup = true);
    try {
      await state.api.put('/groups/${Uri.encodeComponent(cid)}', body: {
        'name': name,
        'avatar': _groupAvatar,
        'membershipClosed': _membershipClosed,
      });
      await state.loadChats();
      if (!mounted) return;
      setState(() => _editingGroup = false);
      state.showToast('اطلاعات گروه ذخیره شد', type: 'success');
    } catch (_) {
      state.showToast('ذخیره تغییرات انجام نشد', type: 'error');
    } finally {
      if (mounted) setState(() => _savingGroup = false);
    }
  }

  Future<void> _banMember(AppUser member) async {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? widget.user.chatId;
    try {
      await state.api.post('/groups/${Uri.encodeComponent(cid)}/ban/${Uri.encodeComponent(member.chatId)}');
      state.showToast('${member.name} از گروه حذف و مسدود شد', type: 'info');
      await _loadDetails();
    } catch (_) {
      state.showToast('عملیات ناموفق بود', type: 'error');
    }
  }

  Future<void> _unbanMember(AppUser member) async {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? widget.user.chatId;
    try {
      await state.api.delete('/groups/${Uri.encodeComponent(cid)}/ban/${Uri.encodeComponent(member.chatId)}');
      state.showToast('رفع مسدودیت ${member.name} انجام شد', type: 'success');
      await _loadDetails();
    } catch (_) {}
  }

  Future<void> _leaveGroup() async {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? widget.user.chatId;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('خروج از گروه'),
        content: const Text('آیا مطمئن هستید که می‌خواهید از این گروه خارج شوید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger(context)),
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await state.api.post('/groups/${Uri.encodeComponent(cid)}/leave');
                await state.loadChats();
                if (mounted) {
                  Navigator.of(context).pop();
                  widget.onLeftGroup?.call();
                }
              } catch (_) {
                state.showToast('خروج از گروه انجام نشد', type: 'error');
              }
            },
            child: const Text('خروج'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAvatarFullScreen() async {
    final avatar = _isGroup ? _groupAvatar : widget.user.avatar;
    if (avatar.isEmpty) return;
    final state = AppScope.read(context);
    final Uint8List? bytes = await state.files.fetchAndDecryptAvatar(avatar);
    if (!mounted || bytes == null) return;
    await Navigator.of(context).push(
      novaPageRoute(
        fromBottom: true,
        visualEffects: state.visualEffects,
        builder: (_) => ImageMediaViewerScreen(bytes: bytes, title: widget.user.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final isBlocked = state.isUserBlocked(widget.user.chatId);
    final isChamp = state.chessChampion?.chatId == widget.user.chatId;

    final filteredMembers = _memberSearch.trim().isEmpty
        ? _members
        : _members
            .where((m) =>
                m.name.toLowerCase().contains(_memberSearch.toLowerCase()) ||
                m.username.toLowerCase().contains(_memberSearch.toLowerCase()))
            .toList();

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: ScreenTransitionWrapper(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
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
                            _isGroup
                                ? (_editingGroup ? 'تنظیمات گروه' : 'اطلاعات گروه')
                                : 'اطلاعات مخاطب',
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
                    if (_isGroup && _canManageGroup)
                      GlassSurface(
                        borderRadius: BorderRadius.circular(999),
                        child: NovaTapButton(
                          onPressed: () => setState(() => _editingGroup = !_editingGroup),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          borderRadius: BorderRadius.circular(999),
                          child: Icon(
                            _editingGroup ? Icons.close_rounded : Icons.settings_outlined,
                            color: nova.accent,
                            size: 20,
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: 44),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    _buildHeroCard(nova, isChamp, isBlocked),
                    const SizedBox(height: 16),
                    if (_editingGroup && _isGroup) ...[
                      _buildGroupEditCard(nova),
                      const SizedBox(height: 16),
                    ],
                    if (!_isGroup) ...[
                      if (widget.user.chatId != state.currentUser?.chatId)
                        Row(
                          children: [
                            if (widget.onOpenChat != null) ...[
                              Expanded(
                                child: NovaTapButton(
                                  onPressed: () async {
                                    final nav = Navigator.of(context);
                                    final cid = await state.openDirectChatWithUser(widget.user);
                                    if (mounted && cid != null) {
                                      nav.pop();
                                      widget.onOpenChat?.call(cid);
                                    }
                                  },
                                  color: nova.accent,
                                  borderRadius: BorderRadius.circular(9999),
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 17),
                                      SizedBox(width: 8),
                                      Text(
                                        'ارسال پیام',
                                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: NovaTapButton(
                                onPressed: () => _confirmBlock(state, isBlocked),
                                color: AppPalette.danger(context).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(9999),
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      isBlocked ? Icons.lock_open_rounded : Icons.block_rounded,
                                      color: AppPalette.danger(context),
                                      size: 17,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isBlocked ? 'آنبلاک کردن' : 'بلاک کردن',
                                      style: TextStyle(
                                        color: AppPalette.danger(context),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (widget.user.bio.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _card(
                          nova,
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'بیوگرافی',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: nova.accent,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                widget.user.bio.trim(),
                                textDirection: isLtrText(widget.user.bio) ? TextDirection.ltr : TextDirection.rtl,
                                style: TextStyle(fontSize: 14.5, color: nova.textPrimary, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      _card(
                        nova,
                        Column(
                          children: [
                            if (widget.user.username.isNotEmpty) ...[
                              _infoRow(
                                nova,
                                icon: Icons.alternate_email_rounded,
                                title: 'نام کاربری',
                                value: '@${widget.user.username}',
                                ltr: true,
                                onCopy: () {
                                  Clipboard.setData(ClipboardData(text: '@${widget.user.username}'));
                                  state.showToast('نام کاربری کپی شد', type: 'success');
                                },
                              ),
                              _divider(nova),
                            ],
                            _infoRow(
                              nova,
                              icon: Icons.tag_rounded,
                              title: 'شناسه چت',
                              value: widget.user.chatId,
                              ltr: true,
                              onCopy: () {
                                Clipboard.setData(ClipboardData(text: widget.user.chatId));
                                state.showToast('شناسه کپی شد', type: 'success');
                              },
                            ),
                            if (_registrationDate.isNotEmpty) ...[
                              _divider(nova),
                              _infoRow(
                                nova,
                                icon: Icons.calendar_today_rounded,
                                title: 'تاریخ عضویت',
                                value: toPersianDigits(_registrationDate),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ] else ...[
                      if (widget.user.username.isNotEmpty) ...[
                        _card(
                          nova,
                          _infoRow(
                            nova,
                            icon: Icons.link_rounded,
                            title: 'لینک دعوت',
                            value: widget.user.username,
                            ltr: true,
                            onCopy: () {
                              Clipboard.setData(ClipboardData(text: widget.user.username));
                              state.showToast('لینک دعوت کپی شد', type: 'success');
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextField(
                        onChanged: (v) => setState(() => _memberSearch = v),
                        decoration: InputDecoration(
                          hintText: 'جستجو در اعضا...',
                          hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14),
                          prefixIcon: Icon(Icons.search_rounded, color: nova.textSecondary, size: 20),
                          filled: true,
                          fillColor: nova.inputBg,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(9999),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_loadingMembers)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator(color: nova.accent)),
                        )
                      else if (filteredMembers.isNotEmpty)
                        _card(
                          nova,
                          Column(
                            children: [
                              for (var i = 0; i < filteredMembers.length; i++) ...[
                                if (i > 0) _divider(nova),
                                _memberRow(context, state, nova, filteredMembers[i]),
                              ],
                            ],
                          ),
                        ),
                      if (_canManageGroup && _bannedUsers.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'لیست حذف‌شده‌ها',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: nova.textSecondary),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _card(
                          nova,
                          Column(
                            children: [
                              for (var i = 0; i < _bannedUsers.length; i++) ...[
                                if (i > 0) _divider(nova),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${_bannedUsers[i].name} (@${_bannedUsers[i].username})',
                                          style: TextStyle(color: nova.textPrimary, fontSize: 14),
                                        ),
                                      ),
                                      NovaTapButton(
                                        onPressed: () => _unbanMember(_bannedUsers[i]),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        color: nova.accentSoft,
                                        borderRadius: BorderRadius.circular(10),
                                        child: Text(
                                          'رفع مسدودیت',
                                          style: TextStyle(color: nova.accent, fontSize: 12, fontWeight: FontWeight.w600),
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
                      const SizedBox(height: 18),
                      NovaTapButton(
                        onPressed: _leaveGroup,
                        color: AppPalette.danger(context).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(18),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.exit_to_app_rounded, color: AppPalette.danger(context), size: 19),
                            const SizedBox(width: 8),
                            Text(
                              'خروج از گروه',
                              style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w700),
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
      ),
    );
  }

  void _confirmBlock(AppState state, bool isBlocked) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isBlocked ? 'آنبلاک کردن کاربر' : 'بلاک کردن کاربر'),
        content: Text(
          isBlocked
              ? 'آیا از خارج کردن ${widget.user.name} از لیست مسدود مطمئن هستید؟'
              : 'آیا مطمئن هستید که می‌خواهید ${widget.user.name} را بلاک کنید؟',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger(context)),
            onPressed: () {
              Navigator.of(ctx).pop();
              state.toggleBlockUser(widget.user);
            },
            child: Text(isBlocked ? 'آنبلاک' : 'بلاک'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(NovaColors nova, bool isChamp, bool isBlocked) {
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
            top: -50,
            right: -30,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [orbColor.withValues(alpha: 0.24), orbColor.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            left: -40,
            child: Container(
              width: 180,
              height: 180,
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
                  onTap: _editingGroup ? _pickGroupAvatar : _openAvatarFullScreen,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      EncryptedAvatar(
                        avatar: _isGroup ? _groupAvatar : widget.user.avatar,
                        name: _isGroup ? _groupNameCtrl.text : widget.user.name,
                        size: 86,
                        isGroup: _isGroup,
                        isChessChampion: isChamp,
                      ),
                      if (_editingGroup)
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: nova.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: nova.bgSecondary, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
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
                        _isGroup ? _groupNameCtrl.text : widget.user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: nova.textPrimary,
                        ),
                      ),
                    ),
                    if (widget.user.verified) ...[
                      const SizedBox(width: 6),
                      const VerifiedBadge(size: 19),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: nova.bgTertiary.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _isGroup
                        ? '${toPersianDigits(_onlineMembers)} آنلاین • ${toPersianDigits(_totalMembers)} عضو'
                        : formatLastSeenText(
                            lastSeen: widget.user.lastSeen,
                            lastSeenCategory: widget.user.lastSeenCategory,
                            online: widget.user.online,
                            hideOnline: widget.user.hideOnlineStatus || isBlocked || widget.user.blockedByOther,
                          ),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: widget.user.online && !_isGroup ? nova.accent : nova.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupEditCard(NovaColors nova) {
    return _card(
      nova,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('نام گروه', style: TextStyle(fontSize: 13, color: nova.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _groupNameCtrl,
            decoration: InputDecoration(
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
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'بستن عضویت گروه',
              style: TextStyle(fontSize: 14.5, color: nova.textPrimary, fontWeight: FontWeight.w600),
            ),
            value: _membershipClosed,
            activeTrackColor: nova.accent,
            onChanged: (v) => setState(() => _membershipClosed = v),
          ),
          if (_groupAvatar.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() => _groupAvatar = ''),
                icon: Icon(Icons.delete_outline_rounded, size: 17, color: AppPalette.danger(context)),
                label: Text('حذف تصویر گروه', style: TextStyle(color: AppPalette.danger(context))),
              ),
            ),
          const SizedBox(height: 10),
          NovaTapButton(
            onPressed: _savingGroup ? null : _saveGroupEdit,
            color: nova.accent,
            borderRadius: BorderRadius.circular(9999),
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Center(
              child: _savingGroup
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text(
                      'ذخیره تغییرات',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberRow(BuildContext context, AppState state, NovaColors nova, AppUser member) {
    final isMe = member.chatId == state.currentUser?.chatId;
    final isCreator = member.chatId == widget.user.createdBy;
    return NovaTapButton(
      onPressed: () {
        Navigator.of(context).push(
          novaPageRoute(
            visualEffects: state.visualEffects,
            builder: (_) => ContactGroupInfoScreen(
              user: member,
              onOpenChat: widget.onOpenChat,
            ),
          ),
        );
      },
      onLongPress: (_canManageGroup && !isMe && !isCreator)
          ? () {
              showModalBottomSheet<void>(
                context: context,
                backgroundColor: nova.bgSecondary,
                showDragHandle: true,
                builder: (ctx) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    child: ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      leading: Icon(Icons.block_rounded, color: AppPalette.danger(context)),
                      title: Text(
                        'حذف و مسدودسازی از گروه',
                        style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600),
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _banMember(member);
                      },
                    ),
                  ),
                ),
              );
            }
          : null,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      borderRadius: BorderRadius.circular(14),
      child: Row(
        children: [
          EncryptedAvatar(
            avatar: member.avatar,
            name: member.name,
            size: 42,
            online: member.online,
            showOnlineDot: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isMe ? '${member.name} (شما)' : member.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: nova.textPrimary),
                      ),
                    ),
                    if (member.verified) ...[
                      const SizedBox(width: 4),
                      const VerifiedBadge(size: 14),
                    ],
                    if (isCreator) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: nova.accentSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'مالک',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: nova.accent),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '@${member.username}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 12, color: nova.textSecondary),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_left_rounded, size: 18, color: nova.textTertiary),
        ],
      ),
    );
  }

  Widget _card(NovaColors nova, Widget child) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: nova.borderPrimary, width: 0.7),
      ),
      child: child,
    );
  }

  Widget _divider(NovaColors nova) {
    return Divider(height: 16, thickness: 0.7, color: nova.borderPrimary);
  }

  Widget _infoRow(
    NovaColors nova, {
    required IconData icon,
    required String title,
    required String value,
    bool ltr = false,
    VoidCallback? onCopy,
  }) {
    return Row(
      children: [
        Icon(icon, size: 19, color: nova.textSecondary),
        const SizedBox(width: 12),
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
                  fontSize: 14,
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
            color: nova.bgTertiary.withValues(alpha: 0.6),
            child: Icon(Icons.copy_rounded, size: 16, color: nova.textSecondary),
          ),
      ],
    );
  }
}
