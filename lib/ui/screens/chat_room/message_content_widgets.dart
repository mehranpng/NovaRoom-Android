import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/emoji_text.dart';
import '../../widgets/media_viewers.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/telegram_icons.dart';
import 'chat_theme.dart';

bool isEmojiOnlyMessage(ChatMessage msg) {
  if (msg.file != null || msg.replyTo != null || msg.forwardedFrom != null) return false;
  if (msg.ticTacToe != null || msg.chessInvite != null) return false;
  final trimmed = msg.text.trim();
  if (trimmed.isEmpty || trimmed.length > 40) return false;
  if (RegExp(r'[a-zA-Z0-9\u0600-\u06FF]').hasMatch(trimmed)) return false;
  final noSpace = trimmed.replaceAll(RegExp(r'\s+'), '');
  if (noSpace.isEmpty) return false;
  final count = countEmojiGraphemes(noSpace);
  return count >= 1 && count <= 5;
}

int countEmojiGraphemes(String input) {
  final matches = RegExp(
    r'([\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2300}-\u{23FF}\u{2B50}\u{2B55}\u{203C}\u{2049}\u{3030}\u{303D}\u{3297}\u{3299}](?:\uFE0F|\u200D[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}])*)',
    unicode: true,
  ).allMatches(input);
  var covered = 0;
  var count = 0;
  for (final m in matches) {
    covered += m.end - m.start;
    count++;
  }
  return covered == input.length ? count : 0;
}

bool hasMarkdownSyntax(String text) {
  return RegExp(
    r'(^#{1,6}\s|^[-*+]\s|^\d+\.\s|^>\s|```|`[^`\n]+`|\[[^\]]+\]\([^)]+\)|\*\*[^*\n]+\*\*|__[^_\n]+__)',
    multiLine: true,
  ).hasMatch(text);
}

class _Id3Meta {
  final Uint8List? cover;
  final String? title;
  final String? artist;

  const _Id3Meta({this.cover, this.title, this.artist});
}

_Id3Meta _extractId3Info(Uint8List bytes) {
  if (bytes.length < 10 || bytes[0] != 0x49 || bytes[1] != 0x44 || bytes[2] != 0x33) {
    return const _Id3Meta();
  }
  final version = bytes[3];
  final tagSize = ((bytes[6] & 0x7F) << 21) |
      ((bytes[7] & 0x7F) << 14) |
      ((bytes[8] & 0x7F) << 7) |
      (bytes[9] & 0x7F);
  final limit = (10 + tagSize).clamp(10, bytes.length);

  Uint8List? cover;
  String? title;
  String? artist;

  var offset = 10;
  if ((bytes[5] & 0x40) != 0 && offset + 4 <= limit) {
    final extSize = version == 4
        ? (((bytes[offset] & 0x7F) << 21) |
            ((bytes[offset + 1] & 0x7F) << 14) |
            ((bytes[offset + 2] & 0x7F) << 7) |
            (bytes[offset + 3] & 0x7F))
        : ((bytes[offset] << 24) |
            (bytes[offset + 1] << 16) |
            (bytes[offset + 2] << 8) |
            bytes[offset + 3]);
    offset += extSize;
  }

  String? decodeTextFrame(int start, int end) {
    if (start >= end) return null;
    final enc = bytes[start];
    final payload = bytes.sublist(start + 1, end);
    if (payload.isEmpty) return null;
    try {
      String raw;
      if (enc == 3) {
        raw = utf8.decode(payload, allowMalformed: true);
      } else if (enc == 1 || enc == 2) {
        final hasBom = payload.length >= 2 &&
            ((payload[0] == 0xFF && payload[1] == 0xFE) ||
                (payload[0] == 0xFE && payload[1] == 0xFF));
        final bigEndian = enc == 2 || (hasBom && payload[0] == 0xFE);
        final startIdx = hasBom ? 2 : 0;
        final codeUnits = <int>[];
        for (var i = startIdx; i + 1 < payload.length; i += 2) {
          final cu = bigEndian
              ? ((payload[i] << 8) | payload[i + 1])
              : (payload[i] | (payload[i + 1] << 8));
          if (cu == 0) break;
          codeUnits.add(cu);
        }
        raw = String.fromCharCodes(codeUnits);
      } else {
        raw = latin1.decode(payload);
      }
      final cleaned = raw.replaceAll('\x00', '').trim();
      return cleaned.isEmpty ? null : cleaned;
    } catch (_) {
      return null;
    }
  }

  while (offset + 10 <= limit) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    if (id.codeUnits.any((c) => c == 0)) break;
    final frameSize = version == 4
        ? (((bytes[offset + 4] & 0x7F) << 21) |
            ((bytes[offset + 5] & 0x7F) << 14) |
            ((bytes[offset + 6] & 0x7F) << 7) |
            (bytes[offset + 7] & 0x7F))
        : ((bytes[offset + 4] << 24) |
            (bytes[offset + 5] << 16) |
            (bytes[offset + 6] << 8) |
            bytes[offset + 7]);
    if (frameSize <= 0 || offset + 10 + frameSize > limit) break;
    final dataStart = offset + 10;
    final dataEnd = dataStart + frameSize;

    if (id == 'TIT2' && title == null) {
      title = decodeTextFrame(dataStart, dataEnd);
    } else if (id == 'TPE1' && artist == null) {
      artist = decodeTextFrame(dataStart, dataEnd);
    } else if (id == 'APIC' && cover == null) {
      for (var i = dataStart; i + 3 < dataEnd; i++) {
        if ((bytes[i] == 0xFF && bytes[i + 1] == 0xD8 && bytes[i + 2] == 0xFF) ||
            (bytes[i] == 0x89 &&
                bytes[i + 1] == 0x50 &&
                bytes[i + 2] == 0x4E &&
                bytes[i + 3] == 0x47)) {
          cover = Uint8List.fromList(bytes.sublist(i, dataEnd));
          break;
        }
      }
    }

    offset = dataEnd;
    if (cover != null && title != null && artist != null) break;
  }

  return _Id3Meta(cover: cover, title: title, artist: artist);
}

class ChatRichText extends StatelessWidget {
  final String text;
  final double fontSize;
  final Color textColor;
  final Color linkColor;
  final Color quoteHighlightBg;
  final String? highlightQuoteText;
  final bool isDark;
  final ValueChanged<String> onTapMention;
  final ValueChanged<String> onTapGroupInvite;

  const ChatRichText({
    super.key,
    required this.text,
    required this.fontSize,
    required this.textColor,
    required this.linkColor,
    required this.quoteHighlightBg,
    this.highlightQuoteText,
    required this.isDark,
    required this.onTapMention,
    required this.onTapGroupInvite,
  });

