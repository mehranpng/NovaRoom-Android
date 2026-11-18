import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import '../widgets/ios_tap_button.dart';
import '../widgets/mini_music_player.dart';
import '../widgets/screen_transition.dart';
import 'ai_chat_screen.dart';
import 'chat_list_screen.dart';
import 'chat_room_screen.dart';
import 'chess_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final GlobalKey<NavigatorState> _chatsNavKey = GlobalKey<NavigatorState>();

  void _openChatRoom(String chatId) {
    final state = AppScope.read(context);
    state.setSelectedTab(2);
    _chatsNavKey.currentState?.popUntil((r) => r.isFirst);
    _chatsNavKey.currentState?.push(
      CupertinoPageRoute(
        builder: (_) => ChatRoomScreen(
          chatId: chatId,
          onOpenChessGame: (gameId) {
            state.activeChessGameId = gameId;
            state.closeActiveChat();
            _chatsNavKey.currentState?.popUntil((r) => r.isFirst);
            state.setSelectedTab(1);
          },
          onSwitchChat: (nextChatId) {
            _openChatRoom(nextChatId);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final accent = state.accentColorFor(context);
    final idx = state.selectedTabIndex.clamp(0, 4);

    final totalUnread = state.chats.fold<int>(0, (sum, c) => sum + c.unreadCount);
    final hasSettingsDot = state.hasUnseenLoginLogs || state.currentUser?.deletionScheduledFor != null;

    return Stack(
      children: [
        Column(
          children: [
            const SafeArea(
              bottom: false,
              child: MiniMusicPlayer(),
            ),
            Expanded(
              child: IndexedStack(
                index: idx,
                children: [
                  const AiChatScreen(),
                  const ChessScreen(),
                  Navigator(
                    key: _chatsNavKey,
                    onGenerateRoute: (_) => CupertinoPageRoute(
                      builder: (_) => ChatListScreen(onOpenChat: _openChatRoom),
                    ),
                  ),
                  const SettingsScreen(),
                  const ProfileScreen(),
                ],
              ),
            ),
          ],
        ),
        if (state.activeChatId == null || idx != 2)
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: SafeArea(
              top: false,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: Container(
                    height: 62,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppPalette.glassBar(context),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppPalette.border(context), width: 0.7),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 16,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        _tabButton(
                          context,
                          index: 0,
                          activeIndex: idx,
                          icon: CupertinoIcons.sparkles,
                          label: 'هوش',
                          accent: accent,
                          onTap: () => state.setSelectedTab(0),
                        ),
                        _tabButton(
                          context,
                          index: 1,
                          activeIndex: idx,
                          icon: CupertinoIcons.flag_fill,
                          label: 'شطرنج',
                          accent: accent,
                          onTap: () => state.setSelectedTab(1),
                        ),
                        _tabButton(
                          context,
                          index: 2,
                          activeIndex: idx,
                          icon: CupertinoIcons.chat_bubble_2_fill,
                          label: 'پیام‌ها',
                          badgeCount: totalUnread,
                          accent: accent,
                          onTap: () => state.setSelectedTab(2),
                        ),
                        _tabButton(
                          context,
                          index: 3,
                          activeIndex: idx,
                          icon: CupertinoIcons.settings_solid,
                          label: 'تنظیمات',
                          showDot: hasSettingsDot,
                          dotDanger: state.currentUser?.deletionScheduledFor != null,
                          accent: accent,
                          onTap: () => state.setSelectedTab(3),
                        ),
                        _tabButton(
                          context,
                          index: 4,
                          activeIndex: idx,
                          icon: CupertinoIcons.person_fill,
                          label: 'پروفایل',
                          accent: accent,
                          onTap: () => state.setSelectedTab(4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (state.currentToast != null)
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: SafeArea(
              bottom: false,
              child: GestureDetector(
                onTap: state.dismissToast,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: state.currentToast!.type == 'error'
                        ? AppPalette.danger(context)
                        : (state.currentToast!.type == 'success'
                            ? AppPalette.success(context)
                            : AppPalette.bgSecondary(context)),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppPalette.border(context), width: 0.6),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    state.currentToast!.message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: (state.currentToast!.type == 'error' || state.currentToast!.type == 'success')
                          ? CupertinoColors.white
                          : AppPalette.textPrimary(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _tabButton(
    BuildContext context, {
    required int index,
    required int activeIndex,
    required IconData icon,
    required String label,
    required Color accent,
    required VoidCallback onTap,
    int badgeCount = 0,
    bool showDot = false,
    bool dotDanger = false,
  }) {
    final active = index == activeIndex;
    return Expanded(
      child: IosTapButton(
        onPressed: onTap,
        backgroundColor: active ? accent.withValues(alpha: 0.14) : CupertinoColors.transparent,
        pressedColor: accent.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(22),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 21,
                  color: active ? accent : AppPalette.textSecondary(context),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? accent : AppPalette.textSecondary(context),
                  ),
                ),
              ],
            ),
            if (badgeCount > 0)
              Positioned(
                top: 0,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppPalette.danger(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeCount > 99 ? '۹۹+' : toPersianDigits(badgeCount),
                    style: const TextStyle(color: CupertinoColors.white, fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            if (showDot)
              Positioned(
                top: 2,
                left: 14,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotDanger ? AppPalette.danger(context) : accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
