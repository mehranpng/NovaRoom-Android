import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novaroom_android/theme/app_theme.dart';
import 'package:novaroom_android/ui/widgets/chat_wallpaper_layer.dart';
import 'package:novaroom_android/ui/widgets/nova_icons.dart';
import 'package:novaroom_android/ui/widgets/nova_tap_button.dart';
import 'package:novaroom_android/ui/widgets/screen_transition.dart';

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
}
