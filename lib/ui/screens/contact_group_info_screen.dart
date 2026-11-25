import 'dart:async';
import 'dart:math' as math;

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
import '../widgets/shimmer_skeleton.dart';
import '../widgets/telegram_icons.dart';
import '../widgets/telegram_profile_scaffold.dart';
import 'chat_room_screen.dart';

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
  late AppUser _user;
  bool _loadingMembers = false;
  bool _loadingBans = false;
  bool _canManageGroup = false;
  bool _editingGroup = false;
  bool _savingGroup = false;
  bool _openingDirectChat = false;
  bool _membershipClosed = false;
  final _groupNameCtrl = TextEditingController();
  String _groupAvatar = '';
  String _originalGroupAvatar = '';
  String? _pendingUploadedAvatarId;
  String? _unbanningId;

  List<AppUser> _members = [];
  List<AppUser> _bannedUsers = [];
  int _totalMembers = 0;
  int _onlineMembers = 0;
  String _creatorId = '';
  String _inviteCode = '';
  String _memberSearch = '';
  String _registrationDate = '';
  String? _copiedField;
  Timer? _copyTimer;
  final _userMenuKey = GlobalKey();

  bool get _isGroup =>
      _user.isGroup ||
      _user.chatId.startsWith('grp_') ||
      (widget.chatId?.startsWith('grp_') ?? false);

  bool get _isAvatarRemoved =>
      _groupAvatar.isEmpty && _originalGroupAvatar.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _membershipClosed = widget.membershipClosed;
    _groupNameCtrl.text = _user.name;
    _groupAvatar = _user.avatar;
    _originalGroupAvatar = _user.avatar;
    _creatorId = _user.createdBy ?? '';
    _registrationDate = (_user.registrationDate ?? '').trim();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetails());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.read(context);
    final thread = _findExistingThread(state);
    if (_registrationDate.isEmpty && thread != null) {
      final reg = (thread.otherUser.registrationDate ?? '').trim();
      if (reg.isNotEmpty) {
        _registrationDate = reg;
      }
    }
    if (_creatorId.isEmpty && thread != null) {
      final cid = (thread.otherUser.createdBy ?? '').trim();
      if (cid.isNotEmpty) {
        _creatorId = cid;
      }
    }
  }

  @override
  void dispose() {
    _cleanupPendingUpload();
    _groupNameCtrl.dispose();
    _copyTimer?.cancel();
    super.dispose();
  }

  void _cleanupPendingUpload() {
    final pending = _pendingUploadedAvatarId;
    if (pending != null && pending.isNotEmpty && mounted) {
      _pendingUploadedAvatarId = null;
      unawaited(AppScope.read(context).files.deleteUploadedFileQuietly(pending));
    }
  }

  void _copyField(String field, String text) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    _copyTimer?.cancel();
    setState(() => _copiedField = field);
    _copyTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedField = null);
    });
  }

  Future<void> _loadDetails() async {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? _user.chatId;

    if (_isGroup) {
      setState(() => _loadingMembers = true);
      try {
        final results = await Future.wait([
          state.api.get('/chats/${Uri.encodeComponent(cid)}/members'),
          state.api.get('/chats/${Uri.encodeComponent(cid)}/stats'),
        ]);

        if (!mounted) return;
        final mRes = results[0];
        final parsedMembers = <AppUser>[];
        if (mRes is List) {
          for (final v in mRes) {
            if (v is Map && v['isMember'] != false) {
              parsedMembers.add(AppUser.fromJson(Map<String, dynamic>.from(v)));
            }
          }
        } else if (mRes is Map) {
          final rawMembers = mRes['members'];
          if (rawMembers is Map) {
            rawMembers.forEach((_, v) {
              if (v is Map && v['isMember'] != false) {
                parsedMembers.add(AppUser.fromJson(Map<String, dynamic>.from(v)));
              }
            });
          } else if (rawMembers is List) {
            for (final v in rawMembers) {
              if (v is Map && v['isMember'] != false) {
                parsedMembers.add(AppUser.fromJson(Map<String, dynamic>.from(v)));
              }
            }
          }
        }
        _members = parsedMembers;

        final sRes = results[1];
        if (sRes is Map) {
          _totalMembers = (sRes['totalMembers'] is num)
              ? (sRes['totalMembers'] as num).toInt()
              : _members.length;
          _onlineMembers = (sRes['onlineMembers'] is num)
              ? (sRes['onlineMembers'] as num).toInt()
              : 0;
          final cId = (sRes['creatorId'] ?? '').toString().trim();
          if (cId.isNotEmpty) _creatorId = cId;
          _inviteCode = (sRes['inviteCode'] ?? '').toString().trim();
          if (sRes['membershipClosed'] is bool) {
            _membershipClosed = sRes['membershipClosed'] == true;
          }
        }

        final myId = state.currentUser?.chatId ?? '';
        final isAdmin = (state.currentUser?.adminLevel ?? '').isNotEmpty;
        _canManageGroup = isAdmin || (_creatorId.isNotEmpty && _creatorId == myId);

        if (_canManageGroup) {
          await _loadBannedUsers(state, cid);
        }
      } catch (_) {
      } finally {
        if (mounted) setState(() => _loadingMembers = false);
      }
      return;
    }

    if (_user.username.isNotEmpty) {
      try {
        final uRes = await state.api.get(
          '/users/by-username/${Uri.encodeComponent(_user.username)}',
        );
        if (!mounted) return;
        if (uRes is Map) {
          final refreshed = AppUser.fromJson(Map<String, dynamic>.from(uRes));
          setState(() {
            _user = _user.copyWith(
              name: refreshed.name.isNotEmpty ? refreshed.name : _user.name,
              avatar: refreshed.avatar,
              bio: refreshed.bio,
              online: refreshed.online,
              lastSeen: refreshed.lastSeen,
              lastSeenCategory: refreshed.lastSeenCategory,
              verified: refreshed.verified,
              registrationDate: refreshed.registrationDate ?? _user.registrationDate,
              blockedByMe: refreshed.blockedByMe,
              blockedByOther: refreshed.blockedByOther,
            );
            if ((refreshed.registrationDate ?? '').trim().isNotEmpty) {
              _registrationDate = refreshed.registrationDate!.trim();
            }
          });
        }
      } catch (_) {}
    }

    if (_registrationDate.isEmpty && _user.username.length >= 2) {
      try {
        final sRes = await state.api.get(
          '/users/search?query=${Uri.encodeQueryComponent(_user.username)}',
        );
        if (mounted && sRes is List) {
          for (final item in sRes) {
            if (item is Map) {
              final uName = (item['username'] ?? '').toString().toLowerCase();
              final uId = (item['chatId'] ?? '').toString();
              if ((uName.isNotEmpty && uName == _user.username.toLowerCase()) ||
                  uId == _user.chatId) {
                final reg = (item['registrationDate'] ?? '').toString().trim();
                if (reg.isNotEmpty) {
                  setState(() => _registrationDate = reg);
                }
                break;
              }
            }
          }
        }
      } catch (_) {}
    }

    if (_registrationDate.isEmpty && mounted) {
      for (final chat in state.chats) {
        if (chat.otherUser.chatId == _user.chatId ||
            (_user.username.isNotEmpty &&
                chat.otherUser.username.toLowerCase() == _user.username.toLowerCase())) {
          final reg = (chat.otherUser.registrationDate ?? '').trim();
          if (reg.isNotEmpty) {
            setState(() => _registrationDate = reg);
          }
          break;
        }
      }
    }
  }

  Future<void> _loadBannedUsers(AppState state, String cid) async {
    if (mounted) setState(() => _loadingBans = true);
    try {
      final bRes = await state.api.get('/groups/${Uri.encodeComponent(cid)}/bans');
      if (mounted && bRes is Map) {
        final rawList = bRes['bannedUsers'] ?? bRes['bans'];
        if (rawList is List) {
          setState(() {
            _bannedUsers = rawList
                .whereType<Map>()
                .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
                .toList();
          });
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingBans = false);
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

  Future<void> _pickGroupAvatar() async {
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
      return;
    }
    final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List?>(
      novaPageRoute(
        builder: (_) => DrawingCanvasScreen(
          initialImageBytes: rawBytes,
          squareCrop: true,
        ),
        fromBottom: true,
        visualEffects: state.visualEffects,
      ),
    );
    if (edited == null || !mounted) return;
    if (edited.length > 3 * 1024 * 1024) {
      return;
    }
    setState(() => _savingGroup = true);
    try {
      final uploaded = await state.files.uploadAvatarBytes(
        plainBytes: edited,
        fileName: xfile.name,
      );
      final prevPending = _pendingUploadedAvatarId;
      if (prevPending != null && prevPending != uploaded.fileId) {
        unawaited(state.files.deleteUploadedFileQuietly(prevPending));
      }
      _pendingUploadedAvatarId = uploaded.fileId;
      if (mounted) setState(() => _groupAvatar = uploaded.fileId);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _savingGroup = false);
    }
  }

  Future<void> _saveGroupEdit() async {
    final name = _groupNameCtrl.text.trim();
    if (name.length < 3) {
      return;
    }
    final state = AppScope.read(context);
    final cid = widget.chatId ?? _user.chatId;
    setState(() => _savingGroup = true);
    try {
      await state.api.put('/groups/${Uri.encodeComponent(cid)}', body: {
        'name': name,
        'avatar': _groupAvatar,
        'membershipClosed': _membershipClosed,
      });
      _pendingUploadedAvatarId = null;
      _originalGroupAvatar = _groupAvatar;
      await state.loadChats();
      if (!mounted) return;
      setState(() {
        _user = _user.copyWith(name: name, avatar: _groupAvatar);
        _editingGroup = false;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _savingGroup = false);
    }
  }

  Future<void> _toggleMembershipClosed(bool next) async {
    if (_savingGroup) return;
    final state = AppScope.read(context);
    final cid = widget.chatId ?? _user.chatId;
    final prev = _membershipClosed;
    setState(() => _membershipClosed = next);
    try {
      await state.api.put('/groups/${Uri.encodeComponent(cid)}', body: {
        'membershipClosed': next,
      });
      await state.loadChats();
    } catch (_) {
      if (mounted) setState(() => _membershipClosed = prev);
    }
  }

  void _enterGroupEdit() {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? _user.chatId;
    _groupNameCtrl.text = _user.name;
    _originalGroupAvatar = _user.avatar;
    _groupAvatar = _user.avatar;
    setState(() => _editingGroup = true);
    unawaited(_loadBannedUsers(state, cid));
  }

  void _exitGroupEdit() {
    _cleanupPendingUpload();
    _groupNameCtrl.text = _user.name;
    _groupAvatar = _originalGroupAvatar;
    setState(() => _editingGroup = false);
  }

  Future<void> _banMember(AppUser member) async {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? _user.chatId;
    try {
      await state.api.post(
        '/groups/${Uri.encodeComponent(cid)}/ban/${Uri.encodeComponent(member.chatId)}',
      );
      await _loadDetails();
    } catch (_) {}
  }

  void _confirmBanMember(AppUser member) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف از گروه؟'),
        content: Text('«${member.name.isNotEmpty ? member.name : 'این کاربر'}» از گروه حذف و مسدود شود؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.danger(context),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              _banMember(member);
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  Future<void> _unbanMember(AppUser member) async {
    if (_unbanningId != null) return;
    final state = AppScope.read(context);
    final cid = widget.chatId ?? _user.chatId;
    setState(() => _unbanningId = member.chatId);
    try {
      await state.api.delete(
        '/groups/${Uri.encodeComponent(cid)}/ban/${Uri.encodeComponent(member.chatId)}',
      );
      if (mounted) {
        setState(() {
          _bannedUsers.removeWhere((u) => u.chatId == member.chatId);
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _unbanningId = null);
    }
  }

  Future<void> _leaveGroup() async {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? _user.chatId;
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
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.danger(context),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final left = await state.leaveGroup(cid);
              if (left && mounted) {
                Navigator.of(context).pop();
                widget.onLeftGroup?.call();
              }
            },
            child: const Text('خروج'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteGroup() async {
    final state = AppScope.read(context);
    final cid = widget.chatId ?? _user.chatId;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف گروه'),
        content: const Text('آیا از حذف کامل این گروه مطمئن هستید؟ این کار قابل بازگشت نیست.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.danger(context),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await state.deleteChat(cid);
              if (mounted) {
                Navigator.of(context).pop();
                widget.onLeftGroup?.call();
              }
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  Future<void> _openDirectChat(AppState state) async {
    if (_openingDirectChat) return;
    final existing = _findExistingThread(state);
    if (!_isGroup &&
        existing != null &&
        widget.chatId != null &&
        widget.chatId == existing.id) {
      Navigator.of(context).pop();
      return;
    }
    _openingDirectChat = true;
    final nav = Navigator.of(context);
    try {
      String? cid;
      if (existing != null && !existing.isGroup && existing.id.isNotEmpty) {
        cid = existing.id;
        unawaited(state.openChat(cid));
      } else {
        cid = await state.openDirectChatWithUser(_user);
      }
      if (!mounted || cid == null || cid.isEmpty) return;
      await nav.pushReplacement(
        novaPageRoute(
          visualEffects: state.visualEffects,
          builder: (_) => ChatRoomScreen(chatId: cid!),
        ),
      );
    } finally {
      if (mounted) _openingDirectChat = false;
    }
  }

  Future<void> _openAvatarFullScreenBytes(Uint8List bytes) async {
    final state = AppScope.read(context);
    await Navigator.of(context, rootNavigator: true).push(
      novaPageRoute(
        fromBottom: true,
        visualEffects: state.visualEffects,
        builder: (_) => ImageMediaViewerScreen(bytes: bytes, title: _user.name),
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
              ? 'آیا از خارج کردن ${_user.name} از لیست مسدود مطمئن هستید؟'
              : 'آیا مطمئن هستید که می‌خواهید ${_user.name} را بلاک کنید؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.danger(context),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              state.toggleBlockUser(_user);
            },
            child: Text(isBlocked ? 'آنبلاک' : 'بلاک'),
          ),
        ],
      ),
    );
  }

  ChatThread? _findExistingThread(AppState state) {
    final targetChatId = widget.chatId;
    for (final c in state.chats) {
      if (targetChatId != null && c.id == targetChatId) return c;
      if (!_isGroup && !c.isGroup && c.otherUser.chatId == _user.chatId) {
        return c;
      }
    }
    return null;
  }

  List<AppUser> _sortedFilteredMembers(String myId) {
    final q = _memberSearch.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<AppUser>.from(_members)
        : _members
            .where((m) =>
                m.name.toLowerCase().contains(q) ||
                m.username.toLowerCase().contains(q))
            .toList();

    int memberRank(AppUser m) {
      if (m.online) return 0;
      if (m.lastSeen != null) return 1;
      if (m.lastSeenCategory == 'recently') return 2;
      if (m.lastSeenCategory != null && m.lastSeenCategory!.isNotEmpty) return 3;
      return 4;
    }

    filtered.sort((a, b) {
      if (a.chatId == myId) return -1;
      if (b.chatId == myId) return 1;
      final rA = memberRank(a);
      final rB = memberRank(b);
      if (rA != rB) return rA - rB;
      if (rA == 1) return (b.lastSeen ?? 0) - (a.lastSeen ?? 0);
      return 0;
    });
    return filtered;
  }

  Future<void> _saveUserAvatarToGallery(AppState state) async {
    if (_user.avatar.isEmpty) {
      return;
    }
    final bytes = await state.files.fetchAndDecryptAvatar(_user.avatar);
    if (!mounted) return;
    if (bytes == null || bytes.isEmpty) {
      return;
    }
    final name = _user.username.isNotEmpty
        ? 'novaroom_${_user.username}.jpg'
        : 'novaroom_${_user.chatId}.jpg';
    await state.files.saveImageToGallery(bytes, fileName: name);
  }

  void _confirmDeleteChat(AppState state, String chatId) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف گفتگو'),
        content: Text('آیا از حذف تاریخچه گفتگو با ${_user.name} مطمئن هستید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.danger(context),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await state.deleteChat(chatId);
              if (mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
            child: const Text('حذف چت'),
          ),
        ],
      ),
    );
  }

  Future<void> _openUserMoreMenu(AppState state, bool isBlocked) async {
    final nova = AppPalette.of(context);
    final dangerColor = AppPalette.danger(context);
    final isMe = _user.chatId == state.currentUser?.chatId;
    final thread = _findExistingThread(state);
    final hasAvatar = _user.avatar.trim().isNotEmpty;

    final items = <TelegramBlurredMenuItem<String>>[
      if (hasAvatar)
        TelegramBlurredMenuItem(
          value: 'save_avatar',
          icon: TgAssetIcon(TgAssets.msgGallery, size: 20, color: nova.textPrimary),
          label: 'ذخیره عکس پروفایل',
        ),
      if (!isMe && _user.chatId != 'saved' && thread != null)
        TelegramBlurredMenuItem(
          value: 'delete_chat',
          icon: TgAssetIcon(TgAssets.msgDelete, size: 20, color: dangerColor),
          label: 'حذف چت',
          isDanger: true,
        ),
      if (!isMe && _user.chatId != 'saved')
        TelegramBlurredMenuItem(
          value: 'block',
          icon: isBlocked
              ? Icon(Icons.lock_open_rounded, size: 20, color: dangerColor)
              : TgProfileStopIcon(size: 20, color: dangerColor),
          label: isBlocked ? 'آنبلاک کردن' : 'بلاک کردن',
          isDanger: true,
        ),
    ];
    if (items.isEmpty) return;

    final selected = await showTelegramBlurredMenu<String>(
      context,
      anchorKey: _userMenuKey,
      items: items,
    );
    if (!mounted || selected == null) return;
    switch (selected) {
      case 'save_avatar':
        await _saveUserAvatarToGallery(state);
        break;
      case 'delete_chat':
        if (thread != null) {
          _confirmDeleteChat(state, thread.id);
        }
        break;
      case 'block':
        _confirmBlock(state, isBlocked);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final isBlocked = state.isUserBlocked(_user.chatId);
    final isChamp = !_isGroup && state.chessChampion?.chatId == _user.chatId;

    return PopScope(
      canPop: !(_isGroup && _editingGroup),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isGroup && _editingGroup) {
          _exitGroupEdit();
        }
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        body: ScreenTransitionWrapper(
          child: AnimatedSwitcher(
            duration: state.visualEffects
                ? const Duration(milliseconds: 240)
                : Duration.zero,
            switchInCurve: MotionCurves.standard,
            switchOutCurve: MotionCurves.standard,
            child: (_isGroup && _editingGroup)
                ? _buildGroupSettingsScaffold(context, state, nova)
                : (_isGroup
                    ? _buildGroupViewScaffold(context, state, nova)
                    : _buildUserViewScaffold(context, state, nova, isChamp, isBlocked)),
          ),
        ),
      ),
    );
  }

  Widget _buildUserViewScaffold(
    BuildContext context,
    AppState state,
    NovaColors nova,
    bool isChamp,
    bool isBlocked,
  ) {
    final isMe = _user.chatId == state.currentUser?.chatId;
    final hideOnline = _user.hideOnlineStatus || isBlocked || _user.blockedByOther;
    final statusText = formatLastSeenText(
      lastSeen: _user.lastSeen,
      lastSeenCategory: _user.lastSeenCategory,
      online: _user.online,
      hideOnline: hideOnline,
    );
    final isOnlineAccent = _user.online && !hideOnline;
    final thread = _findExistingThread(state);
    final rawBio = _user.bio.trim();
    final displayBio = rawBio == 'گروه' ? '' : rawBio;

    final actions = <TelegramProfileActionItem>[];
    if (!isMe && _user.chatId != 'saved') {
      actions.add(
        TelegramProfileActionItem(
          iconBuilder: (color, filled) =>
              TgProfileMessageIcon(size: 22, color: color, filled: filled),
          label: 'پیام',
          onTap: () => _openDirectChat(state),
        ),
      );
      if (thread != null) {
        final isMuted = state.getChatNotifyMode(thread.id) == 'muted';
        actions.add(
          TelegramProfileActionItem(
            iconBuilder: (color, filled) => isMuted
                ? TgProfileUnmuteIcon(size: 22, color: color, filled: filled)
                : TgProfileMuteIcon(size: 22, color: color, filled: filled),
            label: isMuted ? 'باصدا' : 'بی‌صدا',
            onTap: () => state.toggleMuteChat(thread.id),
          ),
        );
      } else if (_user.username.isNotEmpty) {
        actions.add(
          TelegramProfileActionItem(
            iconBuilder: (color, _) => TgChatlistMentionIcon(size: 21, color: color),
            label: 'نام کاربری',
            onTap: () => _copyField(
              'username',
              '@${_user.username}',
            ),
          ),
        );
      }
      actions.add(
        TelegramProfileActionItem(
          iconBuilder: (color, filled) => isBlocked
              ? Icon(Icons.lock_open_rounded, size: 22, color: color)
              : TgProfileStopIcon(size: 22, color: color, filled: filled),
          label: isBlocked ? 'آنبلاک' : 'بلاک',
          isDanger: !isBlocked,
          onTap: () => _confirmBlock(state, isBlocked),
        ),
      );
    }

    final bioPureLatin = displayBio.isNotEmpty && isPureLatinText(displayBio);
    final infoRows = <Widget>[
      if (displayBio.isNotEmpty)
        buildTelegramDetailCell(
          nova,
          value: displayBio,
          label: 'بیوگرافی',
          valueLtr: bioPureLatin,
          alignLeft: bioPureLatin,
          isCopied: _copiedField == 'bio',
          onTap: () => _copyField('bio', displayBio),
        ),
      if (_user.username.isNotEmpty)
        buildTelegramDetailCell(
          nova,
          value: '@${_user.username}',
          label: 'نام کاربری',
          valueLtr: true,
          isCopied: _copiedField == 'username',
          onTap: () => _copyField(
            'username',
            '@${_user.username}',
          ),
          onCopy: () => _copyField(
            'username',
            '@${_user.username}',
          ),
        ),
      buildTelegramDetailCell(
        nova,
        value: _user.chatId,
        label: 'شناسه چت',
        valueLtr: true,
        valueMono: true,
        isCopied: _copiedField == 'chatId',
        onTap: () => _copyField('chatId', _user.chatId),
        onCopy: () => _copyField('chatId', _user.chatId),
      ),
      if (_registrationDate.isNotEmpty)
        buildTelegramDetailCell(
          nova,
          value: toPersianDigits(_registrationDate),
          label: 'تاریخ عضویت',
        ),
    ];

    return TelegramProfileScaffold(
      key: const ValueKey('user-info-view'),
      avatar: _user.avatar,
      name: _user.name,
      verified: _user.verified,
      isChessChampion: isChamp,
      subtitle: statusText,
      subtitleIsAccent: isOnlineAccent,
      initialExpanded: true,
      onOpenFullScreenAvatar: _openAvatarFullScreenBytes,
      trailingActions: [
        if (_user.avatar.trim().isNotEmpty || (!isMe && _user.chatId != 'saved'))
          Container(
            key: _userMenuKey,
            child: NovaTapButton(
              onPressed: () => _openUserMoreMenu(state, isBlocked),
              borderRadius: BorderRadius.circular(999),
              child: const Center(child: Icon(Icons.more_vert_rounded, size: 20)),
            ),
          ),
      ],
      actionItems: actions,
      children: [
        buildTelegramProfileIsland(
          nova,
          children: [
            for (var i = 0; i < infoRows.length; i++) ...[
              if (i > 0) telegramProfileDivider(nova),
              infoRows[i],
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildGroupViewScaffold(
    BuildContext context,
    AppState state,
    NovaColors nova,
  ) {
    final myId = state.currentUser?.chatId ?? '';
    final filteredMembers = _sortedFilteredMembers(myId);
    final thread = _findExistingThread(state);
    final resolvedCreatorId = _creatorId.isNotEmpty
        ? _creatorId
        : (thread?.otherUser.createdBy ?? '').trim();
    final isAdmin = (state.currentUser?.adminLevel ?? '').isNotEmpty;
    final canManage = _canManageGroup ||
        isAdmin ||
        (resolvedCreatorId.isNotEmpty && resolvedCreatorId == myId);
    final rawBio = _user.bio.trim();
    final displayBio = rawBio == 'گروه' ? '' : rawBio;

    final inviteValue = (_user.username.startsWith('novaroom://') ||
            _user.username.startsWith('senoroom://'))
        ? _user.username
        : (_inviteCode.isNotEmpty ? 'novaroom://join/$_inviteCode' : _user.username);

    final memberCountDisplay = _totalMembers > 0 ? _totalMembers : _members.length;
    final onlineCountDisplay = math.max(
      1,
      math.max(_onlineMembers, _members.where((m) => m.online).length),
    );
    final subtitleText =
        '${toPersianDigits(onlineCountDisplay)} آنلاین • ${toPersianDigits(memberCountDisplay)} عضو';

    final actions = <TelegramProfileActionItem>[
      TelegramProfileActionItem(
        iconBuilder: (color, filled) =>
            TgProfileMessageIcon(size: 22, color: color, filled: filled),
        label: 'پیام',
        onTap: () => Navigator.of(context).pop(),
      ),
      if (thread != null) ...[
        () {
          final isMuted = state.getChatNotifyMode(thread.id) == 'muted';
          return TelegramProfileActionItem(
            iconBuilder: (color, filled) => isMuted
                ? TgProfileUnmuteIcon(size: 22, color: color, filled: filled)
                : TgProfileMuteIcon(size: 22, color: color, filled: filled),
            label: isMuted ? 'باصدا' : 'بی‌صدا',
            onTap: () => state.toggleMuteChat(thread.id),
          );
        }(),
      ],
      TelegramProfileActionItem(
        iconBuilder: (color, _) => TgProfileLeaveIcon(size: 22, color: color),
        label: 'خروج',
        isDanger: true,
        onTap: _leaveGroup,
      ),
      if (canManage)
        TelegramProfileActionItem(
          iconBuilder: (color, _) => TgAssetIcon(
            TgAssets.msgDelete,
            size: 22,
            color: color,
          ),
          label: 'حذف گروه',
          isDanger: true,
          onTap: _deleteGroup,
        ),
    ];

    return TelegramProfileScaffold(
      key: const ValueKey('group-info-view'),
      avatar: _groupAvatar,
      name: _user.name,
      isGroup: true,
      subtitle: subtitleText,
      subtitleIsAccent: true,
      initialExpanded: true,
      onOpenFullScreenAvatar: _openAvatarFullScreenBytes,
      trailingActions: [
        if (canManage)
          NovaTapButton(
            onPressed: _enterGroupEdit,
            borderRadius: BorderRadius.circular(999),
            child: Center(
              child: Builder(
                builder: (ctx) => TgProfileSettingsIcon(
                  size: 20,
                  color: IconTheme.of(ctx).color,
                ),
              ),
            ),
          ),
      ],
      actionItems: actions,
      children: [
        if (displayBio.isNotEmpty || inviteValue.isNotEmpty) ...[
          buildTelegramProfileSectionHeader(nova, 'اطلاعات گروه'),
          buildTelegramProfileIsland(
            nova,
            children: [
              if (displayBio.isNotEmpty) ...[
                buildTelegramDetailCell(
                  nova,
                  value: displayBio,
                  label: 'بیوگرافی',
                  valueLtr: isLtrText(displayBio),
                ),
                if (inviteValue.isNotEmpty) telegramProfileDivider(nova),
              ],
              if (inviteValue.isNotEmpty)
                buildTelegramDetailCell(
                  nova,
                  value: inviteValue,
                  label: 'لینک دعوت',
                  valueLtr: true,
                  isCopied: _copiedField == 'invite',
                  onTap: () => _copyField('invite', inviteValue),
                  onCopy: () => _copyField('invite', inviteValue),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        buildTelegramProfileIsland(
          nova,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: TextField(
                onChanged: (v) => setState(() => _memberSearch = v),
                style: TextStyle(color: nova.textPrimary, fontSize: 14.5),
                decoration: InputDecoration(
                  hintText: 'جستجو در اعضا...',
                  hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: nova.textSecondary,
                    size: 20,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        buildTelegramProfileSectionHeader(
          nova,
          'اعضا',
          trailing: _members.isNotEmpty ? toPersianDigits(filteredMembers.length) : null,
        ),
        buildTelegramProfileIsland(
          nova,
          showBorder: !(_loadingMembers && _members.isEmpty),
          children: [
            if (_loadingMembers && _members.isEmpty)
              for (var i = 0; i < 4; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const ShimmerBox(
                        width: 42,
                        height: 42,
                        borderRadius: BorderRadius.all(Radius.circular(21)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBox(
                              width: const [138.0, 102.0, 154.0, 118.0][i],
                              height: 13,
                              borderRadius: const BorderRadius.all(Radius.circular(7)),
                            ),
                            const SizedBox(height: 6),
                            ShimmerBox(
                              width: const [86.0, 68.0, 96.0, 78.0][i],
                              height: 10,
                              borderRadius: const BorderRadius.all(Radius.circular(7)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ]
            else if (filteredMembers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: Center(
                  child: Text(
                    'عضوی یافت نشد',
                    style: TextStyle(color: nova.textSecondary, fontSize: 14),
                  ),
                ),
              )
            else
              for (var i = 0; i < filteredMembers.length; i++) ...[
                if (i > 0) telegramProfileDivider(nova, indent: 68),
                _memberRow(context, state, nova, filteredMembers[i]),
              ],
          ],
        ),
      ],
    );
  }

  Widget _buildGroupSettingsScaffold(
    BuildContext context,
    AppState state,
    NovaColors nova,
  ) {
    final pad = MediaQuery.paddingOf(context);
    return NovaSimpleHeaderScaffold(
      key: const ValueKey('group-settings-edit'),
      title: 'تنظیمات گروه',
      showBack: true,
      onBack: _exitGroupEdit,
      trailing: NovaHeaderIconButton(
        color: nova.accent,
        onPressed: _savingGroup ? null : _saveGroupEdit,
        child: _savingGroup
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(
                Icons.check_rounded,
                size: 22,
                color: Colors.white,
              ),
      ),
      bodyBuilder: (context, topPadding) => ListView(
        padding: EdgeInsets.fromLTRB(16, topPadding + 10, 16, 40 + pad.bottom),
        children: [
          Center(
            child: Column(
              children: [
                GestureDetector(
                  onTap: _savingGroup ? null : _pickGroupAvatar,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      EncryptedAvatar(
                        avatar: _groupAvatar,
                        name: _groupNameCtrl.text,
                        size: 96,
                        isGroup: true,
                      ),
                      if (_savingGroup)
                        Container(
                          width: 96,
                          height: 96,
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
                        onPressed: _savingGroup ? null : _pickGroupAvatar,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                        borderRadius: BorderRadius.circular(999),
                        color: nova.accentSoft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TgProfilePhotoIcon(size: 16, color: nova.accent),
                            const SizedBox(width: 6),
                            Text(
                              'تنظیم عکس جدید',
                              style: TextStyle(
                                color: nova.accent,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isAvatarRemoved) ...[
                        const SizedBox(width: 8),
                        NovaTapButton(
                          onPressed: _savingGroup
                              ? null
                              : () => setState(() => _groupAvatar = _originalGroupAvatar),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          borderRadius: BorderRadius.circular(999),
                          color: nova.bgTertiary,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.restore_rounded, size: 16, color: nova.textPrimary),
                              const SizedBox(width: 6),
                              Text(
                                'بازگردانی',
                                style: TextStyle(
                                  color: nova.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (_groupAvatar.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        NovaTapButton(
                          onPressed: _savingGroup
                              ? null
                              : () => setState(() => _groupAvatar = ''),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          borderRadius: BorderRadius.circular(999),
                          color: AppPalette.danger(context).withValues(alpha: 0.12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TgAssetIcon(
                                TgAssets.msgDelete,
                                size: 16,
                                color: AppPalette.danger(context),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'حذف عکس',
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
          buildTelegramProfileSectionHeader(nova, 'نام گروه'),
          buildTelegramProfileIsland(
            nova,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: TextField(
                  controller: _groupNameCtrl,
                  enabled: !_savingGroup,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: nova.textPrimary, fontSize: 15.5),
                  decoration: InputDecoration(
                    hintText: 'مثلاً تیم توسعه',
                    hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14.5),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          buildTelegramProfileIsland(
            nova,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 20, color: nova.accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'بستن عضویت گروه',
                            style: TextStyle(
                              fontSize: 15,
                              color: nova.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'در صورت فعال بودن، کاربران جدید نمی‌توانند از طریق لینک دعوت وارد گروه شوند.',
                            style: TextStyle(
                              fontSize: 12,
                              color: nova.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch.adaptive(
                      value: _membershipClosed,
                      activeTrackColor: nova.accent,
                      onChanged: _savingGroup ? null : _toggleMembershipClosed,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          buildTelegramProfileSectionHeader(nova, 'لیست حذف‌شده‌ها'),
          buildTelegramProfileIsland(
            nova,
            showBorder: !_loadingBans,
            children: [
              if (_loadingBans)
                for (var i = 0; i < 3; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        const ShimmerBox(
                          width: 40,
                          height: 40,
                          borderRadius: BorderRadius.all(Radius.circular(20)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: ShimmerBox(
                              width: const [142.0, 110.0, 128.0][i],
                              height: 13,
                              borderRadius: const BorderRadius.all(Radius.circular(7)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ]
              else if (_bannedUsers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  child: Center(
                    child: Text(
                      'کاربری در لیست مسدودشده‌ها وجود ندارد.',
                      style: TextStyle(color: nova.textSecondary, fontSize: 13.5),
                    ),
                  ),
                )
              else
                for (var i = 0; i < _bannedUsers.length; i++) ...[
                  if (i > 0) telegramProfileDivider(nova, indent: 68),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        EncryptedAvatar(
                          avatar: _bannedUsers[i].avatar,
                          name: _bannedUsers[i].name,
                          size: 40,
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
                                      _bannedUsers[i].name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: nova.textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (_bannedUsers[i].verified) ...[
                                    const SizedBox(width: 4),
                                    const VerifiedBadge(size: 14),
                                  ],
                                ],
                              ),
                              if (_bannedUsers[i].username.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '@${_bannedUsers[i].username}',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    color: nova.textSecondary,
                                    fontSize: 12,
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        NovaTapButton(
                          onPressed: _unbanningId == _bannedUsers[i].chatId
                              ? null
                              : () => _unbanMember(_bannedUsers[i]),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          color: nova.accentSoft,
                          borderRadius: BorderRadius.circular(10),
                          child: _unbanningId == _bannedUsers[i].chatId
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: nova.accent,
                                  ),
                                )
                              : Text(
                                  'رفع مسدودیت',
                                  style: TextStyle(
                                    color: nova.accent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _memberRow(
    BuildContext context,
    AppState state,
    NovaColors nova,
    AppUser member,
  ) {
    final isMe = member.chatId == state.currentUser?.chatId;
    final isCreator = _creatorId.isNotEmpty && member.chatId == _creatorId;
    final statusLabel = member.online
        ? 'آنلاین'
        : formatLastSeenText(
            lastSeen: member.lastSeen,
            lastSeenCategory: member.lastSeenCategory,
            online: false,
            hideOnline: member.hideOnlineStatus,
          );

    return NovaTapButton(
      onPressed: () {
        if (isMe) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          state.setSelectedTab(3);
          return;
        }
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
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      leading: Icon(
                        Icons.block_rounded,
                        color: AppPalette.danger(context),
                      ),
                      title: Text(
                        'حذف و مسدودسازی از گروه',
                        style: TextStyle(
                          color: AppPalette.danger(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _confirmBanMember(member);
                      },
                    ),
                  ),
                ),
              );
            }
          : null,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      borderRadius: BorderRadius.zero,
      minScale: 1.0,
      child: Row(
        children: [
          EncryptedAvatar(
            avatar: member.avatar,
            name: member.name,
            size: 42,
            online: member.online,
            showOnlineDot: true,
            onlineBorderColor: nova.bgSecondary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: nova.textPrimary,
                        ),
                      ),
                    ),
                    if (member.verified) ...[
                      const SizedBox(width: 4),
                      const VerifiedBadge(size: 14),
                    ],
                    if (state.chessChampion?.chatId == member.chatId) ...[
                      const SizedBox(width: 4),
                      const ChessChampionBadge(size: 14),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: member.online ? FontWeight.w600 : FontWeight.w400,
                    color: member.online ? nova.accent : nova.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (isCreator)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: nova.accentSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'مالک',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: nova.accent,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
