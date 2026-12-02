import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/emoji_text.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/nova_icons.dart';
import '../widgets/nova_tap_button.dart';
import '../widgets/screen_transition.dart';
import '../widgets/shimmer_skeleton.dart';
import '../widgets/telegram_icons.dart';
import 'ai_chat_screen.dart';
import 'chat_room_screen.dart';
import 'new_chat_screen.dart';

enum _HeaderStatus { brand, connecting, updating }

class ChatListScreen extends StatefulWidget {
  final ValueChanged<bool>? onScrollCompactChanged;
  final Listenable? scrollToTopListenable;

  const ChatListScreen({
    super.key,
    this.onScrollCompactChanged,
    this.scrollToTopListenable,
  });

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _scrollController = ScrollController();
  final _searchCtrl = EmojiTextEditingController();
  final _searchFocus = FocusNode();

  bool _searchOpen = false;
  bool _fabHidden = false;
  double _lastScrollOffset = 0;
  String _query = '';
  _HeaderStatus _displayStatus = _HeaderStatus.brand;
  _HeaderStatus _pendingTarget = _HeaderStatus.brand;
  bool _statusInitialized = false;
  DateTime _statusShownAt = DateTime.now();
  Timer? _statusTimer;
  final _menuKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    widget.scrollToTopListenable?.addListener(_scrollToTop);
  }

  @override
  void didUpdateWidget(covariant ChatListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToTopListenable != widget.scrollToTopListenable) {
      oldWidget.scrollToTopListenable?.removeListener(_scrollToTop);
      widget.scrollToTopListenable?.addListener(_scrollToTop);
    }
  }

  void _scrollToTop() {
    if (!mounted || !_scrollController.hasClients || _scrollController.offset <= 0) return;
    final visualEffects = AppScope.read(context).visualEffects;
    if (visualEffects) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(0.0);
    }
  }

  @override
  void dispose() {
    widget.scrollToTopListenable?.removeListener(_scrollToTop);
    _statusTimer?.cancel();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _syncHeaderStatus(AppState state) {
    final target = !state.wsConnected
        ? _HeaderStatus.connecting
        : (state.chatsUpdating ? _HeaderStatus.updating : _HeaderStatus.brand);

    if (!_statusInitialized) {
      _statusInitialized = true;
      _displayStatus = target;
      _pendingTarget = target;
      _statusShownAt = DateTime.now();
      return;
    }

    if (target == _pendingTarget && (_statusTimer?.isActive ?? false)) {
      return;
    }
    if (target == _displayStatus) {
      _statusTimer?.cancel();
      _pendingTarget = target;
      return;
    }

    _pendingTarget = target;
    _statusTimer?.cancel();

    Duration delay = Duration.zero;
    if (_displayStatus == _HeaderStatus.brand && target == _HeaderStatus.connecting) {
      delay = const Duration(milliseconds: 300);
    } else if (_displayStatus != _HeaderStatus.brand && target == _HeaderStatus.brand) {
      final elapsed = DateTime.now().difference(_statusShownAt);
      const minShow = Duration(milliseconds: 1100);
      if (elapsed < minShow) {
        delay = minShow - elapsed;
      }
    }

    if (delay == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _displayStatus = target;
          _statusShownAt = DateTime.now();
        });
      });
    } else {
      _statusTimer = Timer(delay, () {
        if (!mounted) return;
        setState(() {
          _displayStatus = target;
          _statusShownAt = DateTime.now();
        });
      });
    }
  }

  Future<void> _openHeaderMenu(NovaColors nova) async {
    final box = _menuKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final pos = box.localToGlobal(Offset.zero, ancestor: overlay);
    final menuOrigin = Offset(pos.dx + box.size.width / 2, pos.dy + box.size.height / 2);
    final top = pos.dy + box.size.height + 4;
    final isRight = (pos.dx + box.size.width / 2) >= overlay.size.width / 2;
    final right = isRight
        ? (overlay.size.width - (pos.dx + box.size.width))
            .clamp(12.0, overlay.size.width - 220.0)
        : null;
    final left = isRight ? null : pos.dx.clamp(12.0, overlay.size.width - 220.0);
    final currentThemeMode = AppScope.read(context).themeMode;
    final nextThemeMode = switch (currentThemeMode) {
      AppThemeMode.system => AppThemeMode.light,
      AppThemeMode.light => AppThemeMode.dark,
      AppThemeMode.dark => AppThemeMode.system,
    };
    final nextThemeIcon = switch (nextThemeMode) {
      AppThemeMode.light => Icons.light_mode_outlined,
      AppThemeMode.dark => Icons.dark_mode_outlined,
      AppThemeMode.system => Icons.brightness_auto_outlined,
    };
    final nextThemeLabel = switch (nextThemeMode) {
      AppThemeMode.light => 'حالت روشن',
      AppThemeMode.dark => 'حالت تاریک',
      AppThemeMode.system => 'حالت خودکار',
    };
    final selected = await ThemeRevealHost.showPopupMenu<String>(
      context,
      builder: (popupCtx, close, animation) {
        return Stack(
          children: [
            Positioned(
              top: top,
              left: left,
              right: right,
              child: BlurredPopupMenuBox(
                animation: animation,
                alignment: isRight ? Alignment.topRight : Alignment.topLeft,
                borderRadius: BorderRadius.circular(24),
                minWidth: 205,
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeaderMenuItem(
                        icon: Icon(nextThemeIcon, size: 20, color: nova.textPrimary),
                        label: nextThemeLabel,
                        nova: nova,
                        onTap: () => close('theme'),
                      ),
                      Divider(height: 0.6, thickness: 0.6, color: nova.borderPrimary),
                      _HeaderMenuItem(
                        icon: TgHeaderSearchIcon(size: 20, color: nova.textPrimary),
                        label: 'جستجو',
                        nova: nova,
                        onTap: () => close('search'),
                      ),
                      Divider(height: 0.6, thickness: 0.6, color: nova.borderPrimary),
                      _HeaderMenuItem(
                        icon: TgSavedMessagesIcon(size: 20, color: nova.textPrimary),
                        label: 'پیام‌های ذخیره شده',
                        nova: nova,
                        onTap: () => close('saved'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (selected == 'search') {
      setState(() => _searchOpen = true);
      Future.delayed(const Duration(milliseconds: 60), () {
        if (mounted) _searchFocus.requestFocus();
      });
    } else if (selected == 'saved') {
      await _openSavedMessages();
    } else if (selected == 'theme') {
      await ThemeRevealHost.switchThemeWithReveal(
        context,
        nextMode: nextThemeMode,
        origin: menuOrigin,
      );
    }
  }

  TextDirection _detectTextDirection(String text) {
    for (final rune in text.runes) {
      if ((rune >= 0x0590 && rune <= 0x08FF) ||
          (rune >= 0xFB50 && rune <= 0xFDFF) ||
          (rune >= 0xFE70 && rune <= 0xFEFF)) {
        return TextDirection.rtl;
      }
    }
    return TextDirection.ltr;
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.position.pixels;
    final delta = offset - _lastScrollOffset;
    _lastScrollOffset = offset;

    if (offset <= 16 || _scrollController.position.userScrollDirection == ScrollDirection.forward) {
      if (delta < -8 || offset <= 16) {
        if (_fabHidden) setState(() => _fabHidden = false);
        widget.onScrollCompactChanged?.call(false);
      }
    } else if (delta > 8 && offset > 16) {
      if (!_fabHidden) setState(() => _fabHidden = true);
      widget.onScrollCompactChanged?.call(true);
    }
  }

  Future<void> _openChat(String chatId) async {
    final state = AppScope.read(context);
    unawaited(state.openChat(chatId));
    if (!mounted) return;
    await Navigator.of(context, rootNavigator: true).push(
      novaPageRoute(
        builder: (_) => ChatRoomScreen(chatId: chatId),
        visualEffects: state.visualEffects,
      ),
    );
    if (!mounted) return;
    state.closeActiveChat();
  }

  Future<void> _openSavedMessages() async {
    final state = AppScope.read(context);
    final existing = state.chats.where((c) => c.isSavedMessages).firstOrNull;
    if (existing != null) {
      await _openChat(existing.id);
      return;
    }
    final userId = state.currentUser?.chatId;
    if (userId != null && userId.isNotEmpty) {
      await _openChat('saved_messages_$userId');
    }
  }

  Future<void> _openAiChat() async {
    final state = AppScope.read(context);
    await Navigator.of(context, rootNavigator: true).push(
      novaPageRoute(
        builder: (_) => const AiChatScreen(),
        visualEffects: state.visualEffects,
      ),
    );
  }

  Future<void> _openNewChat() async {
    final state = AppScope.read(context);
    final chatId = await Navigator.of(context, rootNavigator: true).push<String>(
      novaPageRoute(
        builder: (_) => const NewChatScreen(),
        visualEffects: state.visualEffects,
      ),
    );
    if (chatId != null && chatId.isNotEmpty && mounted) {
      await _openChat(chatId);
    }
  }

  void _showPinLimitReachedSheet() {
    final nova = AppPalette.of(context);
    final animate = AppScope.read(context).visualEffects;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: nova.bgSecondary,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _PinLimitReachedSheet(
        animate: animate,
        onOk: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _showChatContextSheet(ChatThread chat) {
    final state = AppScope.read(context);
    final nova = AppPalette.of(context);
    final isPinned = state.pinnedChatIds.contains(chat.id);
    final isOwner = state.currentUser != null && chat.otherUser.createdBy == state.currentUser!.chatId;
    final subLabel = chat.isOfficialChannel
        ? 'کانال رسمی'
        : (chat.isGroup
            ? 'گروه'
            : (chat.otherUser.username.isNotEmpty ? '@${chat.otherUser.username}' : ''));

    final notifyMode = state.getChatNotifyMode(chat.id);
    final isMuted = notifyMode == 'muted';
    final isGroupNotifications = chat.isGroup && !chat.isSavedMessages && !chat.isOfficialChannel;
    var showNotificationsMenu = false;

    final animDuration = state.visualEffects ? const Duration(milliseconds: 240) : Duration.zero;
    final switchDuration = state.visualEffects ? const Duration(milliseconds: 240) : Duration.zero;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: nova.bgSecondary,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                        child: Row(
                          children: [
                            EncryptedAvatar(
                              avatar: chat.otherUser.avatar,
                              name: chat.otherUser.name,
                              size: 42,
                              isGroup: chat.isGroup,
                              isSavedMessages: chat.isSavedMessages,
                              isOfficialChannel: chat.isOfficialChannel,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  EmojiText(
                                    chat.otherUser.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textDirection: _detectTextDirection(chat.otherUser.name),
                                    textAlign: TextAlign.left,
                                    style: TextStyle(
                                      color: nova.textPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (subLabel.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      subLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: _detectTextDirection(subLabel),
                                      textAlign: TextAlign.left,
                                      style: TextStyle(
                                        color: nova.textSecondary,
                                        fontSize: 12.5,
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
                    const Divider(),
                    AnimatedSize(
                      duration: animDuration,
                      curve: MotionCurves.standard,
                      alignment: Alignment.topCenter,
                      clipBehavior: Clip.hardEdge,
                      child: AnimatedSwitcher(
                        duration: switchDuration,
                        switchInCurve: const Interval(0.5, 1.0, curve: Curves.easeOutCubic),
                        switchOutCurve: const Interval(0.5, 1.0, curve: Curves.easeInCubic),
                        layoutBuilder: (currentChild, previousChildren) {
                          return Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              ...previousChildren,
                              ?currentChild,
                            ],
                          );
                        },
                        transitionBuilder: (child, anim) {
                          return FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.04),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          );
                        },
                        child: showNotificationsMenu
                            ? Column(
                                key: const ValueKey('notifications-menu'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    leading: Icon(Icons.arrow_back_rounded, color: nova.textPrimary),
                                    title: const Text('بازگشت'),
                                    onTap: () => setSheetState(() => showNotificationsMenu = false),
                                  ),
                                  ListTile(
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    leading: TgAssetIcon(TgAssets.msgUnmute, size: 22, color: nova.textPrimary),
                                    title: const Text('همه پیام‌ها'),
                                    trailing: notifyMode == 'all' ? Icon(Icons.check_rounded, color: nova.accent) : null,
                                    onTap: () {
                                      Navigator.of(ctx).pop();
                                      state.setChatNotifyMode(chat.id, 'all');
                                    },
                                  ),
                                  ListTile(
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    leading: TgChatlistMentionIcon(size: 20, color: nova.textPrimary),
                                    title: const Text('فقط منشن و پاسخ'),
                                    trailing: notifyMode == 'mentions' ? Icon(Icons.check_rounded, color: nova.accent) : null,
                                    onTap: () {
                                      Navigator.of(ctx).pop();
                                      state.setChatNotifyMode(chat.id, 'mentions');
                                    },
                                  ),
                                  ListTile(
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    leading: TgAssetIcon(TgAssets.msgMute, size: 22, color: nova.textPrimary),
                                    title: const Text('بی‌صدا'),
                                    trailing: notifyMode == 'muted' ? Icon(Icons.check_rounded, color: nova.accent) : null,
                                    onTap: () {
                                      Navigator.of(ctx).pop();
                                      state.setChatNotifyMode(chat.id, 'muted');
                                    },
                                  ),
                                ],
                              )
                            : Column(
                                key: const ValueKey('main-menu'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    leading: TgAssetIcon(
                                      isPinned ? TgAssets.msgUnpin : TgAssets.msgPin,
                                      size: 22,
                                      color: nova.textPrimary,
                                    ),
                                    title: Text(isPinned ? 'برداشتن سنجاق' : 'سنجاق کردن'),
                                    onTap: () {
                                      Navigator.of(ctx).pop();
                                      if (!isPinned && state.pinnedChatIds.length >= AppState.maxPinnedChats) {
                                        _showPinLimitReachedSheet();
                                      } else {
                                        state.togglePinChat(chat.id);
                                      }
                                    },
                                  ),
                                  if (!chat.isSavedMessages && isGroupNotifications)
                                    ListTile(
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 12),
                                      leading: TgAssetIcon(TgAssets.msgUnmute, size: 22, color: nova.textPrimary),
                                      title: const Text('اعلان‌ها'),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            notifyMode == 'muted'
                                                ? 'بی‌صدا'
                                                : (notifyMode == 'mentions' ? 'فقط منشن و پاسخ' : 'همه پیام‌ها'),
                                            style: TextStyle(color: nova.textSecondary, fontSize: 13),
                                          ),
                                          const SizedBox(width: 4),
                                          Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Icon(Icons.chevron_left_rounded, color: nova.textTertiary, size: 20),
                                          ),
                                        ],
                                      ),
                                      onTap: () => setSheetState(() => showNotificationsMenu = true),
                                    )
                                  else if (!chat.isSavedMessages)
                                    ListTile(
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      leading: TgAssetIcon(
                                        isMuted ? TgAssets.msgUnmute : TgAssets.msgMute,
                                        size: 22,
                                        color: nova.textPrimary,
                                      ),
                                      title: Text(isMuted ? 'باصدا کردن' : 'بی‌صدا کردن'),
                                      onTap: () {
                                        Navigator.of(ctx).pop();
                                        state.setChatNotifyMode(chat.id, isMuted ? 'all' : 'muted');
                                      },
                                    ),
                                  if (!chat.isSavedMessages && !chat.isOfficialChannel) ...[
                                    if (chat.isGroup) ...[
                                      ListTile(
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                        leading: TgProfileLeaveIcon(
                                          size: 22,
                                          color: nova.textPrimary,
                                        ),
                                        title: const Text('خروج از گروه'),
                                        onTap: () {
                                          Navigator.of(ctx).pop();
                                          _confirmLeaveGroup(chat);
                                        },
                                      ),
                                      if (isOwner || (state.currentUser?.adminLevel ?? '').isNotEmpty)
                                        ListTile(
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                          leading: TgAssetIcon(
                                            TgAssets.msgDelete,
                                            size: 22,
                                            color: AppPalette.danger(context),
                                          ),
                                          title: Text(
                                            'حذف گروه',
                                            style: TextStyle(color: AppPalette.danger(context)),
                                          ),
                                          onTap: () {
                                            Navigator.of(ctx).pop();
                                            _confirmDeleteChat(chat);
                                          },
                                        ),
                                    ] else
                                      ListTile(
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                        leading: TgAssetIcon(
                                          TgAssets.msgDelete,
                                          size: 22,
                                          color: AppPalette.danger(context),
                                        ),
                                        title: Text(
                                          'حذف گفتگو',
                                          style: TextStyle(color: AppPalette.danger(context)),
                                        ),
                                        onTap: () {
                                          Navigator.of(ctx).pop();
                                          _confirmDeleteChat(chat);
                                        },
                                      ),
                                  ],
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _confirmLeaveGroup(ChatThread chat) {
    final state = AppScope.read(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('خروج از گروه'),
        content: Text('آیا از خروج از گروه «${chat.otherUser.name}» مطمئن هستید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger(context)),
            onPressed: () {
              Navigator.of(ctx).pop();
              state.leaveGroup(chat.id);
            },
            child: const Text('خروج'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteChat(ChatThread chat) {
    final state = AppScope.read(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(chat.isGroup ? 'حذف گروه' : 'حذف گفتگو'),
        content: Text(
          chat.isGroup
              ? 'آیا از حذف کامل گروه «${chat.otherUser.name}» مطمئن هستید؟ این کار قابل بازگشت نیست.'
              : 'آیا از حذف گفتگوی «${chat.otherUser.name}» مطمئن هستید؟ این کار قابل بازگشت نیست.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger(context)),
            onPressed: () {
              Navigator.of(ctx).pop();
              state.deleteChat(chat.id);
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  Widget _buildSubtitle(ChatThread chat, AppState state, NovaColors nova) {
    const subtitleStrut = StrutStyle(
      fontFamily: 'Vazir',
      fontFamilyFallback: ['Vazir', 'Nunito', 'sans-serif'],
      fontSize: 14.3,
      height: 1.3,
      leading: 0,
      forceStrutHeight: true,
    );
    const subtitleHeightBehavior = TextHeightBehavior(
      applyHeightToFirstAscent: false,
      applyHeightToLastDescent: false,
      leadingDistribution: TextLeadingDistribution.even,
    );

    final typing = state.typingUsersByChat[chat.id];
    if (typing != null && typing.isNotEmpty) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          PulseTypingDots(color: nova.accent, dotSize: 4),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'در حال نوشتن...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.left,
              strutStyle: subtitleStrut,
              textHeightBehavior: subtitleHeightBehavior,
              style: TextStyle(
                fontFamily: 'Vazir',
                color: nova.accent,
                fontSize: 14.3,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),
        ],
      );
    }

    final uploading = state.uploadingUsersByChat[chat.id];
    if (uploading != null && uploading.isNotEmpty) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          PulseTypingDots(color: nova.accent, dotSize: 4),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'در حال ارسال فایل...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.left,
              strutStyle: subtitleStrut,
              textHeightBehavior: subtitleHeightBehavior,
              style: TextStyle(
                fontFamily: 'Vazir',
                color: nova.accent,
                fontSize: 14.3,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),
        ],
      );
    }

    final draft = state.chatDrafts[chat.id];
    if (draft != null && draft.trim().isNotEmpty) {
      return Text.rich(
        TextSpan(
          style: TextStyle(
            fontFamily: 'Vazir',
            fontSize: 14.3,
            color: nova.textSecondary,
            height: 1.3,
          ),
          children: [
            TextSpan(
              text: 'پیش‌نویس: ',
              style: TextStyle(
                color: AppPalette.danger(context),
                fontWeight: FontWeight.w500,
              ),
            ),
            ...buildEmojiSpans(
              draft.trim(),
              emojiSize: 16,
              style: TextStyle(
                fontFamily: 'Vazir',
                fontSize: 14.3,
                color: nova.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.left,
        strutStyle: subtitleStrut,
        textHeightBehavior: subtitleHeightBehavior,
      );
    }

    final last = chat.lastMessage;
    if (last == null) {
      return Text(
        chat.isGroup ? 'گروه جدید' : 'شروع گفتگو',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.left,
        strutStyle: subtitleStrut,
        textHeightBehavior: subtitleHeightBehavior,
        style: TextStyle(
          fontFamily: 'Vazir',
          color: nova.textTertiary,
          fontSize: 14.3,
          height: 1.3,
        ),
      );
    }

    final isMe = state.currentUser != null && last.senderId == state.currentUser!.chatId;
    final mediaTag = switch (last.file) {
      final f? when f.isImage => 'تصویر',
      final f? when f.isVideo => 'ویدیو',
      final f? when f.isAudio => 'موسیقی',
      final f? when f.fileId.isNotEmpty => f.fileName,
      _ => '',
    };

    final cleanText = last.text.replaceAll('\n', ' ').trim();
    final gameInvite = last.chessInvite != null
        ? 'دعوت به شطرنج'
        : (last.ticTacToe != null ? 'بازی دوز' : '');
    final isStandaloneSpecial =
        cleanText.isEmpty && (gameInvite.isNotEmpty || mediaTag.isNotEmpty);
    final bodyText = cleanText.isNotEmpty
        ? cleanText
        : (gameInvite.isNotEmpty ? gameInvite : mediaTag);

    final previewBaseStyle = TextStyle(
      fontFamily: 'Vazir',
      fontSize: 14.3,
      color: nova.textSecondary,
      height: 1.3,
    );
    final spans = <InlineSpan>[];
    if (isMe && !chat.isOfficialChannel) {
      spans.add(
        TextSpan(
          text: 'شما: ',
          style: TextStyle(color: nova.textPrimary, fontWeight: FontWeight.w500),
        ),
      );
    } else if (chat.isGroup && last.senderName != null && last.senderName!.isNotEmpty) {
      spans.addAll(
        buildEmojiSpans(
          '${last.senderName}: ',
          emojiSize: 16,
          style: previewBaseStyle.copyWith(
            color: nova.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }
    if (mediaTag.isNotEmpty && cleanText.isNotEmpty) {
      spans.add(
        TextSpan(
          text: '$mediaTag · ',
          style: TextStyle(color: nova.accent, fontWeight: FontWeight.w400),
        ),
      );
    }
    spans.addAll(
      buildEmojiSpans(
        bodyText,
        emojiSize: 16,
        style: isStandaloneSpecial
            ? previewBaseStyle.copyWith(color: nova.accent, fontWeight: FontWeight.w400)
            : previewBaseStyle,
      ),
    );

    return Text.rich(
      TextSpan(
        style: previewBaseStyle,
        children: spans,
      ),
      maxLines: state.chatListThreeLines ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.left,
      strutStyle: subtitleStrut,
      textHeightBehavior: subtitleHeightBehavior,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    _syncHeaderStatus(state);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final hasMusic = state.playingAudioFile != null;
    final topBarPaddingTop = pad.top + (hasMusic ? 88.0 : 0.0);
    final topBarTotalHeight = topBarPaddingTop + 56.0;
    final q = _query.trim().toLowerCase();

    final visibleChats = state.chats.where((c) {
      if (q.isEmpty) return true;
      return c.otherUser.name.toLowerCase().contains(q) ||
          c.otherUser.username.toLowerCase().contains(q) ||
          (c.lastMessage?.text.toLowerCase().contains(q) ?? false);
    }).toList();

    final pinnedBg = nova.isDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.035), nova.bgPrimary)
        : const Color(0xFFF7F8FA);
    final hideFab = _fabHidden || _searchOpen;
    final headerBg = nova.blurEffect
        ? nova.bgPrimary.withValues(alpha: 0.80)
        : nova.bgPrimary;
    final searchDir = _query.isEmpty ? TextDirection.rtl : _detectTextDirection(_query);

    final headerContent = Container(
      padding: EdgeInsets.only(top: topBarPaddingTop),
      color: headerBg,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          height: 56,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: MotionCurves.standard,
            child: _searchOpen
                ? Row(
                    key: const ValueKey('search-bar'),
                    children: [
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          focusNode: _searchFocus,
                          onChanged: (v) => setState(() => _query = v),
                          cursorColor: nova.accent,
                          textDirection: searchDir,
                          textAlign: searchDir == TextDirection.rtl ? TextAlign.right : TextAlign.left,
                          style: TextStyle(color: nova.textPrimary, fontSize: 16.5),
                          decoration: InputDecoration(
                            hintText: 'جستجو...',
                            hintTextDirection: TextDirection.rtl,
                            hintStyle: TextStyle(color: nova.textTertiary, fontSize: 16),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: NovaTapButton(
                          onPressed: () {
                            _searchFocus.unfocus();
                            setState(() {
                              _searchOpen = false;
                              _query = '';
                              _searchCtrl.clear();
                            });
                          },
                          padding: const EdgeInsets.all(10),
                          borderRadius: BorderRadius.circular(999),
                          child: TgCloseIcon(
                            size: 24,
                            color: nova.textPrimary.withValues(alpha: 0.86),
                          ),
                        ),
                      ),
                    ],
                  )
                : Stack(
                    key: const ValueKey('brand-bar'),
                    children: [
                      Positioned(
                        left: 6,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: NovaTapButton(
                            onPressed: _openAiChat,
                            padding: const EdgeInsets.all(10),
                            borderRadius: BorderRadius.circular(999),
                            child: PlumpyBotIcon(
                              size: 22,
                              color: nova.textPrimary.withValues(alpha: 0.86),
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOut,
                          switchOutCurve: Curves.easeIn,
                          child: switch (_displayStatus) {
                            _HeaderStatus.brand => Text(
                                'NovaRoom',
                                key: const ValueKey('status-brand'),
                                style: TextStyle(
                                  color: nova.textPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Nunito',
                                  letterSpacing: -0.2,
                                ),
                              ),
                            _HeaderStatus.connecting => Directionality(
                                key: const ValueKey('status-connecting'),
                                textDirection: TextDirection.rtl,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'در حال اتصال',
                                      style: TextStyle(
                                        color: nova.textPrimary,
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    _AnimatedEllipsis(color: nova.textPrimary),
                                  ],
                                ),
                              ),
                            _HeaderStatus.updating => Directionality(
                                key: const ValueKey('status-updating'),
                                textDirection: TextDirection.rtl,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'در حال بروزرسانی',
                                      style: TextStyle(
                                        color: nova.textPrimary,
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    _AnimatedEllipsis(color: nova.textPrimary),
                                  ],
                                ),
                              ),
                          },
                        ),
                      ),
                      Positioned(
                        right: 6,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Container(
                            key: _menuKey,
                            child: NovaTapButton(
                              onPressed: () => _openHeaderMenu(nova),
                              padding: const EdgeInsets.all(10),
                              borderRadius: BorderRadius.circular(999),
                              child: Icon(
                                Icons.more_vert_rounded,
                                size: 22,
                                color: nova.textPrimary.withValues(alpha: 0.86),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: Stack(
        children: [
          if ((state.chatsLoading || !state.initialized) && state.chats.isEmpty)
            ChatListSkeleton(topPadding: topBarTotalHeight)
          else if (visibleChats.isEmpty)
            Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(32, topBarTotalHeight, 32, 32 + pad.bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (q.isNotEmpty)
                      TgHeaderSearchIcon(
                        size: 48,
                        color: nova.textTertiary.withValues(alpha: 0.45),
                      )
                    else
                      NovaLogoIcon(
                        size: 54,
                        color: nova.textTertiary.withValues(alpha: 0.45),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      q.isNotEmpty ? 'گفتگویی یافت نشد' : 'هنوز گفتگویی ندارید',
                      style: TextStyle(
                        color: nova.textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      q.isNotEmpty ? 'عبارت دیگری را جستجو کنید' : 'برای شروع روی دکمه گفتگوی جدید بزنید',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: nova.textSecondary, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
            )
          else
            Directionality(
              textDirection: TextDirection.ltr,
              child: RepaintBoundary(
                child: ListView.builder(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(parent: NovaBouncingScrollPhysics()),
                  itemExtent: state.chatListThreeLines ? 84.0 : 72.0,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(800),
                  padding: EdgeInsets.only(
                    top: topBarTotalHeight,
                    bottom: 100 + pad.bottom,
                  ),
                  itemCount: visibleChats.length,
                  itemBuilder: (context, index) {
                  final chat = visibleChats[index];
                  final isPinned = state.pinnedChatIds.contains(chat.id);
                  final notifyMode = state.getChatNotifyMode(chat.id);
                  final isMuted = notifyMode == 'muted';
                  final isMentionsOnly = notifyMode == 'mentions';
                  final rowBg = isPinned ? pinnedBg : nova.bgPrimary;
                  final last = chat.lastMessage;
                  final isMeLast = last != null &&
                      state.currentUser != null &&
                      last.senderId == state.currentUser!.chatId;
                  final status = last == null
                      ? ''
                      : (last.deliveryStatus == 'sending'
                          ? 'sending'
                          : (last.seen ? 'seen' : 'sent'));
                  final hasUnread = chat.unreadCount > 0;
                  final hasUnmutedUnread = hasUnread && !isMuted;
                  final timeColor = hasUnmutedUnread ? nova.accent : nova.textTertiary;
                  final timeWeight = hasUnread ? FontWeight.w600 : FontWeight.w400;
                  final hasTrailingBadge = chat.unreadReactionIds.isNotEmpty ||
                      chat.unreadMentionIds.isNotEmpty ||
                      hasUnread;

                  return Material(
                    key: ValueKey(chat.id),
                    color: rowBg,
                    child: InkWell(
                      enableFeedback: false,
                      onTap: () => _openChat(chat.id),
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        _showChatContextSheet(chat);
                      },
                      splashColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.12 : 0.07),
                      highlightColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.06 : 0.04),
                      child: SizedBox(
                        height: state.chatListThreeLines ? 84.0 : 72.0,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 14, 0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              EncryptedAvatar(
                                avatar: chat.otherUser.avatar,
                                name: chat.otherUser.name,
                                size: 54,
                                online: chat.otherUser.online && !chat.isGroup && !chat.isSavedMessages,
                                showOnlineDot: !chat.isGroup && !chat.isSavedMessages && !chat.isOfficialChannel,
                                isGroup: chat.isGroup,
                                isSavedMessages: chat.isSavedMessages,
                                isOfficialChannel: chat.isOfficialChannel,
                                isChessChampion: chat.otherUser.isChessChampion,
                                onlineBorderColor: rowBg,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      height: 22,
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            if (chat.isOfficialChannel)
                                              Padding(
                                                padding: const EdgeInsets.only(right: 5),
                                                child: TgChannelBadgeIcon(
                                                  size: 16,
                                                  color: nova.textPrimary.withValues(alpha: 0.85),
                                                ),
                                              )
                                            else if (chat.isGroup)
                                              Padding(
                                                padding: const EdgeInsets.only(right: 5),
                                                child: TgGroupBadgeIcon(
                                                  size: 16,
                                                  color: nova.textPrimary.withValues(alpha: 0.78),
                                                ),
                                              ),
                                            Flexible(
                                              child: EmojiText(
                                                chat.otherUser.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textDirection: TextDirection.rtl,
                                                textAlign: TextAlign.left,
                                                emojiSize: 17.5,
                                                strutStyle: const StrutStyle(
                                                  fontFamily: 'Vazir',
                                                  fontFamilyFallback: ['Vazir', 'Nunito', 'sans-serif'],
                                                  fontSize: 16,
                                                  height: 1.25,
                                                  leading: 0,
                                                  forceStrutHeight: true,
                                                ),
                                                style: TextStyle(
                                                  color: nova.textPrimary,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.25,
                                                ),
                                              ),
                                            ),
                                            if (chat.otherUser.verified) ...[
                                              const SizedBox(width: 4),
                                              const VerifiedBadge(size: 14.5),
                                            ],
                                            if (!chat.isGroup &&
                                                !chat.isSavedMessages &&
                                                !chat.isOfficialChannel &&
                                                (chat.otherUser.isChessChampion ||
                                                    state.chessChampion?.chatId == chat.otherUser.chatId)) ...[
                                              const SizedBox(width: 4),
                                              const ChessChampionBadge(size: 18),
                                            ],
                                            if (isMuted) ...[
                                              const SizedBox(width: 5),
                                              TgAssetIcon(
                                                TgAssets.listMute,
                                                size: 13,
                                                color: nova.textTertiary,
                                              ),
                                            ] else if (isMentionsOnly) ...[
                                              const SizedBox(width: 5),
                                              TgChatlistMentionIcon(
                                                size: 13,
                                                color: nova.textTertiary,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (isMeLast && !chat.isSavedMessages && !chat.isOfficialChannel) ...[
                                        TelegramCheckmark(
                                          status: status,
                                          color: status == 'seen' ? nova.accent : nova.textTertiary,
                                          size: 15,
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                      if (isPinned || last != null)
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 220),
                                          curve: Curves.easeOutCubic,
                                          height: 18,
                                          padding: isPinned
                                              ? const EdgeInsets.only(left: 4.5, right: 6)
                                              : EdgeInsets.zero,
                                          decoration: BoxDecoration(
                                            color: isPinned
                                                ? timeColor.withValues(alpha: 0.11)
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(9),
                                          ),
                                          alignment: Alignment.center,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              AnimatedSwitcher(
                                                duration: const Duration(milliseconds: 220),
                                                switchInCurve: Curves.easeOutBack,
                                                switchOutCurve: Curves.easeIn,
                                                transitionBuilder: (child, anim) => SizeTransition(
                                                  sizeFactor: anim,
                                                  axis: Axis.horizontal,
                                                  alignment: Alignment.centerLeft,
                                                  child: FadeTransition(
                                                    opacity: anim,
                                                    child: ScaleTransition(scale: anim, child: child),
                                                  ),
                                                ),
                                                child: isPinned
                                                    ? Padding(
                                                        key: const ValueKey('pin_on'),
                                                        padding: EdgeInsets.only(right: last != null ? 3 : 0),
                                                        child: TgAssetIcon(
                                                          TgAssets.msgPinMini,
                                                          size: 14,
                                                          color: timeColor,
                                                        ),
                                                      )
                                                    : const SizedBox.shrink(key: ValueKey('pin_off')),
                                              ),
                                              if (last != null)
                                                AnimatedDefaultTextStyle(
                                                  duration: const Duration(milliseconds: 220),
                                                  curve: Curves.easeOutCubic,
                                                  style: TextStyle(
                                                    fontFamily: 'Vazir',
                                                    fontFamilyFallback: const ['Vazir', 'Nunito', 'sans-serif'],
                                                    color: timeColor,
                                                    fontSize: isPinned ? 12 : 12.5,
                                                    fontWeight: timeWeight,
                                                    height: 1.0,
                                                    leadingDistribution: TextLeadingDistribution.even,
                                                  ),
                                                  child: Directionality(
                                                    textDirection: TextDirection.rtl,
                                                    child: Text(
                                                      formatChatListTime(last.timestamp),
                                                      textScaler: TextScaler.noScaling,
                                                      textHeightBehavior: const TextHeightBehavior(
                                                        applyHeightToFirstAscent: false,
                                                        applyHeightToLastDescent: false,
                                                        leadingDistribution: TextLeadingDistribution.even,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 3.5),
                                    SizedBox(
                                      height: state.chatListThreeLines ? 38.0 : 24.0,
                                      child: Row(
                                        crossAxisAlignment: state.chatListThreeLines
                                            ? CrossAxisAlignment.start
                                            : CrossAxisAlignment.center,
                                        children: [
                                      Expanded(child: _buildSubtitle(chat, state, nova)),
                                      if (hasTrailingBadge) const SizedBox(width: 8),
                                      if (chat.unreadReactionIds.isNotEmpty)
                                        Container(
                                          width: 22,
                                          height: 22,
                                          margin: const EdgeInsets.only(left: 4),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFF1485B),
                                            shape: BoxShape.circle,
                                          ),
                                          alignment: Alignment.center,
                                          child: const TgChatlistReactionIcon(
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                        ),
                                      if (chat.unreadMentionIds.isNotEmpty)
                                        Container(
                                          width: 22,
                                          height: 22,
                                          margin: const EdgeInsets.only(left: 4),
                                          decoration: BoxDecoration(
                                            color: nova.accent,
                                            shape: BoxShape.circle,
                                          ),
                                          alignment: Alignment.center,
                                          child: const TgChatlistMentionIcon(
                                            size: 14,
                                            color: Colors.white,
                                          ),
                                        ),
                                      if (chat.unreadCount > 0)
                                        Container(
                                          height: 22,
                                          constraints: const BoxConstraints(minWidth: 22),
                                          margin: const EdgeInsets.only(left: 4),
                                          padding: const EdgeInsets.symmetric(horizontal: 6.5),
                                          decoration: BoxDecoration(
                                            color: isMuted
                                                ? (nova.isDark
                                                    ? const Color(0xFF4C525A)
                                                    : const Color(0xFFC5C9CC))
                                                : nova.accent,
                                            borderRadius: BorderRadius.circular(11),
                                          ),
                                          alignment: Alignment.center,
                                          child: Padding(
                                            padding: const EdgeInsets.only(top: 1.5),
                                            child: Text(
                                              toPersianDigits(chat.unreadCount),
                                              textScaler: TextScaler.noScaling,
                                              textHeightBehavior: const TextHeightBehavior(
                                                applyHeightToFirstAscent: false,
                                                applyHeightToLastDescent: false,
                                                leadingDistribution: TextLeadingDistribution.even,
                                              ),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                height: 1.0,
                                                leadingDistribution: TextLeadingDistribution.even,
                                              ),
                                            ),
                                          ),
                                        ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ClipRect(
              child: nova.blurEffect
                  ? BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: headerContent,
                    )
                  : headerContent,
            ),
          ),
          Positioned(
            bottom: 84 + pad.bottom,
            right: 16,
            child: IgnorePointer(
              ignoring: hideFab,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 240),
                curve: MotionCurves.standard,
                offset: hideFab ? const Offset(0, 0.45) : Offset.zero,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 240),
                  curve: MotionCurves.standard,
                  scale: hideFab ? 0.65 : 1.0,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: hideFab ? 0.0 : 1.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: nova.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: nova.isDark ? 0.42 : 0.22),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: NovaTapButton(
                        onPressed: _openNewChat,
                        color: Colors.transparent,
                        splashColor: Colors.white,
                        borderRadius: BorderRadius.circular(9999),
                        child: const SizedBox(
                          width: 56,
                          height: 56,
                          child: Center(
                            child: TgFabComposeIcon(size: 34, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderMenuItem extends StatelessWidget {
  final Widget icon;
  final String label;
  final NovaColors nova;
  final VoidCallback onTap;

  const _HeaderMenuItem({
    required this.icon,
    required this.label,
    required this.nova,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.14 : 0.08),
      highlightColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.07 : 0.04),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: nova.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinLimitReachedSheet extends StatefulWidget {
  final bool animate;
  final VoidCallback onOk;

  const _PinLimitReachedSheet({
    required this.animate,
    required this.onOk,
  });

  @override
  State<_PinLimitReachedSheet> createState() => _PinLimitReachedSheetState();
}

class _PinLimitReachedSheetState extends State<_PinLimitReachedSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.animate ? const Duration(milliseconds: 220) : Duration.zero,
    );
    _scale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final limitText = toPersianDigits(AppState.maxPinnedChats);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: _opacity,
              child: ScaleTransition(
                scale: _scale,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  decoration: BoxDecoration(
                    color: nova.accent,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const TgAssetIcon(
                        TgAssets.msgLimitPin,
                        size: 22,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        limitText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'محدودیت تکمیل شد',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: nova.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'متأسفانه نمی‌توانید بیش از $limitText گفتگو را در بالا سنجاق کنید. سنجاق برخی از گفتگوهای فعلی را بردارید.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: nova.textPrimary.withValues(alpha: 0.9),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: NovaTapButton(
                onPressed: widget.onOk,
                color: nova.accent,
                borderRadius: BorderRadius.circular(24),
                child: const SizedBox(
                  height: 48,
                  child: Center(
                    child: Text(
                      'متوجه شدم',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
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
}

class _AnimatedEllipsis extends StatefulWidget {
  final Color color;

  const _AnimatedEllipsis({required this.color});

  @override
  State<_AnimatedEllipsis> createState() => _AnimatedEllipsisState();
}

class _AnimatedEllipsisState extends State<_AnimatedEllipsis>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _dotOpacity(int index, double ms) {
    final start = index * 150.0;
    final end = start + 300.0;
    if (ms < start) return 0.0;
    if (ms < end) return Curves.easeInOut.transform((ms - start) / 300.0);
    if (ms < 1000.0) return 1.0;
    if (ms < 1400.0) return 1.0 - Curves.easeInOut.transform((ms - 1000.0) / 400.0);
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final ms = _controller.value * 1700.0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            return Opacity(
              opacity: _dotOpacity(index, ms),
              child: Text(
                '.',
                style: TextStyle(
                  color: widget.color,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
