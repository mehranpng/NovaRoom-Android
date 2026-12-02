import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../utils/emoji_data.dart';
import 'emoji_pack.dart';

class EmojiDrawableInfo {
  final int page;
  final int page2;

  const EmojiDrawableInfo(this.page, this.page2);

  int get key => page * 4096 + page2;
}

class EmojiRange {
  final int start;
  final int end;
  final String code;

  const EmojiRange(this.start, this.end, this.code);
}

class EmojiService extends ChangeNotifier {
  static final EmojiService instance = EmojiService._();

  final Map<String, EmojiDrawableInfo> _rects = <String, EmojiDrawableInfo>{};
  final Map<int, ui.Image> _cache = <int, ui.Image>{};
  final Set<int> _loading = <int>{};
  EmojiPack? _pack;
  Future<void>? _initFuture;
  bool _notifyScheduled = false;

  EmojiService._() {
    for (var j = 0; j < emojiDataPages.length; j++) {
      final page = emojiDataPages[j];
      for (var i = 0; i < page.length; i++) {
        _rects[page[i]] = EmojiDrawableInfo(j, i);
      }
    }
  }

  bool get isReady => _pack != null;

  Future<void> init() {
    return _initFuture ??= _loadPack();
  }

  Future<void> _loadPack() async {
    try {
      _pack = await EmojiPack.loadAsset();
      notifyListeners();
    } catch (_) {
      _initFuture = null;
    }
  }

  void setPackForTest(EmojiPack pack) {
    _pack = pack;
    _initFuture = Future<void>.value();
    notifyListeners();
  }

  bool endsWithRightArrow(String code) {
    return code.length > 2 &&
        code.codeUnitAt(code.length - 2) == 0x200D &&
        code.codeUnitAt(code.length - 1) == 0x27A1;
  }

  EmojiDrawableInfo? getDrawableInfo(String code) {
    var lookup = code;
    if (endsWithRightArrow(lookup)) {
      lookup = lookup.substring(0, lookup.length - 2);
    }
    var info = _rects[lookup];
    if (info == null) {
      final alias = emojiAliasMap[lookup];
      if (alias != null) {
        info = _rects[alias];
      }
    }
    return info;
  }

  ui.Image? getCachedImage(EmojiDrawableInfo info) => _cache[info.key];

