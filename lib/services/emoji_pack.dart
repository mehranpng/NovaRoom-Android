import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

class EmojiPack {
  static const String defaultAssetName = 'assets/emoji/emoji.pack';
  static const int _noMask = 0xFFFF;
  static const int _headerSize = 32;
  static const int _entrySize = 20;
  static const int _side = 64;
  static const int _pixelsCount = _side * _side;
  static const int _rootCacheSize = 8;

  static const int _codecDeflate = 0;
  static const int _codecIndexWebp = 1;
  static const int _codecRgbaWebp = 2;
  static const int _codecFullImage = 3;
  static const int _codecMapReference = 4;

  final Uint8List _bytes;
  final ByteData _data;
  final int count;
  final int emojiCount;
  final ZLibDecoder _inflater = ZLibDecoder(raw: true);

  final Uint8List _indices = Uint8List(_pixelsCount);
  final Uint8List _paletteBytes = Uint8List(1024);
  final Uint8List _paletteRgba = Uint8List(256 * 4);
  final Uint8List _emojiRgba = Uint8List(_pixelsCount * 4);
  final Uint8List _maskRgba = Uint8List(_pixelsCount * 4);
  final List<int> _rootIds = List<int>.filled(_rootCacheSize, -1);
  final List<int> _rootAges = List<int>.filled(_rootCacheSize, 0);
  final List<Uint8List?> _rootMaps = List<Uint8List?>.filled(_rootCacheSize, null);
  int _age = 0;
  Future<void> _mutex = Future<void>.value();

  EmojiPack._(this._bytes, this._data, this.count, this.emojiCount) {
    _validateMetadata();
  }

  static Future<EmojiPack> loadAsset([String path = defaultAssetName]) async {
    final byteData = await rootBundle.load(path);
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    return EmojiPack.fromBytes(bytes);
  }

  factory EmojiPack.fromBytes(Uint8List bytes) {
    if (bytes.lengthInBytes < _headerSize) {
      throw StateError('Invalid emoji pack length: ${bytes.lengthInBytes}');
    }
    final data = ByteData.sublistView(bytes);
    final magic = data.getUint32(0, Endian.little);
    final version = data.getUint16(4, Endian.little);
    final entrySize = data.getUint16(6, Endian.little);
    final width = data.getUint32(8, Endian.little);
    final height = data.getUint32(12, Endian.little);
    final count = data.getUint32(16, Endian.little);
    final emojiCount = data.getUint32(20, Endian.little);
    final fileSize = data.getUint32(24, Endian.little);
    final reserved = data.getUint32(28, Endian.little);

    if (magic != 0x334B5045 ||
        (version != 2 && version != 3) ||
        entrySize != _entrySize ||
        width != _side ||
        height != _side ||
        fileSize != bytes.lengthInBytes ||
        reserved != 0) {
      throw StateError('Unsupported or damaged EPK3 header');
    }
    if (count < 1 ||
        count > 65535 ||
        emojiCount > count ||
        _headerSize + count * _entrySize > bytes.lengthInBytes) {
      throw StateError('Invalid EPK3 record count');
    }
    return EmojiPack._(bytes, data, count, emojiCount);
  }

  int _u16(int offset) => _data.getUint16(offset, Endian.little);
  int _u32(int offset) => _data.getUint32(offset, Endian.little);
  int _u8(int offset) => _bytes[offset];
  static int _entry(int record) => _headerSize + record * _entrySize;