  static final RegExp _tokenRegex = RegExp(
    r'((?:https?:\/\/|www\.)[^\s<>"\)\]]+|(?:novaroom|senoroom):\/\/group\/[A-Za-z0-9_-]+|@[a-zA-Z0-9_]{3,32})',
    caseSensitive: false,
  );

  static String? extractGroupInviteCode(String url) {
    final m1 = RegExp(r'^(?:novaroom|senoroom):\/\/group\/([A-Za-z0-9_-]+)', caseSensitive: false)
        .firstMatch(url);
    if (m1 != null) return m1.group(1);
    final m2 = RegExp(r'(?:\/group\/|\?groupInvite=)([A-Za-z0-9_-]+)', caseSensitive: false)
        .firstMatch(url);
    return m2?.group(1);
  }

  Future<void> _openUrl(String raw) async {
    final invite = extractGroupInviteCode(raw);
    if (invite != null && invite.isNotEmpty) {
      onTapGroupInvite(invite);
      return;
    }
    final normalized =
        raw.startsWith('http://') || raw.startsWith('https://') ? raw : 'https://$raw';
    final uri = Uri.tryParse(normalized);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  List<InlineSpan> _buildInlineSpans(String input, TextStyle baseStyle) {
    final spans = <InlineSpan>[];
    final q = highlightQuoteText?.trim();
    var cursor = 0;

    for (final m in _tokenRegex.allMatches(input)) {
      if (m.start > cursor) {
        _appendHighlightedSegment(spans, input.substring(cursor, m.start), baseStyle, q);
      }
      final token = m.group(0)!;
      if (token.startsWith('@')) {
        final username = token.substring(1);
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () => onTapMention(username),
              child: Text(
                token,
                style: baseStyle.copyWith(
                  color: linkColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        );
      } else {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () => _openUrl(token),
              child: Text(
                token,
                style: baseStyle.copyWith(
                  color: linkColor,
                  decoration: TextDecoration.underline,
                  decorationColor: linkColor,
                ),
              ),
            ),
          ),
        );
      }
      cursor = m.end;
    }

