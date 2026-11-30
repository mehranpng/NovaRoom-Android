import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';
import 'api_service.dart';
import 'e2ee_service.dart';

class FileService {
  static const MethodChannel _mediaChannel = MethodChannel('co.novaroom.novaroom_android/media');
  final ApiService api;
  final E2eeService e2ee;

  final Map<String, Uint8List> _memoryFileCache = {};
  final Map<String, Uint8List> _memoryAvatarCache = {};
  final Map<String, Future<Uint8List?>> _pendingFileFetches = {};
  final Map<String, Future<Uint8List?>> _pendingAvatarFetches = {};

  FileService({
    required this.api,
    required this.e2ee,
  });

  static String extractFileIdFromUrlOrId(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return '';
    const marker = '/files/';
    final idx = raw.indexOf(marker);
    if (idx != -1) {
      final tail = raw
          .substring(idx + marker.length)
          .split('?')
          .first
          .split('#')
          .first
          .replaceFirst(RegExp(r'^/+'), '');
      if (tail.isNotEmpty && !tail.contains('/')) {
        try {
          return Uri.decodeComponent(tail);
        } catch (_) {
          return tail;
        }
      }
      return '';
    }
    if (raw.startsWith('http://') || raw.startsWith('https://') || raw.startsWith('/')) {
      return '';
    }
    return raw.contains('/') ? '' : raw;
  }

