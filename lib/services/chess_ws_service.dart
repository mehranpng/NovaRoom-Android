import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/models.dart';
import 'api_service.dart';

class ChessWsService {
  final ApiService api;

  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _retryTimer;
  bool _closed = false;
  int _attempts = 0;
  String? _gameId;

  bool connected = false;
  Map<String, int> latencies = {};

  void Function(ChessGameView game, Map<String, dynamic>? event)? onState;
  void Function(String by, String emote)? onEmote;
  void Function(Map<String, int> latencies)? onLatency;
  void Function(String code)? onError;
  void Function(bool connected)? onConnectionChange;

  ChessWsService({required this.api});

  void connect(String gameId) {
    final token = api.token;
    if (token == null || token.isEmpty || gameId.isEmpty) return;
    if (_gameId == gameId && _channel != null) return;

    disconnect();
    _closed = false;
    _attempts = 0;
    _gameId = gameId;
    _openSocket();
  }

  void _openSocket() {
    unawaited(_connectAsync());
  }

  Future<void> _connectAsync() async {
    final gameId = _gameId;
    final token = api.token;
    if (_closed || gameId == null || token == null || token.isEmpty) return;

    final params = <String, String>{
      'gameId': gameId,
      'token': token,
      if (api.deviceId.isNotEmpty) 'deviceId': api.deviceId,
    };
    final query = Uri(queryParameters: params).query;
    final url = '${api.wsBaseUrl}/ws/chess?$query';
    final wsUri = Uri.parse(url);

    try {
      await api.ensureCookies();
      if (_closed || _gameId != gameId) return;

      final headers = <String, dynamic>{};
      final cookieHeader = api.cookieHeaderFor(wsUri);
      if (cookieHeader != null && cookieHeader.isNotEmpty) {
        headers[HttpHeaders.cookieHeader] = cookieHeader;
      }

      final socket = await WebSocket.connect(
        url,
        headers: headers.isEmpty ? null : headers,
      ).timeout(const Duration(seconds: 12));

      if (_closed || _gameId != gameId) {
        try {
          await socket.close();
        } catch (_) {}
        return;
      }

      final ch = IOWebSocketChannel(socket);
      _channel = ch;
      connected = true;
      _attempts = 0;
      onConnectionChange?.call(true);

      _sub = ch.stream.listen(
        (raw) {
          if (raw is! String) return;
          try {
            final decoded = jsonDecode(raw);
            if (decoded is! Map) return;
            final data = Map<String, dynamic>.from(decoded);
            final type = (data['type'] ?? '').toString();
            if (type == 'game_state' && data['game'] is Map) {
              final game = ChessGameView.fromJson(Map<String, dynamic>.from(data['game']));
              final ev = data['event'] is Map ? Map<String, dynamic>.from(data['event']) : null;
              onState?.call(game, ev);
            } else if (type == 'emote' && data['by'] != null && data['emote'] != null) {
              onEmote?.call(data['by'].toString(), data['emote'].toString());
            } else if (type == 'ping' && data['ts'] != null) {
              send({'type': 'pong', 'ts': data['ts']});
            } else if (type == 'latency' && data['latency'] is Map) {
              final next = <String, int>{};
              (data['latency'] as Map).forEach((k, v) {
                if (v is num) next[k.toString()] = v.toInt();
              });
              latencies = next;
              onLatency?.call(next);
            } else if (type == 'error') {
              onError?.call((data['code'] ?? 'error').toString());
            }
          } catch (_) {}
        },
        onDone: _handleClose,
        onError: (_) => _handleClose(),
      );
    } catch (_) {
      _handleClose();
    }
  }

  void _handleClose() {
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    connected = false;
    latencies = {};
    onConnectionChange?.call(false);

    if (_closed || _attempts >= 8) return;
    _attempts += 1;
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(milliseconds: 1500), _openSocket);
  }

  bool send(Map<String, dynamic> payload) {
    final ch = _channel;
    if (ch == null) return false;
    try {
      ch.sink.add(jsonEncode(payload));
      return true;
    } catch (_) {
      return false;
    }
  }

  void sendMove(String uci) => send({'type': 'move', 'uci': uci});
  void resign() => send({'type': 'resign'});
  void abort() => send({'type': 'abort'});
  void offerDraw() => send({'type': 'draw_offer'});
  void acceptDraw() => send({'type': 'draw_accept'});
  void declineDraw() => send({'type': 'draw_decline'});
  void sendEmote(String emote) => send({'type': 'emote', 'emote': emote});

  void disconnect() {
    _closed = true;
    _gameId = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    connected = false;
    latencies = {};
  }
}
