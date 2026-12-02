import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../services/emoji_service.dart';

class EmojiGlyph extends StatefulWidget {
  final EmojiDrawableInfo info;
  final double size;
  final bool invert;

  const EmojiGlyph({
    super.key,
    required this.info,
    required this.size,
    this.invert = false,
  });

  @override
  State<EmojiGlyph> createState() => _EmojiGlyphState();
}

class _EmojiGlyphState extends State<EmojiGlyph> {
  ui.Image? _image;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    _syncImage();
  }

  @override
  void didUpdateWidget(covariant EmojiGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.info.key != widget.info.key) {
      _syncImage();
    }
  }

  @override
  void dispose() {
    _setListening(false);
    super.dispose();
  }

  void _setListening(bool value) {
    if (_listening == value) return;
    _listening = value;
    if (value) {
      EmojiService.instance.addListener(_onServiceChanged);
    } else {
      EmojiService.instance.removeListener(_onServiceChanged);
    }
  }

  void _syncImage() {
    final service = EmojiService.instance;
    final img = service.getCachedImage(widget.info);
    _image = img;
    if (img == null) {
      _setListening(true);
      service.requestEmoji(widget.info);
    } else {
      _setListening(false);
    }
  }

  void _onServiceChanged() {
    final service = EmojiService.instance;
    final img = service.getCachedImage(widget.info);
    if (img != null) {
      _setListening(false);
      if (mounted) {
        setState(() => _image = img);
      }
    } else if (service.isReady) {
      service.requestEmoji(widget.info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    if (img == null) {
      return SizedBox(width: widget.size, height: widget.size);
    }
    Widget child = RawImage(
      image: img,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    if (widget.invert) {
      child = Transform.flip(flipX: true, child: child);
    }
    return child;
  }
}

List<InlineSpan> buildEmojiSpans(
  String text, {
  TextStyle? style,
  double? emojiSize,
  bool forEditableText = false,
}) {
  if (text.isEmpty) return const <InlineSpan>[];
  final service = EmojiService.instance;
  final ranges = service.parseEmojis(text);
  if (ranges.isEmpty) {
    return <InlineSpan>[TextSpan(text: text, style: style)];
  }

  final resolvedSize = emojiSize ?? ((style?.fontSize ?? 14.0) * 1.22);
  final spans = <InlineSpan>[];
  var cursor = 0;

  for (final range in ranges) {
    if (range.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, range.start), style: style));
    }
    final info = service.getDrawableInfo(range.code);
    if (info == null) {
      spans.add(TextSpan(text: text.substring(range.start, range.end), style: style));
    } else {
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 0.5),
            child: EmojiGlyph(
              info: info,
              size: resolvedSize,
              invert: service.endsWithRightArrow(range.code),
            ),
          ),
        ),
      );
      if (forEditableText) {
        final padCount = (range.end - range.start) - 1;
        if (padCount > 0) {
          spans.add(
            TextSpan(
              text: '\u200B' * padCount,
              style: const TextStyle(
                fontSize: 0.001,
                letterSpacing: 0,
                color: Colors.transparent,
              ),
            ),
          );
        }
      }
    }
    cursor = range.end;
  }

  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: style));
  }
  return spans;
}

class EmojiText extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final double? emojiSize;

  const EmojiText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.emojiSize,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveFontSize =
        style?.fontSize ?? DefaultTextStyle.of(context).style.fontSize ?? 14.0;
    final resolvedEmojiSize = emojiSize ?? effectiveFontSize * 1.22;
    return Text.rich(
      TextSpan(
        style: style,
        children: buildEmojiSpans(
          data,
          style: style,
          emojiSize: resolvedEmojiSize,
        ),
      ),
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
    );
  }
}

class EmojiSelectableText extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final TextScaler? textScaler;
  final int? maxLines;
  final double? emojiSize;

  const EmojiSelectableText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.textScaler,
    this.maxLines,
    this.emojiSize,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveFontSize =
        style?.fontSize ?? DefaultTextStyle.of(context).style.fontSize ?? 14.0;
    final resolvedEmojiSize = emojiSize ?? effectiveFontSize * 1.22;
    return SelectableText.rich(
      TextSpan(
        style: style,
        children: buildEmojiSpans(
          data,
          style: style,
          emojiSize: resolvedEmojiSize,
        ),
      ),
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: maxLines,
    );
  }
}

class EmojiTextEditingController extends TextEditingController {
  EmojiTextEditingController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final effectiveFontSize =
        style?.fontSize ?? DefaultTextStyle.of(context).style.fontSize ?? 14.0;
    final resolvedEmojiSize = effectiveFontSize * 1.22;
    final composing = value.composing;
    final hasComposing =
        withComposing && value.isComposingRangeValid && !composing.isCollapsed;

    if (!hasComposing) {
      return TextSpan(
        style: style,
        children: buildEmojiSpans(
          text,
          style: style,
          emojiSize: resolvedEmojiSize,
          forEditableText: true,
        ),
      );
    }

    final ranges = EmojiService.instance.parseEmojis(text);
    final splitsInsideEmoji = ranges.any(
      (r) =>
          (composing.start > r.start && composing.start < r.end) ||
          (composing.end > r.start && composing.end < r.end),
    );
    if (splitsInsideEmoji) {
      return TextSpan(
        style: style,
        children: buildEmojiSpans(
          text,
          style: style,
          emojiSize: resolvedEmojiSize,
          forEditableText: true,
        ),
      );
    }

    final composingStyle = (style ?? const TextStyle()).merge(
      const TextStyle(decoration: TextDecoration.underline),
    );
    return TextSpan(
      style: style,
      children: <InlineSpan>[
        ...buildEmojiSpans(
          composing.textBefore(text),
          style: style,
          emojiSize: resolvedEmojiSize,
          forEditableText: true,
        ),
        ...buildEmojiSpans(
          composing.textInside(text),
          style: composingStyle,
          emojiSize: resolvedEmojiSize,
          forEditableText: true,
        ),
        ...buildEmojiSpans(
          composing.textAfter(text),
          style: style,
          emojiSize: resolvedEmojiSize,
          forEditableText: true,
        ),
      ],
    );
  }
}
