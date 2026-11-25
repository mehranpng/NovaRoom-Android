import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import '../widgets/shimmer_skeleton.dart';
import '../widgets/telegram_icons.dart';

class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  String _mode = 'chat';
  final _searchCtrl = TextEditingController();
  final _groupNameCtrl = TextEditingController();
  final _inviteCtrl = TextEditingController();

  Timer? _searchTimer;
  int _searchSeq = 0;
  List<AppUser> _searchResults = [];
  bool _searchingUsers = false;
  String? _openingUserId;
  String _directError = '';

  List<Map<String, dynamic>> _ownedGroups = [];
  bool _loadingOwnedGroups = true;

  bool _creatingGroup = false;
  bool _joiningGroup = false;
  String _groupError = '';
  String _joinError = '';

  String? _copiedGroupId;
  Timer? _copiedTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOwnedGroups());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _groupNameCtrl.dispose();
    _inviteCtrl.dispose();
    _searchTimer?.cancel();
    _copiedTimer?.cancel();
    super.dispose();
  }

  String get _trimmedSearchQuery =>
      _searchCtrl.text.trim().replaceAll(RegExp(r'^@+'), '');

  TextDirection _detectTextDirection(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty && RegExp(r'^[\x00-\x7F]+$').hasMatch(trimmed)) {
      return TextDirection.ltr;
    }
    return TextDirection.rtl;
  }

  Future<void> _loadOwnedGroups() async {
    final state = AppScope.read(context);
    setState(() => _loadingOwnedGroups = true);
    try {
      final res = await state.api.get('/profile/groups');
      if (!mounted) return;
      if (res is List) {
        _ownedGroups = res
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOwnedGroups = false);
    }
  }

  void _onSearchChanged(String raw) {
    final q = raw.trim().replaceAll(RegExp(r'^@+'), '');
    _searchTimer?.cancel();
    final seq = ++_searchSeq;
    if (_directError.isNotEmpty) {
      setState(() => _directError = '');
    }
    if (q.length < 3) {
      setState(() {
        _searchResults = [];
        _searchingUsers = false;
      });
      return;
    }
    setState(() => _searchingUsers = true);
    _searchTimer = Timer(const Duration(milliseconds: 300), () async {
      final state = AppScope.read(context);
      try {
        final res = await state.api.get(
          '/users/search?query=${Uri.encodeQueryComponent(q)}',
        );
        if (!mounted || seq != _searchSeq) return;
        final lower = q.toLowerCase();
        final list = res is List
            ? res
                .whereType<Map>()
                .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
                .where((u) => u.username.toLowerCase().contains(lower))
                .toList()
            : <AppUser>[];
        setState(() => _searchResults = list);
      } catch (_) {
      } finally {
        if (mounted && seq == _searchSeq) {
          setState(() => _searchingUsers = false);
        }
      }
    });
  }

  Future<void> _handleSelectUser(AppUser user) async {
    if (_openingUserId != null) return;
    setState(() {
      _openingUserId = user.chatId;
      _directError = '';
    });
    final state = AppScope.read(context);
    final nav = Navigator.of(context);
    final cid = await state.openDirectChatWithUser(user);
    if (!mounted) return;
    if (cid != null && cid.isNotEmpty) {
      nav.pop(cid);
      return;
    }
    setState(() {
      _openingUserId = null;
      _directError = 'امکان شروع گفتگو با این کاربر وجود ندارد';
    });
  }

  String _extractInviteCode(String rawValue) {
    final v = rawValue.trim();
    if (v.isEmpty) return '';
    final m1 = RegExp(
      r'(?:senoroom|novaroom)://group/([a-zA-Z0-9]+)',
    ).firstMatch(v);
    if (m1 != null) return m1.group(1)!;
    final m2 = RegExp(r'/group/([a-zA-Z0-9]+)').firstMatch(v);
    if (m2 != null) return m2.group(1)!;
    final m3 = RegExp(r'groupInvite=([a-zA-Z0-9]+)').firstMatch(v);
    if (m3 != null) return m3.group(1)!;
    return v;
  }

  Future<void> _handleCreateGroup() async {
    final name = _groupNameCtrl.text.trim();
    if (name.length < 3) {
      setState(() => _groupError = 'نام گروه باید حداقل ۳ کاراکتر باشد');
      return;
    }
    if (name.length > 64) {
      setState(() => _groupError = 'نام گروه نباید بیشتر از ۶۴ کاراکتر باشد');
      return;
    }
    setState(() {
      _creatingGroup = true;
      _groupError = '';
    });
    final state = AppScope.read(context);
    try {
      final cid = await state.createGroup(name, rethrowError: true);
      if (!mounted) return;
      setState(() => _creatingGroup = false);
      if (cid != null && cid.isNotEmpty) {
        Navigator.of(context).pop(cid);
      } else {
        setState(() => _groupError = 'ساخت گروه با خطا مواجه شد');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _creatingGroup = false;
        _groupError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creatingGroup = false;
        _groupError = 'ساخت گروه با خطا مواجه شد';
      });
    }
  }

  Future<void> _handlePreviewAndJoin() async {
    if (_joiningGroup) return;
    final code = _extractInviteCode(_inviteCtrl.text);
    if (code.isEmpty) {
      setState(() => _joinError = 'لینک یا کد دعوت گروه را وارد کنید');
      return;
    }
    setState(() {
      _joiningGroup = true;
      _joinError = '';
    });
    final state = AppScope.read(context);
    try {
      final raw = await state.api.get(
        '/groups/preview/${Uri.encodeComponent(code)}',
      );
      if (!mounted) return;
      if (raw is! Map || raw['chatId'] == null) {
        setState(() => _joinError = 'گروهی با این لینک یافت نشد');
        return;
      }
      final preview = GroupPreview.fromJson(Map<String, dynamic>.from(raw));
      if (preview.alreadyMember) {
        final cid = await state.joinGroup(preview.inviteCode ?? code);
        if (mounted && cid != null && cid.isNotEmpty) {
          Navigator.of(context).pop(cid);
        }
        return;
      }
      setState(() => _joiningGroup = false);
      final joinedCid = await _showJoinPreviewSheet(preview, code);
      if (mounted && joinedCid != null && joinedCid.isNotEmpty) {
        Navigator.of(context).pop(joinedCid);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => _joinError = e.message.isNotEmpty
              ? e.message
              : 'گروهی با این لینک یافت نشد',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _joinError = 'گروهی با این لینک یافت نشد');
      }
    } finally {
      if (mounted) setState(() => _joiningGroup = false);
    }
  }

  Future<String?> _showJoinPreviewSheet(
    GroupPreview preview,
    String fallbackCode,
  ) {
    final nova = AppPalette.of(context);
    return showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: nova.bgSecondary,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _GroupJoinBottomSheet(
        preview: preview,
        fallbackCode: fallbackCode,
      ),
    );
  }

  void _copyInviteLink(String chatId, String link) {
    Clipboard.setData(ClipboardData(text: link));
    _copiedTimer?.cancel();
    setState(() => _copiedGroupId = chatId);
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedGroupId = null);
    });
  }

  String _avatarForOwnedGroup(AppState state, String chatId) {
    for (final c in state.chats) {
      if (c.id == chatId) return c.otherUser.avatar;
    }
    return '';
  }

  InputDecoration _telegramFieldDecoration(
    NovaColors nova, {
    required String hint,
    Widget? prefix,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14),
      prefixIcon: prefix,
      prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      suffixIcon: suffix,
      suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      filled: true,
      fillColor: nova.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9999),
        borderSide: BorderSide(color: nova.borderSecondary, width: 0.7),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9999),
        borderSide: BorderSide(color: nova.borderPrimary, width: 0.7),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9999),
        borderSide: BorderSide(color: nova.accent, width: 1.4),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9999),
        borderSide: BorderSide(
          color: nova.borderPrimary.withValues(alpha: 0.5),
          width: 0.7,
        ),
      ),
    );
  }

  Widget _clearSuffix(
    TextEditingController ctrl,
    VoidCallback onCleared,
    NovaColors nova,
    bool animate,
  ) {
    return SizedBox(
      width: 40,
      height: 40,
      child: Center(
        child: AnimatedSwitcher(
          duration: animate ? MotionCurves.fast : Duration.zero,
          child: ctrl.text.isEmpty
              ? const SizedBox.shrink(key: ValueKey('empty'))
              : NovaTapButton(
                  key: const ValueKey('clear'),
                  onPressed: onCleared,
                  borderRadius: BorderRadius.circular(999),
                  padding: const EdgeInsets.all(6),
                  child: TgCloseIcon(size: 24, color: nova.textSecondary),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final groupLimit = state.currentUser?.adminLevel != null ? 30 : 2;
    final animate = state.visualEffects;

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: ScreenTransitionWrapper(
        child: NovaSimpleHeaderScaffold(
          title: 'گفتگوی جدید',
          bodyBuilder: (context, topPadding) => ListView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16,
              topPadding + 4,
              16,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _buildModeSwitcher(nova, animate),
              const SizedBox(height: 12),
              ClipRect(
                child: AnimatedSwitcher(
                  duration: animate
                      ? const Duration(milliseconds: 280)
                      : Duration.zero,
                  switchInCurve: MotionCurves.easeOutQuint,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final isGroupWidget = child.key == const ValueKey('group');
                    final beginOffset = isGroupWidget
                        ? const Offset(-1.0, 0.0)
                        : const Offset(1.0, 0.0);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: beginOffset,
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      ...previousChildren,
                      ?currentChild,
                    ],
                  ),
                  child: _mode == 'chat'
                      ? _buildDirectSearch(context, state, nova, animate)
                      : _buildGroupTab(
                          context,
                          state,
                          nova,
                          groupLimit,
                          animate,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeSwitcher(NovaColors nova, bool animate) {
    final isChat = _mode == 'chat';
    final duration = animate ? MotionCurves.standardDuration : Duration.zero;

    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: nova.borderPrimary, width: 0.7),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: duration,
            curve: MotionCurves.standard,
            alignment: isChat
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: nova.accent,
                  borderRadius: BorderRadius.circular(9999),
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: NovaTapButton(
                  onPressed: () {
                    if (!isChat) setState(() => _mode = 'chat');
                  },
                  borderRadius: BorderRadius.circular(9999),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TgNewContactIcon(
                          size: 18,
                          color: isChat ? Colors.white : nova.textSecondary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'چت خصوصی',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: isChat
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isChat ? Colors.white : nova.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: NovaTapButton(
                  onPressed: () {
                    if (isChat) setState(() => _mode = 'group');
                  },
                  borderRadius: BorderRadius.circular(9999),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TgGroupsOutlineIcon(
                          size: 19,
                          color: !isChat ? Colors.white : nova.textSecondary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'گروه',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: !isChat
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: !isChat ? Colors.white : nova.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDirectSearch(
    BuildContext context,
    AppState state,
    NovaColors nova,
    bool animate,
  ) {
    final searchDir = _detectTextDirection(_searchCtrl.text);
    final trimmed = _trimmedSearchQuery;

    return Column(
      key: const ValueKey('direct'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _searchCtrl,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          textDirection: searchDir,
          textAlign:
              searchDir == TextDirection.ltr ? TextAlign.left : TextAlign.right,
          style: TextStyle(color: nova.textPrimary, fontSize: 14.5),
          decoration: _telegramFieldDecoration(
            nova,
            hint: 'جستجو با نام کاربری...',
            prefix: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: TgHeaderSearchIcon(size: 19, color: nova.textSecondary),
              ),
            ),
            suffix: _clearSuffix(
              _searchCtrl,
              () {
                _searchCtrl.clear();
                _onSearchChanged('');
              },
              nova,
              animate,
            ),
          ).copyWith(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9999),
              borderSide: BorderSide(color: nova.borderSecondary, width: 0.7),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9999),
              borderSide: BorderSide(color: nova.borderPrimary, width: 0.7),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9999),
              borderSide: BorderSide(color: nova.accent, width: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 10),
        AnimatedSize(
          duration: animate ? MotionCurves.fast : Duration.zero,
          curve: MotionCurves.standard,
          child: _directError.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.danger(context).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _directError,
                      style: TextStyle(
                        color: AppPalette.danger(context),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
        ),
        if (_searchingUsers)
          _buildSearchSkeleton(nova)
        else if (_searchResults.isEmpty)
          _buildSearchEmptyState(nova, trimmed)
        else
          _tgIsland(
            nova,
            children: [
              for (int i = 0; i < _searchResults.length; i++) ...[
                if (i > 0) _tgRowDivider(nova),
                _buildUserRow(_searchResults[i], nova),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildSearchSkeleton(NovaColors nova) {
    return _tgIsland(
      nova,
      children: [
        for (int i = 0; i < 3; i++) ...[
          if (i > 0) _tgRowDivider(nova),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                ShimmerBox(
                  width: 46,
                  height: 46,
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: 128, height: 14),
                      SizedBox(height: 8),
                      ShimmerBox(width: 86, height: 11),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSearchEmptyState(NovaColors nova, String trimmedQuery) {
    final waitingForInput = trimmedQuery.length < 3;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 64),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: nova.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: waitingForInput
                  ? TgChatlistMentionIcon(size: 30, color: nova.accent)
                  : TgHeaderSearchIcon(size: 30, color: nova.accent),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            waitingForInput
                ? 'جستجوی کاربر با نام کاربری'
                : 'کاربری یافت نشد',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: nova.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            waitingForInput
                ? 'حداقل ۳ کاراکتر از نام کاربری مورد نظر را وارد کنید'
                : 'کاربری با این نام کاربری پیدا نشد. املای آن را بررسی کنید.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: nova.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserRow(AppUser user, NovaColors nova) {
    final isOpening = _openingUserId == user.chatId;
    return InkWell(
      onTap: _openingUserId == null ? () => _handleSelectUser(user) : null,
      splashColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.12 : 0.07),
      highlightColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.06 : 0.04),
      enableFeedback: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            EncryptedAvatar(
              avatar: user.avatar,
              name: user.name,
              size: 46,
              online: user.online,
              showOnlineDot: true,
              isChessChampion: user.isChessChampion,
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
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: nova.textPrimary,
                          ),
                        ),
                      ),
                      if (user.verified) ...[
                        const SizedBox(width: 4),
                        const VerifiedBadge(size: 14),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${user.username}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 13, color: nova.textSecondary),
                  ),
                ],
              ),
            ),
            if (isOpening)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: nova.accent,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupTab(
    BuildContext context,
    AppState state,
    NovaColors nova,
    int groupLimit,
    bool animate,
  ) {
    final limitReached = !_loadingOwnedGroups && _ownedGroups.length >= groupLimit;
    final groupDir = _detectTextDirection(_groupNameCtrl.text);
    final inviteDir = _detectTextDirection(_inviteCtrl.text);

    return Column(
      key: const ValueKey('group'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tgIsland(
          nova,
          padding: const EdgeInsets.all(16),
          children: [
            _tgCardHeader(
              nova,
              icon: const TgLinkIcon(size: 20, color: Colors.white),
              topColor: const Color(0xFF4F85F6),
              bottomColor: const Color(0xFF3568E8),
              title: 'عضویت با لینک دعوت',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _inviteCtrl,
              textDirection: inviteDir,
              textAlign:
                  inviteDir == TextDirection.ltr ? TextAlign.left : TextAlign.right,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _handlePreviewAndJoin(),
              onChanged: (_) {
                setState(() {
                  if (_joinError.isNotEmpty) _joinError = '';
                });
              },
              style: TextStyle(color: nova.textPrimary, fontSize: 14),
              decoration: _telegramFieldDecoration(
                nova,
                hint: 'لینک یا کد دعوت گروه...',
                prefix: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: TgLinkIcon(size: 18, color: nova.textSecondary),
                  ),
                ),
                suffix: _clearSuffix(
                  _inviteCtrl,
                  () {
                    _inviteCtrl.clear();
                    setState(() => _joinError = '');
                  },
                  nova,
                  animate,
                ),
              ),
            ),
            AnimatedSize(
              duration: animate ? MotionCurves.fast : Duration.zero,
              curve: MotionCurves.standard,
              child: _joinError.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _joinError,
                        style: TextStyle(
                          color: AppPalette.danger(context),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            NovaTapButton(
              onPressed: (_joiningGroup || _inviteCtrl.text.trim().isEmpty)
                  ? null
                  : _handlePreviewAndJoin,
              color: nova.accentSoft,
              borderRadius: BorderRadius.circular(9999),
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Center(
                child: _joiningGroup
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: nova.accent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'در حال جستجو...',
                            style: TextStyle(
                              color: nova.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TgHeaderSearchIcon(size: 17, color: nova.accent),
                          const SizedBox(width: 7),
                          Text(
                            'بررسی و عضویت',
                            style: TextStyle(
                              color: nova.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _tgIsland(
          nova,
          padding: const EdgeInsets.all(16),
          children: [
            _tgCardHeader(
              nova,
              icon: const TgGroupBadgeIcon(size: 20, color: Colors.white),
              topColor: const Color(0xFF55CA47),
              bottomColor: const Color(0xFF27B434),
              title: 'ساخت گروه جدید',
              trailing: _loadingOwnedGroups
                  ? const ShimmerBox(
                      width: 42,
                      height: 22,
                      borderRadius: BorderRadius.all(Radius.circular(999)),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: limitReached
                            ? AppPalette.danger(context).withValues(alpha: 0.12)
                            : nova.accentSoft,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        '${toPersianDigits(_ownedGroups.length)} / ${toPersianDigits(groupLimit)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: limitReached
                              ? AppPalette.danger(context)
                              : nova.accent,
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _groupNameCtrl,
              enabled: !limitReached && !_creatingGroup,
              textDirection: groupDir,
              textAlign:
                  groupDir == TextDirection.ltr ? TextAlign.left : TextAlign.right,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (!_creatingGroup && !limitReached) {
                  _handleCreateGroup();
                }
              },
              onChanged: (_) {
                setState(() {
                  if (_groupError.isNotEmpty) _groupError = '';
                });
              },
              style: TextStyle(color: nova.textPrimary, fontSize: 14.5),
              decoration: _telegramFieldDecoration(
                nova,
                hint: 'نام گروه...',
                suffix: _clearSuffix(
                  _groupNameCtrl,
                  () {
                    _groupNameCtrl.clear();
                    setState(() => _groupError = '');
                  },
                  nova,
                  animate,
                ),
              ),
            ),
            AnimatedSize(
              duration: animate ? MotionCurves.fast : Duration.zero,
              curve: MotionCurves.standard,
              child: _groupError.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _groupError,
                        style: TextStyle(
                          color: AppPalette.danger(context),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            NovaTapButton(
              onPressed: (_creatingGroup || limitReached)
                  ? null
                  : _handleCreateGroup,
              color: limitReached ? nova.bgTertiary : nova.accent,
              borderRadius: BorderRadius.circular(9999),
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Center(
                child: _creatingGroup
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'در حال ساخت...',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TgGroupsOutlineIcon(
                            size: 18,
                            color:
                                limitReached ? nova.textTertiary : Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            limitReached
                                ? 'سقف تعداد گروه پر شده'
                                : 'ساخت گروه جدید',
                            style: TextStyle(
                              color: limitReached
                                  ? nova.textTertiary
                                  : Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'گروه‌های ساخته‌شده شما',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: nova.accent,
                ),
              ),
              if (_loadingOwnedGroups)
                const ShimmerBox(
                  width: 36,
                  height: 12,
                  borderRadius: BorderRadius.all(Radius.circular(6)),
                )
              else
                Text(
                  '${toPersianDigits(_ownedGroups.length)} از ${toPersianDigits(groupLimit)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: nova.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        if (_loadingOwnedGroups)
          _tgIsland(
            nova,
            children: [
              for (int i = 0; i < 2; i++) ...[
                if (i > 0) _tgRowDivider(nova),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      ShimmerBox(
                        width: 44,
                        height: 44,
                        borderRadius: BorderRadius.all(Radius.circular(999)),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBox(width: 120, height: 14),
                            SizedBox(height: 7),
                            ShimmerBox(width: 80, height: 11),
                          ],
                        ),
                      ),
                      ShimmerBox(
                        width: 34,
                        height: 34,
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          )
        else if (_ownedGroups.isEmpty)
          _tgIsland(
            nova,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            children: [
              Column(
                children: [
                  TgGroupsOutlineIcon(size: 32, color: nova.textTertiary),
                  const SizedBox(height: 8),
                  Text(
                    'هنوز گروهی نساخته‌اید',
                    style: TextStyle(
                      color: nova.textSecondary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          )
        else
          _tgIsland(
            nova,
            children: [
              for (int i = 0; i < _ownedGroups.length; i++) ...[
                if (i > 0) _tgRowDivider(nova),
                _buildOwnedGroupRow(state, nova, _ownedGroups[i], animate),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildOwnedGroupRow(
    AppState state,
    NovaColors nova,
    Map<String, dynamic> g,
    bool animate,
  ) {
    final gName = (g['name'] ?? 'گروه').toString();
    final gId = (g['chatId'] ?? '').toString();
    final code = (g['inviteCode'] ?? '').toString();
    final link = (g['inviteLink'] ?? '').toString();
    final isCopied = _copiedGroupId == gId;
    final avatar = _avatarForOwnedGroup(state, gId);

    return InkWell(
      onTap: () async {
        final nav = Navigator.of(context);
        await state.openChat(gId);
        if (mounted) nav.pop(gId);
      },
      splashColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.12 : 0.07),
      highlightColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.06 : 0.04),
      enableFeedback: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            EncryptedAvatar(
              avatar: avatar,
              name: gName,
              size: 44,
              isGroup: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    gName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: nova.textPrimary,
                    ),
                  ),
                  if (code.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      code,
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: nova.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            if (link.isNotEmpty)
              NovaTapButton(
                onPressed: () => _copyInviteLink(gId, link),
                padding: const EdgeInsets.all(8),
                color: isCopied
                    ? AppPalette.success(context).withValues(alpha: 0.14)
                    : nova.accentSoft,
                borderRadius: BorderRadius.circular(9999),
                child: AnimatedSwitcher(
                  duration: animate ? MotionCurves.fast : Duration.zero,
                  child: isCopied
                      ? TgCheckIcon(
                          key: const ValueKey('copied'),
                          size: 18,
                          color: AppPalette.success(context),
                        )
                      : TgCopyIcon(
                          key: const ValueKey('copy'),
                          size: 18,
                          color: nova.accent,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tgIsland(
    NovaColors nova, {
    required List<Widget> children,
    EdgeInsetsGeometry? padding,
  }) {
    return Material(
      color: nova.bgSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: nova.borderPrimary, width: 0.7),
      ),
      clipBehavior: Clip.antiAlias,
      child: padding != null
          ? Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
    );
  }

  Widget _tgRowDivider(NovaColors nova) {
    return Divider(
      height: 0.7,
      thickness: 0.7,
      indent: 72,
      color: nova.borderPrimary,
    );
  }

  Widget _tgCardHeader(
    NovaColors nova, {
    required Widget icon,
    required Color topColor,
    required Color bottomColor,
    required String title,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [topColor, bottomColor],
            ),
          ),
          child: Center(child: icon),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: nova.textPrimary,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _GroupJoinBottomSheet extends StatefulWidget {
  final GroupPreview preview;
  final String fallbackCode;

  const _GroupJoinBottomSheet({
    required this.preview,
    required this.fallbackCode,
  });

  @override
  State<_GroupJoinBottomSheet> createState() => _GroupJoinBottomSheetState();
}

class _GroupJoinBottomSheetState extends State<_GroupJoinBottomSheet> {
  bool _joining = false;
  String _error = '';

  Future<void> _confirmJoin() async {
    if (_joining) return;
    setState(() {
      _joining = true;
      _error = '';
    });
    final state = AppScope.read(context);
    try {
      final cid = await state.joinGroup(
        widget.preview.inviteCode ?? widget.fallbackCode,
      );
      if (!mounted) return;
      if (cid != null && cid.isNotEmpty) {
        Navigator.of(context).pop(cid);
        return;
      }
      setState(() {
        _joining = false;
        _error = 'خطا در عضویت در گروه';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        _error = e.message.isNotEmpty ? e.message : 'خطا در عضویت در گروه';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        _error = 'خطا در عضویت در گروه';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final preview = widget.preview;
    final animate = state.visualEffects;
    final membersLabel = preview.onlineMembers > 0
        ? '${toPersianDigits(preview.onlineMembers)} آنلاین • ${toPersianDigits(preview.totalMembers)} عضو'
        : '${toPersianDigits(preview.totalMembers)} عضو';

    return PopScope(
      canPop: !_joining,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: nova.textTertiary.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 18),
              EncryptedAvatar(
                avatar: preview.avatar,
                name: preview.name,
                size: 80,
                isGroup: true,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      preview.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18.5,
                        fontWeight: FontWeight.w700,
                        color: nova.textPrimary,
                      ),
                    ),
                  ),
                  if (preview.verified) ...[
                    const SizedBox(width: 6),
                    const VerifiedBadge(size: 18),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TgGroupBadgeIcon(size: 16, color: nova.textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    membersLabel,
                    style: TextStyle(fontSize: 13.5, color: nova.textSecondary),
                  ),
                ],
              ),
              AnimatedSize(
                duration: animate ? MotionCurves.fast : Duration.zero,
                curve: MotionCurves.standard,
                child: _error.isEmpty
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.danger(context)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _error,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppPalette.danger(context),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 22),
              if (preview.isBanned)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppPalette.danger(context).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'امکان عضویت شما در این گروه وجود ندارد',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppPalette.danger(context),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else if (preview.membershipClosed)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: nova.bgTertiary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'عضویت جدید در این گروه بسته شده است',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: nova.textSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: NovaTapButton(
                        onPressed:
                            _joining ? null : () => Navigator.of(context).pop(),
                        color: nova.bgTertiary,
                        borderRadius: BorderRadius.circular(9999),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Center(
                          child: Text(
                            'انصراف',
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: NovaTapButton(
                        onPressed: _joining ? null : _confirmJoin,
                        color: nova.accent,
                        borderRadius: BorderRadius.circular(9999),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Center(
                          child: _joining
                              ? const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'در حال عضویت...',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                )
                              : const Text(
                                  'عضویت در گروه',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
