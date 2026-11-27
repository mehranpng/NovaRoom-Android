import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';

class ChatBubblePalette {
  final bool isDark;
  final bool ultraDark;
  final Color accent;
  final Color outBubble;
  final Color outBubbleTop;
  final Color outBubbleBottom;
  final Color outBubblePressed;
  final Color inBubble;
  final Color inBubblePressed;
  final Color outText;
  final Color inText;
  final Color outTime;
  final Color inTime;
  final Color outCheck;
  final Color outClock;
  final Color outReplyBar;
  final Color outReplyBg;
  final Color inReplyBar;
  final Color inReplyBg;
  final Color mediaTimePillBg;
  final Color servicePillBg;
  final Color selectionOverlay;
  final Color selectionCheckGreen;
  final Color reactionUnselectedOut;
  final Color reactionUnselectedIn;
  final Color reactionSelectedOut;
  final Color reactionSelectedIn;
  final Color bubbleShadow;
  final Color quoteHighlightBg;
  final Color menuBg;
  final Color menuDivider;
  final Color composerBg;
  final Color composerBorder;

  const ChatBubblePalette({
    required this.isDark,
    required this.ultraDark,
    required this.accent,
    required this.outBubble,
    required this.outBubbleTop,
    required this.outBubbleBottom,
    required this.outBubblePressed,
    required this.inBubble,
    required this.inBubblePressed,
    required this.outText,
    required this.inText,
    required this.outTime,
    required this.inTime,
    required this.outCheck,
    required this.outClock,
    required this.outReplyBar,
    required this.outReplyBg,
    required this.inReplyBar,
    required this.inReplyBg,
    required this.mediaTimePillBg,
    required this.servicePillBg,
    required this.selectionOverlay,
    required this.selectionCheckGreen,
    required this.reactionUnselectedOut,
    required this.reactionUnselectedIn,
    required this.reactionSelectedOut,
    required this.reactionSelectedIn,
    required this.bubbleShadow,
    required this.quoteHighlightBg,
    required this.menuBg,
    required this.menuDivider,
    required this.composerBg,
    required this.composerBorder,
  });

