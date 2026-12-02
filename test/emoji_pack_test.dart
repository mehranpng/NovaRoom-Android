import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novaroom_android/services/emoji_pack.dart';
import 'package:novaroom_android/services/emoji_service.dart';
import 'package:novaroom_android/ui/widgets/emoji_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late EmojiPack pack;

  setUpAll(() {
    final bytes = File('assets/emoji/emoji.pack').readAsBytesSync();
    pack = EmojiPack.fromBytes(bytes);
    EmojiService.instance.setPackForTest(pack);
  });

  test('EPK3 header counts match Telegram emoji.pack', () {
    expect(pack.emojiCount, 3606);
    expect(pack.count, 3969);
  });

  test('parseEmojis handles plain text, single, skin tone, flag, ZWJ, keycap, mixed', () {
    final service = EmojiService.instance;

    expect(service.parseEmojis('hello سلام'), isEmpty);

    final samples = <String>[
      '\u{1F600}',
      '\u2764\uFE0F',
      '\u{1F44D}',
      '\u{1F44D}\u{1F3FD}',
      '\u{1F1EE}\u{1F1F7}',
      '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}',
      '1\uFE0F\u20E3',
    ];

    for (final s in samples) {
      final ranges = service.parseEmojis(s);
      expect(ranges.length, 1, reason: 'Failed for $s');
      expect(ranges.first.start, 0);
      expect(ranges.first.end, s.length);
      expect(service.getDrawableInfo(ranges.first.code), isNotNull, reason: 'No info for $s');
    }

    const mixed = 'سلام \u{1F600}\u2764\uFE0F دنیا \u{1F1EE}\u{1F1F7}';
    final mixedRanges = service.parseEmojis(mixed);
    expect(mixedRanges.length, 3);
  });

  test('buildEmojiSpans forEditableText preserves exact UTF-16 length', () {
    const cases = <String>[
      '',
      'plain text',
      '\u{1F600}',
      '\u2764\uFE0F',
      '\u{1F44D}\u{1F3FD}',
      '\u{1F1EE}\u{1F1F7}',
      '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}',
      '1\uFE0F\u20E3',
      'سلام \u{1F600}\u200D\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466} تست \u{1F1EE}\u{1F1F7}!',
    ];

    for (final input in cases) {
      final span = TextSpan(
        children: buildEmojiSpans(input, forEditableText: true),
      );
      expect(
        span.toPlainText().length,
        input.length,
        reason: 'Length mismatch for "$input"',
      );
    }
  });

  test('EmojiPack decodes all 5 codecs and masked emojis to 64x64 images', () async {
    const coords = <(int, int)>[
      (0, 0),
      (0, 6),
      (0, 15),
      (0, 131),
      (0, 394),
    ];

    for (final (x, y) in coords) {
      final img = await pack.getEmoji(x, y);
      expect(img, isNotNull, reason: 'Null image for ($x, $y)');
      expect(img!.width, 64);
      expect(img.height, 64);
      img.dispose();
    }
  });
}