  int _find(int key, int first, int end) {
    var low = first;
    var high = end - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final value = _u16(_entry(mid));
      if (value < key) {
        low = mid + 1;
      } else if (value > key) {
        high = mid - 1;
      } else {
        return mid;
      }
    }
    return -1;
  }

  int _findEmoji(int x, int y) {
    if (x < 0 || x > 15 || y < 0 || y >= 4096) return -1;
    return _find(x * 4096 + y, 0, emojiCount);
  }

  void _validateMetadata() {
    final dataStart = _headerSize + count * _entrySize;
    for (var i = 0; i < count; i++) {
      final e = _entry(i);
      if (i != 0 && i != emojiCount && _u16(e) <= _u16(e - _entrySize)) {
        throw StateError('Unsorted EPK3 IDs');
      }
      final mask = _u16(e + 2);
      if ((i >= emojiCount && mask != _noMask) ||
          (i < emojiCount &&
              mask != _noMask &&
              _find(mask, emojiCount, count) < 0)) {
        throw StateError('Invalid mask reference at record $i');
      }
      final offset = _u32(e + 4);
      final length = _u16(e + 8);
      final a = _u16(e + 10);
      final b = _u16(e + 12);
      final colors = _u16(e + 14);
      final codec = _u8(e + 16);
      final prediction = _u8(e + 17);
      final channels = _u8(e + 18) & 127;
      if (offset < dataStart ||
          length == 0 ||
          offset + length > _bytes.lengthInBytes ||
          codec > _codecMapReference ||
          prediction > 6) {
        throw StateError('Invalid EPK3 record $i');
      }
      if (codec == _codecRgbaWebp || codec == _codecFullImage) {
        if (colors != 0 ||
            _u8(e + 18) != 0 ||
            prediction != 0 ||
            (_u8(e + 19) & 127) != 0 ||
            a != _noMask ||
            b != _noMask) {
          throw StateError('Invalid full image record $i');
        }
        continue;
      }
      final pLen = _paletteLength(e);
      if (colors < 1 ||
          colors > 256 ||
          channels == 2 ||
          channels > 4 ||
          (channels == 0 && colors != 256) ||
          (codec == _codecMapReference ? pLen != length : pLen >= length) ||
          (channels == 0 &&
              ((_u8(e + 19) & 1) != 0 || (_u8(e + 18) & 128) != 0))) {
        throw StateError('Invalid palette at record $i');
      }
      if ((codec == _codecMapReference) != (prediction == 4)) {
        throw StateError('Invalid map reference encoding');
      }
      if (codec == _codecMapReference &&
          (a >= count || colors != _u16(_entry(a) + 14))) {
        throw StateError('Map reference palette size mismatch');
      }
      if (prediction == 0) {
        if (a != _noMask || b != _noMask) {
          throw StateError('Unexpected root reference');
        }
      } else {
        _validateRoot(a, i);
        if (prediction == 3 || prediction == 5 || prediction == 6) {
          _validateRoot(b, i);
        } else if (b != _noMask) {
          throw StateError('Unexpected second root');
        }
      }
    }
  }

  void _validateRoot(int root, int child) {
    if (root >= count || root == child) {
      throw StateError('Invalid root reference');
    }
    final e = _entry(root);
    if (_u8(e + 16) > _codecIndexWebp ||
        _u8(e + 17) != 0 ||
        _u16(e + 10) != _noMask ||
        _u16(e + 12) != _noMask) {
      throw StateError('EPK3 dependency chains are forbidden');
    }
  }

  Future<ui.Image?> getEmoji(int x, int y) {
    final completer = Completer<ui.Image?>();
    _mutex = _mutex.then((_) async {
      try {
        completer.complete(await _getEmojiUnlocked(x, y));
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<ui.Image?> _getEmojiUnlocked(int x, int y) async {
    final record = _findEmoji(x, y);
    if (record < 0) return null;
    final maskId = _u16(_entry(record) + 2);
    if (maskId == _noMask) return _decode(record);
    await _decodePixels(record, _emojiRgba);
    await _decodePixels(_find(maskId, emojiCount, count), _maskRgba);
    for (var i = 0; i < _pixelsCount; i++) {
      final base = i * 4;
      final alpha = (_emojiRgba[base + 3] * _maskRgba[base + 2] + 127) ~/ 255;
      _emojiRgba[base + 3] = alpha;
    }
    return _imageFromRgba(_emojiRgba);
  }

  Future<void> clearCache() {
    final completer = Completer<void>();
    _mutex = _mutex.then((_) {
      _rootIds.fillRange(0, _rootCacheSize, -1);
      _rootMaps.fillRange(0, _rootCacheSize, null);
      _rootAges.fillRange(0, _rootCacheSize, 0);
      _age = 0;
      completer.complete();
    });
    return completer.future;
  }

  Future<ui.Image> _decode(int record) async {
    final e = _entry(record);
    final offset = _u32(e + 4);
    final length = _u16(e + 8);
    final codec = _u8(e + 16);
    if (codec == _codecRgbaWebp || codec == _codecFullImage) {
      return codec == _codecRgbaWebp
          ? _decodeWebpImage(offset, length)
          : _decodeEncodedImage(_bytes.sublist(offset, offset + length));
    }
    await _decodePixels(record, _emojiRgba);
    return _imageFromRgba(_emojiRgba);
  }

  Future<void> _decodePixels(int record, Uint8List output) async {
    final e = _entry(record);
    final offset = _u32(e + 4);
    final length = _u16(e + 8);
    final codec = _u8(e + 16);
    if (codec == _codecRgbaWebp || codec == _codecFullImage) {
      final image = codec == _codecRgbaWebp
          ? await _decodeWebpImage(offset, length)
          : await _decodeEncodedImage(_bytes.sublist(offset, offset + length));
      try {
        final bd = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        if (bd == null) {
          throw StateError('Damaged emoji.pack: failed to read RGBA pixels');
        }
        output.setAll(0, bd.buffer.asUint8List(bd.offsetInBytes, _pixelsCount * 4));
      } finally {
        image.dispose();
      }
      return;
    }

    await _decodeIndices(record, _indices);
    final colors = _u16(e + 14);
    final channels = _u8(e + 18) & 127;
    final components = colors * channels;
    final compressedPalette = (_u8(e + 18) & 128) != 0;
    final sevenBit = (_u8(e + 19) & 1) != 0;
    List<int>? inflatedPalette;
    if (compressedPalette) {
      final compressedLength = _paletteLength(e) - 2;
      final expected = sevenBit ? (components * 7 + 7) ~/ 8 : components;
      inflatedPalette = _inflate(offset + 2, compressedLength, expected);
    }
    if (sevenBit) {
      for (var i = 0; i < components; i++) {
        final bit = i * 7;
        final shift = bit & 7;
        final pos = bit >> 3;
        var v = (compressedPalette ? inflatedPalette![pos] : _u8(offset + pos)) >>
            shift;
        if (shift > 1) {
          v |= (compressedPalette
                  ? inflatedPalette![pos + 1]
                  : _u8(offset + pos + 1)) <<
              (8 - shift);
        }
        v &= 127;
        _paletteBytes[i] = ((v << 1) | (v >> 6)) & 0xFF;
      }
    } else {
      if (compressedPalette) {
        for (var i = 0; i < components; i++) {
          _paletteBytes[i] = inflatedPalette![i];
        }
      } else {
        for (var i = 0; i < components; i++) {
          _paletteBytes[i] = _bytes[offset + i];
        }
      }
    }

    var cursor = 0;
    for (var i = 0; i < colors; i++) {
      final pBase = i * 4;
      if (channels == 0) {
        _paletteRgba[pBase] = i;
        _paletteRgba[pBase + 1] = i;
        _paletteRgba[pBase + 2] = i;
        _paletteRgba[pBase + 3] = 255;
      } else if (channels == 1) {
        final v = _paletteBytes[cursor++];
        _paletteRgba[pBase] = v;
        _paletteRgba[pBase + 1] = v;
        _paletteRgba[pBase + 2] = v;
        _paletteRgba[pBase + 3] = 255;
      } else {
        _paletteRgba[pBase] = _paletteBytes[cursor++];
        _paletteRgba[pBase + 1] = _paletteBytes[cursor++];
        _paletteRgba[pBase + 2] = _paletteBytes[cursor++];
        _paletteRgba[pBase + 3] = channels == 4 ? _paletteBytes[cursor++] : 255;
      }
    }

    for (var i = 0; i < _pixelsCount; i++) {
      final index = _indices[i];
      if (index >= colors) {
        throw StateError('Damaged emoji.pack: Palette index out of range');
      }
      final pBase = index * 4;
      final oBase = i * 4;
      output[oBase] = _paletteRgba[pBase];
      output[oBase + 1] = _paletteRgba[pBase + 1];
      output[oBase + 2] = _paletteRgba[pBase + 2];
      output[oBase + 3] = _paletteRgba[pBase + 3];
    }
  }

  Future<Uint8List> _rootMap(int record) async {
    var slot = 0;
    for (var i = 0; i < _rootCacheSize; i++) {
      if (_rootIds[i] == record) {
        _rootAges[i] = ++_age;
        return _rootMaps[i]!;
      }
      if (_rootAges[i] < _rootAges[slot]) slot = i;
    }
    _rootMaps[slot] ??= Uint8List(_pixelsCount);
    _rootIds[slot] = -1;
    await _decodeIndices(record, _rootMaps[slot]!);
    _rootIds[slot] = record;
    _rootAges[slot] = ++_age;
    return _rootMaps[slot]!;
  }

  Future<void> _decodeIndices(int record, Uint8List result) async {
    final e = _entry(record);
    final prediction = _u8(e + 17);
    Uint8List? a;
    Uint8List? b;
    var aColors = 0;
    var bColors = 0;
    if (prediction != 0) {
      final aId = _u16(e + 10);
      a = await _rootMap(aId);
      aColors = _u16(_entry(aId) + 14);
      if (prediction == 3 || prediction == 5 || prediction == 6) {
        final bId = _u16(e + 12);
        b = await _rootMap(bId);
        bColors = _u16(_entry(bId) + 14);
      }
    }
    final aTransform = (_u8(e + 19) >> 1) & 7;
    final bTransform = (_u8(e + 19) >> 4) & 7;
    if (prediction == 4) {
      final srcA = a!;
      for (var i = 0; i < _pixelsCount; i++) {
        result[i] = srcA[_sourceIndex(i, aTransform)];
      }
      return;
    }

    final lutLength = aColors + bColors;
    final pLen = _paletteLength(e);
    var offset = _u32(e + 4) + pLen;
    var length = _u16(e + 8) - pLen;
    var cut = 32;
    if (prediction == 5 || prediction == 6) {
      if (length < 2) {
        throw StateError('Damaged emoji.pack: Truncated split record');
      }
      cut = _u8(offset++);
      length--;
      if (cut < 1 || cut >= _side) {
        throw StateError('Damaged emoji.pack: Invalid split position');
      }
    }

    late final List<int> lut;
    if (_u8(e + 16) == _codecDeflate) {
      final inflated = _inflate(offset, length, _pixelsCount + lutLength);
      lut = inflated;
      for (var i = 0; i < _pixelsCount; i++) {
        result[i] = inflated[lutLength + i];
      }
    } else {
      if (length <= lutLength) {
        throw StateError('Damaged emoji.pack: Truncated index WebP');
      }
      lut = _bytes.sublist(offset, offset + lutLength);
      final image = await _decodeWebpImage(offset + lutLength, length - lutLength);
      try {
        final bd = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        if (bd == null) {
          throw StateError('Damaged emoji.pack: Failed to read index WebP pixels');
        }
        final rgba = bd.buffer.asUint8List(bd.offsetInBytes, _pixelsCount * 4);
        for (var i = 0; i < _pixelsCount; i++) {
          result[i] = rgba[i * 4 + 2];
        }
      } finally {
        image.dispose();
      }
    }

    if (prediction == 1 || prediction == 2) {
      final srcA = a!;
      for (var i = 0; i < _pixelsCount; i++) {
        final index = srcA[_sourceIndex(i, aTransform)];
        if (index >= aColors) {
          throw StateError('Damaged emoji.pack: Root index out of range');
        }
        final p = lut[index] & 0xFF;
        result[i] = prediction == 1
            ? (result[i] ^ p) & 0xFF
            : (result[i] + p) & 0xFF;
      }
    } else if (prediction == 3 || prediction == 5 || prediction == 6) {
      final srcA = a!;
      final srcB = b!;
      for (var i = 0; i < _pixelsCount; i++) {
        final left = prediction == 6 ? (i >> 6) < cut : (i & 63) < cut;
        final index = left
            ? srcA[_sourceIndex(i, aTransform)]
            : srcB[_sourceIndex(i, bTransform)];
        if (index >= (left ? aColors : bColors)) {
          throw StateError('Damaged emoji.pack: Half root index out of range');
        }
        final p = lut[(left ? 0 : aColors) + index] & 0xFF;
        result[i] = (result[i] + p) & 0xFF;
      }
    }

    final colors = _u16(e + 14);
    if (colors < 256) {
      for (var i = 0; i < _pixelsCount; i++) {
        if (result[i] >= colors) {
          throw StateError('Damaged emoji.pack: Decoded index out of range');
        }
      }
    }
  }

  static int _sourceIndex(int i, int transform) {
    var x = i & 63;
    var y = i >> 6;
    if ((transform & 1) != 0) x = 63 - x;
    if ((transform & 2) != 0) y = 63 - y;
    return (transform & 4) != 0 ? (x << 6) | y : (y << 6) | x;
  }

  int _paletteLength(int e) {
    if ((_u8(e + 18) & 128) != 0) {
      if (_u16(e + 8) < 3) {
        throw StateError('Damaged emoji.pack: Truncated compressed palette');
      }
      final length = _u16(_u32(e + 4));
      if (length == 0 || length + 2 > _u16(e + 8)) {
        throw StateError('Damaged emoji.pack: Invalid compressed palette');
      }
      return length + 2;
    }
    final n = _u16(e + 14) * (_u8(e + 18) & 127);
    return (_u8(e + 19) & 1) != 0 ? (n * 7 + 7) ~/ 8 : n;
  }

  List<int> _inflate(int offset, int length, int expected) {
    final out = _inflater.convert(_bytes.sublist(offset, offset + length));
    if (out.length != expected) {
      throw StateError(
        'Damaged EPK3 DEFLATE stream: expected $expected, got ${out.length}',
      );
    }
    return out;
  }

  Future<ui.Image> _decodeWebpImage(int offset, int length) {
    final pad = length & 1;
    final webp = Uint8List(20 + length + pad);
    final bd = ByteData.sublistView(webp);
    bd.setUint32(0, 0x46464952, Endian.little);
    bd.setUint32(4, 12 + length + pad, Endian.little);
    bd.setUint32(8, 0x50424557, Endian.little);
    bd.setUint32(12, 0x4C385056, Endian.little);
    bd.setUint32(16, length, Endian.little);
    webp.setRange(20, 20 + length, _bytes, offset);
    return _decodeEncodedImage(webp);
  }

  Future<ui.Image> _decodeEncodedImage(Uint8List encoded) async {
    final codec = await ui.instantiateImageCodec(encoded);
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      if (image.width != _side || image.height != _side) {
        image.dispose();
        throw StateError('Damaged emoji.pack: Unexpected bitmap dimensions');
      }
      return image;
    } finally {
      codec.dispose();
    }
  }

  Future<ui.Image> _imageFromRgba(Uint8List rgba) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      Uint8List.fromList(rgba),
      _side,
      _side,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }
}