    if (cursor < input.length) {
      _appendHighlightedSegment(spans, input.substring(cursor), baseStyle, q);
    }
    return spans;
  }

  void _appendHighlightedSegment(
    List<InlineSpan> spans,
    String segment,
    TextStyle baseStyle,
    String? quote,
  ) {
    if (quote == null || quote.isEmpty) {
      spans.addAll(buildEmojiSpans(segment, style: baseStyle));
      return;
    }
    final idx = segment.indexOf(quote);
    if (idx == -1) {
      spans.addAll(buildEmojiSpans(segment, style: baseStyle));
      return;
    }
    if (idx > 0) {
      spans.addAll(
        buildEmojiSpans(segment.substring(0, idx), style: baseStyle),
      );
    }
    spans.addAll(
      buildEmojiSpans(
        quote,
        style: baseStyle.copyWith(
          backgroundColor: quoteHighlightBg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final after = idx + quote.length;
    if (after < segment.length) {
      _appendHighlightedSegment(spans, segment.substring(after), baseStyle, quote);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dir = isLtrText(text) ? TextDirection.ltr : TextDirection.rtl;
    final baseStyle = TextStyle(
      color: textColor,
      fontSize: fontSize,
      height: 1.42,
    );

    if (!hasMarkdownSyntax(text)) {
      return Directionality(
        textDirection: dir,
        child: Text.rich(
          TextSpan(children: _buildInlineSpans(text, baseStyle)),
          textAlign: dir == TextDirection.ltr ? TextAlign.left : TextAlign.right,
        ),
      );
    }

    return _MarkdownBlockRenderer(
      text: text,
      baseStyle: baseStyle,
      linkColor: linkColor,
      isDark: isDark,
      inlineBuilder: _buildInlineSpans,
      onOpenUrl: _openUrl,
    );
  }
}

class _MarkdownBlockRenderer extends StatelessWidget {
  final String text;
  final TextStyle baseStyle;
  final Color linkColor;
  final bool isDark;
  final List<InlineSpan> Function(String, TextStyle) inlineBuilder;
  final Future<void> Function(String) onOpenUrl;

  const _MarkdownBlockRenderer({
    required this.text,
    required this.baseStyle,
    required this.linkColor,
    required this.isDark,
    required this.inlineBuilder,
    required this.onOpenUrl,
  });

  List<InlineSpan> _parseFormattedInline(String line, TextStyle style) {
    final regex = RegExp(r'(\*\*[^*\n]+\*\*|__[^_\n]+__|`[^`\n]+`|\[([^\]]+)\]\(([^)]+)\))');
    final out = <InlineSpan>[];
    var cursor = 0;

    for (final m in regex.allMatches(line)) {
      if (m.start > cursor) {
        out.addAll(inlineBuilder(line.substring(cursor, m.start), style));
      }
      final full = m.group(0)!;
      if ((full.startsWith('**') && full.endsWith('**')) ||
          (full.startsWith('__') && full.endsWith('__'))) {
        final inner = full.substring(2, full.length - 2);
        out.addAll(inlineBuilder(inner, style.copyWith(fontWeight: FontWeight.w700)));
      } else if (full.startsWith('`') && full.endsWith('`')) {
        final code = full.substring(1, full.length - 1);
        out.add(
          TextSpan(
            text: ' $code ',
            style: style.copyWith(
              fontFamily: 'monospace',
              fontSize: (style.fontSize ?? 15) * 0.9,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.08),
            ),
          ),
        );
      } else if (m.group(2) != null && m.group(3) != null) {
        final label = m.group(2)!;
        final url = m.group(3)!;
        out.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () => onOpenUrl(url),
              child: Text(
                label,
                style: style.copyWith(
                  color: linkColor,
                  decoration: TextDecoration.underline,
                  decorationColor: linkColor,
                ),
              ),
            ),
          ),
        );
      }
      cursor = m.end;
    }

    if (cursor < line.length) {
      out.addAll(inlineBuilder(line.substring(cursor), style));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final codeRegex = RegExp(r'```([a-zA-Z0-9_+-]*)\n?([\s\S]*?)```');
    final widgets = <Widget>[];
    var cursor = 0;

    void addPlainBlocks(String chunk) {
      if (chunk.trim().isEmpty) return;
      final lines = chunk.split('\n');
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trim().isEmpty) {
          if (i > 0 && i < lines.length - 1) {
            widgets.add(const SizedBox(height: 6));
          }
          continue;
        }
        final headingMatch = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line);
        final quoteMatch = RegExp(r'^>\s?(.*)$').firstMatch(line);
        final lineDir = isLtrText(line) ? TextDirection.ltr : TextDirection.rtl;

        if (headingMatch != null) {
          final level = headingMatch.group(1)!.length;
          final scale = level == 1 ? 1.2 : (level == 2 ? 1.12 : 1.05);
          widgets.add(
            Directionality(
              textDirection: lineDir,
              child: Text.rich(
                TextSpan(
                  children: _parseFormattedInline(
                    headingMatch.group(2)!,
                    baseStyle.copyWith(
                      fontSize: (baseStyle.fontSize ?? 15) * scale,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          );
        } else if (quoteMatch != null) {
          widgets.add(
            Container(
              margin: const EdgeInsets.symmetric(vertical: 2),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                border: Border(
                  right: lineDir == TextDirection.rtl
                      ? BorderSide(color: linkColor, width: 3)
                      : BorderSide.none,
                  left: lineDir == TextDirection.ltr
                      ? BorderSide(color: linkColor, width: 3)
                      : BorderSide.none,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Directionality(
                textDirection: lineDir,
                child: Text.rich(
                  TextSpan(children: _parseFormattedInline(quoteMatch.group(1)!, baseStyle)),
                ),
              ),
            ),
          );
        } else {
          widgets.add(
            Directionality(
              textDirection: lineDir,
              child: Text.rich(
                TextSpan(children: _parseFormattedInline(line, baseStyle)),
                textAlign: lineDir == TextDirection.ltr ? TextAlign.left : TextAlign.right,
              ),
            ),
          );
        }
      }
    }

    for (final m in codeRegex.allMatches(text)) {
      if (m.start > cursor) {
        addPlainBlocks(text.substring(cursor, m.start));
      }
      final lang = (m.group(1) ?? '').trim();
      final code = (m.group(2) ?? '').trimRight();
      widgets.add(
        _CodeBlockCard(
          lang: lang.isEmpty ? 'code' : lang,
          code: code,
          isDark: isDark,
          textColor: baseStyle.color ?? Colors.white,
        ),
      );
      cursor = m.end;
    }

    if (cursor < text.length) {
      addPlainBlocks(text.substring(cursor));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }
}

class _CodeBlockCard extends StatefulWidget {
  final String lang;
  final String code;
  final bool isDark;
  final Color textColor;

  const _CodeBlockCard({
    required this.lang,
    required this.code,
    required this.isDark,
    required this.textColor,
  });

  @override
  State<_CodeBlockCard> createState() => _CodeBlockCardState();
}

class _CodeBlockCardState extends State<_CodeBlockCard> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0x66000000) : const Color(0x14000000),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: widget.isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.05),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: Row(
              children: [
                Text(
                  widget.lang,
                  style: TextStyle(
                    color: widget.textColor.withValues(alpha: 0.7),
                    fontSize: 11,
                    fontFamily: 'Nunito',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                NovaTapButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: widget.code));
                    setState(() => _copied = true);
                    Future.delayed(const Duration(seconds: 2), () {
                      if (mounted) setState(() => _copied = false);
                    });
                  },
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _copied
                          ? TgCheckIcon(size: 13, color: widget.textColor)
                          : TgCopyIcon(size: 13, color: widget.textColor.withValues(alpha: 0.8)),
                      const SizedBox(width: 4),
                      Text(
                        _copied ? 'کپی شد' : 'کپی',
                        style: TextStyle(
                          color: widget.textColor.withValues(alpha: 0.8),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(10),
            child: Text(
              widget.code,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: widget.textColor,
                fontSize: 12.5,
                fontFamily: 'monospace',
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TelegramMediaAttachmentWidget extends StatefulWidget {
  final ChatMessage message;
  final String chatId;
  final bool isMe;
  final AppState state;
  final ChatBubblePalette palette;
  final Widget? mediaOverlayMeta;
  final BorderRadius? borderRadius;

  const TelegramMediaAttachmentWidget({
    super.key,
    required this.message,
    required this.chatId,
    required this.isMe,
    required this.state,
    required this.palette,
    this.mediaOverlayMeta,
    this.borderRadius,
  });

  @override
  State<TelegramMediaAttachmentWidget> createState() => _TelegramMediaAttachmentWidgetState();
}

class _TelegramMediaAttachmentWidgetState extends State<TelegramMediaAttachmentWidget> {
  static final Map<String, _Id3Meta> _id3Cache = {};
  Uint8List? _bytes;
  Uint8List? _previewBytes;
  Uint8List? _audioCoverBytes;
  String? _id3Title;
  String? _id3Artist;
  double? _decodedAspectRatio;
  VideoPlayerController? _thumbVideoCtrl;
  bool _loading = false;
  bool _failed = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _initMedia();
  }

  @override
  void didUpdateWidget(covariant TelegramMediaAttachmentWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextFile = widget.message.file;
    if (oldWidget.message.file?.fileId != nextFile?.fileId) {
      _disposeVideoThumb();
      _bytes = null;
      _previewBytes = null;
      _audioCoverBytes = null;
      _id3Title = null;
      _id3Artist = null;
      _decodedAspectRatio = null;
      _failed = false;
      _saved = false;
      _initMedia();
    } else if (nextFile != null && _bytes == null && _previewBytes == null) {
      final previewId = _resolvePreviewId(nextFile);
      if (previewId != null) {
        final cachedPreview = widget.state.files.getCachedPreviewSync(previewId);
        if (cachedPreview != null) {
          _previewBytes = cachedPreview;
        } else {
          unawaited(_loadPreview(previewId, nextFile));
        }
      }
    }
  }

  @override
  void dispose() {
    _disposeVideoThumb();
    super.dispose();
  }

  void _disposeVideoThumb() {
    final ctrl = _thumbVideoCtrl;
    _thumbVideoCtrl = null;
    if (ctrl != null) {
      unawaited(ctrl.dispose());
    }
  }

  String? _resolvePreviewId(FileMetadata file) {
    final pid = file.previewFileId?.trim();
    if (pid != null && pid.isNotEmpty) return pid;
    final purl = file.previewUrl?.trim();
    if (purl != null && purl.isNotEmpty) return purl;
    return null;
  }

  void _initMedia() {
    final file = widget.message.file;
    if (file == null) return;

    if (file.isAudio) {
      _resolveInlineAudioCover(file);
    }

    final cached = widget.state.files.getCachedFileSync(widget.chatId, file);
    if (cached != null) {
      _onFullBytesReady(cached, file);
      return;
    }

    final previewId = _resolvePreviewId(file);
    if (previewId != null) {
      final cachedPreview = widget.state.files.getCachedPreviewSync(previewId);
      if (cachedPreview != null) {
        _previewBytes = cachedPreview;
      } else {
        unawaited(_loadPreview(previewId, file));
      }
    }

    if (file.isAudio) {
      unawaited(_checkDiskAudioCover(file));
    }

    final shouldAuto = (file.isImage && widget.state.autoDownloadImages) ||
        (file.isVideo && widget.state.autoDownloadVideos) ||
        (file.isAudio && widget.state.autoDownloadAudio) ||
        (!file.isImage && !file.isVideo && !file.isAudio && widget.state.autoDownloadFiles);
    if (shouldAuto && widget.message.uploadPhase == null) {
      unawaited(_download());
    }
  }

  void _resolveInlineAudioCover(FileMetadata file) {
    final inline = file.audioCover;
    if (inline != null && inline.startsWith('data:image/')) {
      final comma = inline.indexOf(',');
      if (comma > 0) {
        try {
          _audioCoverBytes = base64Decode(inline.substring(comma + 1));
          return;
        } catch (_) {}
      }
    }
    final coverId = file.coverArtFileId ?? file.coverArtUrl;
    if (coverId != null && coverId.isNotEmpty) {
      unawaited(
        widget.state.files.fetchAndDecryptPreview(previewFileIdOrUrl: coverId).then((b) {
          if (mounted && b != null) {
            setState(() => _audioCoverBytes = b);
          }
        }),
      );
    }
  }

  Future<void> _checkDiskAudioCover(FileMetadata file) async {
    final cachedMeta = _id3Cache[file.fileId];
    if (cachedMeta != null) {
      if (mounted) {
        setState(() {
          _audioCoverBytes ??= cachedMeta.cover;
          _id3Title ??= cachedMeta.title;
          _id3Artist ??= cachedMeta.artist;
        });
      }
      return;
    }
    final onDisk = await widget.state.files.isFileCached(widget.chatId, file);
    if (onDisk && mounted) {
      await _download();
    }
  }

  void _onFullBytesReady(Uint8List bytes, FileMetadata file) {
    _bytes = bytes;
    if (file.isImage && (file.width == null || file.height == null)) {
      _decodeDimensions(bytes);
    } else if (file.isVideo) {
      unawaited(_initVideoThumb(file, bytes));
    } else if (file.isAudio) {
      final meta = _id3Cache.putIfAbsent(file.fileId, () => _extractId3Info(bytes));
      _audioCoverBytes ??= meta.cover;
      _id3Title ??= meta.title;
      _id3Artist ??= meta.artist;
    }
  }

  void _decodeDimensions(Uint8List bytes) {
    ui.decodeImageFromList(bytes, (img) {
      if (mounted && img.width > 0 && img.height > 0) {
        setState(() => _decodedAspectRatio = img.width / img.height);
      }
      img.dispose();
    });
  }

  Future<void> _initVideoThumb(FileMetadata file, Uint8List bytes) async {
    if (_thumbVideoCtrl != null) return;
    try {
      final tempFile = await widget.state.files.ensureLocalTempFile(
        file.fileName,
        bytes,
        mimeType: file.mimeType,
        cacheKey: file.fileId,
      );
      if (!mounted) return;
      final ctrl = VideoPlayerController.file(tempFile);
      _thumbVideoCtrl = ctrl;
      await ctrl.initialize();
      await ctrl.setVolume(0);
      await ctrl.seekTo(Duration.zero);
      if (!mounted) return;
      setState(() {
        if (_decodedAspectRatio == null && ctrl.value.aspectRatio > 0) {
          _decodedAspectRatio = ctrl.value.aspectRatio;
        }
      });
    } catch (_) {}
  }

  Future<void> _loadPreview(String previewId, FileMetadata file) async {
    final bytes = await widget.state.files.fetchAndDecryptPreview(
      previewFileIdOrUrl: previewId,
      chatId: widget.chatId,
    );
    if (mounted && bytes != null) {
      setState(() => _previewBytes = bytes);
      if ((file.width == null || file.height == null) && _decodedAspectRatio == null) {
        _decodeDimensions(bytes);
      }
    }
  }

  Future<Uint8List?> _download() async {
    final file = widget.message.file;
    if (file == null || _loading) return _bytes;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final res = await widget.state.files.fetchAndDecryptChatFile(
      chatId: widget.chatId,
      file: file,
    );
    if (!mounted) return res;
    setState(() {
      _loading = false;
      _failed = res == null;
      if (res != null) {
        _onFullBytesReady(res, file);
      }
    });
    return res;
  }

  String _resolveMediaViewerTitle(String fallback) {
    if (widget.isMe) {
      final myName = widget.state.currentUser?.name.trim() ?? '';
      return myName.isNotEmpty ? myName : 'شما';
    }
    final sender = widget.message.senderName?.trim() ?? '';
    if (sender.isNotEmpty) return sender;
    for (final c in widget.state.chats) {
      if (c.id == widget.chatId) {
        final chatTitle = c.otherUser.name.trim();
        if (chatTitle.isNotEmpty) return chatTitle;
        break;
      }
    }
    return fallback;
  }

  String? _resolveMediaViewerSubtitle() {
    final ts = widget.message.timestamp;
    if (ts <= 0) return null;
    return '${formatChatDateLabel(ts)}، ${formatTimeHm(ts)}';
  }

  Future<void> _ensureMediaVisibleBeforeOpen() async {
    final scrollable = Scrollable.maybeOf(context);
    final renderObj = context.findRenderObject();
    if (scrollable == null || renderObj is! RenderBox || !renderObj.hasSize) {
      return;
    }
    final pos = scrollable.position;
    final screenH = MediaQuery.sizeOf(context).height;
    final pad = MediaQuery.paddingOf(context);
    final safeTop = pad.top + 68.0;
    final safeBottom = screenH - pad.bottom - 86.0;
    final topY = renderObj.localToGlobal(Offset.zero).dy;
    final bottomY = topY + renderObj.size.height;

    double deltaScreen = 0.0;
    if (topY < safeTop) {
      deltaScreen = safeTop - topY;
    } else if (bottomY > safeBottom) {
      deltaScreen = safeBottom - bottomY;
    }
    if (deltaScreen.abs() <= 2.0) return;

    final isReversed = pos.axisDirection == AxisDirection.up;
    final targetPixels = (isReversed
            ? pos.pixels + deltaScreen
            : pos.pixels - deltaScreen)
        .clamp(pos.minScrollExtent, pos.maxScrollExtent)
        .toDouble();
    if ((targetPixels - pos.pixels).abs() <= 2.0) return;

    await pos.animateTo(
      targetPixels,
      duration: widget.state.visualEffects
          ? const Duration(milliseconds: 180)
          : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openImage() async {
    final bytes = _bytes ?? await _download();
    if (bytes == null || !mounted) return;
    await _ensureMediaVisibleBeforeOpen();
    if (!mounted) return;
    final caption = widget.message.text.trim();
    await Navigator.of(context, rootNavigator: true).push(
      telegramPhotoViewerRoute(
        builder: (_) => ImageMediaViewerScreen(
          bytes: bytes,
          title: _resolveMediaViewerTitle('تصویر'),
          subtitle: _resolveMediaViewerSubtitle(),
          caption: caption.isNotEmpty ? caption : null,
          fileName: widget.message.file?.fileName,
          heroTag: 'media_${widget.message.id}',
        ),
        visualEffects: widget.state.visualEffects,
      ),
    );
  }

  Future<void> _openVideo() async {
    final file = widget.message.file;
    if (file == null) return;
    final bytes = _bytes ?? await _download();
    if (bytes == null || !mounted) return;
    await _ensureMediaVisibleBeforeOpen();
    if (!mounted) return;
    _disposeVideoThumb();
    final tempFile = await widget.state.files.ensureLocalTempFile(
      file.fileName,
      bytes,
      mimeType: file.mimeType,
      cacheKey: file.fileId,
    );
    if (!mounted) return;
    final caption = widget.message.text.trim();
    final box = _computeMediaBoxSize(file, isVideo: true);
    final aspectRatio = box.width / box.height;
    await Navigator.of(context, rootNavigator: true).push(
      telegramPhotoViewerRoute(
        builder: (_) => VideoMediaViewerScreen(
          file: tempFile,
          title: _resolveMediaViewerTitle('ویدیو'),
          subtitle: _resolveMediaViewerSubtitle(),
          caption: caption.isNotEmpty ? caption : null,
          fileName: file.fileName,
          heroTag: 'media_${widget.message.id}',
          previewBytes: _previewBytes,
          aspectRatio: aspectRatio,
        ),
        visualEffects: widget.state.visualEffects,
      ),
    );
    if (mounted && _bytes != null) {
      unawaited(_initVideoThumb(file, _bytes!));
    }
  }

  Future<void> _saveGenericFile() async {
    final file = widget.message.file;
    if (file == null) return;
    final bytes = _bytes ?? await _download();
    if (bytes == null || !mounted) return;
    final path = await widget.state.files.saveFileToDevice(
      bytes,
      fileName: file.fileName,
      mimeType: file.mimeType,
    );
    if (!mounted) return;
    if (path != null) {
      setState(() => _saved = true);
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _saved = false);
      });
    }
  }

  Size _computeMediaBoxSize(FileMetadata file, {required bool isVideo}) {
    final double rawRatio;
    if (file.width != null && file.height != null && file.width! > 0 && file.height! > 0) {
      rawRatio = file.width! / file.height!;
    } else if (_decodedAspectRatio != null) {
      rawRatio = _decodedAspectRatio!;
    } else {
      rawRatio = isVideo ? (16 / 9) : 0.78;
    }
    final ratio = isVideo ? rawRatio.clamp(0.45, 2.2) : rawRatio.clamp(0.5, 2.0);
    const maxW = 268.0;
    const maxH = 380.0;
    if (ratio < maxW / maxH) {
      return Size((maxH * ratio).roundToDouble(), maxH);
    }
    return Size(maxW, (maxW / ratio).roundToDouble());
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.message.file!;
    final isUploading = widget.message.uploadPhase != null;

    if (file.isImage) {
      return _buildImageBubble(file, isUploading);
    }
    if (file.isVideo) {
      return _buildVideoBubble(file, isUploading);
    }
    if (file.isAudio) {
      return _buildAudioBubble(file, isUploading);
    }
    return _buildGenericFileBubble(file, isUploading);
  }

  Widget _buildImageBubble(FileMetadata file, bool isUploading) {
    final box = _computeMediaBoxSize(file, isVideo: false);
    final radius = widget.borderRadius ?? BorderRadius.circular(14);

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: box.width,
        height: box.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_bytes != null)
              GestureDetector(
                onTap: _openImage,
                child: Hero(
                  tag: 'media_${widget.message.id}',
                  child: Image.memory(_bytes!, fit: BoxFit.cover, gaplessPlayback: true),
                ),
              )
            else if (_previewBytes != null)
              ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: Image.memory(_previewBytes!, fit: BoxFit.cover, gaplessPlayback: true),
              )
            else
              Container(
                color: widget.palette.isDark ? const Color(0xFF1A1C22) : const Color(0xFFE2E8F0),
              ),
            if (_bytes == null || isUploading)
              Center(
                child: _MediaProgressCircle(
                  isUploading: isUploading,
                  isLoading: _loading,
                  failed: _failed,
                  progress: widget.message.uploadProgress,
                  fileSize: file.fileSize,
                  onTap: () {
                    if (isUploading) {
                      widget.state.cancelFileUpload(widget.chatId, widget.message.id);
                    } else {
                      _download();
                    }
                  },
                ),
              ),
            if (widget.mediaOverlayMeta != null)
              Positioned(
                right: 7,
                bottom: 7,
                child: widget.mediaOverlayMeta!,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoBubble(FileMetadata file, bool isUploading) {
    final box = _computeMediaBoxSize(file, isVideo: true);
    final radius = widget.borderRadius ?? BorderRadius.circular(14);
    final ctrl = _thumbVideoCtrl;
    final hasVideoFrame = ctrl != null && ctrl.value.isInitialized;

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: box.width,
        height: box.height,
        child: GestureDetector(
          onTap: (isUploading || _loading)
              ? null
              : (_bytes == null ? _download : _openVideo),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'media_${widget.message.id}',
                child: hasVideoFrame
                    ? FittedBox(
                        fit: BoxFit.cover,
                        clipBehavior: Clip.hardEdge,
                        child: SizedBox(
                          width: ctrl.value.size.width > 0 ? ctrl.value.size.width : box.width,
                          height: ctrl.value.size.height > 0 ? ctrl.value.size.height : box.height,
                          child: VideoPlayer(ctrl),
                        ),
                      )
                    : _previewBytes != null
                        ? ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                            child: Image.memory(_previewBytes!, fit: BoxFit.cover, gaplessPlayback: true),
                          )
                        : Container(
                            color: widget.palette.isDark ? const Color(0xFF14161B) : const Color(0xFFCBD5E1),
                          ),
              ),
              Container(color: Colors.black.withValues(alpha: 0.16)),
              if (file.duration != null && file.duration! > 0)
                Positioned(
                  top: 7,
                  left: 7,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0x78000000),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      formatDurationSec(file.duration!),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontFamily: 'Nunito',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              Center(
                child: isUploading || _loading
                    ? _MediaProgressCircle(
                        isUploading: isUploading,
                        isLoading: _loading,
                        failed: _failed,
                        progress: widget.message.uploadProgress,
                        fileSize: file.fileSize,
                        onTap: () {
                          if (isUploading) {
                            widget.state.cancelFileUpload(widget.chatId, widget.message.id);
                          }
                        },
                      )
                    : Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: Color(0x88000000),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: _bytes == null
                              ? const TgDownloadIcon(size: 22, color: Colors.white)
                              : const TgPlayFilledIcon(size: 24, color: Colors.white),
                        ),
                      ),
              ),
              if (widget.mediaOverlayMeta != null)
                Positioned(
                  right: 7,
                  bottom: 7,
                  child: widget.mediaOverlayMeta!,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAudioBubble(FileMetadata file, bool isUploading) {
    final state = widget.state;
    final isCurrent = state.playingAudioFile?.fileId == file.fileId;
    final isPlaying = isCurrent && state.audioIsPlaying;
    final isAudioLoading = isCurrent && state.audioLoading;
    final rawTitle = (file.title != null && file.title!.trim().isNotEmpty)
        ? file.title!.trim()
        : (_id3Title ?? file.fileName.replaceFirst(RegExp(r'\.[^/.]+$'), ''));
    final artist = (file.artist != null && file.artist!.trim().isNotEmpty)
        ? file.artist!.trim()
        : (_id3Artist ?? '');
    final durStr = file.duration != null && file.duration! > 0
        ? formatDurationSec(file.duration!)
        : formatFileSize(file.fileSize);
    final subtitle = artist.isNotEmpty ? '$durStr • $artist' : durStr;
    final textColor = widget.isMe ? widget.palette.outText : widget.palette.inText;
    final metaColor = widget.isMe ? widget.palette.outTime : widget.palette.inTime;
    final buttonBg = widget.isMe
        ? (widget.palette.isDark ? Colors.white.withValues(alpha: 0.22) : widget.palette.accent)
        : widget.palette.accent;
    final isCached = _bytes != null;

    return SizedBox(
      width: 242,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          NovaTapButton(
            onPressed: isUploading
                ? () => state.cancelFileUpload(widget.chatId, widget.message.id)
                : () => state.playAudioFile(widget.chatId, file),
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: _audioCoverBytes != null
                        ? ClipOval(
                            child: Image.memory(
                              _audioCoverBytes!,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                            ),
                          )
                        : Container(
                            decoration: BoxDecoration(
                              color: buttonBg,
                              shape: BoxShape.circle,
                            ),
                          ),
                  ),
                  if (_audioCoverBytes != null)
                    Positioned.fill(
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0x55000000),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  Center(
                    child: isUploading || isAudioLoading || _loading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              value: isUploading && widget.message.uploadProgress > 0
                                  ? widget.message.uploadProgress / 100.0
                                  : null,
                              color: Colors.white,
                            ),
                          )
                        : (isPlaying
                            ? const TgPauseFilledIcon(size: 20, color: Colors.white)
                            : const TgPlayFilledIcon(size: 20, color: Colors.white)),
                  ),
                  if (!isCached && !isUploading && !_loading)
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          color: widget.isMe ? widget.palette.outBubble : widget.palette.inBubble,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: buttonBg,
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: TgDownloadIcon(size: 9, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  rawTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: isLtrText(rawTitle) ? TextDirection.ltr : TextDirection.rtl,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                if (isCurrent) ...[
                  Builder(
                    builder: (context) {
                      final totalMs = (state.audioDuration.inMilliseconds > 0
                              ? state.audioDuration.inMilliseconds
                              : ((file.duration ?? 1.0) * 1000).round())
                          .clamp(1, 86400000);
                      final posMs = state.audioPosition.inMilliseconds.clamp(0, totalMs);
                      final barColor = widget.palette.isDark && widget.isMe
                          ? Colors.white
                          : widget.palette.accent;
                      return _TelegramAudioSeekBar(
                        ratio: posMs / totalMs,
                        activeColor: barColor,
                        trackColor: metaColor.withValues(alpha: 0.35),
                        onSeekRatio: (r) =>
                            state.seekAudio(Duration(milliseconds: (r * totalMs).round())),
                      );
                    },
                  ),
                  const SizedBox(height: 1),
                ],
                Text(
                  isCurrent
                      ? '${formatDurationSec(state.audioPosition.inSeconds.toDouble())} / $subtitle'
                      : subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: metaColor,
                    fontSize: 11.5,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGenericFileBubble(FileMetadata file, bool isUploading) {
    final ext = file.fileName.contains('.') ? file.fileName.split('.').last : 'file';
    final shortExt = ext.length > 4 ? ext.substring(0, 4) : ext;
    final extColor = _fileExtensionColor(shortExt.toUpperCase(), widget.palette.accent);
    final textColor = widget.isMe ? widget.palette.outText : widget.palette.inText;
    final metaColor = widget.isMe ? widget.palette.outTime : widget.palette.inTime;

    return NovaTapButton(
      onPressed: isUploading
          ? () => widget.state.cancelFileUpload(widget.chatId, widget.message.id)
          : _saveGenericFile,
      minScale: 0.98,
      child: SizedBox(
        width: 236,
        child: Row(
          children: [
            SizedBox(
              width: 40,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _TelegramDocFileIcon(color: extColor),
                  if (isUploading || _loading)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.0,
                        value: isUploading && widget.message.uploadProgress > 0
                            ? widget.message.uploadProgress / 100.0
                            : null,
                        color: Colors.white,
                      ),
                    )
                  else if (_saved)
                    const TgCheckIcon(size: 18, color: Colors.white)
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        shortExt.toLowerCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Nunito',
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    file.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: isLtrText(file.fileName) ? TextDirection.ltr : TextDirection.rtl,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _saved
                        ? 'ذخیره شد • ${formatFileSize(file.fileSize)}'
                        : (isUploading
                            ? '${toPersianDigits(widget.message.uploadProgress)}٪ • ${formatFileSize(file.fileSize)}'
                            : formatFileSize(file.fileSize)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      color: metaColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (!isUploading && !_loading && _bytes == null)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: TgDownloadIcon(size: 18, color: metaColor),
              ),
          ],
        ),
      ),
    );
  }

  Color _fileExtensionColor(String ext, Color fallback) {
    switch (ext) {
      case 'PDF':
        return const Color(0xFFDC2626);
      case 'ZIP':
      case 'RAR':
      case '7Z':
        return const Color(0xFFD97706);
      case 'DOC':
      case 'DOCX':
        return const Color(0xFF2563EB);
      case 'TXT':
        return const Color(0xFF3898EC);
      case 'XLS':
      case 'XLSX':
      case 'CSV':
        return const Color(0xFF16A34A);
      case 'APK':
        return const Color(0xFF059669);
      default:
        return fallback;
    }
  }
}

class _TelegramAudioSeekBar extends StatelessWidget {
  final double ratio;
  final Color activeColor;
  final Color trackColor;
  final ValueChanged<double> onSeekRatio;

  const _TelegramAudioSeekBar({
    required this.ratio,
    required this.activeColor,
    required this.trackColor,
    required this.onSeekRatio,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (details) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null || box.size.width <= 0) return;
        onSeekRatio((details.localPosition.dx / box.size.width).clamp(0.0, 1.0));
      },
      onTapDown: (details) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null || box.size.width <= 0) return;
        onSeekRatio((details.localPosition.dx / box.size.width).clamp(0.0, 1.0));
      },
      child: SizedBox(
        height: 16,
        width: double.infinity,
        child: CustomPaint(
          painter: _TelegramAudioSeekPainter(
            ratio: ratio.clamp(0.0, 1.0),
            activeColor: activeColor,
            trackColor: trackColor,
          ),
        ),
      ),
    );
  }
}

