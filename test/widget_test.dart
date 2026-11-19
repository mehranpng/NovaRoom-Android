import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novaroom_android/theme/app_theme.dart';
import 'package:novaroom_android/ui/widgets/chat_wallpaper_layer.dart';
import 'package:novaroom_android/ui/widgets/nova_icons.dart';
import 'package:novaroom_android/ui/widgets/nova_tap_button.dart';
import 'package:novaroom_android/ui/widgets/screen_transition.dart';
import 'package:novaroom_android/ui/widgets/shimmer_skeleton.dart';
import 'package:novaroom_android/ui/widgets/telegram_icons.dart';

void main() {
  testWidgets('NovaTapButton and ScreenTransitionWrapper render cleanly in Material 3', (WidgetTester tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppPalette.buildThemeData(
          isDark: false,
          accentId: 'blue',
          accentIntensity: AccentIntensity.high,
          ultraDark: false,
          blurEffect: true,
          visualEffects: true,
        ),
        home: Scaffold(
          body: Stack(
            children: [
              const ChatWallpaperLayer(patternId: 'topography'),
              Center(
                child: ScreenTransitionWrapper(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const NovaLogoIcon(size: 40),
                      const SizedBox(height: 12),
                      NovaTapButton(
                        onPressed: () => tapped = true,
                        color: const Color(0xFF2563EB),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          child: Text('تست', style: TextStyle(color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('تست'), findsOneWidget);
    await tester.tap(find.text('تست'));
    expect(tapped, isTrue);
  });

  testWidgets('Telegram icons, checkmarks, and left-aligned ChatListSkeleton render cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppPalette.buildThemeData(
          isDark: false,
          accentId: 'blue',
          accentIntensity: AccentIntensity.high,
          ultraDark: false,
          blurEffect: true,
          visualEffects: true,
        ),
        home: const Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TgFabComposeIcon(color: Colors.blue),
                    TgHeaderSearchIcon(color: Colors.black),
                    TgSavedMessagesIcon(color: Colors.black),
                    TgChannelBadgeIcon(color: Colors.black),
                    TgGroupBadgeIcon(color: Colors.black),
                    TgCloseIcon(color: Colors.black),
                    TgChatlistMentionIcon(color: Colors.blue),
                    TgChatlistReactionIcon(color: Colors.red),
                    TelegramCheckmark(status: 'sending', color: Colors.grey),
                    TelegramCheckmark(status: 'sent', color: Colors.green),
                    TelegramCheckmark(status: 'seen', color: Colors.green),
                  ],
                ),
                Expanded(child: ChatListSkeleton(count: 3)),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(TgFabComposeIcon), findsOneWidget);
    expect(find.byType(TgHeaderSearchIcon), findsOneWidget);
    expect(find.byType(TgSavedMessagesIcon), findsOneWidget);
    expect(find.byType(TgChannelBadgeIcon), findsOneWidget);
    expect(find.byType(TgGroupBadgeIcon), findsOneWidget);
    expect(find.byType(TelegramCheckmark), findsNWidgets(3));
    expect(find.byType(ChatListSkeleton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
