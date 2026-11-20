import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class _StoredCookie {
  final Cookie cookie;
  final String domain;
  final String path;
  final bool hostOnly;
  final DateTime? expiresAt;

  const _StoredCookie({
    required this.cookie,
    required this.domain,
    required this.path,
    required this.hostOnly,
    required this.expiresAt,
  });

  bool get isExpired {
    final exp = expiresAt;
    if (exp == null) return false;
    return !DateTime.now().isBefore(exp);
  }
}

class CookieJar {
  final Map<String, _StoredCookie> _cookies = {};

  static String _defaultPath(String requestPath) {
    if (requestPath.isEmpty || !requestPath.startsWith('/')) return '/';
    final idx = requestPath.lastIndexOf('/');
    if (idx <= 0) return '/';
    return requestPath.substring(0, idx);
  }

  void _pruneExpired() {
    _cookies.removeWhere((_, entry) => entry.isExpired);
  }

  void saveFromResponse(Uri requestUri, HttpHeaders headers) {
    final rawList = headers[HttpHeaders.setCookieHeader];
    if (rawList == null || rawList.isEmpty) return;

    final now = DateTime.now();
    for (final raw in rawList) {
      if (raw.trim().isEmpty) continue;
      try {
        final parsed = Cookie.fromSetCookieValue(raw);
        final rawDomain = (parsed.domain ?? '').trim().toLowerCase();
        final hostOnly = rawDomain.isEmpty;
        final domain = hostOnly
            ? requestUri.host.toLowerCase()
            : rawDomain.replaceFirst(RegExp(r'^\.+'), '');
        if (domain.isEmpty) continue;

        final path = (parsed.path != null && parsed.path!.isNotEmpty)
            ? parsed.path!
            : _defaultPath(requestUri.path);

        DateTime? expiresAt;
        if (parsed.maxAge != null) {
          expiresAt = parsed.maxAge! <= 0
              ? DateTime.fromMillisecondsSinceEpoch(0)
              : now.add(Duration(seconds: parsed.maxAge!));
        } else if (parsed.expires != null) {
          expiresAt = parsed.expires;
        }

        final key = '$domain|$path|${parsed.name}';
        final stored = _StoredCookie(
          cookie: parsed,
          domain: domain,
          path: path,
          hostOnly: hostOnly,
          expiresAt: expiresAt,
        );
        if (stored.isExpired) {
          _cookies.remove(key);
        } else {
          _cookies[key] = stored;
        }
      } catch (_) {}
    }
    _pruneExpired();
  }

  String? headerFor(Uri uri) {
    _pruneExpired();
    if (_cookies.isEmpty) return null;

    final host = uri.host.toLowerCase();
    final path = uri.path.isEmpty ? '/' : uri.path;
    final isSecure = uri.scheme == 'https' || uri.scheme == 'wss';

    final matched = <_StoredCookie>[];
    for (final entry in _cookies.values) {
      if (entry.cookie.secure && !isSecure) continue;
      final domainOk = entry.hostOnly
          ? host == entry.domain
          : (host == entry.domain || host.endsWith('.${entry.domain}'));
      if (!domainOk) continue;

      final p = entry.path;
      final pathOk = path == p ||
          p == '/' ||
          path.startsWith(p.endsWith('/') ? p : '$p/');
      if (!pathOk) continue;

      matched.add(entry);
    }

    if (matched.isEmpty) return null;
    matched.sort((a, b) => b.path.length.compareTo(a.path.length));
    return matched.map((e) => '${e.cookie.name}=${e.cookie.value}').join('; ');
  }

  void clear() {
    _cookies.clear();
  }
}

class CookieHttpClient extends http.BaseClient {
  final HttpClient _ioClient = HttpClient();
  final CookieJar cookieJar = CookieJar();
  final int maxRedirects;

  CookieHttpClient({this.maxRedirects = 6});

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    var currentMethod = request.method.toUpperCase();
    var currentUri = request.url;
    final currentHeaders = Map<String, String>.from(request.headers);
    Uint8List? bodyBytes = await request.finalize().toBytes();

    for (var redirectCount = 0; redirectCount <= maxRedirects; redirectCount++) {
      final ioReq = await _ioClient.openUrl(currentMethod, currentUri);
      ioReq.followRedirects = false;

      currentHeaders.forEach((name, value) {
        if (name.toLowerCase() == HttpHeaders.cookieHeader) return;
        if (name.toLowerCase() == HttpHeaders.contentLengthHeader) return;
        ioReq.headers.set(name, value);
      });

      final cookieHeader = cookieJar.headerFor(currentUri);
      if (cookieHeader != null && cookieHeader.isNotEmpty) {
        ioReq.headers.set(HttpHeaders.cookieHeader, cookieHeader);
      }

      if (bodyBytes != null &&
          bodyBytes.isNotEmpty &&
          currentMethod != 'GET' &&
          currentMethod != 'HEAD') {
        ioReq.contentLength = bodyBytes.length;
        ioReq.add(bodyBytes);
      } else if (currentMethod == 'POST' || currentMethod == 'PUT' || currentMethod == 'PATCH') {
        ioReq.contentLength = bodyBytes?.length ?? 0;
      }

      final ioRes = await ioReq.close();
      cookieJar.saveFromResponse(currentUri, ioRes.headers);

      final status = ioRes.statusCode;
      final location = ioRes.headers.value(HttpHeaders.locationHeader);
      final isRedirectStatus = status == 301 ||
          status == 302 ||
          status == 303 ||
          status == 307 ||
          status == 308;

      if (isRedirectStatus && location != null && location.isNotEmpty && redirectCount < maxRedirects) {
        await ioRes.drain<void>();
        final nextUri = currentUri.resolve(location);
        if (nextUri.origin != currentUri.origin) {
          currentHeaders.removeWhere(
            (k, _) => k.toLowerCase() == HttpHeaders.authorizationHeader,
          );
        }
        if (status == 303 || ((status == 301 || status == 302) && currentMethod == 'POST')) {
          currentMethod = 'GET';
          bodyBytes = null;
          currentHeaders.removeWhere(
            (k, _) => k.toLowerCase() == HttpHeaders.contentTypeHeader,
          );
        }
        currentUri = nextUri;
        continue;
      }

      final resHeaders = <String, String>{};
      ioRes.headers.forEach((name, values) {
        resHeaders[name.toLowerCase()] = values.join(', ');
      });

      return http.StreamedResponse(
        ioRes,
        ioRes.statusCode,
        contentLength: ioRes.contentLength == -1 ? null : ioRes.contentLength,
        request: request,
        headers: resHeaders,
        isRedirect: ioRes.isRedirect,
        reasonPhrase: ioRes.reasonPhrase,
      );
    }

    throw http.ClientException('Too many redirects', currentUri);
  }

  @override
  void close() {
    _ioClient.close(force: true);
    super.close();
  }
}
