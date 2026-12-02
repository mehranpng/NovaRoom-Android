import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mime/mime.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/emoji_text.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _inputCtrl = EmojiTextEditingController();
  final _memoryCtrl = EmojiTextEditingController();
  final _scrollCtrl = ScrollController();

  bool _useReasoner = false;
  bool _useWebSearch = false;
  bool _uploadingAttachment = false;
  AIAttachmentMeta? _pendingAttachment;
  final Set<String> _expandedReasoningIds = {};
  final Set<String> _expandedSearchIds = {};
  bool _memoriesExpanded = false;
  bool _historyExpanded = true;
  late final String _emptyPrompt;
  Timer? _streamClock;

  static const List<String> _prompts = [
    'درمورد چه چیزی سوال دارید؟',
    'امروز چطور می‌تونم کمکتون کنم؟',
    'چه ایده‌ای در ذهن دارید؟',
    'از کجا شروع کنیم؟',
  ];

  @override
  void initState() {
    super.initState();
    _emptyPrompt = _prompts[DateTime.now().millisecond % _prompts.length];
    _streamClock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      if (state.streamingAiChatId != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _streamClock?.cancel();
    _inputCtrl.dispose();
    _memoryCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAiAttachment() async {
    final state = AppScope.read(context);
    final res = await FilePicker.platform.pickFiles(withData: true);
    if (res == null || res.files.isEmpty || !mounted) return;
    final f = res.files.first;
    final bytes = f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
    if (bytes == null || !mounted) return;
    final mime = lookupMimeType(f.name) ?? 'application/octet-stream';
    setState(() => _uploadingAttachment = true);
    try {
      final meta = await state.files.uploadAiAttachment(
        bytes: bytes,
        fileName: f.name,
        mimeType: mime,
      );
      if (mounted) setState(() => _pendingAttachment = meta);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _uploadingAttachment = false);
    }
  }

  Future<void> _send() async {
    final state = AppScope.read(context);
    final text = _inputCtrl.text.trim();
    if (text.isEmpty && _pendingAttachment == null) return;
    final att = _pendingAttachment;
    _inputCtrl.clear();
    setState(() => _pendingAttachment = null);
    await state.sendAiMessage(
      text: text.isEmpty ? 'این فایل را بررسی کن' : text,
      useReasoner: _useReasoner,
      useWebSearch: _useWebSearch,
      attachment: att,
    );
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
        duration: MotionCurves.standardDuration,
        curve: MotionCurves.standard,
      );
    }
  }

  void _showModelPicker(AppState state, NovaColors nova) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'انتخاب مدل Nova AI',
                textAlign: TextAlign.center,
                style: TextStyle(color: nova.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _modelOption(
                ctx,
                state,
                nova,
                id: 'nova-flash',
                title: 'Nova Flash',
                desc: 'سریع و سبک برای پاسخ‌های روزمره',
                usage: state.aiFlashUsage,
              ),
              const SizedBox(height: 8),
              _modelOption(
                ctx,
                state,
                nova,
                id: 'nova-pro',
                title: 'Nova Pro',
                desc: 'دقیق‌تر برای تحلیل عمیق و کدنویسی',
                usage: state.aiProUsage,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modelOption(
    BuildContext ctx,
    AppState state,
    NovaColors nova, {
    required String id,
    required String title,
    required String desc,
    required AIUsageStatus usage,
  }) {
    final active = state.aiSelectedModel == id;
    final exhausted = usage.tokens.exhausted || (usage.tokens.limit > 0 && usage.tokens.used >= usage.tokens.limit);
    return NovaTapButton(
      onPressed: exhausted
          ? null
          : () {
              Navigator.of(ctx).pop();
              state.aiSelectedModel = id;
              state.loadAiData();
            },
      borderRadius: BorderRadius.circular(18),
      color: active ? nova.accentSoft : nova.bgTertiary.withValues(alpha: 0.65),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(
            id == 'nova-pro' ? Icons.auto_awesome_rounded : Icons.bolt_rounded,
            color: active ? nova.accent : nova.textSecondary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: active ? nova.accent : nova.textPrimary,
                    fontFamily: 'Nunito',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  exhausted ? 'سقف توکن روزانه پر شده' : desc,
                  style: TextStyle(
                    fontSize: 12,
                    color: exhausted ? AppPalette.danger(ctx) : nova.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (active) Icon(Icons.check_circle_rounded, color: nova.accent, size: 20),
        ],
      ),
    );
  }

  void _showPlusMenu(AppState state, NovaColors nova) {
    final usage = state.aiSelectedModel == 'nova-pro' ? state.aiProUsage : state.aiFlashUsage;
    final fileLeft = usage.files.remaining;
    final searchLeft = usage.search.remaining;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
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
                leading: Icon(Icons.attach_file_rounded, color: nova.accent),
                title: const Text('آپلود فایل یا تصویر'),
                trailing: Text(
                  '${toPersianDigits(fileLeft)}/${toPersianDigits(usage.files.limit)}',
                  style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAiAttachment();
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: Icon(Icons.psychology_rounded, color: _useReasoner ? nova.accent : nova.textSecondary),
                title: const Text('حالت استدلال'),
                trailing: Icon(
                  _useReasoner ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: _useReasoner ? nova.accent : nova.textTertiary,
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _useReasoner = !_useReasoner);
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: Icon(Icons.travel_explore_rounded, color: _useWebSearch ? nova.accent : nova.textSecondary),
                title: const Text('جستجو در وب'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${toPersianDigits(searchLeft)}/${toPersianDigits(usage.search.limit)}',
                      style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      _useWebSearch ? Icons.check_circle_rounded : Icons.circle_outlined,
                      color: _useWebSearch ? nova.accent : nova.textTertiary,
                    ),
                  ],
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _useWebSearch = !_useWebSearch);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _promptRenameChat(AIChatSummary chat) {
    final state = AppScope.read(context);
    final ctrl = EmojiTextEditingController(text: chat.title);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تغییر نام گفتگو'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'عنوان گفتگو...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
          FilledButton(
            onPressed: () {
              final next = ctrl.text.trim();
              Navigator.of(ctx).pop();
              if (next.isNotEmpty) {
                state.renameAiChat(chat.id, next);
              }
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
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;
    final headerTop = pad.top + (hasMusic ? 60.0 : 8.0);
    final activeId = state.activeAiChatId;
    final messages = activeId != null
        ? (state.aiMessagesByChat[activeId] ?? const <ChatMessage>[])
        : const <ChatMessage>[];
    final isStreaming = state.streamingAiChatId != null && state.streamingAiChatId == activeId;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          _scaffoldKey.currentState?.closeDrawer();
          return;
        }
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: nova.bgPrimary,
        drawer: _buildAiDrawer(state, nova, pad),
        body: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: messages.isEmpty
                      ? _buildEmptyState(state, nova)
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: EdgeInsets.fromLTRB(12, headerTop + 66, 12, 16),
                          itemCount: messages.length,
                          itemBuilder: (ctx, i) {
                            final msg = messages[i];
                            final isUser = msg.senderId == state.currentUser?.chatId;
                            return _buildMessageBubble(state, nova, msg, isUser);
                          },
                        ),
                ),
                _buildComposer(state, nova, isStreaming, pad),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: BackdropGroup(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    8,
                    pad.top + (hasMusic ? 57.0 : 5.0),
                    8,
                    5,
                  ),
                  child: SizedBox(
                    height: 46,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        children: [
                          NovaHeaderBackButton(
                            onPressed: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Center(
                              child: TelegramHeaderGlassBox(
                                height: 44,
                                child: NovaTapButton(
                                  onPressed: () => _showModelPicker(state, nova),
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        state.aiSelectedModel == 'nova-pro'
                                            ? Icons.auto_awesome_rounded
                                            : Icons.bolt_rounded,
                                        size: 17,
                                        color: nova.accent,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        state.aiSelectedModel == 'nova-pro'
                                            ? 'Nova Pro'
                                            : 'Nova Flash',
                                        style: TextStyle(
                                          color: nova.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'Nunito',
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 18,
                                        color: nova.textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          NovaHeaderIconButton(
                            onPressed: () => state.createAiChat(temporary: false),
                            child: Icon(
                              Icons.edit_note_rounded,
                              size: 21,
                              color: nova.accent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          NovaHeaderIconButton(
                            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                            child: Icon(
                              Icons.menu_rounded,
                              size: 21,
                              color: nova.textPrimary,
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildEmptyState(AppState state, NovaColors nova) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (state.aiTemporaryMode) ...[
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: nova.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.chat_bubble_outline_rounded, size: 32, color: nova.accent),
              ),
              const SizedBox(height: 16),
              Text(
                'گفتگوی موقت',
                style: TextStyle(color: nova.textPrimary, fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'این گفتگو در تاریخچه و حافظه ذخیره نمی‌شود و با بستن چت پاک خواهد شد.',
                textAlign: TextAlign.center,
                style: TextStyle(color: nova.textSecondary, fontSize: 13.5, height: 1.5),
              ),
            ] else ...[
              NovaLogoIcon(size: 74, color: nova.textTertiary.withValues(alpha: 0.45)),
              const SizedBox(height: 18),
              Text(
                _emptyPrompt,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: nova.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAiDrawer(AppState state, NovaColors nova, EdgeInsets pad) {
    final usage = state.aiSelectedModel == 'nova-pro' ? state.aiProUsage : state.aiFlashUsage;
    final tokenRatio = (usage.tokens.usedPercent / 100.0).clamp(0.0, 1.0);
    final tokenPct = usage.tokens.usedPercent.round();
    final fileLeft = usage.files.remaining;
    final searchLeft = usage.search.remaining;

    return Drawer(
      width: 310,
      backgroundColor: nova.bgSecondary,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: NovaTapButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        state.createAiChat(temporary: false);
                      },
                      color: nova.accent,
                      borderRadius: BorderRadius.circular(14),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_rounded, color: Colors.white, size: 18),
                          SizedBox(width: 5),
                          Text('گفتگوی جدید', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: NovaTapButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        state.createAiChat(temporary: true);
                      },
                      color: nova.accentSoft,
                      borderRadius: BorderRadius.circular(14),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.visibility_off_outlined, color: nova.accent, size: 17),
                          const SizedBox(width: 5),
                          Text('گفتگوی موقت', style: TextStyle(color: nova.accent, fontSize: 13, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: nova.bgTertiary.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('میزان استفاده', style: TextStyle(color: nova.textPrimary, fontSize: 13, fontWeight: FontWeight.w700)),
                            Text(
                              '${toPersianDigits(tokenPct)}%',
                              style: TextStyle(color: nova.accent, fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: tokenRatio,
                            minHeight: 7,
                            backgroundColor: nova.borderSecondary,
                            color: nova.accent,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: nova.bgSecondary,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'فایل: ${toPersianDigits(fileLeft)}/${toPersianDigits(usage.files.limit)}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: nova.textSecondary, fontSize: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: nova.bgSecondary,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'جستجو: ${toPersianDigits(searchLeft)}/${toPersianDigits(usage.search.limit)}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: nova.textSecondary, fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _memoriesExpanded = !_memoriesExpanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'حافظه (${toPersianDigits(state.aiMemories.length)}/۱۰)',
                            style: TextStyle(color: nova.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          Icon(
                            _memoriesExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                            color: nova.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_memoriesExpanded) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _memoryCtrl,
                            maxLength: 200,
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: 'یک نکته درباره خودت بنویس...',
                              hintStyle: TextStyle(color: nova.textTertiary, fontSize: 12.5),
                              filled: true,
                              fillColor: nova.inputBg,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(9999),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        NovaTapButton(
                          onPressed: () async {
                            final txt = _memoryCtrl.text.trim();
                            if (txt.isEmpty) return;
                            final ok = await state.addAiMemory(txt);
                            if (ok) _memoryCtrl.clear();
                          },
                          padding: const EdgeInsets.all(8),
                          borderRadius: BorderRadius.circular(999),
                          color: nova.accent,
                          child: const Icon(Icons.add_rounded, color: Colors.white, size: 18),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final mem in state.aiMemories)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: nova.bgTertiary.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                mem.content,
                                style: TextStyle(color: nova.textPrimary, fontSize: 12.5),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.delete_outline_rounded, size: 17, color: AppPalette.danger(context)),
                              onPressed: () => state.deleteAiMemory(mem.id),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _historyExpanded = !_historyExpanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'تاریخچه',
                            style: TextStyle(color: nova.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          Icon(
                            _historyExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                            color: nova.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_historyExpanded)
                    ...state.aiChats.map((item) {
                      final active = item.id == state.activeAiChatId && !state.aiTemporaryMode;
                      final streaming = state.streamingAiChatId == item.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: NovaTapButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            state.selectAiChat(item.id);
                          },
                          onLongPress: () {
                            showModalBottomSheet<void>(
                              context: context,
                              useRootNavigator: true,
                              backgroundColor: nova.bgSecondary,
                              showDragHandle: true,
                              builder: (ctx) => SafeArea(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        leading: const Icon(Icons.edit_outlined),
                                        title: const Text('تغییر نام'),
                                        onTap: () {
                                          Navigator.of(ctx).pop();
                                          _promptRenameChat(item);
                                        },
                                      ),
                                      ListTile(
                                        leading: Icon(Icons.delete_outline_rounded, color: AppPalette.danger(context)),
                                        title: Text('حذف', style: TextStyle(color: AppPalette.danger(context))),
                                        onTap: () {
                                          Navigator.of(ctx).pop();
                                          state.deleteAiChat(item.id);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(14),
                          color: active ? nova.accentSoft : Colors.transparent,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Row(
                            children: [
                              if (streaming) ...[
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: nova.accent),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: EmojiText(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: active ? nova.accent : nova.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(AppState state, NovaColors nova, ChatMessage msg, bool isUser) {
    final fontSize = state.messageFontSize;
    final reasoningExpanded = _expandedReasoningIds.contains(msg.id);
    final searchExpanded = _expandedSearchIds.contains(msg.id);
    final hasReasoning = msg.reasoningContent != null && msg.reasoningContent!.trim().isNotEmpty;
    final waitingStream = msg.isStreaming && msg.text.isEmpty && !hasReasoning;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Align(
        alignment: isUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        child: GestureDetector(
          onLongPress: () {
            HapticFeedback.mediumImpact();
            showModalBottomSheet<void>(
              context: context,
              useRootNavigator: true,
              backgroundColor: nova.bgSecondary,
              showDragHandle: true,
              builder: (ctx) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.copy_rounded),
                        title: const Text('کپی متن'),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          Clipboard.setData(ClipboardData(text: msg.text));
                        },
                      ),
                      ListTile(
                        leading: Icon(Icons.delete_outline_rounded, color: AppPalette.danger(context)),
                        title: Text('حذف پیام', style: TextStyle(color: AppPalette.danger(context))),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          state.deleteAiMessage(msg.chatId, msg.id);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * (isUser ? 0.78 : 0.9),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isUser ? nova.accent : nova.incomingBubble,
              gradient: isUser
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [nova.accent, AppPalette.darken(nova.accent, 0.1)],
                    )
                  : null,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(isUser ? 18 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 18),
              ),
              border: isUser ? null : Border.all(color: nova.borderPrimary, width: 0.7),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (msg.aiAttachment != null) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isUser ? Colors.white.withValues(alpha: 0.18) : nova.bgTertiary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          msg.aiAttachment!.isImage ? Icons.image_outlined : Icons.description_outlined,
                          size: 16,
                          color: isUser ? Colors.white : nova.accent,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            msg.aiAttachment!.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isUser ? Colors.white : nova.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (hasReasoning || (msg.isStreaming && msg.reasoningEnabled)) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      setState(() {
                        if (reasoningExpanded) {
                          _expandedReasoningIds.remove(msg.id);
                        } else {
                          _expandedReasoningIds.add(msg.id);
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.psychology_rounded, size: 16, color: nova.accent),
                          const SizedBox(width: 6),
                          Text(
                            msg.isStreaming && msg.text.isEmpty ? 'در حال استدلال...' : 'روند استدلال',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: nova.accent,
                            ),
                          ),
                          if (msg.reasoningDurationSec != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              '(${toPersianDigits(msg.reasoningDurationSec!.toStringAsFixed(1))} ثانیه)',
                              style: TextStyle(fontSize: 11, color: nova.textSecondary),
                            ),
                          ],
                          const SizedBox(width: 4),
                          Icon(
                            reasoningExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                            size: 16,
                            color: nova.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (reasoningExpanded && hasReasoning) ...[
                    Container(
                      margin: const EdgeInsets.only(top: 4, bottom: 8),
                      padding: const EdgeInsetsDirectional.only(start: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(color: nova.accent.withValues(alpha: 0.5), width: 2.5),
                        ),
                      ),
                      child: EmojiSelectableText(
                        msg.reasoningContent!,
                        style: TextStyle(
                          color: nova.textSecondary,
                          fontSize: fontSize - 2,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ],
                if (msg.searchSources.isNotEmpty || (msg.searchStatus != null && msg.searchStatus!.isNotEmpty)) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      setState(() {
                        if (searchExpanded) {
                          _expandedSearchIds.remove(msg.id);
                        } else {
                          _expandedSearchIds.add(msg.id);
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.travel_explore_rounded, size: 15, color: nova.accent),
                          const SizedBox(width: 6),
                          Text(
                            msg.searchSources.isNotEmpty
                                ? 'جستجو در وب · ${toPersianDigits(msg.searchSources.length)} منبع'
                                : msg.searchStatus!,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: nova.accent),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (searchExpanded && msg.searchSources.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    for (final src in msg.searchSources)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: NovaTapButton(
                          onPressed: () {
                            final uri = Uri.tryParse(src.url);
                            if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
                          },
                          padding: const EdgeInsets.all(9),
                          color: nova.bgTertiary,
                          borderRadius: BorderRadius.circular(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                src.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: nova.accent, fontSize: 12.5, fontWeight: FontWeight.w700),
                              ),
                              if (src.snippet.isNotEmpty)
                                Text(
                                  src.snippet,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: nova.textSecondary, fontSize: 11.5),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
                if (waitingStream)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: PulseTypingDots(color: nova.accent, dotSize: 6),
                  )
                else if (msg.text.isNotEmpty)
                  EmojiSelectableText(
                    msg.text,
                    textDirection: isLtrText(msg.text) ? TextDirection.ltr : TextDirection.rtl,
                    style: TextStyle(
                      color: isUser ? Colors.white : nova.textPrimary,
                      fontSize: fontSize,
                      height: 1.5,
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatChatListTime(msg.timestamp),
                      style: TextStyle(
                        fontSize: 10.5,
                        color: isUser ? Colors.white70 : nova.textTertiary,
                      ),
                    ),
                    if (!isUser && msg.aiModelName != null && msg.aiModelName!.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text(
                        '• ${msg.aiModelName}',
                        style: TextStyle(fontSize: 10.5, color: nova.textTertiary, fontFamily: 'Nunito'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(AppState state, NovaColors nova, bool isStreaming, EdgeInsets pad) {
    return Container(
      padding: EdgeInsets.fromLTRB(12, 6, 12, pad.bottom + 10),
      decoration: BoxDecoration(
        color: nova.bgPrimary,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_pendingAttachment != null || _uploadingAttachment || _useReasoner || _useWebSearch)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (_uploadingAttachment)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: Chip(
                          avatar: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: nova.accent),
                          ),
                          label: const Text('در حال آپلود فایل...'),
                        ),
                      ),
                    if (_pendingAttachment != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: InputChip(
                          label: Text(_pendingAttachment!.fileName),
                          onDeleted: () => setState(() => _pendingAttachment = null),
                        ),
                      ),
                    if (_useReasoner)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: InputChip(
                          avatar: Icon(Icons.psychology_rounded, size: 16, color: nova.accent),
                          label: const Text('استدلال'),
                          onDeleted: () => setState(() => _useReasoner = false),
                        ),
                      ),
                    if (_useWebSearch)
                      InputChip(
                        avatar: Icon(Icons.travel_explore_rounded, size: 16, color: nova.accent),
                        label: const Text('جستجوی وب'),
                        onDeleted: () => setState(() => _useWebSearch = false),
                      ),
                  ],
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GlassSurface(
                borderRadius: BorderRadius.circular(999),
                child: NovaTapButton(
                  onPressed: () => _showPlusMenu(state, nova),
                  padding: const EdgeInsets.all(11),
                  borderRadius: BorderRadius.circular(999),
                  child: Icon(Icons.add_rounded, size: 22, color: nova.textPrimary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(25),
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 5,
                    style: TextStyle(color: nova.textPrimary, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'پیام خود را بنویسید...',
                      hintStyle: TextStyle(color: nova.textTertiary, fontSize: 14),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              NovaTapButton(
                onPressed: isStreaming ? state.stopAiGeneration : _send,
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: MotionCurves.fast,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isStreaming ? AppPalette.danger(context) : nova.accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isStreaming ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
