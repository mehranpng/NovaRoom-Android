import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:mime/mime.dart';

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

class _LinuxFileEntry {
  final File file;
  final FileStat stat;
  final bool isVideo;

  const _LinuxFileEntry({
    required this.file,
    required this.stat,
    required this.isVideo,
  });
}

class MediaGalleryService {
  MediaGalleryService._();

  static final MediaGalleryService instance = MediaGalleryService._();
  static const MethodChannel _channel = MethodChannel('co.novaroom.novaroom_android/media');
  static const int _maxThumbCache = 180;

  static const Set<String> _imageExts = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.bmp',
  };
  static const Set<String> _videoExts = {
    '.mp4',
    '.mov',
    '.mkv',
    '.webm',
    '.m4v',
    '.avi',
    '.3gp',
  };
  static const Set<String> _audioExts = {
    '.mp3',
    '.m4a',
    '.aac',
    '.ogg',
    '.opus',
    '.wav',
    '.flac',
  };

  bool nativeBridgeUnavailable = false;
  final Map<String, Uint8List> _thumbCache = {};
  final Map<String, Future<Uint8List?>> _pendingThumbs = {};
  final Map<String, int> _linuxDurationCache = {};

  bool get _isLinux => Platform.isLinux;

  Future<bool> hasPermission() async {
    if (_isLinux) {
      nativeBridgeUnavailable = false;
      return true;
    }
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
    if (_isLinux) {
      nativeBridgeUnavailable = false;
      return true;
    }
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
    if (_isLinux) {
      nativeBridgeUnavailable = false;
      return _queryLinuxAlbums();
    }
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
    if (_isLinux) {
      nativeBridgeUnavailable = false;
      return _queryLinuxGalleryMedia(
        limit: limit,
        offset: offset,
        filter: filter,
        bucketId: bucketId,
      );
    }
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
        final bytes = _isLinux
            ? await _loadLinuxThumbnail(uri, isVideo: isVideo, size: size)
            : await _channel.invokeMethod<Uint8List>(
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
    if (_isLinux) {
      nativeBridgeUnavailable = false;
      return _queryLinuxAudioFiles(limit: limit, offset: offset, query: query);
    }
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
    if (_isLinux) {
      try {
        final file = File(uri);
        if (!await file.exists()) return null;
        if (await file.length() > maxBytes) return null;
        return await file.readAsBytes();
      } catch (_) {
        return null;
      }
    }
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

  Future<String?> copyContentUriToTempFile(String uri) async {
    if (_isLinux) {
      final file = File(uri);
      return await file.exists() ? file.path : null;
    }
    try {
      return await _channel.invokeMethod<String>(
        'copyContentUriToTempFile',
        {'uri': uri},
      );
    } on MissingPluginException {
      nativeBridgeUnavailable = true;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<Uint8List>> getVideoTimelineFrames(
    String uri, {
    int count = 8,
    int width = 72,
    int height = 96,
  }) async {
    if (_isLinux) {
      return _getLinuxVideoTimelineFrames(
        uri,
        count: count,
        width: width,
        height: height,
      );
    }
    try {
      final res = await _channel.invokeMethod<List<dynamic>>(
        'getVideoTimelineFrames',
        {
          'uri': uri,
          'count': count,
          'width': width,
          'height': height,
        },
      );
      if (res == null) return const [];
      return res.whereType<Uint8List>().toList();
    } on MissingPluginException {
      nativeBridgeUnavailable = true;
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<Map<String, dynamic>?> exportEditedVideo({
    required String inputPath,
    required int startMs,
    required int endMs,
    required double cropLeft,
    required double cropTop,
    required double cropRight,
    required double cropBottom,
  }) async {
    if (_isLinux) {
      return _exportLinuxEditedVideo(
        inputPath: inputPath,
        startMs: startMs,
        endMs: endMs,
        cropLeft: cropLeft,
        cropTop: cropTop,
        cropRight: cropRight,
        cropBottom: cropBottom,
      );
    }
    final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'exportEditedVideo',
      {
        'inputPath': inputPath,
        'startMs': startMs,
        'endMs': endMs,
        'cropLeft': cropLeft,
        'cropTop': cropTop,
        'cropRight': cropRight,
        'cropBottom': cropBottom,
      },
    );
    if (res == null) return null;
    return res.map((k, v) => MapEntry(k.toString(), v));
  }

  List<Directory> _linuxRoots(List<String> subdirs) {
    final roots = <Directory>[];
    final seen = <String>{};
    final customDir = Platform.environment['NOVAROOM_TEST_MEDIA_DIR'];
    if (customDir != null && customDir.trim().isNotEmpty) {
      final dir = Directory(customDir.trim());
      if (seen.add(dir.path)) roots.add(dir);
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      for (final sub in subdirs) {
        final path = '$home/$sub';
        if (seen.add(path)) roots.add(Directory(path));
      }
    }
    return roots;
  }

  String _basename(String path) {
    final normalized = path.endsWith('/') && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final idx = normalized.lastIndexOf('/');
    return idx >= 0 ? normalized.substring(idx + 1) : normalized;
  }

  String _extension(String path) {
    final name = _basename(path);
    final dot = name.lastIndexOf('.');
    return dot >= 0 ? name.substring(dot).toLowerCase() : '';
  }

  Future<void> _collectFiles(
    Directory dir,
    int depth,
    void Function(File file, FileStat stat) onFile,
  ) async {
    if (depth < 0) return;
    if (!await dir.exists()) return;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        final name = _basename(entity.path);
        if (name.startsWith('.')) continue;
        if (entity is Directory) {
          await _collectFiles(entity, depth - 1, onFile);
        } else if (entity is File) {
          try {
            final stat = await entity.stat();
            if (stat.type == FileSystemEntityType.file && stat.size > 0) {
              onFile(entity, stat);
            }
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  Future<List<_LinuxFileEntry>> _scanLinuxMedia() async {
    final entries = <_LinuxFileEntry>[];
    final seen = <String>{};
    for (final root in _linuxRoots(const ['Pictures', 'Videos'])) {
      await _collectFiles(root, 3, (file, stat) {
        if (!seen.add(file.path)) return;
        final ext = _extension(file.path);
        final isImg = _imageExts.contains(ext);
        final isVid = _videoExts.contains(ext);
        if (!isImg && !isVid) return;
        entries.add(_LinuxFileEntry(file: file, stat: stat, isVideo: isVid));
      });
    }
    entries.sort((a, b) => b.stat.modified.compareTo(a.stat.modified));
    return entries;
  }

  Future<List<DeviceMediaAlbum>> _queryLinuxAlbums() async {
    final entries = await _scanLinuxMedia();
    final grouped = <String, List<_LinuxFileEntry>>{};
    for (final e in entries) {
      grouped.putIfAbsent(e.file.parent.path, () => []).add(e);
    }
    final albums = <DeviceMediaAlbum>[];
    grouped.forEach((bucketId, list) {
      final newest = list.first;
      albums.add(
        DeviceMediaAlbum(
          id: bucketId,
          name: _basename(bucketId),
          count: list.length,
          coverUri: newest.file.path,
          isVideo: newest.isVideo,
        ),
      );
    });
    return albums;
  }

  Future<int> _probeDurationMs(String path) async {
    final cached = _linuxDurationCache[path];
    if (cached != null) return cached;
    try {
      final res = await Process.run(
        'ffprobe',
        [
          '-v',
          'error',
          '-show_entries',
          'format=duration',
          '-of',
          'default=noprint_wrappers=1:nokey=1',
          path,
        ],
      );
      if (res.exitCode == 0) {
        final sec = double.tryParse(res.stdout.toString().trim());
        if (sec != null && sec.isFinite && sec > 0) {
          final ms = (sec * 1000).round();
          _linuxDurationCache[path] = ms;
          return ms;
        }
      }
    } catch (_) {}
    _linuxDurationCache[path] = 0;
    return 0;
  }

  Future<List<DeviceMediaItem>> _queryLinuxGalleryMedia({
    required int limit,
    required int offset,
    required String filter,
    String? bucketId,
  }) async {
    final entries = await _scanLinuxMedia();
    final filtered = entries.where((e) {
      if (filter == 'image' && e.isVideo) return false;
      if (filter == 'video' && !e.isVideo) return false;
      if (bucketId != null && bucketId.isNotEmpty && e.file.parent.path != bucketId) {
        return false;
      }
      return true;
    }).toList();

    if (offset >= filtered.length) return const [];
    final end = (offset + limit) > filtered.length ? filtered.length : (offset + limit);
    final slice = filtered.sublist(offset, end);

    final items = <DeviceMediaItem>[];
    for (final e in slice) {
      final path = e.file.path;
      final name = _basename(path);
      final mime = lookupMimeType(name) ?? (e.isVideo ? 'video/mp4' : 'image/jpeg');
      final durationMs = e.isVideo ? await _probeDurationMs(path) : 0;
      items.add(
        DeviceMediaItem(
          id: path,
          uri: path,
          displayName: name,
          mimeType: mime,
          size: e.stat.size,
          durationMs: durationMs,
          width: 0,
          height: 0,
          bucketId: e.file.parent.path,
          bucketName: _basename(e.file.parent.path),
          isVideo: e.isVideo,
        ),
      );
    }
    return items;
  }

  Future<Uint8List?> _loadLinuxThumbnail(
    String uri, {
    required bool isVideo,
    required int size,
  }) async {
    final file = File(uri);
    if (!await file.exists()) return null;
    if (!isVideo) {
      final len = await file.length();
      if (len <= 0 || len > 15 * 1024 * 1024) return null;
      return await file.readAsBytes();
    }
    for (final seek in const ['00:00:00.5', '00:00:00']) {
      try {
        final res = await Process.run(
          'ffmpeg',
          [
            '-loglevel',
            'error',
            '-ss',
            seek,
            '-i',
            uri,
            '-vframes',
            '1',
            '-vf',
            'scale=$size:-1',
            '-f',
            'image2pipe',
            '-vcodec',
            'mjpeg',
            'pipe:1',
          ],
          stdoutEncoding: null,
        );
        if (res.exitCode == 0 && res.stdout is List<int>) {
          final bytes = Uint8List.fromList(res.stdout as List<int>);
          if (bytes.isNotEmpty) return bytes;
        }
      } catch (_) {}
    }
    return null;
  }

  Future<List<Uint8List>> _getLinuxVideoTimelineFrames(
    String path, {
    required int count,
    required int width,
    required int height,
  }) async {
    final durationMs = await _probeDurationMs(path);
    if (durationMs <= 0 || count <= 0) return const [];
    final out = <Uint8List>[];
    final stepMs = durationMs / count;
    for (var i = 0; i < count; i++) {
      final tSec = ((i * stepMs + stepMs / 2) / 1000.0)
          .clamp(0.0, (durationMs - 50) / 1000.0);
      try {
        final res = await Process.run(
          'ffmpeg',
          [
            '-loglevel',
            'error',
            '-ss',
            tSec.toStringAsFixed(3),
            '-i',
            path,
            '-vframes',
            '1',
            '-vf',
            'scale=$width:$height:force_original_aspect_ratio=increase,crop=$width:$height',
            '-f',
            'image2pipe',
            '-vcodec',
            'mjpeg',
            'pipe:1',
          ],
          stdoutEncoding: null,
        );
        if (res.exitCode == 0 && res.stdout is List<int>) {
          final bytes = Uint8List.fromList(res.stdout as List<int>);
          if (bytes.isNotEmpty) out.add(bytes);
        }
      } catch (_) {}
    }
    return out;
  }

  Future<Map<String, dynamic>> _exportLinuxEditedVideo({
    required String inputPath,
    required int startMs,
    required int endMs,
    required double cropLeft,
    required double cropTop,
    required double cropRight,
    required double cropBottom,
  }) async {
    final durationMs = await _probeDurationMs(inputPath);
    final safeStartMs = startMs < 0 ? 0 : startMs;
    final safeEndMs = durationMs > 0
        ? endMs.clamp(safeStartMs + 200, durationMs)
        : (endMs > safeStartMs + 200 ? endMs : safeStartMs + 200);
    final isTrimmed =
        safeStartMs > 60 || (durationMs > 0 && safeEndMs < durationMs - 60);
    final isCropped = cropLeft > 0.005 ||
        cropTop > 0.005 ||
        cropRight < 0.995 ||
        cropBottom < 0.995;

    String outPath = inputPath;
    if (isTrimmed || isCropped) {
      final tmpDir = Directory.systemTemp;
      final candidate =
          '${tmpDir.path}/nova_vid_out_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final args = <String>[
        '-y',
        '-loglevel',
        'error',
        '-ss',
        (safeStartMs / 1000.0).toStringAsFixed(3),
        '-i',
        inputPath,
        '-t',
        ((safeEndMs - safeStartMs) / 1000.0).toStringAsFixed(3),
      ];
      if (isCropped) {
        final cw = (cropRight - cropLeft).clamp(0.05, 1.0);
        final ch = (cropBottom - cropTop).clamp(0.05, 1.0);
        args.addAll([
          '-vf',
          'crop=trunc(iw*${cw.toStringAsFixed(4)}/2)*2:trunc(ih*${ch.toStringAsFixed(4)}/2)*2:trunc(iw*${cropLeft.toStringAsFixed(4)}/2)*2:trunc(ih*${cropTop.toStringAsFixed(4)}/2)*2',
          '-c:v',
          'libx264',
          '-preset',
          'veryfast',
          '-c:a',
          'copy',
        ]);
      } else {
        args.addAll(['-c', 'copy']);
      }
      args.add(candidate);
      try {
        final res = await Process.run('ffmpeg', args);
        if (res.exitCode == 0 && await File(candidate).exists()) {
          outPath = candidate;
        }
      } catch (_) {}
    }

    final thumb = await _loadLinuxThumbnail(outPath, isVideo: true, size: 320);
    return {
      'path': outPath,
      'durationMs': (safeEndMs - safeStartMs).clamp(200, 1 << 30),
      'thumbnail': thumb,
      'wasEdited': isTrimmed || isCropped,
    };
  }

  Future<List<DeviceAudioItem>> _queryLinuxAudioFiles({
    required int limit,
    required int offset,
    required String query,
  }) async {
    final entries = <_LinuxFileEntry>[];
    final seen = <String>{};
    for (final root in _linuxRoots(const ['Music'])) {
      await _collectFiles(root, 3, (file, stat) {
        if (!seen.add(file.path)) return;
        final ext = _extension(file.path);
        if (!_audioExts.contains(ext)) return;
        entries.add(_LinuxFileEntry(file: file, stat: stat, isVideo: false));
      });
    }
    entries.sort((a, b) => b.stat.modified.compareTo(a.stat.modified));

    final q = query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? entries
        : entries
            .where((e) => _basename(e.file.path).toLowerCase().contains(q))
            .toList();

    if (offset >= filtered.length) return const [];
    final end = (offset + limit) > filtered.length ? filtered.length : (offset + limit);
    final slice = filtered.sublist(offset, end);

    final items = <DeviceAudioItem>[];
    for (final e in slice) {
      final path = e.file.path;
      final name = _basename(path);
      final title = name.replaceFirst(RegExp(r'\.[^/.]+$'), '');
      final mime = lookupMimeType(name) ?? 'audio/mpeg';
      final durationMs = await _probeDurationMs(path);
      items.add(
        DeviceAudioItem(
          id: path,
          uri: path,
          displayName: name,
          title: title,
          artist: '',
          durationMs: durationMs,
          size: e.stat.size,
          mimeType: mime,
        ),
      );
    }
    return items;
  }
}
