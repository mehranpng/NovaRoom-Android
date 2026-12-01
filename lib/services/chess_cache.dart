import '../models/models.dart';

class ChessLobbySnapshot {
  final ChessGameView? currentGame;
  final List<ChessGameView> history;
  final bool hasMore;
  final int updatedAt;

  const ChessLobbySnapshot({
    required this.currentGame,
    required this.history,
    required this.hasMore,
    required this.updatedAt,
  });
}

class ChessLeaderboardSnapshot {
  final List<ChessLeaderboardEntry> entries;
  final ChessLeaderboardStats myStats;
  final int updatedAt;

  const ChessLeaderboardSnapshot({
    required this.entries,
    required this.myStats,
    required this.updatedAt,
  });
}

class ChessProfileSnapshot {
  final List<ChessGameView> history;
  final bool hasMore;
  final int updatedAt;

  const ChessProfileSnapshot({
    required this.history,
    required this.hasMore,
    required this.updatedAt,
  });
}

class ChessCache {
  ChessCache._();

  static final ChessCache instance = ChessCache._();

  static const int _lobbyFreshMs = 10000;
  static const int _leaderboardFreshMs = 30000;
  static const int _profileFreshMs = 15000;
  static const int _maxGames = 200;

  final Map<String, ChessGameView> _gamesById = {};
  final Set<String> _cancelledIds = {};
  final Map<String, ChessProfileSnapshot> _profileSnapshots = {};

  ChessLobbySnapshot? _lobbySnapshot;
  ChessLeaderboardSnapshot? _leaderboardSnapshot;

  ChessLobbySnapshot? getLobbySnapshot() => _lobbySnapshot;

  void setLobbySnapshot({
    required ChessGameView? currentGame,
    required List<ChessGameView> history,
    required bool hasMore,
  }) {
    if (currentGame != null && !isCancelled(currentGame.id)) {
      _gamesById[currentGame.id] = currentGame;
    }
    seedGames(history);
    _lobbySnapshot = ChessLobbySnapshot(
      currentGame: currentGame,
      history: List.unmodifiable(history),
      hasMore: hasMore,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool isLobbyFresh() {
    final snap = _lobbySnapshot;
    if (snap == null) return false;
    return DateTime.now().millisecondsSinceEpoch - snap.updatedAt < _lobbyFreshMs;
  }

  ChessLeaderboardSnapshot? getLeaderboardSnapshot() => _leaderboardSnapshot;

  void setLeaderboardSnapshot({
    required List<ChessLeaderboardEntry> entries,
    required ChessLeaderboardStats myStats,
  }) {
    _leaderboardSnapshot = ChessLeaderboardSnapshot(
      entries: List.unmodifiable(entries),
      myStats: myStats,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool isLeaderboardFresh() {
    final snap = _leaderboardSnapshot;
    if (snap == null) return false;
    return DateTime.now().millisecondsSinceEpoch - snap.updatedAt < _leaderboardFreshMs;
  }

  void seedGames(List<ChessGameView> games) {
    for (final g in games) {
      if (g.id.isNotEmpty) {
        _gamesById[g.id] = g;
      }
    }
    if (_gamesById.length > _maxGames) {
      final keysToRemove = _gamesById.keys.take(_gamesById.length - _maxGames).toList();
      for (final k in keysToRemove) {
        _gamesById.remove(k);
      }
    }
  }

  ChessGameView? getGame(String id) => _gamesById[id];

  void setGame(ChessGameView game) {
    if (game.id.isEmpty) return;
    _gamesById[game.id] = game;
  }

  void markCancelled(String id) {
    _cancelledIds.add(id);
    _gamesById.remove(id);
    if (_lobbySnapshot?.currentGame?.id == id) {
      _lobbySnapshot = ChessLobbySnapshot(
        currentGame: null,
        history: _lobbySnapshot!.history,
        hasMore: _lobbySnapshot!.hasMore,
        updatedAt: _lobbySnapshot!.updatedAt,
      );
    }
  }

  bool isCancelled(String id) => _cancelledIds.contains(id);

  ChessProfileSnapshot? getProfileSnapshot(String userId) => _profileSnapshots[userId];

  void setProfileSnapshot(
    String userId, {
    required List<ChessGameView> history,
    required bool hasMore,
  }) {
    seedGames(history);
    _profileSnapshots[userId] = ChessProfileSnapshot(
      history: List.unmodifiable(history),
      hasMore: hasMore,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool isProfileFresh(String userId) {
    final snap = _profileSnapshots[userId];
    if (snap == null) return false;
    return DateTime.now().millisecondsSinceEpoch - snap.updatedAt < _profileFreshMs;
  }
}
