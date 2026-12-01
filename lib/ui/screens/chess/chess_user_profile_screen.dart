import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../models/models.dart';
import '../../../services/chess_cache.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/chess_helpers.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/encrypted_avatar.dart';
import '../../widgets/nova_icons.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/screen_transition.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../contact_group_info_screen.dart';
import 'chess_online_game_screen.dart';
import 'chess_shared_widgets.dart';

class ChessUserProfileScreen extends StatefulWidget {
  final ChessLeaderboardEntry entry;

  const ChessUserProfileScreen({super.key, required this.entry});

  @override
  State<ChessUserProfileScreen> createState() => _ChessUserProfileScreenState();
}

class _ChessUserProfileScreenState extends State<ChessUserProfileScreen> {
  static const int _pageSize = 30;

  final ScrollController _scrollController = ScrollController();
  final List<ChessGameView> _history = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    final cache = ChessCache.instance;
    final snap = cache.getProfileSnapshot(widget.entry.user.chatId);
    if (snap != null) {
      _history.addAll(snap.history);
      _hasMore = snap.hasMore;
      _loading = false;
    }
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !cache.isProfileFresh(widget.entry.user.chatId)) {
        unawaited(_loadInitial(silent: snap != null));
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _loadingMore || !_hasMore) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 220) {
      unawaited(_loadMore());
    }
  }

  Future<void> _loadInitial({bool silent = false}) async {
    final state = AppScope.read(context);
    if (!silent) setState(() => _loading = true);
    try {
      final res = await state.api.get(
        '/chess/games/history?userId=${Uri.encodeComponent(widget.entry.user.chatId)}&skip=0&limit=$_pageSize',
      );
      if (!mounted) return;
      if (res is Map && res['games'] is List) {
        final games = (res['games'] as List)
            .whereType<Map>()
            .map((e) => ChessGameView.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        final hasMore = res['hasMore'] == true;
        ChessCache.instance.setProfileSnapshot(
          widget.entry.user.chatId,
          history: games,
          hasMore: hasMore,
        );
        setState(() {
          _history
            ..clear()
            ..addAll(games);
          _hasMore = hasMore;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    final state = AppScope.read(context);
    setState(() => _loadingMore = true);
    try {
      final res = await state.api.get(
        '/chess/games/history?userId=${Uri.encodeComponent(widget.entry.user.chatId)}&skip=${_history.length}&limit=$_pageSize',
      );
      if (!mounted) return;
      if (res is Map && res['games'] is List) {
        final next = (res['games'] as List)
            .whereType<Map>()
            .map((e) => ChessGameView.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        final seen = _history.map((g) => g.id).toSet();
        final hasMore = res['hasMore'] == true;
        setState(() {
          _history.addAll(next.where((g) => !seen.contains(g.id)));
          _hasMore = hasMore;
        });
        ChessCache.instance.setProfileSnapshot(
          widget.entry.user.chatId,
          history: _history,
          hasMore: hasMore,
        );
      } else {
        setState(() => _hasMore = false);
      }
    } catch (_) {
      if (mounted) setState(() => _hasMore = false);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final nova = AppPalette.of(context);
    final entry = widget.entry;
    final user = entry.user;
    final isChamp = entry.rank == 1;
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: NovaSimpleHeaderScaffold(
        title: 'پروفایل شطرنج',
        onBack: () => Navigator.of(context).pop(),
        bodyBuilder: (context, topPadding) => ListView(
          controller: _scrollController,
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, topPadding + 6, 16, 28 + pad.bottom),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: nova.bgSecondary,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: nova.borderPrimary, width: 0.7),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      EncryptedAvatar(
                        avatar: user.avatar,
                        name: user.name,
                        size: 56,
                        isChessChampion: isChamp,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    user.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: nova.textPrimary,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (user.verified) ...[
                                  const SizedBox(width: 4),
                                  const VerifiedBadge(size: 15),
                                ],
                                if (isChamp) ...[
                                  const SizedBox(width: 4),
                                  const ChessChampionBadge(size: 18),
                                ],
                              ],
                            ),
                            if (user.username.isNotEmpty)
                              Text(
                                '@${user.username}',
                                textDirection: TextDirection.ltr,
                                style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: nova.accentSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'امتیاز ${toPersianDigits(entry.elo)}',
                          style: TextStyle(
                            color: nova.accent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _statBox(nova, 'رتبه', toPersianDigits(entry.rank), nova.accent),
                      const SizedBox(width: 8),
                      _statBox(nova, 'برد', toPersianDigits(entry.wins), AppPalette.success(context)),
                      const SizedBox(width: 8),
                      _statBox(nova, 'مساوی', toPersianDigits(entry.draws), nova.textSecondary),
                      const SizedBox(width: 8),
                      _statBox(nova, 'باخت', toPersianDigits(entry.losses), AppPalette.danger(context)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  NovaTapButton(
                    onPressed: () {
                      Navigator.of(context, rootNavigator: true).push(
                        novaPageRoute(
                          visualEffects: state.visualEffects,
                          builder: (_) => ContactGroupInfoScreen(
                            user: user.copyWith(isChessChampion: isChamp),
                          ),
                        ),
                      );
                    },
                    color: nova.accent,
                    borderRadius: BorderRadius.circular(999),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.person_outline_rounded, color: Colors.white, size: 18),
                        SizedBox(width: 6),
                        Text(
                          'مشاهده پروفایل چت',
                          style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Text(
                'سابقه بازی‌ها',
                style: TextStyle(color: nova.textSecondary, fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
            if (_loading)
              Column(
                children: List.generate(
                  4,
                  (_) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: nova.bgSecondary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: nova.borderPrimary, width: 0.7),
                    ),
                    child: const Row(
                      children: [
                        ShimmerBox(width: 40, height: 40, borderRadius: BorderRadius.all(Radius.circular(999))),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShimmerBox(width: 115, height: 13, borderRadius: BorderRadius.all(Radius.circular(6))),
                              SizedBox(height: 6),
                              ShimmerBox(width: 160, height: 11, borderRadius: BorderRadius.all(Radius.circular(6))),
                            ],
                          ),
                        ),
                        ShimmerBox(width: 48, height: 24, borderRadius: BorderRadius.all(Radius.circular(999))),
                      ],
                    ),
                  ),
                ),
              )
            else if (_history.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Center(
                  child: Text('هنوز بازی‌ای ثبت نشده است', style: TextStyle(color: nova.textSecondary)),
                ),
              )
            else ...[
              for (final g in _history) _buildHistoryItem(context, state, nova, g),
              if (_loadingMore)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator(color: nova.accent)),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statBox(NovaColors nova, String label, String value, Color valueColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: nova.bgTertiary,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(color: valueColor, fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(color: nova.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryItem(
    BuildContext context,
    AppState state,
    NovaColors nova,
    ChessGameView g,
  ) {
    final targetId = widget.entry.user.chatId;
    final isWhite = g.whitePlayerId == targetId;
    final oppId = isWhite ? g.blackPlayerId : g.whitePlayerId;
    final opp = oppId != null ? g.playerInfo[oppId] : null;
    final won = (g.result == '1-0' && isWhite) || (g.result == '0-1' && !isWhite);
    final draw = g.result == '1/2-1/2';
    final label = draw ? 'مساوی' : (won ? 'برد' : 'باخت');
    final badgeColor = draw
        ? const Color(0xFFF59E0B)
        : (won ? AppPalette.success(context) : AppPalette.danger(context));
    final reason = describeChessReason(g.reason);
    final moveCount = (g.ply / 2).ceil();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NovaTapButton(
        onPressed: () {
          pushChessSubpage(
            context,
            state,
            ChessOnlineGameScreen(gameId: g.id, initialGame: g),
          );
        },
        color: nova.bgSecondary,
        borderRadius: BorderRadius.circular(999),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            if (opp?.isGuest == true)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: nova.bgTertiary, shape: BoxShape.circle),
                child: Icon(Icons.person_outline_rounded, color: nova.textSecondary, size: 20),
              )
            else
              EncryptedAvatar(
                avatar: opp?.avatar,
                name: opp?.name ?? 'حریف',
                size: 40,
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    opp?.name ?? 'حریف',
                    style: TextStyle(color: nova.textPrimary, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatChessTimeControl(g.timeControl)}${reason.isNotEmpty ? ' • $reason' : ''} • ${toPersianDigits(moveCount)} حرکت',
                    style: TextStyle(color: nova.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                label,
                style: TextStyle(color: badgeColor, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
