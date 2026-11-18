import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/media_viewers.dart';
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
          _canManageGroup = mRes['canManage'] == true || mRes['isCreator'] == true || state.currentUser?.adminLevel == 'admin0';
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
    final bytes = await xfile.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 3 * 1024 * 1024) {
      state.showToast('حجم تصویر پروفایل نباید بیشتر از ۳ مگابایت باشد', type: 'error');
      return;
    }
    setState(() => _savingGroup = true);
    try {
      final uploaded = await state.files.uploadAvatarBytes(plainBytes: bytes, fileName: xfile.name);
      if (mounted) {
        setState(() => _groupAvatar = uploaded.fileId);
      }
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
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('خروج از گروه'),
        content: const Text('آیا مطمئن هستید که می‌خواهید از این گروه خارج شوید؟'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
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
      CupertinoPageRoute(
        fullscreenDialog: true,
        builder: (_) => ImageMediaViewerScreen(bytes: bytes, title: widget.user.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);
    final isBlocked = state.isUserBlocked(widget.user.chatId);
    final isChamp = state.chessChampion?.chatId == widget.user.chatId;

    final filteredMembers = _memberSearch.trim().isEmpty
        ? _members
        : _members
            .where((m) =>
                m.name.toLowerCase().contains(_memberSearch.toLowerCase()) ||
                m.username.toLowerCase().contains(_memberSearch.toLowerCase()))
            .toList();

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        middle: Text(_isGroup ? 'اطلاعات گروه' : 'اطلاعات کاربر'),
        leading: IosTapButton(
          onPressed: () => Navigator.of(context).pop(),
          padding: const EdgeInsets.all(6),
          child: Icon(CupertinoIcons.chevron_right, color: accent, size: 22),
        ),
        trailing: _isGroup && _canManageGroup
            ? IosTapButton(
                onPressed: () => setState(() => _editingGroup = !_editingGroup),
                padding: const EdgeInsets.all(6),
                child: Text(
                  _editingGroup ? 'لغو' : 'ویرایش',
                  style: TextStyle(color: accent, fontSize: 15, fontWeight: FontWeight.w600),
                ),
              )
            : null,
      ),
      child: SafeArea(
        child: ScreenTransitionWrapper(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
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
                            size: 94,
                            isGroup: _isGroup,
                            isChessChampion: isChamp,
                          ),
                          if (_editingGroup)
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
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _isGroup ? _groupNameCtrl.text : widget.user.name,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: AppPalette.textPrimary(context),
                          ),
                        ),
                        if (widget.user.verified) ...[
                          const SizedBox(width: 6),
                          const VerifiedBadgeIcon(size: 18),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isGroup
                          ? '${toPersianDigits(_totalMembers)} عضو • ${toPersianDigits(_onlineMembers)} آنلاین'
                          : formatLastSeenText(
                              lastSeen: widget.user.lastSeen,
                              lastSeenCategory: widget.user.lastSeenCategory,
                              online: widget.user.online,
                              hideOnline: widget.user.hideOnlineStatus || isBlocked || widget.user.blockedByOther,
                            ),
                      style: TextStyle(fontSize: 13.5, color: AppPalette.textSecondary(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (_editingGroup && _isGroup) ...[
                _card(
                  context,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('نام گروه', style: TextStyle(fontSize: 13, color: AppPalette.textSecondary(context))),
                      const SizedBox(height: 6),
                      CupertinoTextField(
                        controller: _groupNameCtrl,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'بستن عضویت جدید',
                            style: TextStyle(fontSize: 14.5, color: AppPalette.textPrimary(context)),
                          ),
                          CupertinoSwitch(
                            value: _membershipClosed,
                            onChanged: (v) => setState(() => _membershipClosed = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      IosTapButton(
                        onPressed: _savingGroup ? null : _saveGroupEdit,
                        disabled: _savingGroup,
                        backgroundColor: accent,
                        borderRadius: BorderRadius.circular(12),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: _savingGroup
                              ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                              : const Text(
                                  'ذخیره تغییرات',
                                  style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (!_isGroup) ...[
                _card(
                  context,
                  Column(
                    children: [
                      if (widget.user.username.isNotEmpty)
                        _infoRow(
                          context,
                          icon: CupertinoIcons.at,
                          title: 'نام کاربری',
                          value: '@${widget.user.username}',
                          ltr: true,
                          onCopy: () {
                            Clipboard.setData(ClipboardData(text: '@${widget.user.username}'));
                            state.showToast('نام کاربری کپی شد', type: 'success');
                          },
                        ),
                      if (widget.user.bio.trim().isNotEmpty) ...[
                        _divider(context),
                        _infoRow(
                          context,
                          icon: CupertinoIcons.doc_text,
                          title: 'بیوگرافی',
                          value: widget.user.bio.trim(),
                          ltr: isLtrText(widget.user.bio),
                        ),
                      ],
                      _divider(context),
                      _infoRow(
                        context,
                        icon: CupertinoIcons.number,
                        title: 'شناسه',
                        value: widget.user.chatId,
                        ltr: true,
                        onCopy: () {
                          Clipboard.setData(ClipboardData(text: widget.user.chatId));
                          state.showToast('شناسه کپی شد', type: 'success');
                        },
                      ),
                      if (_registrationDate.isNotEmpty) ...[
                        _divider(context),
                        _infoRow(
                          context,
                          icon: CupertinoIcons.calendar,
                          title: 'تاریخ عضویت',
                          value: toPersianDigits(_registrationDate),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (widget.user.chatId != state.currentUser?.chatId)
                  Row(
                    children: [
                      if (widget.onOpenChat != null) ...[
                        Expanded(
                          child: IosTapButton(
                            onPressed: () async {
                              final nav = Navigator.of(context);
                              final cid = await state.openDirectChatWithUser(widget.user);
                              if (mounted && cid != null) {
                                nav.pop();
                                widget.onOpenChat?.call(cid);
                              }
                            },
                            backgroundColor: accent,
                            borderRadius: BorderRadius.circular(14),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(CupertinoIcons.chat_bubble_fill, color: CupertinoColors.white, size: 17),
                                SizedBox(width: 8),
                                Text('ارسال پیام', style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: IosTapButton(
                          onPressed: () => state.toggleBlockUser(widget.user),
                          backgroundColor: AppPalette.danger(context).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.nosign,
                                color: AppPalette.danger(context),
                                size: 17,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isBlocked ? 'رفع مسدودیت' : 'مسدود کردن',
                                style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ] else ...[
                if (widget.user.username.isNotEmpty)
                  _card(
                    context,
                    _infoRow(
                      context,
                      icon: CupertinoIcons.link,
                      title: 'لینک دعوت گروه',
                      value: widget.user.username,
                      ltr: true,
                      onCopy: () {
                        Clipboard.setData(ClipboardData(text: widget.user.username));
                        state.showToast('لینک دعوت کپی شد', type: 'success');
                      },
                    ),
                  ),
                const SizedBox(height: 14),
                CupertinoSearchTextField(
                  placeholder: 'جستجوی عضو...',
                  onChanged: (v) => setState(() => _memberSearch = v),
                ),
                const SizedBox(height: 10),
                if (_loadingMembers)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CupertinoActivityIndicator()),
                  )
                else
                  _card(
                    context,
                    Column(
                      children: [
                        for (var i = 0; i < filteredMembers.length; i++) ...[
                          if (i > 0) _divider(context),
                          _memberRow(context, state, filteredMembers[i]),
                        ],
                      ],
                    ),
                  ),
                if (_canManageGroup && _bannedUsers.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'کاربران مسدود شده',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppPalette.textSecondary(context)),
                  ),
                  const SizedBox(height: 8),
                  _card(
                    context,
                    Column(
                      children: [
                        for (var i = 0; i < _bannedUsers.length; i++) ...[
                          if (i > 0) _divider(context),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${_bannedUsers[i].name} (@${_bannedUsers[i].username})',
                                    style: TextStyle(color: AppPalette.textPrimary(context), fontSize: 14),
                                  ),
                                ),
                                IosTapButton(
                                  onPressed: () => _unbanMember(_bannedUsers[i]),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  backgroundColor: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Text('رفع مسدودیت', style: TextStyle(color: accent, fontSize: 12)),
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
                IosTapButton(
                  onPressed: _leaveGroup,
                  backgroundColor: AppPalette.danger(context).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Center(
                    child: Text(
                      'خروج از گروه',
                      style: TextStyle(color: AppPalette.danger(context), fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _memberRow(BuildContext context, dynamic state, AppUser member) {
    final isMe = member.chatId == state.currentUser?.chatId;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.of(context).push(
          CupertinoPageRoute(
            builder: (_) => ContactGroupInfoScreen(
              user: member,
              onOpenChat: widget.onOpenChat,
            ),
          ),
        );
      },
      onLongPress: (_canManageGroup && !isMe)
          ? () {
              showCupertinoModalPopup(
                context: context,
                builder: (ctx) => CupertinoActionSheet(
                  title: Text(member.name),
                  actions: [
                    CupertinoActionSheetAction(
                      isDestructiveAction: true,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _banMember(member);
                      },
                      child: const Text('حذف و مسدود کردن از گروه'),
                    ),
                  ],
                  cancelButton: CupertinoActionSheetAction(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('انصراف'),
                  ),
                ),
              );
            }
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            EncryptedAvatar(
              avatar: member.avatar,
              name: member.name,
              size: 40,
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
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppPalette.textPrimary(context),
                          ),
                        ),
                      ),
                      if (member.verified) ...[
                        const SizedBox(width: 4),
                        const VerifiedBadgeIcon(size: 14),
                      ],
                    ],
                  ),
                  Text(
                    '@${member.username}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(context)),
                  ),
                ],
              ),
            ),
            Icon(CupertinoIcons.chevron_back, size: 16, color: AppPalette.textTertiary(context)),
          ],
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