  Future<Directory> _cacheDir() async {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/novaroom_media_cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _safeCacheKey(String key) {
    return key.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
  }

  Future<Uint8List?> _readDiskCache(String cacheKey) async {
    try {
      final dir = await _cacheDir();
      final file = File('${dir.path}/${_safeCacheKey(cacheKey)}');
      if (await file.exists()) {
        return await file.readAsBytes();
      }
    } catch (_) {}
    return null;
  }

  Future<void> _writeDiskCache(String cacheKey, Uint8List bytes) async {
    try {
      final dir = await _cacheDir();
      final file = File('${dir.path}/${_safeCacheKey(cacheKey)}');
      await file.writeAsBytes(bytes, flush: false);
    } catch (_) {}
  }

  bool isFileCachedSync(String chatId, FileMetadata file) {
    final cacheKey = 'chat_${chatId}_file_${file.fileId}';
    return _memoryFileCache.containsKey(cacheKey);
  }

  Uint8List? getCachedFileSync(String chatId, FileMetadata file) {
    final cacheKey = 'chat_${chatId}_file_${file.fileId}';
    return _memoryFileCache[cacheKey];
  }

  Future<bool> isFileCached(String chatId, FileMetadata file) async {
    final cacheKey = 'chat_${chatId}_file_${file.fileId}';
    if (_memoryFileCache.containsKey(cacheKey)) return true;
    try {
      final dir = await _cacheDir();
      final f = File('${dir.path}/${_safeCacheKey(cacheKey)}');
      return await f.exists();
    } catch (_) {
      return false;
    }
  }

  Future<int> getDiskCacheSizeBytes() async {
    try {
      final dir = await _cacheDir();
      var total = 0;
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> clearAllMediaCache() async {
    _memoryFileCache.clear();
    _memoryAvatarCache.clear();
    try {
      final dir = await _cacheDir();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  Future<void> deleteUploadedFileQuietly(String fileIdOrUrl) async {
    final cleanId = extractFileIdFromUrlOrId(fileIdOrUrl);
    if (cleanId.isEmpty || (api.token ?? '').isEmpty) return;
    try {
      await api.delete('/files/${Uri.encodeComponent(cleanId)}');
    } catch (_) {}
  }

  static Future<({Uint8List? previewBytes, int width, int height})> _processImageInfoAndPreview(
    Uint8List plainBytes,
  ) async {
    return Isolate.run(() {
      try {
        final decoded = img.decodeImage(plainBytes);
        if (decoded == null) {
          return (previewBytes: null, width: 0, height: 0);
        }
        final w = decoded.width;
        final h = decoded.height;
        final maxWidth = 320;
        final resized = w > maxWidth ? img.copyResize(decoded, width: maxWidth) : decoded;
        final blurred = img.gaussianBlur(resized, radius: 6);
        final jpg = Uint8List.fromList(img.encodeJpg(blurred, quality: 70));
        return (previewBytes: jpg, width: w, height: h);
      } catch (_) {
        return (previewBytes: null, width: 0, height: 0);
      }
    });
  }

  Future<FileMetadata> uploadChatFile({
    required Uint8List plainBytes,
    required String fileName,
    required String mimeType,
    required String chatId,
    int? width,
    int? height,
    double? duration,
    void Function(String phase, int progress)? onPhase,
  }) async {
    final token = api.token ?? '';
    final isAudio = mimeType.startsWith('audio/');
    final isImage = mimeType.startsWith('image/');

    var resolvedWidth = width ?? 0;
    var resolvedHeight = height ?? 0;
    Uint8List? previewBytes;

    if (!isAudio) {
      onPhase?.call('encrypting', 0);
    }

    if (isImage) {
      final info = await _processImageInfoAndPreview(plainBytes);
      if (resolvedWidth == 0) resolvedWidth = info.width;
      if (resolvedHeight == 0) resolvedHeight = info.height;
      previewBytes = info.previewBytes;
    }

    Uint8List uploadBytes;
    String? encryptedFileKey;
    if (isAudio) {
      uploadBytes = plainBytes;
    } else {
      final payload = await e2ee.encryptFileWithRandomKey(plainBytes, token, chatId);
      uploadBytes = payload.encryptedBytes;
      encryptedFileKey = payload.encryptedFileKey;
    }

    onPhase?.call('uploading', 10);

    final uploadedMeta = await uploadBytesDirectOrLegacy(
      bytes: uploadBytes,
      fileName: fileName,
      contentType: isAudio ? mimeType : 'application/octet-stream',
      previewBytes: previewBytes,
      previewFileName: 'preview-$fileName.jpg',
      duration: duration,
      onProgress: (p) => onPhase?.call('uploading', p),
    );

    final result = FileMetadata(
      fileId: uploadedMeta.fileId,
      fileName: fileName,
      fileSize: plainBytes.length,
      mimeType: mimeType.isNotEmpty ? mimeType : uploadedMeta.mimeType,
      uploadedAt: uploadedMeta.uploadedAt,
      encryptedFileKey: encryptedFileKey,
      title: uploadedMeta.title,
      artist: uploadedMeta.artist,
      audioCover: uploadedMeta.audioCover,
      coverArtUrl: uploadedMeta.coverArtUrl,
      coverArtFileId: uploadedMeta.coverArtFileId,
      previewUrl: uploadedMeta.previewUrl,
      previewFileId: uploadedMeta.previewFileId,
      width: resolvedWidth > 0 ? resolvedWidth : uploadedMeta.width,
      height: resolvedHeight > 0 ? resolvedHeight : uploadedMeta.height,
      duration: duration ?? uploadedMeta.duration,
    );

    final cacheKey = 'chat_${chatId}_file_${result.fileId}';
    _memoryFileCache[cacheKey] = plainBytes;
    unawaited(_writeDiskCache(cacheKey, plainBytes));
    onPhase?.call('uploading', 100);
    return result;
  }

  Future<FileMetadata> uploadAvatarBytes({
    required Uint8List plainBytes,
    required String fileName,
  }) async {
    final encrypted = await e2ee.encryptAvatarBytesClientSide(plainBytes);
    final uploaded = await uploadBytesDirectOrLegacy(
      bytes: encrypted,
      fileName: fileName,
      contentType: 'application/octet-stream',
    );
    _memoryAvatarCache[uploaded.fileId] = plainBytes;
    unawaited(_writeDiskCache('avatar_${uploaded.fileId}', plainBytes));
    return uploaded;
  }

  Future<FileMetadata> uploadBytesDirectOrLegacy({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    Uint8List? previewBytes,
    String? previewFileName,
    double? duration,
    void Function(int progress)? onProgress,
  }) async {
    final presignBody = <String, dynamic>{
      'fileName': fileName,
      'fileSize': bytes.length,
      'mimeType': contentType,
      if (previewBytes != null)
        'preview': {
          'fileName': previewFileName ?? 'preview-$fileName.jpg',
          'fileSize': previewBytes.length,
          'mimeType': 'image/jpeg',
        },
    };

    final presign = await api.post('/files/presign-upload', body: presignBody);
    final isDirect = presign is Map && presign['direct'] == true && presign['file'] is Map;

    if (!isDirect) {
      return _multipartUpload(
        bytes: bytes,
        fileName: fileName,
        contentType: contentType,
        previewBytes: previewBytes,
        previewFileName: previewFileName,
        duration: duration,
        onProgress: onProgress,
      );
    }

    final fileSlot = Map<String, dynamic>.from(presign['file'] as Map);
    final fileId = (fileSlot['fileId'] ?? '').toString();
    final uploadUrl = (fileSlot['uploadUrl'] ?? '').toString();
    final slotCt = (fileSlot['contentType'] ?? contentType).toString();
    final uploadedIds = <String>[];

    try {
      final putRes = await http.put(
        Uri.parse(uploadUrl),
        headers: {'Content-Type': slotCt},
        body: bytes,
      );
      if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
        throw ApiException(putRes.statusCode, 'S3 upload failed (${putRes.statusCode})');
      }
      uploadedIds.add(fileId);
      onProgress?.call(80);

      String? previewFileId;
      if (previewBytes != null && presign['preview'] is Map) {
        final previewSlot = Map<String, dynamic>.from(presign['preview'] as Map);
        previewFileId = (previewSlot['fileId'] ?? '').toString();
        final pUrl = (previewSlot['uploadUrl'] ?? '').toString();
        final pCt = (previewSlot['contentType'] ?? 'image/jpeg').toString();
        final pPut = await http.put(
          Uri.parse(pUrl),
          headers: {'Content-Type': pCt},
          body: previewBytes,
        );
        if (pPut.statusCode >= 200 && pPut.statusCode < 300) {
          uploadedIds.add(previewFileId);
        }
      }

      final confirm = await api.post('/files/confirm-upload', body: {
        'fileId': fileId,
        'fileName': fileName,
        if (previewFileId != null && previewFileId.isNotEmpty) 'previewFileId': previewFileId,
        if (duration != null && duration > 0) 'duration': duration,
      });

      if (confirm is Map && confirm['success'] == true && confirm['file'] is Map) {
        onProgress?.call(100);
        return FileMetadata.fromJson(Map<String, dynamic>.from(confirm['file'] as Map));
      }
      throw const ApiException(500, 'Invalid confirm upload response');
    } catch (e) {
      for (final id in uploadedIds) {
        unawaited(deleteUploadedFileQuietly(id));
      }
      rethrow;
    }
  }

  Future<FileMetadata> _multipartUpload({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    Uint8List? previewBytes,
    String? previewFileName,
    double? duration,
    void Function(int progress)? onProgress,
  }) async {
    final uri = api.buildUri('/files/upload');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(api.buildHeaders(jsonContent: false));

    MediaType? mediaType;
    try {
      mediaType = MediaType.parse(contentType);
    } catch (_) {}

    request.files.add(http.MultipartFile.fromBytes(
      'file',
      bytes,
      filename: fileName,
      contentType: mediaType,
    ));

    if (duration != null && duration > 0) {
      request.fields['duration'] = duration.toString();
    }

    if (previewBytes != null) {
      request.files.add(http.MultipartFile.fromBytes(
        'preview',
        previewBytes,
        filename: previewFileName ?? 'preview-$fileName.jpg',
        contentType: MediaType('image', 'jpeg'),
      ));
    }

    onProgress?.call(45);
    final streamed = await api.client.send(request);
    final response = await http.Response.fromStream(streamed);
    final text = utf8.decode(response.bodyBytes);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, 'Upload failed (${response.statusCode})');
    }

    final parsed = jsonDecode(text);
    if (parsed is Map && parsed['success'] == true && parsed['file'] is Map) {
      onProgress?.call(100);
      return FileMetadata.fromJson(Map<String, dynamic>.from(parsed['file'] as Map));
    }
    throw const ApiException(500, 'Invalid upload response');
  }

  Future<Uint8List> _fetchProtectedFileBytes(String fileIdOrUrl) async {
    final fileId = extractFileIdFromUrlOrId(fileIdOrUrl);
    if (fileId.isEmpty) {
      final trimmed = fileIdOrUrl.trim();
      final uri = trimmed.startsWith('/') ? api.buildUri(trimmed) : Uri.parse(trimmed);
      final res = trimmed.startsWith('/')
          ? await api.client.get(uri, headers: api.buildHeaders(jsonContent: false))
          : await http.get(uri);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ApiException(res.statusCode, 'Download failed');
      }
      return res.bodyBytes;
    }

    final resolved = await api.get('/files/${Uri.encodeComponent(fileId)}?resolve=1');
    if (resolved is Map && resolved['direct'] == true && resolved['url'] != null) {
      final res = await http.get(Uri.parse(resolved['url'].toString()));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ApiException(res.statusCode, 'Download failed');
      }
      return res.bodyBytes;
    }

    final fallbackPath = (resolved is Map && resolved['url'] != null)
        ? resolved['url'].toString()
        : '/files/${Uri.encodeComponent(fileId)}?proxy=1';
    final fallbackUri = fallbackPath.startsWith('http')
        ? Uri.parse(fallbackPath)
        : api.buildUri(fallbackPath);
    final res = await api.client.get(
      fallbackUri,
      headers: api.buildHeaders(jsonContent: false),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, 'Download failed');
    }
    return res.bodyBytes;
  }

  Future<Uint8List?> fetchAndDecryptChatFile({
    required String chatId,
    required FileMetadata file,
  }) async {
    final cacheKey = 'chat_${chatId}_file_${file.fileId}';
    final mem = _memoryFileCache[cacheKey];
    if (mem != null) return mem;

    final existing = _pendingFileFetches[cacheKey];
    if (existing != null) return existing;

    final future = () async {
      try {
        final disk = await _readDiskCache(cacheKey);
        if (disk != null) {
          if (!e2ee.isEncryptedFilePayload(disk)) {
            _memoryFileCache[cacheKey] = disk;
            return disk;
          }
          final repaired = await e2ee.decryptFileBytesClientSide(
            disk,
            api.token ?? '',
            chatId,
            encryptedFileKey: file.encryptedFileKey,
          );
          if (!e2ee.isEncryptedFilePayload(repaired)) {
            _memoryFileCache[cacheKey] = repaired;
            unawaited(_writeDiskCache(cacheKey, repaired));
            return repaired;
          }
        }
        final raw = await _fetchProtectedFileBytes(file.fileId);
        final decrypted = await e2ee.decryptFileBytesClientSide(
          raw,
          api.token ?? '',
          chatId,
          encryptedFileKey: file.encryptedFileKey,
        );
        if (e2ee.isEncryptedFilePayload(decrypted)) {
          return null;
        }
        _memoryFileCache[cacheKey] = decrypted;
        unawaited(_writeDiskCache(cacheKey, decrypted));
        return decrypted;
      } catch (_) {
        return null;
      } finally {
        _pendingFileFetches.remove(cacheKey);
      }
    }();

    _pendingFileFetches[cacheKey] = future;
    return future;
  }

  Uint8List? getCachedPreviewSync(String previewFileIdOrUrl) {
    final trimmed = previewFileIdOrUrl.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('data:image/')) {
      final comma = trimmed.indexOf(',');
      if (comma > 0) {
        try {
          return base64.decode(trimmed.substring(comma + 1));
        } catch (_) {
          return null;
        }
      }
      return null;
    }
    final id = extractFileIdFromUrlOrId(trimmed);
    final key = id.isNotEmpty ? 'preview_$id' : 'preview_${trimmed.hashCode}';
    return _memoryFileCache[key];
  }

  Future<Uint8List?> fetchAndDecryptPreview({
    required String previewFileIdOrUrl,
    String? chatId,
  }) async {
    final trimmed = previewFileIdOrUrl.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('data:image/')) {
      final comma = trimmed.indexOf(',');
      if (comma > 0) {
        try {
          return base64.decode(trimmed.substring(comma + 1));
        } catch (_) {
          return null;
        }
      }
      return null;
    }
    final id = extractFileIdFromUrlOrId(trimmed);
    final key = id.isNotEmpty ? 'preview_$id' : 'preview_${trimmed.hashCode}';
    final mem = _memoryFileCache[key];
    if (mem != null) return mem;

    try {
      final disk = await _readDiskCache(key);
      if (disk != null && !e2ee.isEncryptedFilePayload(disk)) {
        _memoryFileCache[key] = disk;
        return disk;
      }
      var raw = await _fetchProtectedFileBytes(trimmed);
      if (e2ee.isEncryptedFilePayload(raw)) {
        if (chatId != null && chatId.isNotEmpty) {
          raw = await e2ee.decryptFileBytesClientSide(raw, api.token ?? '', chatId);
        }
        if (e2ee.isEncryptedFilePayload(raw)) {
          return null;
        }
      }
      _memoryFileCache[key] = raw;
      unawaited(_writeDiskCache(key, raw));
      return raw;
    } catch (_) {
      return null;
    }
  }

  Uint8List? getCachedAvatarSync(String avatarValue) {
    final trimmed = avatarValue.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('data:image/')) {
      try {
        final comma = trimmed.indexOf(',');
        if (comma > 0) {
          return base64.decode(trimmed.substring(comma + 1));
        }
      } catch (_) {
        return null;
      }
    }
    final fileId = extractFileIdFromUrlOrId(trimmed);
    final cacheKey = fileId.isNotEmpty ? fileId : trimmed;
    return _memoryAvatarCache[cacheKey];
  }

  Future<Uint8List?> fetchAndDecryptAvatar(String avatarValue) async {
    final trimmed = avatarValue.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('data:image/')) {
      try {
        final comma = trimmed.indexOf(',');
        if (comma > 0) {
          return base64.decode(trimmed.substring(comma + 1));
        }
      } catch (_) {
        return null;
      }
    }

    final fileId = extractFileIdFromUrlOrId(trimmed);
    final cacheKey = fileId.isNotEmpty ? fileId : trimmed;
    final mem = _memoryAvatarCache[cacheKey];
    if (mem != null) return mem;

    final existing = _pendingAvatarFetches[cacheKey];
    if (existing != null) return existing;

    final future = () async {
      try {
        final disk = await _readDiskCache('avatar_$cacheKey');
        if (disk != null) {
          _memoryAvatarCache[cacheKey] = disk;
          return disk;
        }
        final raw = await _fetchProtectedFileBytes(trimmed);
        final decrypted = await e2ee.decryptAvatarBytesClientSide(raw);
        _memoryAvatarCache[cacheKey] = decrypted;
        unawaited(_writeDiskCache('avatar_$cacheKey', decrypted));
        return decrypted;
      } catch (_) {
        return null;
      } finally {
        _pendingAvatarFetches.remove(cacheKey);
      }
    }();

    _pendingAvatarFetches[cacheKey] = future;
    return future;
  }

  String _resolveTempExt(String safeName, String? mimeType) {
    final lower = safeName.toLowerCase();
    const validExts = [
      '.mp4',
      '.mov',
      '.mkv',
      '.webm',
      '.m4v',
      '.3gp',
      '.avi',
      '.mp3',
      '.m4a',
      '.ogg',
      '.opus',
      '.wav',
      '.flac',
      '.aac',
    ];
    for (final ext in validExts) {
      if (lower.endsWith(ext)) return '';
    }
    final mt = (mimeType ?? '').toLowerCase();
    if (mt.contains('webm')) return '.webm';
    if (mt.contains('matroska') || mt.contains('mkv')) return '.mkv';
    if (mt.contains('quicktime')) return '.mov';
    if (mt.contains('3gpp')) return '.3gp';
    if (mt.startsWith('video/')) return '.mp4';
    if (mt.contains('mpeg') || mt.contains('mp3')) return '.mp3';
    if (mt.contains('ogg')) return '.ogg';
    if (mt.contains('wav')) return '.wav';
    if (mt.startsWith('audio/')) return '.m4a';
    return '';
  }

  Future<File> ensureLocalTempFile(
    String fileName,
    Uint8List bytes, {
    String? mimeType,
    String? cacheKey,
  }) async {
    final dir = await _cacheDir();
    final safeName = _safeCacheKey(fileName);
    final ext = _resolveTempExt(safeName, mimeType);
    final keyPart = (cacheKey != null && cacheKey.isNotEmpty)
        ? _safeCacheKey(cacheKey)
        : '${bytes.length}_${bytes.isNotEmpty ? bytes.first : 0}_${bytes.isNotEmpty ? bytes.last : 0}';
    final f = File('${dir.path}/play_${keyPart}_$safeName$ext');
    if (!await f.exists() || await f.length() != bytes.length) {
      await f.writeAsBytes(bytes, flush: true);
    }
    return f;
  }

  Future<AIAttachmentMeta> uploadAiAttachment({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final uri = api.buildUri('/ai/files/upload');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(api.buildHeaders(jsonContent: false));

    MediaType? mediaType;
    try {
      mediaType = MediaType.parse(mimeType);
    } catch (_) {}

    request.files.add(http.MultipartFile.fromBytes(
      'file',
      bytes,
      filename: fileName,
      contentType: mediaType,
    ));

    final streamed = await api.client.send(request);
    final response = await http.Response.fromStream(streamed);
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var detail = 'آپلود فایل انجام نشد';
      try {
        final err = jsonDecode(text);
        if (err is Map && err['detail'] != null) detail = err['detail'].toString();
      } catch (_) {}
      throw ApiException(response.statusCode, detail);
    }
    final parsed = jsonDecode(text);
    if (parsed is Map && parsed['attachment'] is Map) {
      return AIAttachmentMeta.fromJson(Map<String, dynamic>.from(parsed['attachment'] as Map));
    }
    return AIAttachmentMeta.fromJson(Map<String, dynamic>.from(parsed as Map));
  }

  Future<bool> saveImageToGallery(Uint8List bytes, {String? fileName}) async {
    if (bytes.isEmpty) return false;
    final cleanName = (fileName != null && fileName.trim().isNotEmpty)
        ? fileName.trim()
        : 'novaroom_${DateTime.now().millisecondsSinceEpoch}.jpg';
    try {
      if (Platform.isAndroid) {
        final ok = await _mediaChannel.invokeMethod<bool>(
          'saveImageToGallery',
          {
            'bytes': bytes,
            'fileName': cleanName,
          },
        );
        return ok == true;
      }
      final dir = (await getDownloadsDirectory()) ?? await getApplicationDocumentsDirectory();
      final out = File('${dir.path}/$cleanName');
      await out.writeAsBytes(bytes, flush: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> saveFileToDevice(
    Uint8List bytes, {
    required String fileName,
    required String mimeType,
  }) async {
    if (bytes.isEmpty) return null;
    if (mimeType.startsWith('image/')) {
      final ok = await saveImageToGallery(bytes, fileName: fileName);
      return ok ? 'Pictures/NovaRoom/$fileName' : null;
    }
    final cleanName = (fileName.trim().isNotEmpty ? fileName.trim() : 'novaroom_file')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._\-\u0600-\u06FF ]'), '_');
    try {
      Directory? targetDir;
      if (Platform.isAndroid) {
        final publicDownload = Directory('/storage/emulated/0/Download/NovaRoom');
        try {
          if (!await publicDownload.exists()) {
            await publicDownload.create(recursive: true);
          }
          targetDir = publicDownload;
        } catch (_) {
          targetDir = (await getExternalStorageDirectory()) ?? await getApplicationDocumentsDirectory();
        }
      } else {
        targetDir = (await getDownloadsDirectory()) ?? await getApplicationDocumentsDirectory();
      }
      final out = File('${targetDir.path}/$cleanName');
      await out.writeAsBytes(bytes, flush: true);
      return out.path;
    } catch (_) {
      return null;
    }
  }
}
