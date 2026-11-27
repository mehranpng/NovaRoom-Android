import 'dart:async';

import 'package:flutter/services.dart';

class DeviceMediaAlbum {
  final String id;
  final String name;
  final int count;
  final String coverUri;
  final bool isVideo;

  const DeviceMediaAlbum({
    required this.id,
    required this.name,
    required this.count,
    required this.coverUri,
    required this.isVideo,
  });

  factory DeviceMediaAlbum.fromMap(Map<dynamic, dynamic> map) {
    return DeviceMediaAlbum(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      count: (map['count'] is num) ? (map['count'] as num).toInt() : 0,
      coverUri: (map['coverUri'] ?? '').toString(),
      isVideo: map['isVideo'] == true,
    );
  }
}

class DeviceMediaItem {
  final String id;
  final String uri;
  final String displayName;
  final String mimeType;
  final int size;
  final int durationMs;
  final int width;
  final int height;
  final String bucketId;
  final String bucketName;
  final bool isVideo;

  const DeviceMediaItem({
    required this.id,
    required this.uri,
    required this.displayName,
    required this.mimeType,
    required this.size,
    required this.durationMs,
    required this.width,
    required this.height,
    required this.bucketId,
    required this.bucketName,
    required this.isVideo,
  });

  factory DeviceMediaItem.fromMap(Map<dynamic, dynamic> map) {
    return DeviceMediaItem(
      id: (map['id'] ?? '').toString(),
      uri: (map['uri'] ?? '').toString(),
      displayName: (map['displayName'] ?? '').toString(),
      mimeType: (map['mimeType'] ?? 'application/octet-stream').toString(),
      size: (map['size'] is num) ? (map['size'] as num).toInt() : 0,
      durationMs: (map['durationMs'] is num) ? (map['durationMs'] as num).toInt() : 0,
      width: (map['width'] is num) ? (map['width'] as num).toInt() : 0,
      height: (map['height'] is num) ? (map['height'] as num).toInt() : 0,
      bucketId: (map['bucketId'] ?? '').toString(),
      bucketName: (map['bucketName'] ?? '').toString(),
      isVideo: map['isVideo'] == true,
    );
  }
}

class DeviceAudioItem {
  final String id;
  final String uri;
  final String displayName;
  final String title;
  final String artist;
  final int durationMs;
  final int size;
  final String mimeType;

  const DeviceAudioItem({
    required this.id,
    required this.uri,
    required this.displayName,
    required this.title,
    required this.artist,
    required this.durationMs,
    required this.size,
    required this.mimeType,
  });

  factory DeviceAudioItem.fromMap(Map<dynamic, dynamic> map) {
    return DeviceAudioItem(
      id: (map['id'] ?? '').toString(),
      uri: (map['uri'] ?? '').toString(),
      displayName: (map['displayName'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      artist: (map['artist'] ?? '').toString(),
      durationMs: (map['durationMs'] is num) ? (map['durationMs'] as num).toInt() : 0,
      size: (map['size'] is num) ? (map['size'] as num).toInt() : 0,
      mimeType: (map['mimeType'] ?? 'audio/mpeg').toString(),
    );
  }
}

class MediaGalleryService {
  MediaGalleryService._();

  static final MediaGalleryService instance = MediaGalleryService._();
  static const MethodChannel _channel = MethodChannel('co.novaroom.novaroom_android/media');
  static const int _maxThumbCache = 180;

  bool nativeBridgeUnavailable = false;
  final Map<String, Uint8List> _thumbCache = {};
  final Map<String, Future<Uint8List?>> _pendingThumbs = {};

  Future<bool> hasPermission() async {
    try {
      final res = await _channel.invokeMethod<bool>('hasMediaPermission');
      nativeBridgeUnavailable = false;
      return res == true;
    } on MissingPluginException {
      nativeBridgeUnavailable = true;
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    try {
      final res = await _channel.invokeMethod<bool>('requestMediaPermissions');
      nativeBridgeUnavailable = false;
      return res == true;
    } on MissingPluginException {
      nativeBridgeUnavailable = true;
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<List<DeviceMediaAlbum>> queryAlbums() async {
    try {
      final res = await _channel.invokeMethod<List<dynamic>>('queryGalleryAlbums');
      nativeBridgeUnavailable = false;
      if (res == null) return const [];
      return res
          .whereType<Map>()
          .map((m) => DeviceMediaAlbum.fromMap(m))
          .toList();
    } on MissingPluginException {
      nativeBridgeUnavailable = true;
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<List<DeviceMediaItem>> queryGalleryMedia({
    int limit = 60,
    int offset = 0,
    String filter = 'all',
    String? bucketId,
  }) async {
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'queryGalleryMedia',
        {
          'limit': limit,
          'offset': offset,
          'filter': filter,
          if (bucketId != null && bucketId.isNotEmpty) 'bucketId': bucketId,
        },
      );
      nativeBridgeUnavailable = false;
      if (res == null) return const [];
      return res
          .whereType<Map>()
          .map((m) => DeviceMediaItem.fromMap(m))
          .toList();
    } on MissingPluginException {
      nativeBridgeUnavailable = true;
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Uint8List? getCachedThumbnailSync(String uri, {int size = 280}) {
    return _thumbCache['$uri@$size'];
  }

  Future<Uint8List?> loadThumbnail(
    String uri, {
    required bool isVideo,
    int size = 280,
  }) {
    final key = '$uri@$size';
    final cached = _thumbCache[key];
    if (cached != null) return Future.value(cached);
    final pending = _pendingThumbs[key];
    if (pending != null) return pending;

    final future = () async {
      try {
        final bytes = await _channel.invokeMethod<Uint8List>(
          'getMediaThumbnail',
          {
            'uri': uri,
            'isVideo': isVideo,
            'size': size,
          },
        );
        if (bytes != null && bytes.isNotEmpty) {
          if (_thumbCache.length >= _maxThumbCache) {
            _thumbCache.remove(_thumbCache.keys.first);
          }
          _thumbCache[key] = bytes;
          return bytes;
        }
        return null;
      } on MissingPluginException {
        nativeBridgeUnavailable = true;
        return null;
      } catch (_) {
        return null;
      } finally {
        _pendingThumbs.remove(key);
      }
    }();

    _pendingThumbs[key] = future;
    return future;
  }

  Future<List<DeviceAudioItem>> queryAudioFiles({
    int limit = 60,
    int offset = 0,
    String query = '',
  }) async {
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'queryAudioFiles',
        {
          'limit': limit,
          'offset': offset,
          'query': query,
        },
      );
      nativeBridgeUnavailable = false;
      if (res == null) return const [];
      return res
          .whereType<Map>()
          .map((m) => DeviceAudioItem.fromMap(m))
          .toList();
    } on MissingPluginException {
      nativeBridgeUnavailable = true;
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<Uint8List?> readUriBytes(
    String uri, {
    int maxBytes = 20 * 1024 * 1024,
  }) async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>(
        'readContentUriBytes',
        {
          'uri': uri,
          'maxBytes': maxBytes,
        },
      );
      return bytes;
    } on MissingPluginException {
      nativeBridgeUnavailable = true;
      return null;
    } catch (_) {
      return null;
    }
  }
}
