import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/encrypted_avatar.dart';
import '../widgets/mini_music_player.dart';
import '../widgets/notification_toast.dart';
import '../widgets/nova_icons.dart';
import '../widgets/screen_transition.dart';
import 'ai_chat_screen.dart';
import 'chat_list_screen.dart';
import 'chess_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _navCompact = false;
  bool _inProfileEdit = false;
  bool _inChessMatch = false;
  Timer? _deletionTicker;
  String? _lastMatchAlertGameId;

  @override
  void initState() {
    super.initState();
    _deletionTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      if (state.currentUser?.deletionScheduledFor != null) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      state.onChessMatchFoundAlert = _handleMatchFound;
    });
  }

  @override
  void dispose() {
    _deletionTicker?.cancel();
    super.dispose();
  }

  void _handleMatchFound(String gameId, String opponentName) {
    if (!mounted || _lastMatchAlertGameId == gameId) return;
    _lastMatchAlertGameId = gameId;
    final state = AppScope.read(context);
    state.setSelectedTab(1);
    if (mounted) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('حریف پیدا شد!'),
          content: Text('بازی آنلاین شطرنج با $opponentName آماده است.'),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                state.setSelectedTab(1);
              },
              child: const Text('ورود به بازی'),
            ),
          ],
        ),
      );
    }
  }

  String _formatDeletionCountdown(int targetMs) {
    final diffSec = ((targetMs - DateTime.now().millisecondsSinceEpoch) / 1000).floor();
    if (diffSec <= 0) return '0m';
    final hours = diffSec ~/ 3600;
    final mins = (diffSec % 3600) ~/ 60;
    if (hours > 0) return '${toPersianDigits(hours)}س';
    return '${toPersianDigits(math.max(1, mins))}د';
  }

  void _selectTab(AppState state, int idx) {
    if (state.selectedTabIndex != idx) {
      HapticFeedback.selectionClick();
      if (_navCompact && idx != 2) {
        setState(() => _navCompact = false);
      }
      state.setSelectedTab(idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final pad = MediaQuery.paddingOf(context);
    final idx = state.selectedTabIndex.clamp(0, 4);
    final showBottomNav = idx != 0 && !_inProfileEdit && !(_inChessMatch && idx == 1);
    final hasMusic = state.playingAudioFile != null;

    final screens = <Widget>[
      const AiChatScreen(),
      ChessScreen(
        onActiveMatchChanged: (active) {
          if (_inChessMatch != active) {
            setState(() => _inChessMatch = active);
          }
        },
      ),
      ChatListScreen(
        onScrollCompactChanged: (compact) {
          if (_navCompact != compact) {
            setState(() => _navCompact = compact);
          }
        },
      ),
      const SettingsScreen(),
      ProfileScreen(
        onEditingChanged: (editing) {
          if (_inProfileEdit != editing) {
            setState(() => _inProfileEdit = editing);
          }
        },
      ),
    ];

    return PopScope(
      canPop: idx == 2 && !_inProfileEdit && !_inChessMatch,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (idx != 2) {
          _selectTab(state, 2);
        }
      },
      child: Scaffold(
        backgroundColor: nova.bgPrimary,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(
                index: idx,
                children: List.generate(screens.length, (i) {
                  return AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: idx == i ? 1.0 : 0.0,
                    child: screens[i],
                  );
                }),
              ),
            ),
            if (hasMusic)
              Positioned(
                top: pad.top + 4,
                left: 0,
                right: 0,
                child: const MiniMusicPlayer(),
              ),
            if (showBottomNav)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 78 + pad.bottom,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        stops: const [0.0, 0.45, 1.0],
                        colors: [
                          nova.bgPrimary.withValues(alpha: 0.72),
                          nova.bgPrimary.withValues(alpha: 0.30),
                          nova.bgPrimary.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 12 + pad.bottom,
              child: IgnorePointer(
                ignoring: !showBottomNav,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 280),
                  curve: MotionCurves.standard,
                  offset: showBottomNav ? Offset.zero : const Offset(0, 1.4),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: showBottomNav ? 1.0 : 0.0,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 360),
                      curve: MotionCurves.standard,
                      scale: _navCompact && idx == 2 ? 0.86 : 1.0,
                      child: Center(
                        child: _FloatingBottomPillBar(
                          activeIndex: idx,
                          hasUnseenSettings: state.hasUnseenLoginLogs,
                          deletionBadge: state.currentUser?.deletionScheduledFor != null
                              ? _formatDeletionCountdown(state.currentUser!.deletionScheduledFor!)
                              : null,
                          userAvatar: state.currentUser?.avatar,
                          userName: state.currentUser?.name ?? '',
                          hasUser: state.currentUser != null,
                          onSelect: (t) => _selectTab(state, t),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: NotificationToastBanner(
                toast: state.currentToast,
                onDismiss: () => state.dismissToast(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingBottomPillBar extends StatelessWidget {
  final int activeIndex;
  final bool hasUnseenSettings;
  final String? deletionBadge;
  final String? userAvatar;
  final String userName;
  final bool hasUser;
  final ValueChanged<int> onSelect;

  const _FloatingBottomPillBar({
    required this.activeIndex,
    required this.hasUnseenSettings,
    required this.deletionBadge,
    required this.userAvatar,
    required this.userName,
    required this.hasUser,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final width = math.min(MediaQuery.sizeOf(context).width - 32, 380.0);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(9999),
        blurSigma: 22,
        padding: const EdgeInsets.all(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: nova.isDark ? 0.55 : 0.14),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
        child: SizedBox(
          width: width - 12,
          height: 46,
          child: Row(
            children: List.generate(5, (i) {
              final selected = activeIndex == i;
              final iconColor = selected ? nova.accent : nova.textSecondary;

              Widget icon;
              switch (i) {
                case 0:
                  icon = PlumpyBotIcon(size: 24, color: iconColor);
                  break;
                case 1:
                  icon = PlumpyChessIcon(size: 24, color: iconColor);
                  break;
                case 2:
                  icon = PlumpyChatIcon(size: 24, color: iconColor);
                  break;
                case 3:
                  icon = Stack(
                    clipBehavior: Clip.none,
                    children: [
                      PlumpySettingsIcon(size: 24, color: iconColor),
                      if (deletionBadge != null)
                        Positioned(
                          top: -3,
                          right: -7,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 16, minHeight: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE11919),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: nova.bgPrimary, width: 1.5),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              deletionBadge!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                              ),
                            ),
                          ),
                        )
                      else if (hasUnseenSettings)
                        Positioned(
                          top: -1,
                          right: -2,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: nova.accent,
                              shape: BoxShape.circle,
                              border: Border.all(color: nova.bgPrimary, width: 1.4),
                            ),
                          ),
                        ),
                    ],
                  );
                  break;
                default:
                  icon = hasUser
                      ? Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected ? nova.accent : Colors.transparent,
                              width: 1.6,
                            ),
                          ),
                          child: EncryptedAvatar(
                            avatar: userAvatar,
                            name: userName,
                            size: 25,
                            isChessChampion: false,
                          ),
                        )
                      : PlumpyUserIcon(size: 24, color: iconColor);
              }

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _NavTabButton(
                    selected: selected,
                    accent: nova.accent,
                    onTap: () => onSelect(i),
                    child: icon,
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavTabButton extends StatefulWidget {
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final Widget child;

  const _NavTabButton({
    required this.selected,
    required this.accent,
    required this.onTap,
    required this.child,
  });

  @override
  State<_NavTabButton> createState() => _NavTabButtonState();
}

class _NavTabButtonState extends State<_NavTabButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedScale(
            duration: const Duration(milliseconds: 220),
            curve: MotionCurves.easeOutBack,
            scale: widget.selected ? 1.0 : 0.6,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: widget.selected ? 1.0 : 0.0,
              child: Container(
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9999),
                ),
              ),
            ),
          ),
          AnimatedScale(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            scale: _pressed ? 0.86 : 1.0,
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