class _TelegramAudioSeekPainter extends CustomPainter {
  final double ratio;
  final Color activeColor;
  final Color trackColor;

  const _TelegramAudioSeekPainter({
    required this.ratio,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2.0;
    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final activePaint = Paint()
      ..color = activeColor
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, cy), Offset(size.width, cy), trackPaint);
    final x = size.width * ratio;
    canvas.drawLine(Offset(0, cy), Offset(x, cy), activePaint);
    canvas.drawCircle(
      Offset(x.clamp(4.0, size.width - 4.0), cy),
      4.5,
      Paint()..color = activeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _TelegramAudioSeekPainter old) =>
      old.ratio != ratio || old.activeColor != activeColor || old.trackColor != trackColor;
}

class _TelegramDocFileIcon extends StatelessWidget {
  final Color color;

  const _TelegramDocFileIcon({required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(40, 44),
      painter: _TelegramDocFilePainter(color),
    );
  }
}

class _TelegramDocFilePainter extends CustomPainter {
  final Color color;

  const _TelegramDocFilePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const fold = 11.0;
    const r = 6.0;

    final bodyPath = Path()
      ..moveTo(r, 0)
      ..lineTo(w - fold, 0)
      ..lineTo(w, fold)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..close();

    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    final foldPath = Path()
      ..moveTo(w - fold, 0)
      ..lineTo(w - fold, fold - 2)
      ..arcToPoint(Offset(w - fold + 2, fold), radius: const Radius.circular(2), clockwise: false)
      ..lineTo(w, fold)
      ..close();

