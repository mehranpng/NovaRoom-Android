import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:mime/mime.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/screen_transition.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _inputCtrl = TextEditingController();
  bool _useReasoner = false;
  bool _useWebSearch = false;
  bool _uploadingAttachment = false;
  AIAttachmentMeta? _pendingAttachment;
  final Set<String> _expandedReasoningIds = {};

  @override
  void dispose() {
    _inputCtrl.dispose();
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
    } catch (e) {
      state.showToast(e.toString(), type: 'error');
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
  }

  void _showHistoryAndSettingsSheet() {
    final state = AppScope.read(context);
    final accent = state.accentColorFor(context);

    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        height: 520,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
        decoration: BoxDecoration(
          color: AppPalette.bgSecondary(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'گفتگوهای Nova AI',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(ctx)),
                  ),
                  Row(
                    children: [
                      IosTapButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await state.createAiChat(temporary: true);
                        },
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        backgroundColor: AppPalette.bgTertiary(ctx),
                        borderRadius: BorderRadius.circular(10),
                        child: Text('موقت', style: TextStyle(fontSize: 12.5, color: AppPalette.textPrimary(ctx))),
                      ),
                      const SizedBox(width: 8),
                      IosTapButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await state.createAiChat(temporary: false);
                        },
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        backgroundColor: accent,
                        borderRadius: BorderRadius.circular(10),
                        child: const Text('گفتگوی جدید', style: TextStyle(fontSize: 12.5, color: CupertinoColors.white, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _usageSummaryCard(ctx, state, accent),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('تاریخچه گفتگوها', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppPalette.textSecondary(ctx))),
                  IosTapButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _showMemoriesSheet();
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    backgroundColor: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    child: Text('حافظه‌ها (${toPersianDigits(state.aiMemories.length)})', style: TextStyle(fontSize: 12, color: accent)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: state.aiChats.isEmpty
                    ? Center(child: Text('تاریخچه‌ای وجود ندارد', style: TextStyle(color: AppPalette.textTertiary(ctx))))
                    : ListView.separated(
                        itemCount: state.aiChats.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, i) {
                          final item = state.aiChats[i];
                          final active = item.id == state.activeAiChatId;
                          return IosTapButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              state.selectAiChat(item.id);
                            },
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            backgroundColor: active ? accent.withValues(alpha: 0.14) : AppPalette.bgPrimary(ctx),
                            borderRadius: BorderRadius.circular(14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                                      color: active ? accent : AppPalette.textPrimary(ctx),
                                    ),
                                  ),
                                ),
                                IosTapButton(
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    _promptRenameChat(item);
                                  },
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(CupertinoIcons.pencil, size: 16, color: AppPalette.textSecondary(ctx)),
                                ),
                                IosTapButton(
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    state.deleteAiChat(item.id);
                                  },
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(CupertinoIcons.trash, size: 16, color: AppPalette.danger(ctx)),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _usageSummaryCard(BuildContext context, dynamic state, Color accent) {
    final usage = state.aiSelectedModel == 'nova-pro' ? state.aiProUsage : state.aiFlashUsage;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppPalette.bgPrimary(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'مصرف روزانه (${state.aiSelectedModel == 'nova-pro' ? 'Nova Pro' : 'Nova Flash'})',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppPalette.textPrimary(context)),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('توکن: ${toPersianDigits(usage.tokens.remainingPercent.round())}% باقی‌مانده',
                  style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary(context))),
              Text('فایل: ${toPersianDigits(usage.files.remaining)}/${toPersianDigits(usage.files.limit)}',
                  style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary(context))),
              Text('وب: ${toPersianDigits(usage.search.remaining)}/${toPersianDigits(usage.search.limit)}',
                  style: TextStyle(fontSize: 11.5, color: AppPalette.textSecondary(context))),
            ],
          ),
        ],
      ),
    );
  }

  void _promptRenameChat(AIChatSummary chat) {
    final ctrl = TextEditingController(text: chat.title);
    final state = AppScope.read(context);
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('تغییر نام گفتگو'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(controller: ctrl),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('انصراف')),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              state.renameAiChat(chat.id, ctrl.text);
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
  }

  void _showMemoriesSheet() {
    final state = AppScope.read(context);
    final accent = state.accentColorFor(context);
    final memCtrl = TextEditingController();

    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          height: 440,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
          decoration: BoxDecoration(
            color: AppPalette.bgSecondary(ctx),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('حافظه Nova AI', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(ctx))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: CupertinoTextField(
                        controller: memCtrl,
                        placeholder: 'نکته یا ترجیح جدید برای یادآوری...',
                      ),
                    ),
                    const SizedBox(width: 8),
                    IosTapButton(
                      onPressed: () async {
                        final ok = await state.addAiMemory(memCtrl.text);
                        if (ok) {
                          memCtrl.clear();
                          setModalState(() {});
                        }
                      },
                      backgroundColor: accent,
                      borderRadius: BorderRadius.circular(10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: const Text('افزودن', style: TextStyle(color: CupertinoColors.white, fontSize: 13)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: state.aiMemories.isEmpty
                      ? Center(child: Text('حافظه‌ای ثبت نشده است', style: TextStyle(color: AppPalette.textTertiary(ctx))))
                      : ListView.separated(
                          itemCount: state.aiMemories.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, i) {
                            final mem = state.aiMemories[i];
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppPalette.bgPrimary(ctx),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(child: Text(mem.content, style: TextStyle(fontSize: 13.5, color: AppPalette.textPrimary(ctx)))),
                                  IosTapButton(
                                    onPressed: () async {
                                      await state.deleteAiMemory(mem.id);
                                      setModalState(() {});
                                    },
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(CupertinoIcons.trash, size: 16, color: AppPalette.danger(ctx)),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);
    final activeId = state.activeAiChatId;
    final messages = activeId != null ? (state.aiMessagesByChat[activeId] ?? const <ChatMessage>[]) : const <ChatMessage>[];
    final isStreaming = state.streamingAiChatId != null && state.streamingAiChatId == activeId;

    return CupertinoPageScaffold(
      backgroundColor: AppPalette.bgPrimary(context),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppPalette.glassBar(context),
        leading: IosTapButton(
          onPressed: _showHistoryAndSettingsSheet,
          padding: const EdgeInsets.all(6),
          child: Icon(CupertinoIcons.sidebar_right, size: 21, color: accent),
        ),
        middle: CupertinoSlidingSegmentedControl<String>(
          groupValue: state.aiSelectedModel,
          children: const {
            'nova-flash': Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text('Flash', style: TextStyle(fontSize: 12.5)),
            ),
            'nova-pro': Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text('Pro', style: TextStyle(fontSize: 12.5)),
            ),
          },
          onValueChanged: (v) {
            if (v != null) {
              state.aiSelectedModel = v;
              state.loadAiData();
            }
          },
        ),
        trailing: IosTapButton(
          onPressed: () => state.createAiChat(temporary: false),
          padding: const EdgeInsets.all(6),
          child: Icon(CupertinoIcons.plus_circle, size: 22, color: accent),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ScreenTransitionWrapper(
          child: Column(
            children: [
              if (state.aiTemporaryMode)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  color: const Color(0xFFFF9500).withValues(alpha: 0.14),
                  child: const Text(
                    'گفتگوی موقت (ذخیره نمی‌شود)',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Color(0xFFFF9500), fontWeight: FontWeight.w600),
                  ),
                ),
              Expanded(
                child: messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(CupertinoIcons.sparkles, size: 34, color: accent),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Nova AI',
                                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppPalette.textPrimary(context)),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'هر سوالی دارید بپرسید، فایل تحلیل کنید یا با تفکر عمیق پاسخ بگیرید.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13.5, color: AppPalette.textSecondary(context)),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                        itemCount: messages.length,
                        itemBuilder: (ctx, i) {
                          final msg = messages[i];
                          final isUser = msg.senderId == state.currentUser?.chatId;
                          return _buildAiBubble(ctx, state, msg, isUser, accent);
                        },
                      ),
              ),
              _buildAiComposer(context, isStreaming, accent),
              const SizedBox(height: 76),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiBubble(BuildContext context, dynamic state, ChatMessage msg, bool isUser, Color accent) {
    final hasReasoning = (msg.reasoningContent ?? '').trim().isNotEmpty;
    final reasoningExpanded = _expandedReasoningIds.contains(msg.id);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isUser ? accent : AppPalette.bgSecondary(context),
            borderRadius: BorderRadius.circular(18),
            border: isUser ? null : Border.all(color: AppPalette.border(context), width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (msg.aiAttachment != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: isUser ? const Color(0x22FFFFFF) : AppPalette.bgPrimary(context),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.doc, size: 14, color: isUser ? CupertinoColors.white : accent),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          msg.aiAttachment!.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: isUser ? CupertinoColors.white : AppPalette.textPrimary(context)),
                        ),
                      ),
                    ],
                  ),
                ),
              if (msg.searchStatus == 'searching')
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CupertinoActivityIndicator(radius: 7, color: accent),
                      const SizedBox(width: 6),
                      Text('در حال جستجو در وب...', style: TextStyle(fontSize: 12, color: accent)),
                    ],
                  ),
                ),
              if (hasReasoning) ...[
                IosTapButton(
                  onPressed: () {
                    setState(() {
                      if (reasoningExpanded) {
                        _expandedReasoningIds.remove(msg.id);
                      } else {
                        _expandedReasoningIds.add(msg.id);
                      }
                    });
                  },
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  backgroundColor: AppPalette.bgPrimary(context),
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.lightbulb, size: 14, color: accent),
                      const SizedBox(width: 6),
                      Text(
                        reasoningExpanded ? 'بستن فرآیند تفکر' : 'مشاهده فرآیند تفکر',
                        style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                if (reasoningExpanded)
                  Container(
                    margin: const EdgeInsets.only(top: 6, bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppPalette.bgPrimary(context),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      msg.reasoningContent!,
                      textDirection: isLtrText(msg.reasoningContent!) ? TextDirection.ltr : TextDirection.rtl,
                      style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary(context), height: 1.45),
                    ),
                  ),
              ],
              if (msg.text.isNotEmpty)
                Text(
                  msg.text,
                  textDirection: isLtrText(msg.text) ? TextDirection.ltr : TextDirection.rtl,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.5,
                    color: isUser ? CupertinoColors.white : AppPalette.textPrimary(context),
                  ),
                )
              else if (msg.isStreaming)
                CupertinoActivityIndicator(radius: 9, color: accent),
              if (msg.searchSources.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: msg.searchSources.map((src) {
                    return IosTapButton(
                      onPressed: () => launchUrl(Uri.parse(src.url), mode: LaunchMode.externalApplication),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      backgroundColor: AppPalette.bgPrimary(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Text(
                        src.domain.isNotEmpty ? src.domain : src.title,
                        style: TextStyle(fontSize: 11, color: accent),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (!isUser && msg.text.isNotEmpty && !msg.isStreaming)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IosTapButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: msg.text));
                          state.showToast('پاسخ کپی شد', type: 'success');
                        },
                        padding: const EdgeInsets.all(4),
                        child: Icon(CupertinoIcons.doc_on_doc, size: 15, color: AppPalette.textSecondary(context)),
                      ),
                      const SizedBox(width: 8),
                      IosTapButton(
                        onPressed: () => state.deleteAiMessage(msg.chatId, msg.id),
                        padding: const EdgeInsets.all(4),
                        child: Icon(CupertinoIcons.trash, size: 15, color: AppPalette.textTertiary(context)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiComposer(BuildContext context, bool isStreaming, Color accent) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: AppPalette.glassBar(context),
        border: Border(top: BorderSide(color: AppPalette.border(context), width: 0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _toggleChip(
                context,
                label: 'تفکر عمیق',
                icon: CupertinoIcons.lightbulb,
                active: _useReasoner,
                accent: accent,
                onTap: () => setState(() => _useReasoner = !_useReasoner),
              ),
              const SizedBox(width: 8),
              _toggleChip(
                context,
                label: 'جستجوی وب',
                icon: CupertinoIcons.globe,
                active: _useWebSearch,
                accent: accent,
                onTap: () => setState(() => _useWebSearch = !_useWebSearch),
              ),
              const Spacer(),
              if (_pendingAttachment != null)
                IosTapButton(
                  onPressed: () => setState(() => _pendingAttachment = null),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  backgroundColor: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _pendingAttachment!.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: accent),
                      ),
                      const SizedBox(width: 4),
                      Icon(CupertinoIcons.xmark, size: 12, color: accent),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IosTapButton(
                onPressed: _uploadingAttachment ? null : _pickAiAttachment,
                padding: const EdgeInsets.all(9),
                backgroundColor: AppPalette.bgSecondary(context),
                borderRadius: BorderRadius.circular(20),
                child: _uploadingAttachment
                    ? CupertinoActivityIndicator(radius: 9, color: accent)
                    : Icon(CupertinoIcons.paperclip, size: 20, color: AppPalette.textSecondary(context)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CupertinoTextField(
                  controller: _inputCtrl,
                  placeholder: 'از Nova AI بپرسید...',
                  minLines: 1,
                  maxLines: 5,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppPalette.bgSecondary(context),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppPalette.border(context), width: 0.6),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IosTapButton(
                onPressed: isStreaming ? () => AppScope.read(context).stopAiGeneration() : _send,
                padding: const EdgeInsets.all(10),
                backgroundColor: isStreaming ? AppPalette.danger(context) : accent,
                borderRadius: BorderRadius.circular(22),
                child: Icon(
                  isStreaming ? CupertinoIcons.stop_fill : CupertinoIcons.arrow_up,
                  size: 19,
                  color: CupertinoColors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toggleChip(
    BuildContext context, {
    required String label,
    required IconData icon,
    required bool active,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return IosTapButton(
      onPressed: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      backgroundColor: active ? accent.withValues(alpha: 0.18) : AppPalette.bgSecondary(context),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: active ? accent : AppPalette.border(context), width: 0.6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: active ? accent : AppPalette.textSecondary(context)),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              color: active ? accent : AppPalette.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