  factory ChatBubblePalette.fromNova(NovaColors nova) {
    final isDark = nova.isDark;
    final ultraDark = nova.ultraDark;
    final accent = nova.accent;
    const selectionGreen = Color(0xFF52C44B);

    if (!isDark) {
      final outBg = Color.lerp(Colors.white, accent, 0.18) ?? const Color(0xFFE6F2FC);
      final outTop = Color.lerp(Colors.white, accent, 0.15) ?? outBg;
      final outBottom = Color.lerp(Colors.white, accent, 0.21) ?? outBg;
      final outPressed = Color.lerp(Colors.white, accent, 0.27) ?? const Color(0xFFD5E9FB);
      final outMeta = AppPalette.darken(accent, 0.12);
      return ChatBubblePalette(
        isDark: false,
        ultraDark: false,
        accent: accent,
        outBubble: outBg,
        outBubbleTop: outTop,
        outBubbleBottom: outBottom,
        outBubblePressed: outPressed,
        inBubble: Colors.white,
        inBubblePressed: const Color(0xFFF1F5F9),
        outText: const Color(0xFF0F172A),
        inText: const Color(0xFF0F172A),
        outTime: outMeta,
        inTime: const Color(0xFF8C96A0),
        outCheck: outMeta,
        outClock: outMeta,
        outReplyBar: outMeta,
        outReplyBg: outMeta.withValues(alpha: 0.11),
        inReplyBar: accent,
        inReplyBg: accent.withValues(alpha: 0.10),
        mediaTimePillBg: const Color(0x66000000),
        servicePillBg: const Color(0x59000000),
        selectionOverlay: accent.withValues(alpha: 0.12),
        selectionCheckGreen: selectionGreen,
        reactionUnselectedOut: outMeta.withValues(alpha: 0.14),
        reactionUnselectedIn: accent.withValues(alpha: 0.12),
        reactionSelectedOut: accent,
        reactionSelectedIn: accent,
        bubbleShadow: const Color(0x14000000),
        quoteHighlightBg: accent.withValues(alpha: 0.24),
        menuBg: const Color(0xFFFFFFFF),
        menuDivider: const Color(0xFFF1F3F5),
        composerBg: const Color(0xFFFFFFFF),
        composerBorder: const Color(0xFFE5E7EB),
      );
    }

    if (ultraDark) {
      final outTop = AppPalette.lighten(accent, 0.04);
      final outBottom = AppPalette.darken(accent, 0.06);
      return ChatBubblePalette(
        isDark: true,
        ultraDark: true,
        accent: accent,
        outBubble: accent,
        outBubbleTop: outTop,
        outBubbleBottom: outBottom,
        outBubblePressed: AppPalette.darken(accent, 0.10),
        inBubble: const Color(0xFF1A1A1D),
        inBubblePressed: const Color(0xFF26262B),
        outText: const Color(0xFFFFFFFF),
        inText: const Color(0xFFF5F5F7),
        outTime: Colors.white.withValues(alpha: 0.76),
        inTime: const Color(0xFF7A7A82),
        outCheck: const Color(0xFFFFFFFF),
        outClock: Colors.white.withValues(alpha: 0.80),
        outReplyBar: Colors.white.withValues(alpha: 0.90),
        outReplyBg: Colors.black.withValues(alpha: 0.18),
        inReplyBar: accent,
        inReplyBg: accent.withValues(alpha: 0.14),
        mediaTimePillBg: const Color(0x66000000),
        servicePillBg: const Color(0x9918181C),
        selectionOverlay: accent.withValues(alpha: 0.16),
        selectionCheckGreen: selectionGreen,
        reactionUnselectedOut: Colors.black.withValues(alpha: 0.22),
        reactionUnselectedIn: Colors.white.withValues(alpha: 0.14),
        reactionSelectedOut: Colors.white.withValues(alpha: 0.92),
        reactionSelectedIn: accent,
        bubbleShadow: const Color(0x28000000),
        quoteHighlightBg: Colors.white.withValues(alpha: 0.24),
        menuBg: const Color(0xFF222226),
        menuDivider: const Color(0xFF17171A),
        composerBg: const Color(0xFF18181B),
        composerBorder: const Color(0xFF2B2B30),
      );
    }

    final outTop = AppPalette.lighten(accent, 0.04);
    final outBottom = AppPalette.darken(accent, 0.06);
    return ChatBubblePalette(
      isDark: true,
      ultraDark: false,
      accent: accent,
      outBubble: accent,
      outBubbleTop: outTop,
      outBubbleBottom: outBottom,
      outBubblePressed: AppPalette.darken(accent, 0.10),
      inBubble: const Color(0xFF21242B),
      inBubblePressed: const Color(0xFF2B303A),
      outText: const Color(0xFFFFFFFF),
      inText: const Color(0xFFF5F5F7),
      outTime: Colors.white.withValues(alpha: 0.76),
      inTime: const Color(0xFF838A96),
      outCheck: const Color(0xFFFFFFFF),
      outClock: Colors.white.withValues(alpha: 0.80),
      outReplyBar: Colors.white.withValues(alpha: 0.90),
      outReplyBg: Colors.black.withValues(alpha: 0.18),
      inReplyBar: accent,
      inReplyBg: accent.withValues(alpha: 0.14),
      mediaTimePillBg: const Color(0x66000000),
      servicePillBg: const Color(0x8824272D),
      selectionOverlay: accent.withValues(alpha: 0.16),
      selectionCheckGreen: selectionGreen,
      reactionUnselectedOut: Colors.black.withValues(alpha: 0.22),
      reactionUnselectedIn: Colors.white.withValues(alpha: 0.14),
      reactionSelectedOut: Colors.white.withValues(alpha: 0.92),
      reactionSelectedIn: accent,
      bubbleShadow: const Color(0x24000000),
      quoteHighlightBg: Colors.white.withValues(alpha: 0.24),
      menuBg: const Color(0xFF222226),
      menuDivider: const Color(0xFF17171A),
      composerBg: const Color(0xFF20232A),
      composerBorder: const Color(0xFF313640),
    );
  }

  static const List<String> reactionEmojis = [
    '👍',
    '👎',
    '🤣',
    '😢',
    '❤️',
    '💔',
    '🙏',
    '😐',
    '🫩',
    '😍',
    '🤔',
    '🤯',
    '🔥',
    '💯',
    '✅️',
    '❌️',
    '💩',
    '😡',
    '😭',
    '😨',
  ];
}
