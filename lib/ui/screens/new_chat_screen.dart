import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/screen_transition.dart';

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
  List<AppUser> _searchResults = [];
  bool _searchingUsers = false;

  List<Map<String, dynamic>> _ownedGroups = [];
  bool _loadingOwnedGroups = true;

  bool _creatingGroup = false;
  bool _joiningGroup = false;
  String _groupError = '';
  String _joinError = '';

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
    super.dispose();
  }

  Future<void> _loadOwnedGroups() async {
    final state = AppScope.read(context);
    setState(() => _loadingOwnedGroups = true);
    try {
      final res = await state.api.get('/profile/groups');
      if (!mounted) return;
      if (res is List) {
        _ownedGroups = res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOwnedGroups = false);
    }
  }

  void _onSearchChanged(String raw) {
    final q = raw.trim().replaceAll(RegExp(r'^@+'), '');
    _searchTimer?.cancel();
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
        final res = await state.api.get('/users/search?query=${Uri.encodeQueryComponent(q)}');
        if (!mounted) return;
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
        if (mounted) setState(() => _searchingUsers = false);
      }
    });
  }

  String _extractInviteCode(String rawValue) {
    final v = rawValue.trim();
    if (v.isEmpty) return '';
    final m1 = RegExp(r'(?:senoroom|novaroom)://group/([a-zA-Z0-9]+)').firstMatch(v);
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
    setState(() {
      _creatingGroup = true;
      _groupError = '';
    });
    final state = AppScope.read(context);
    final cid = await state.createGroup(name);
    if (!mounted) return;
    setState(() => _creatingGroup = false);
    if (cid != null && cid.isNotEmpty) {
      Navigator.of(context).pop(cid);
    }
  }

  Future<void> _handlePreviewAndJoin() async {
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
      final raw = await state.api.get('/groups/preview/${Uri.encodeComponent(code)}');
      if (!mounted) return;
      if (raw is! Map || raw['chatId'] == null) {
        setState(() => _joinError = 'گروهی با این لینک یافت نشد');
        return;
      }
      final preview = GroupPreview.fromJson(Map<String, dynamic>.from(raw));
      if (preview.alreadyMember) {
        final cid = await state.joinGroup(preview.inviteCode ?? code);
        if (mounted && cid != null) Navigator.of(context).pop(cid);
        return;
      }
      _showJoinPreviewSheet(preview, code);
    } catch (e) {
      if (mounted) setState(() => _joinError = e.toString());
    } finally {
      if (mounted) setState(() => _joiningGroup = false);
    }
  }

  void _showJoinPreviewSheet(GroupPreview preview, String fallbackCode) {
    final state = AppScope.read(context);
    final accent = state.accentColorFor(context);
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: BoxDecoration(
          color: AppPalette.bgSecondary(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EncryptedAvatar(
                avatar: preview.avatar,
                name: preview.name,
                size: 72,
                isGroup: true,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    preview.name,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.textPrimary(ctx),
                    ),
                  ),
                  if (preview.verified) ...[
                    const SizedBox(width: 6),
                    const VerifiedBadgeIcon(size: 18),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${toPersianDigits(preview.totalMembers)} عضو • ${toPersianDigits(preview.onlineMembers)} آنلاین',
                style: TextStyle(fontSize: 13, color: AppPalette.textSecondary(ctx)),
              ),
              const SizedBox(height: 18),
              if (preview.isBanned)
                Text(
                  'امکان عضویت شما در این گروه وجود ندارد',
                  style: TextStyle(color: AppPalette.danger(ctx), fontSize: 14),
                )
              else if (preview.membershipClosed)
                Text(
                  'عضویت جدید در این گروه بسته شده است',
                  style: TextStyle(color: AppPalette.textSecondary(ctx), fontSize: 14),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: IosTapButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        backgroundColor: AppPalette.bgTertiary(ctx),
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Center(
                          child: Text('انصراف', style: TextStyle(color: AppPalette.textPrimary(ctx))),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: IosTapButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          final cid = await state.joinGroup(preview.inviteCode ?? fallbackCode);
                          if (mounted && cid != null) {
                            Navigator.of(context).pop(cid);
                          }
                        },
                        backgroundColor: accent,
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: const Center(
                          child: Text(
                            'عضویت در گروه',
                            style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600),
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

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);
    final groupLimit = state.currentUser?.adminLevel != null ? 30 : 2;

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        middle: const Text('گفتگو یا گروه جدید'),
        leading: IosTapButton(
          onPressed: () => Navigator.of(context).pop(),
          padding: const EdgeInsets.all(6),
          child: Icon(CupertinoIcons.chevron_right, color: accent, size: 22),
        ),
      ),
      child: SafeArea(
        child: ScreenTransitionWrapper(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<String>(
                    groupValue: _mode,
                    children: const {
                      'chat': Padding(
                        padding: EdgeInsets.symmetric(vertical: 7),
                        child: Text('چت خصوصی', style: TextStyle(fontSize: 13)),
                      ),
                      'group': Padding(
                        padding: EdgeInsets.symmetric(vertical: 7),
                        child: Text('گروه', style: TextStyle(fontSize: 13)),
                      ),
                    },
                    onValueChanged: (v) {
                      if (v != null) setState(() => _mode = v);
                    },
                  ),
                ),
              ),
              Expanded(
                child: _mode == 'chat'
                    ? _buildDirectSearch(context, state, accent)
                    : _buildGroupTab(context, state, accent, groupLimit),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDirectSearch(BuildContext context, dynamic state, Color accent) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: CupertinoSearchTextField(
            controller: _searchCtrl,
            placeholder: 'جستجو با @نام_کاربری (حداقل ۳ حرف)',
            onChanged: _onSearchChanged,
          ),
        ),
        Expanded(
          child: _searchingUsers
              ? const Center(child: CupertinoActivityIndicator())
              : _searchResults.isEmpty
                  ? Center(
                      child: Text(
                        _searchCtrl.text.trim().length < 3
                            ? 'نام کاربری شخص مورد نظر را وارد کنید'
                            : 'کاربری یافت نشد',
                        style: TextStyle(color: AppPalette.textSecondary(context), fontSize: 14),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final user = _searchResults[i];
                        return IosTapButton(
                          onPressed: () async {
                            final nav = Navigator.of(context);
                            final cid = await state.openDirectChatWithUser(user);
                            if (mounted && cid != null) {
                              nav.pop(cid);
                            }
                          },
                          padding: const EdgeInsets.all(12),
                          backgroundColor: AppPalette.bgSecondary(ctx),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppPalette.border(ctx), width: 0.5),
                          child: Row(
                            children: [
                              EncryptedAvatar(
                                avatar: user.avatar,
                                name: user.name,
                                size: 46,
                                online: user.online,
                                showOnlineDot: true,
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
                                              color: AppPalette.textPrimary(ctx),
                                            ),
                                          ),
                                        ),
                                        if (user.verified) ...[
                                          const SizedBox(width: 4),
                                          const VerifiedBadgeIcon(size: 15),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '@${user.username}',
                                      textDirection: TextDirection.ltr,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppPalette.textSecondary(ctx),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(CupertinoIcons.chevron_back, size: 18, color: AppPalette.textTertiary(ctx)),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildGroupTab(BuildContext context, dynamic state, Color accent, int groupLimit) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppPalette.bgSecondary(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppPalette.border(context), width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ساخت گروه جدید',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppPalette.textPrimary(context)),
                  ),
                  Text(
                    'سقف: ${toPersianDigits(_ownedGroups.length)}/${toPersianDigits(groupLimit)}',
                    style: TextStyle(fontSize: 12, color: AppPalette.textSecondary(context)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: _groupNameCtrl,
                placeholder: 'نام گروه (حداقل ۳ کاراکتر)',
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: AppPalette.bgPrimary(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppPalette.border(context), width: 0.6),
                ),
              ),
              if (_groupError.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_groupError, style: TextStyle(color: AppPalette.danger(context), fontSize: 12)),
              ],
              const SizedBox(height: 12),
              IosTapButton(
                onPressed: _creatingGroup ? null : _handleCreateGroup,
                disabled: _creatingGroup,
                backgroundColor: accent,
                borderRadius: BorderRadius.circular(12),
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: _creatingGroup
                      ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                      : const Text(
                          'ایجاد گروه',
                          style: TextStyle(color: CupertinoColors.white, fontWeight: FontWeight.w600),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppPalette.bgSecondary(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppPalette.border(context), width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'عضویت با لینک یا کد دعوت',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppPalette.textPrimary(context)),
              ),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: _inviteCtrl,
                placeholder: 'novaroom://group/... یا کد دعوت',
                textDirection: TextDirection.ltr,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: AppPalette.bgPrimary(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppPalette.border(context), width: 0.6),
                ),
              ),
              if (_joinError.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_joinError, style: TextStyle(color: AppPalette.danger(context), fontSize: 12)),
              ],
              const SizedBox(height: 12),
              IosTapButton(
                onPressed: _joiningGroup ? null : _handlePreviewAndJoin,
                disabled: _joiningGroup,
                backgroundColor: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: _joiningGroup
                      ? CupertinoActivityIndicator(color: accent)
                      : Text(
                          'بررسی و عضویت',
                          style: TextStyle(color: accent, fontWeight: FontWeight.w600),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'گروه‌های ساخته شده توسط شما',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppPalette.textSecondary(context)),
        ),
        const SizedBox(height: 8),
        if (_loadingOwnedGroups)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CupertinoActivityIndicator()),
          )
        else if (_ownedGroups.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'هنوز گروهی نساخته‌اید',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppPalette.textTertiary(context), fontSize: 13),
            ),
          )
        else
          ..._ownedGroups.map((g) {
            final gName = (g['name'] ?? 'گروه').toString();
            final gId = (g['chatId'] ?? '').toString();
            final link = (g['inviteLink'] ?? '').toString();
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: IosTapButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  await state.openChat(gId);
                  if (mounted) nav.pop(gId);
                },
                padding: const EdgeInsets.all(12),
                backgroundColor: AppPalette.bgSecondary(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppPalette.border(context), width: 0.5),
                child: Row(
                  children: [
                    EncryptedAvatar(name: gName, size: 42, isGroup: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        gName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppPalette.textPrimary(context),
                        ),
                      ),
                    ),
                    IosTapButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: link));
                        state.showToast('لینک دعوت کپی شد', type: 'success');
                      },
                      padding: const EdgeInsets.all(8),
                      backgroundColor: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      child: Icon(CupertinoIcons.doc_on_doc, size: 16, color: accent),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
