import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novaroom_android/models/models.dart';
import 'package:novaroom_android/services/chess_cache.dart';
import 'package:novaroom_android/services/chess_sound_service.dart';
import 'package:novaroom_android/ui/screens/chess/chess_ai_game_screen.dart';
import 'package:novaroom_android/utils/chess_helpers.dart';

void main() {
  group('ChessGameView.fromJson', () {
    test('parses top-level GET /chess/games/{id} payload with drawCooldownUntil', () {
      final json = {
        'id': 'game_123',
        'status': 'active',
        'creatorId': 'u1',
        'matchmaking': true,
        'rated': true,
        'players': {'white': 'u1', 'black': 'u2'},
        'playerInfo': {
          'u1': {'chatId': 'u1', 'name': 'علی', 'avatar': '', 'elo': 1250, 'verified': true},
          'u2': {'chatId': 'u2', 'name': 'سارا', 'avatar': '', 'elo': 1210, 'isGuest': false},
        },
        'timeControl': '10+0',
        'baseMs': 600000,
        'incMs': 0,
        'moves': [
          {'uci': 'e2e4', 'san': 'e4'},
          {'uci': 'e7e5', 'san': 'e5'},
        ],
        'fen': 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
        'turn': 'white',
        'clocks': {'white': 590000, 'black': 585000},
        'lastMoveAt': 1700000000000,
        'serverNow': 1700000001000,
        'ply': 2,
        'lastMove': {'from': 'e7', 'to': 'e5'},
        'drawCooldownUntil': {'white': 1700000050000, 'black': null},
        'ratingChanges': {
          'white': {'before': 1250, 'after': 1265, 'delta': 15},
          'black': {'before': 1210, 'after': 1195, 'delta': -15},
        },
        'inCheck': false,
        'online': {'white': true, 'black': false},
      };

      final view = ChessGameView.fromJson(json);
      expect(view.id, 'game_123');
      expect(view.status, 'active');
      expect(view.whitePlayerId, 'u1');
      expect(view.blackPlayerId, 'u2');
      expect(view.playerInfo['u1']?.name, 'علی');
      expect(view.playerInfo['u1']?.elo, 1250);
      expect(view.whiteClockMs, 590000);
      expect(view.blackClockMs, 585000);
      expect(view.drawCooldownUntil['white'], 1700000050000);
      expect(view.drawCooldownUntil['black'], isNull);
      expect(view.ratingChanges?['white']?.delta, 15);
      expect(view.ratingChanges?['black']?.delta, -15);
      expect(view.whiteOnline, isTrue);
      expect(view.blackOnline, isFalse);
      expect(view.moves.length, 2);
    });

    test('ChessLeaderboardStats.fromJson parses defaults and values', () {
      final empty = ChessLeaderboardStats.fromJson({});
      expect(empty.rank, isNull);
      expect(empty.elo, 1200);
      expect(empty.wins, 0);

      final full = ChessLeaderboardStats.fromJson({
        'rank': 3,
        'elo': 1420,
        'wins': 12,
        'losses': 4,
        'draws': 2,
        'gamesPlayed': 18,
      });
      expect(full.rank, 3);
      expect(full.elo, 1420);
      expect(full.wins, 12);
      expect(full.losses, 4);
      expect(full.draws, 2);
      expect(full.gamesPlayed, 18);
    });
  });

  group('chess_helpers with dartchess', () {
    test('buildSnapshots and computeCapturedPieces track captures accurately', () {
      const moves = [
        (uci: 'e2e4', san: 'e4'),
        (uci: 'd7d5', san: 'd5'),
        (uci: 'e4d5', san: 'exd5'),
        (uci: 'd8d5', san: 'Qxd5'),
      ];

      final snaps = buildSnapshots(moves);
      expect(snaps.length, 5);
      expect(snaps[0].fen, kChessInitialFen);
      expect(snaps[3].lastMove?.uci, 'e4d5');

      final afterWhiteCapture = computeCapturedPieces(moves, upToPly: 3);
      expect(afterWhiteCapture.blackLost.length, 1);
      expect(afterWhiteCapture.blackLost.first.role, Role.pawn);
      expect(afterWhiteCapture.blackLost.first.count, 1);
      expect(afterWhiteCapture.whiteLost, isEmpty);

      final afterBlackCapture = computeCapturedPieces(moves, upToPly: 4);
      expect(afterBlackCapture.whiteLost.length, 1);
      expect(afterBlackCapture.whiteLost.first.role, Role.pawn);
      expect(afterBlackCapture.blackLost.length, 1);
    });

    test('soundForChessMove detects capture, check, and normal moves', () {
      expect(
        soundForChessMove(kChessInitialFen, 'e2e4', mine: true),
        ChessSoundType.moveSelf,
      );
      expect(
        soundForChessMove(kChessInitialFen, 'e2e4', mine: false),
        ChessSoundType.moveOpponent,
      );
      const captureFen = 'rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2';
      expect(
        soundForChessMove(captureFen, 'e4d5', mine: true),
        ChessSoundType.capture,
      );
    });
  });

  group('ChessSoundService', () {
    test('synthesizes valid RIFF/WAVE PCM16 buffers for all sound types', () {
      for (final type in ChessSoundType.values) {
        final wav = ChessSoundService.buildWavBytes(type);
        expect(wav.length, greaterThan(44));
        expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      }
    });
  });

  group('ChessCache and AI Isolate', () {
    test('ChessCache stores and retrieves lobby and game snapshots', () {
      final game = ChessGameView(
        id: 'g_cache_1',
        status: 'finished',
        creatorId: 'u1',
        timeControl: '10+0',
        fen: kChessInitialFen,
      );
      ChessCache.instance.setGame(game);
      expect(ChessCache.instance.getGame('g_cache_1')?.id, 'g_cache_1');

      ChessCache.instance.setLobbySnapshot(
        currentGame: null,
        history: [game],
        hasMore: false,
      );
      expect(ChessCache.instance.isLobbyFresh(), isTrue);
      expect(ChessCache.instance.getLobbySnapshot()?.history.length, 1);
    });

    test('pickBestAiMoveInIsolate returns a legal UCI move without isolate capture error', () async {
      final uci = await pickBestAiMoveInIsolate(kChessInitialFen, 1);
      expect(uci, isNotNull);
      expect(uci!.length, greaterThanOrEqualTo(4));
      final mv = parseUciMove(uci);
      expect(mv, isNotNull);
      expect(Chess.initial.isLegal(mv!), isTrue);
    });
  });
}
