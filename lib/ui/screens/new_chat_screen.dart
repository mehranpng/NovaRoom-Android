import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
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
    final nova = AppPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EncryptedAvatar(
                avatar: preview.avatar,
                name: preview.name,
                size: 78,
                isGroup: true,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      preview.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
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
              Text(
                '${toPersianDigits(preview.onlineMembers)} آنلاین • ${toPersianDigits(preview.totalMembers)} عضو',
                style: TextStyle(fontSize: 13.5, color: nova.textSecondary),
              ),
              const SizedBox(height: 20),
              if (preview.isBanned)
                Text(
                  'امکان عضویت شما در این گروه وجود ندارد',
                  style: TextStyle(color: AppPalette.danger(ctx), fontSize: 14),
                )
              else if (preview.membershipClosed)
                Text(
                  'عضویت جدید در این گروه بسته شده است',
                  style: TextStyle(color: nova.textSecondary, fontSize: 14),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: NovaTapButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        color: nova.bgTertiary,
                        borderRadius: BorderRadius.circular(9999),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Center(
                          child: Text(
                            'انصراف',
                            style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: NovaTapButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          final cid = await state.joinGroup(preview.inviteCode ?? fallbackCode);
                          if (mounted && cid != null) {
                            Navigator.of(context).pop(cid);
                          }
                        },
                        color: nova.accent,
                        borderRadius: BorderRadius.circular(9999),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: const Center(
                          child: Text(
                            'عضویت در گروه',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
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

  InputDecoration _pillInput(NovaColors nova, String hint, {Widget? prefix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14),
      prefixIcon: prefix,
      filled: true,
      fillColor: nova.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final groupLimit = state.currentUser?.adminLevel != null ? 30 : 2;

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: ScreenTransitionWrapper(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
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
                            _mode == 'chat' ? 'گفتگوی جدید' : 'ساخت یا عضویت در گروه',
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 52),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: nova.bgTertiary,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Row(
                    children: [
                      _modeTab(nova, 'chat', 'چت خصوصی'),
                      _modeTab(nova, 'group', 'گروه'),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: MotionCurves.standard,
                  child: _mode == 'chat'
                      ? _buildDirectSearch(context, state, nova)
                      : _buildGroupTab(context, state, nova, groupLimit),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeTab(NovaColors nova, String id, String label) {
    final active = _mode == id;
    return Expanded(
      child: NovaTapButton(
        onPressed: () => setState(() => _mode = id),
        borderRadius: BorderRadius.circular(9999),
        child: AnimatedContainer(
          duration: MotionCurves.fast,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? nova.bgSecondary : Colors.transparent,
            borderRadius: BorderRadius.circular(9999),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: nova.isDark ? 0.3 : 0.08),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? nova.accent : nova.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDirectSearch(BuildContext context, dynamic state, NovaColors nova) {
    return Column(
      key: const ValueKey('direct'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            textDirection: TextDirection.ltr,
            decoration: _pillInput(
              nova,
              'جستجو با نام کاربری...',
              prefix: Icon(Icons.search_rounded, color: nova.textSecondary, size: 20),
            ),
          ),
        ),
        Expanded(
          child: _searchingUsers
              ? Center(child: CircularProgressIndicator(color: nova.accent))
              : _searchResults.isEmpty
                  ? Center(
                      child: Text(
                        _searchCtrl.text.trim().length < 3
                            ? 'حداقل ۳ کاراکتر از نام کاربری را وارد کنید'
                            : 'کاربری یافت نشد',
                        style: TextStyle(color: nova.textSecondary, fontSize: 14),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final user = _searchResults[i];
                        return NovaTapButton(
                          onPressed: () async {
                            final nav = Navigator.of(context);
                            final cid = await state.openDirectChatWithUser(user);
                            if (mounted && cid != null) {
                              nav.pop(cid);
                            }
                          },
                          padding: const EdgeInsets.all(12),
                          color: nova.bgSecondary,
                          borderRadius: BorderRadius.circular(18),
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
                              Icon(Icons.chevron_left_rounded, size: 20, color: nova.textTertiary),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildGroupTab(BuildContext context, dynamic state, NovaColors nova, int groupLimit) {
    final limitReached = _ownedGroups.length >= groupLimit;

    return ListView(
      key: const ValueKey('group'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: nova.borderPrimary, width: 0.7),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ساخت گروه جدید',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: nova.textPrimary),
                  ),
                  Text(
                    '${toPersianDigits(_ownedGroups.length)} / ${toPersianDigits(groupLimit)}',
                    style: TextStyle(fontSize: 12.5, color: nova.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _groupNameCtrl,
                enabled: !limitReached,
                decoration: _pillInput(nova, 'نام گروه (حداقل ۳ کاراکتر)'),
              ),
              if (_groupError.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_groupError, style: TextStyle(color: AppPalette.danger(context), fontSize: 12.5)),
              ],
              const SizedBox(height: 12),
              NovaTapButton(
                onPressed: (_creatingGroup || limitReached) ? null : _handleCreateGroup,
                color: nova.accent,
                borderRadius: BorderRadius.circular(9999),
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Center(
                  child: _creatingGroup
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          limitReached ? 'سقف تعداد گروه پر شده' : 'ساخت گروه',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: nova.bgSecondary,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: nova.borderPrimary, width: 0.7),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'عضویت با لینک دعوت',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: nova.textPrimary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _inviteCtrl,
                textDirection: TextDirection.ltr,
                decoration: _pillInput(nova, 'novaroom://group/... یا کد دعوت'),
              ),
              if (_joinError.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_joinError, style: TextStyle(color: AppPalette.danger(context), fontSize: 12.5)),
              ],
              const SizedBox(height: 12),
              NovaTapButton(
                onPressed: _joiningGroup ? null : _handlePreviewAndJoin,
                color: nova.accentSoft,
                borderRadius: BorderRadius.circular(9999),
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Center(
                  child: _joiningGroup
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: nova.accent),
                        )
                      : Text(
                          'بررسی و عضویت',
                          style: TextStyle(color: nova.accent, fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'گروه‌های ساخته شده توسط شما',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: nova.textSecondary),
          ),
        ),
        const SizedBox(height: 10),
        if (_loadingOwnedGroups)
          Padding(
            padding: const EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator(color: nova.accent)),
          )
        else if (_ownedGroups.isEmpty)
          Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              'هنوز گروهی نساخته‌اید',
              textAlign: TextAlign.center,
              style: TextStyle(color: nova.textTertiary, fontSize: 13.5),
            ),
          )
        else
          ..._ownedGroups.map((g) {
            final gName = (g['name'] ?? 'گروه').toString();
            final gId = (g['chatId'] ?? '').toString();
            final link = (g['inviteLink'] ?? '').toString();
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: NovaTapButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  await state.openChat(gId);
                  if (mounted) nav.pop(gId);
                },
                padding: const EdgeInsets.all(12),
                color: nova.bgSecondary,
                borderRadius: BorderRadius.circular(18),
                child: Row(
                  children: [
                    EncryptedAvatar(name: gName, size: 44, isGroup: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        gName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: nova.textPrimary,
                        ),
                      ),
                    ),
                    if (link.isNotEmpty)
                      NovaTapButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: link));
                          state.showToast('لینک دعوت کپی شد', type: 'success');
                        },
                        padding: const EdgeInsets.all(8),
                        color: nova.accentSoft,
                        borderRadius: BorderRadius.circular(12),
                        child: Icon(Icons.copy_rounded, size: 17, color: nova.accent),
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
