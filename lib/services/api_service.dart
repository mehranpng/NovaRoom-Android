import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'cookie_client.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final Map<String, dynamic>? data;

  const ApiException(this.statusCode, this.message, [this.data]);

  @override
  String toString() => message;
}

class ApiService {
  static const String _baseUrlKey = 'novaroom_api_base_url';
  static const String _tokenKey = 'token';
  static const String _deviceIdKey = 'novaroom_device_id';
  static const String productionBaseUrl = 'https://novaroom.co/api';
  static const String defaultBaseUrl = kReleaseMode ? productionBaseUrl : 'http://10.0.2.2:8000';

  String _baseUrl = defaultBaseUrl;
  String? _token;
  String _deviceId = '';
  final CookieHttpClient _client = CookieHttpClient();
  Future<void>? _cookieWarmup;

  String get baseUrl => _baseUrl;
  String? get token => _token;
  String get deviceId => _deviceId;
  http.Client get client => _client;

  String? cookieHeaderFor(Uri uri) => _client.cookieJar.headerFor(uri);

  Future<void> ensureCookies({bool force = false}) async {
    final uri = buildUri('/health');
    if (!force && _client.cookieJar.headerFor(uri) != null) {
      return;
    }
    if (_cookieWarmup != null) {
      return _cookieWarmup;
    }
    final completer = Completer<void>();
    _cookieWarmup = completer.future;
    try {
      if (force) {
        _client.cookieJar.clear();
      }
      await _client
          .get(
            uri,
            headers: buildHeaders(includeAuth: false, jsonContent: false),
          )
          .timeout(const Duration(seconds: 12));
    } catch (_) {
    } finally {
      _cookieWarmup = null;
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  String get wsBaseUrl {
    if (_baseUrl.startsWith('https://')) {
      return _baseUrl.replaceFirst('https://', 'wss://');
    }
    if (_baseUrl.startsWith('http://')) {
      return _baseUrl.replaceFirst('http://', 'ws://');
    }
    return _baseUrl;
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    if (kReleaseMode) {
      _baseUrl = productionBaseUrl;
    } else {
      final savedUrl = prefs.getString(_baseUrlKey);
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        _baseUrl = normalizeBaseUrl(savedUrl);
      }
    }
    _token = prefs.getString(_tokenKey);
    var savedDeviceId = prefs.getString(_deviceIdKey) ?? '';
    if (!RegExp(r'^[a-zA-Z0-9_-]{12,64}$').hasMatch(savedDeviceId)) {
      savedDeviceId = const Uuid().v4().replaceAll('-', '');
      await prefs.setString(_deviceIdKey, savedDeviceId);
    }
    _deviceId = savedDeviceId;
  }

  static String normalizeBaseUrl(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (s.isEmpty) return defaultBaseUrl;
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    return s;
  }

  Future<void> setBaseUrl(String url) async {
    if (kReleaseMode) {
      _baseUrl = productionBaseUrl;
      return;
    }
    _baseUrl = normalizeBaseUrl(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, _baseUrl);
  }

  Future<void> setToken(String? token) async {
    _token = (token != null && token.isNotEmpty) ? token : null;
    final prefs = await SharedPreferences.getInstance();
    if (_token != null) {
      await prefs.setString(_tokenKey, _token!);
    } else {
      await prefs.remove(_tokenKey);
    }
  }

  String detectDeviceName() {
    try {
      final os = Platform.operatingSystem;
      if (os == 'android') return 'NovaRoom Android';
      if (os == 'ios') return 'NovaRoom iOS';
      return 'NovaRoom Mobile';
    } catch (_) {
      return 'NovaRoom Android';
    }
  }

  Map<String, String> buildHeaders({
    bool includeAuth = true,
    bool jsonContent = true,
    Map<String, String>? extra,
  }) {
    final headers = <String, String>{};
    if (jsonContent) {
      headers['Content-Type'] = 'application/json';
    }
    if (_deviceId.isNotEmpty) {
      headers['X-Device-Id'] = _deviceId;
    }
    if (includeAuth && _token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  Uri buildUri(String endpoint) {
    final clean = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return Uri.parse('$_baseUrl$clean');
  }

  Future<dynamic> request(
    String endpoint, {
    String method = 'GET',
    dynamic body,
    bool includeAuth = true,
    Map<String, String>? extraHeaders,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final uri = buildUri(endpoint);
    final headers = buildHeaders(
      includeAuth: includeAuth,
      jsonContent: body != null,
      extra: extraHeaders,
    );
    final encodedBody = body == null ? null : (body is String ? body : jsonEncode(body));

    late http.Response response;
    switch (method.toUpperCase()) {
      case 'POST':
        response = await _client.post(uri, headers: headers, body: encodedBody).timeout(timeout);
        break;
      case 'PUT':
        response = await _client.put(uri, headers: headers, body: encodedBody).timeout(timeout);
        break;
      case 'PATCH':
        response = await _client.patch(uri, headers: headers, body: encodedBody).timeout(timeout);
        break;
      case 'DELETE':
        response = await _client.delete(uri, headers: headers, body: encodedBody).timeout(timeout);
        break;
      default:
        response = await _client.get(uri, headers: headers).timeout(timeout);
        break;
    }

    final text = utf8.decode(response.bodyBytes);
    dynamic parsed;
    if (text.isNotEmpty) {
      try {
        parsed = jsonDecode(text);
      } catch (_) {
        parsed = null;
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errMap = parsed is Map ? Map<String, dynamic>.from(parsed) : null;
      final detail = errMap?['detail']?.toString() ?? 'API Error (${response.statusCode})';
      throw ApiException(response.statusCode, detail, errMap);
    }

    return parsed ?? <String, dynamic>{};
  }

  Future<dynamic> get(String endpoint, {bool includeAuth = true}) =>
      request(endpoint, method: 'GET', includeAuth: includeAuth);

  Future<dynamic> post(String endpoint, {dynamic body, bool includeAuth = true}) =>
      request(endpoint, method: 'POST', body: body, includeAuth: includeAuth);

  Future<dynamic> put(String endpoint, {dynamic body, bool includeAuth = true}) =>
      request(endpoint, method: 'PUT', body: body, includeAuth: includeAuth);

  Future<dynamic> patch(String endpoint, {dynamic body, bool includeAuth = true}) =>
      request(endpoint, method: 'PATCH', body: body, includeAuth: includeAuth);

  Future<dynamic> delete(String endpoint, {dynamic body, bool includeAuth = true}) =>
      request(endpoint, method: 'DELETE', body: body, includeAuth: includeAuth);

  Future<void> streamSsePost(
    String endpoint, {
    required Map<String, dynamic> body,
    required void Function(Map<String, dynamic> event) onEvent,
    required bool Function() isCancelled,
  }) async {
    final uri = buildUri(endpoint);
    final req = http.Request('POST', uri);
    req.headers.addAll(buildHeaders());
    req.body = jsonEncode(body);

    final streamed = await _client.send(req);
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final bytes = await streamed.stream.toBytes();
      final raw = utf8.decode(bytes);
      var msg = 'خطا در سرویس هوش مصنوعی';
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map && decoded['detail'] != null) {
          msg = decoded['detail'].toString();
        }
      } catch (_) {}
      throw ApiException(streamed.statusCode, msg);
    }

    var buffer = '';
    await for (final chunk in streamed.stream.transform(utf8.decoder)) {
      if (isCancelled()) break;
      buffer += chunk;
      final parts = buffer.split('\n\n');
      buffer = parts.removeLast();
      for (final block in parts) {
        final lines = block.split('\n');
        for (final line in lines) {
          if (!line.startsWith('data:')) continue;
          final raw = line.substring(5).trim();
          if (raw.isEmpty) continue;
          try {
            final parsed = jsonDecode(raw);
            if (parsed is Map) {
              onEvent(Map<String, dynamic>.from(parsed));
            }
          } catch (_) {}
        }
      }
    }
  }
}
