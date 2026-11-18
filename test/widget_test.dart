import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novaroom_android/ui/widgets/ios_tap_button.dart';
import 'package:novaroom_android/ui/widgets/screen_transition.dart';

void main() {
  testWidgets('IosTapButton and ScreenTransitionWrapper render cleanly', (WidgetTester tester) async {
    var tapped = false;
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Center(
            child: ScreenTransitionWrapper(
              child: IosTapButton(
                onPressed: () => tapped = true,
                backgroundColor: const Color(0xFF007AFF),
                child: const Text('تست'),
              ),
            ),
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