    canvas.drawPath(
      foldPath,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.24)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _TelegramDocFilePainter old) => old.color != color;
}

class _MediaProgressCircle extends StatelessWidget {
  final bool isUploading;
  final bool isLoading;
  final bool failed;
  final int progress;
  final int fileSize;
  final VoidCallback onTap;

  const _MediaProgressCircle({
    required this.isUploading,
    required this.isLoading,
    required this.failed,
    required this.progress,
    required this.fileSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NovaTapButton(
      onPressed: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        width: 50,
        height: 50,
        decoration: const BoxDecoration(
          color: Color(0x88000000),
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (isUploading || isLoading)
              SizedBox(
                width: 42,
                height: 42,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  value: isUploading && progress > 0 ? progress / 100.0 : null,
                  color: Colors.white,
                ),
              ),
            if (isUploading)
              const TgCloseIcon(size: 26, color: Colors.white)
            else if (isLoading)
              const SizedBox.shrink()
            else
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const TgDownloadIcon(size: 20, color: Colors.white),
                  if (fileSize > 0)
                    Text(
                      formatFileSize(fileSize),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class TelegramTicTacToeCard extends StatefulWidget {
  final ChatMessage message;
  final String chatId;
  final bool isMe;
  final AppState state;
  final ChatBubblePalette palette;

  const TelegramTicTacToeCard({
    super.key,
    required this.message,
    required this.chatId,
    required this.isMe,
    required this.state,
    required this.palette,
  });

  @override
  State<TelegramTicTacToeCard> createState() => _TelegramTicTacToeCardState();
}

class _TelegramTicTacToeCardState extends State<TelegramTicTacToeCard> {
  bool _submitting = false;

  Future<void> _playMove(int index) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.state.api.post(
        '/tictactoe/games/${Uri.encodeComponent(widget.message.id)}/move',
        body: {'index': index},
      );
    } catch (_) {
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.message.ticTacToe!;
    final myId = widget.state.currentUser?.chatId ?? '';
    final isX = game.playerX == myId;
    final isO = game.playerO == myId;
    final canJoinAsO = game.playerO == null && !isX && game.status == 'playing';
    final isMyTurn = game.status == 'playing' &&
        ((game.turn == 'X' && isX) || (game.turn == 'O' && (isO || canJoinAsO)));
    final winSet = game.winLine?.toSet() ?? const <int>{};
    final textColor = widget.isMe ? widget.palette.outText : widget.palette.inText;
    final cellBg = widget.palette.isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.06);
    final xColor = widget.palette.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
    final oColor = widget.palette.isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7);

    String statusText;
    if (game.status == 'finished') {
      if (game.winner == 'draw') {
        statusText = 'مساوی!';
      } else if (game.winner == 'X') {
        statusText = 'برنده: ${game.playerXName.isNotEmpty ? game.playerXName : 'X'}';
      } else {
        statusText = 'برنده: ${(game.playerOName?.isNotEmpty == true) ? game.playerOName! : 'O'}';
      }
    } else if (canJoinAsO) {
      statusText = 'برای شروع یک خانه انتخاب کنید (O)';
    } else {
      statusText = isMyTurn ? 'نوبت شما (${game.turn})' : 'نوبت حریف (${game.turn})';
    }

    return SizedBox(
      width: 210,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  '⭕ بازی دوز',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: cellBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    game.status == 'finished' ? 'پایان' : 'در حال بازی',
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.85),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var r = 0; r < 3; r++) ...[
              if (r > 0) const SizedBox(height: 6),
              Row(
                children: [
                  for (var c = 0; c < 3; c++) ...[
                    if (c > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final i = r * 3 + c;
                          final val = i < game.board.length ? game.board[i] : '';
                          final isWin = winSet.contains(i);
                          final canTap = val.isEmpty && isMyTurn && !_submitting;
                          return SizedBox(
                            height: 62,
                            child: NovaTapButton(
                              onPressed: canTap ? () => _playMove(i) : null,
                              borderRadius: BorderRadius.circular(10),
                              color: isWin ? const Color(0x4422C55E) : cellBg,
                              child: Center(
                                child: Text(
                                  val,
                                  style: TextStyle(
                                    color: val == 'X' ? xColor : oColor,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              statusText,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textColor.withValues(alpha: 0.85),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TelegramChessInviteCard extends StatefulWidget {
  final ChessInvite invite;
  final bool isMe;
  final AppState state;
  final ChatBubblePalette palette;
  final void Function(String gameId)? onOpenChessGame;

  const TelegramChessInviteCard({
    super.key,
    required this.invite,
    required this.isMe,
    required this.state,
    required this.palette,
    this.onOpenChessGame,
  });

  @override
  State<TelegramChessInviteCard> createState() => _TelegramChessInviteCardState();
}

class _TelegramChessInviteCardState extends State<TelegramChessInviteCard> {
  static final Map<String, Map<String, dynamic>> _cache = {};
  Map<String, dynamic>? _game;
  bool _loading = false;
  bool _acting = false;

  @override
  void initState() {
    super.initState();
    _game = _cache[widget.invite.gameId];
    if (_game == null) {
      unawaited(_fetchGame());
    }
  }

  Future<void> _fetchGame() async {
    if (_loading) return;
    _loading = true;
    try {
      final res =
          await widget.state.api.get('/chess/games/${Uri.encodeComponent(widget.invite.gameId)}');
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        _cache[widget.invite.gameId] = map;
        if (mounted) setState(() => _game = map);
      }
    } catch (_) {
    } finally {
      _loading = false;
    }
  }

  String _timeControlLabel(String tc) {
    if (tc == 'unlimited' || tc == '0+0') return 'بدون زمان';
    if (tc.startsWith('1+') || tc.startsWith('2+')) return 'بولت ($tc)';
    if (tc.startsWith('3+') || tc.startsWith('5+')) return 'بلیتز ($tc)';
    if (tc.startsWith('10+') || tc.startsWith('15+')) return 'رپید ($tc)';
    return 'کلاسیک ($tc)';
  }

  String _playerId(String color) {
    final players = _game?['players'];
    if (players is Map && players[color] != null) {
      return players[color].toString();
    }
    if (color == 'white') {
      return (_game?['whitePlayerId'] ?? _game?['whiteId'] ?? '').toString();
    }
    return (_game?['blackPlayerId'] ?? _game?['blackId'] ?? '').toString();
  }

  String _playerName(String color, String fallback) {
    final id = _playerId(color);
    final pInfo = _game?['playerInfo'];
    if (id.isNotEmpty && pInfo is Map && pInfo[id] is Map) {
      final name = (pInfo[id]['name'] ?? '').toString().trim();
      if (name.isNotEmpty) return name;
    }
    final direct = (_game?['${color}Name'] ?? '').toString().trim();
    return direct.isNotEmpty ? direct : fallback;
  }

  Future<void> _handleAction() async {
    if (_acting) return;
    final status = (_game?['status'] ?? 'waiting').toString();
    final whiteId = _playerId('white');
    final blackId = _playerId('black');
    final myId = widget.state.currentUser?.chatId ?? '';
    final alreadyIn = myId.isNotEmpty && (myId == whiteId || myId == blackId);

    if (status == 'waiting' && !alreadyIn) {
      setState(() => _acting = true);
      try {
        await widget.state.api
            .post('/chess/games/${Uri.encodeComponent(widget.invite.gameId)}/accept');
        await _fetchGame();
      } catch (_) {
      } finally {
        if (mounted) setState(() => _acting = false);
      }
    }

    if (widget.onOpenChessGame != null) {
      widget.onOpenChessGame!(widget.invite.gameId);
    } else {
      widget.state.openChessGame(widget.invite.gameId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textColor = widget.isMe ? widget.palette.outText : widget.palette.inText;
    final metaColor = widget.isMe ? widget.palette.outTime : widget.palette.inTime;
    final status = (_game?['status'] ?? 'waiting').toString();
    final whiteName = _playerName('white', 'سفید');
    final blackName = _playerName('black', 'سیاه');
    final myId = widget.state.currentUser?.chatId ?? '';
    final whiteId = _playerId('white');
    final blackId = _playerId('black');
    final alreadyIn = myId.isNotEmpty && (myId == whiteId || myId == blackId);

    final title = widget.invite.shared
        ? 'نتیجه بازی شطرنج'
        : (status == 'waiting' ? 'دعوت به بازی شطرنج' : 'بازی شطرنج');
    final btnLabel = status == 'waiting' && !alreadyIn
        ? 'قبول دعوت و شروع'
        : (status == 'finished' ? 'مشاهده بازی' : 'ورود به بازی');

    return SizedBox(
      width: 236,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  '♟️ $title',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  _timeControlLabel(widget.invite.timeControl),
                  style: TextStyle(
                    color: metaColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (_game != null) ...[
              const SizedBox(height: 6),
              Text(
                '⬜ $whiteName   •   ⬛ $blackName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.85),
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 8),
            NovaTapButton(
              onPressed: _handleAction,
              color: widget.isMe && widget.palette.isDark
                  ? Colors.white.withValues(alpha: 0.2)
                  : widget.palette.accent,
              borderRadius: BorderRadius.circular(12),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: _acting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        btnLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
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

class TelegramAiForwardedSection extends StatefulWidget {
  final ChatMessage message;
  final bool isMe;
  final ChatBubblePalette palette;

  const TelegramAiForwardedSection({
    super.key,
    required this.message,
    required this.isMe,
    required this.palette,
  });

  @override
  State<TelegramAiForwardedSection> createState() => _TelegramAiForwardedSectionState();
}

class _TelegramAiForwardedSectionState extends State<TelegramAiForwardedSection> {
  bool _showReasoning = false;
  bool _showSources = false;

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final hasReasoning = (msg.reasoningContent ?? '').trim().isNotEmpty;
    final hasSources = msg.searchSources.isNotEmpty;
    if (!hasReasoning && !hasSources) return const SizedBox.shrink();

    final textColor = widget.isMe ? widget.palette.outText : widget.palette.inText;
    final metaColor = widget.isMe ? widget.palette.outTime : widget.palette.inTime;
    final cardBg = widget.palette.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasReasoning) ...[
            NovaTapButton(
              onPressed: () => setState(() => _showReasoning = !_showReasoning),
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  Text(
                    msg.reasoningDurationSec != null
                        ? 'روند استدلال (${toPersianDigits(msg.reasoningDurationSec!.toStringAsFixed(1))} ثانیه)'
                        : 'روند استدلال',
                    style: TextStyle(
                      color: metaColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _showReasoning ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    size: 16,
                    color: metaColor,
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: MotionCurves.fast,
              child: _showReasoning
                  ? Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 4),
                      child: Text(
                        msg.reasoningContent!.trim(),
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.78),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
          if (hasSources) ...[
            const SizedBox(height: 4),
            NovaTapButton(
              onPressed: () => setState(() => _showSources = !_showSources),
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  Text(
                    'جستجو در وب • ${toPersianDigits(msg.searchSources.length)} منبع',
                    style: TextStyle(
                      color: metaColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _showSources ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    size: 16,
                    color: metaColor,
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: MotionCurves.fast,
              child: _showSources
                  ? Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final s in msg.searchSources)
                            NovaTapButton(
                              onPressed: () {
                                final uri = Uri.tryParse(s.url);
                                if (uri != null) {
                                  launchUrl(uri, mode: LaunchMode.externalApplication);
                                }
                              },
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              borderRadius: BorderRadius.circular(8),
                              child: Text(
                                '${s.domain}: ${s.title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: widget.palette.accent,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }
}