  void requestEmoji(EmojiDrawableInfo info) {
    final pack = _pack;
    if (pack == null) return;
    final key = info.key;
    if (_cache.containsKey(key) || _loading.contains(key)) return;
    _loading.add(key);
    pack.getEmoji(info.page, info.page2).then((image) {
      _loading.remove(key);
      if (image != null) {
        _cache[key] = image;
        _scheduleNotify();
      }
    }).catchError((_) {
      _loading.remove(key);
    });
  }

  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      notifyListeners();
    });
  }

  List<EmojiRange> parseEmojis(String cs) {
    final emojis = <EmojiRange>[];
    final length = cs.length;
    if (length == 0) return emojis;

    var buf = 0;
    var startIndex = -1;
    var startLength = 0;
    var previousGoodIndex = 0;
    final emojiCode = StringBuffer();
    var doneEmoji = false;
    var resetStartIndex = false;

    for (var i = 0; i < length; i++) {
      var c = cs.codeUnitAt(i);
      if ((c >= 0xD83C && c <= 0xD83E) ||
          (buf != 0 &&
              (buf & 0xFFFFFFFF00000000) == 0 &&
              (buf & 0xFFFF) == 0xD83C &&
              (c >= 0xDDE6 && c <= 0xDDFF))) {
        if (startIndex == -1) {
          startIndex = i;
        } else if (resetStartIndex) {
          startIndex = i;
          startLength = 0;
          resetStartIndex = false;
        }
        emojiCode.writeCharCode(c);
        startLength++;
        buf = ((buf << 16) | c) & 0xFFFFFFFFFFFFFFFF;
      } else if ((emojiCode.length > 0 &&
              (c == 0x2640 || c == 0x2642 || c == 0x2695)) ||
          (buf > 0 && (c & 0xF000) == 0xD000)) {
        emojiCode.writeCharCode(c);
        startLength++;
        buf = 0;
        doneEmoji = true;
      } else if (c == 0x20E3) {
        if (i > 0) {
          final c2 = cs.codeUnitAt(previousGoodIndex);
          if ((c2 >= 0x30 && c2 <= 0x39) || c2 == 0x23 || c2 == 0x2A) {
            startIndex = previousGoodIndex;
            startLength = i - previousGoodIndex + 1;
            emojiCode.writeCharCode(c2);
            emojiCode.writeCharCode(c);
            doneEmoji = true;
            resetStartIndex = false;
          }
        }
      } else if ((c == 0x00A9 ||
              c == 0x00AE ||
              (c >= 0x203C && c <= 0x3299)) &&
          emojiDataChars.contains(c)) {
        if (startIndex == -1) {
          startIndex = i;
        } else if (resetStartIndex) {
          startIndex = i;
          startLength = 0;
          resetStartIndex = false;
        }
        startLength++;
        emojiCode.writeCharCode(c);
        doneEmoji = true;
      } else if (startIndex != -1) {
        emojiCode.clear();
        startIndex = -1;
        startLength = 0;
        doneEmoji = false;
        resetStartIndex = false;
      }

      if (doneEmoji && i + 2 < length) {
        var next = cs.codeUnitAt(i + 1);
        if (next == 0xD83C) {
          next = cs.codeUnitAt(i + 2);
          if (next >= 0xDFFB && next <= 0xDFFF) {
            emojiCode.write(cs.substring(i + 1, i + 3));
            startLength += 2;
            i += 2;
          }
        } else if (emojiCode.length >= 2) {
          final codeStr = emojiCode.toString();
          if (codeStr.codeUnitAt(0) == 0xD83C &&
              codeStr.codeUnitAt(1) == 0xDFF4 &&
              next == 0xDB40) {
            i++;
            while (true) {
              if (i < length) {
                emojiCode.writeCharCode(cs.codeUnitAt(i));
              }
              if (i + 1 < length) {
                emojiCode.writeCharCode(cs.codeUnitAt(i + 1));
              }
              startLength += 2;
              i += 2;
              if (i >= length || cs.codeUnitAt(i) != 0xDB40) {
                i--;
                break;
              }
            }
          }
        }
      }

      previousGoodIndex = i;
      final prevCh = c;
      for (var a = 0; a < 3; a++) {
        if (i + 1 < length) {
          c = cs.codeUnitAt(i + 1);
          if (a == 1) {
            if (c == 0x200D && emojiCode.length > 0) {
              emojiCode.writeCharCode(c);
              i++;
              startLength++;
              doneEmoji = false;
            }
          } else if (prevCh == 0x2A ||
              prevCh == 0x23 ||
              (prevCh >= 0x30 && prevCh <= 0x39)) {
            if (c >= 0xFE00 && c <= 0xFE0F) {
              startIndex = previousGoodIndex;
              resetStartIndex = true;
              i++;
              startLength++;
              if (!doneEmoji) {
                doneEmoji = i + 1 >= length;
              }
            }
          } else if (startIndex != -1) {
            if (c >= 0xFE00 && c <= 0xFE0F) {
              i++;
              startLength++;
              if (!doneEmoji) {
                doneEmoji = i + 1 >= length;
              }
            }
          }
        }
      }

      if (doneEmoji && i + 2 < length && cs.codeUnitAt(i + 1) == 0xD83C) {
        final next = cs.codeUnitAt(i + 2);
        if (next >= 0xDFFB && next <= 0xDFFF) {
          emojiCode.write(cs.substring(i + 1, i + 3));
          startLength += 2;
          i += 2;
        }
      }

      if (doneEmoji) {
        if (startIndex >= 0 && startIndex + startLength <= length) {
          emojis.add(
            EmojiRange(startIndex, startIndex + startLength, emojiCode.toString()),
          );
        }
        startLength = 0;
        startIndex = -1;
        emojiCode.clear();
        doneEmoji = false;
        resetStartIndex = false;
      }
    }

    return emojis;
  }
}
