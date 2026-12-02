import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'chess_champion_3d.dart';
import 'edge_blur.dart';
import 'emoji_text.dart';
import 'encrypted_avatar.dart';
import 'nova_icons.dart';
import 'nova_tap_button.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';

class TelegramProfileSnapScrollPhysics extends ClampingScrollPhysics {
  final double expandedDelta;
  final bool Function() canExpand;
  final bool Function() isExpanded;
  final bool Function() expandedAtRest;

  static final SpringDescription _snapSpring =
      SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 340.0,
    ratio: 1.0,
  );

  const TelegramProfileSnapScrollPhysics({
    required this.expandedDelta,
    required this.canExpand,
    required this.isExpanded,
    required this.expandedAtRest,
    super.parent,
  });

  static ScrollPhysics? _stripBouncing(ScrollPhysics? ancestor) {
    if (ancestor == null) return null;
    if (ancestor is BouncingScrollPhysics) {
      return _stripBouncing(ancestor.parent);
    }
    return ancestor;
  }

  @override
  TelegramProfileSnapScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return TelegramProfileSnapScrollPhysics(
      expandedDelta: expandedDelta,
      canExpand: canExpand,
      isExpanded: isExpanded,
      expandedAtRest: expandedAtRest,
      parent: buildParent(_stripBouncing(ancestor)),
    );
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final minExtent = (canExpand() && expandedDelta > 0)
        ? 0.0
        : math.min(expandedDelta, position.maxScrollExtent);
    if (value < position.pixels && position.pixels <= minExtent) {
      return value - position.pixels;
    }
    if (value < minExtent && minExtent < position.pixels) {
      return value - minExtent;
    }
    if (position.maxScrollExtent <= position.pixels &&
        position.pixels < value) {
      return value - position.pixels;
    }
    if (position.pixels < position.maxScrollExtent &&
        position.maxScrollExtent < value) {
      return value - position.maxScrollExtent;
    }
    return 0.0;
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final pixels = position.pixels;
    final tol = toleranceFor(position);
    final expandable = canExpand() && expandedDelta > 0;

    if (expandable && pixels > 0.0 && pixels < expandedDelta) {
      final double target;
      if (velocity < -200.0) {
        target = 0.0;
      } else if (velocity > 160.0) {
        target = expandedDelta;
      } else if (expandedAtRest()) {
        target = pixels >= expandedDelta * 0.18 ? expandedDelta : 0.0;
      } else if (isExpanded()) {
        target = 0.0;
      } else {
        target = expandedDelta;
      }
      if ((target - pixels).abs() < tol.distance &&
          velocity.abs() < tol.velocity) {
        return null;
      }
      return ScrollSpringSimulation(
        _snapSpring,
        pixels,
        target,
        velocity,
        tolerance: tol,
      );
    }

    final sim = super.createBallisticSimulation(position, velocity);
    if (sim != null && expandedDelta > 0 && pixels >= expandedDelta) {
      final end = sim.x(double.infinity);
      if (!expandable && end < expandedDelta) {
        return ScrollSpringSimulation(
          _snapSpring,
          pixels,
          expandedDelta,
          velocity.clamp(-1200.0, 1200.0),
          tolerance: tol,
        );
      }
      if (expandable && end < expandedDelta) {
        if (end < expandedDelta * 0.5) {
          return ScrollSpringSimulation(
            _snapSpring,
            pixels,
            0.0,
            velocity,
            tolerance: tol,
          );
        }
        return ScrollSpringSimulation(
          _snapSpring,
          pixels,
          expandedDelta,
          velocity.clamp(-1200.0, 1200.0),
          tolerance: tol,
        );
      }
    }
    return sim;
  }
}

class TelegramProfileActionItem {
  final IconData? icon;
  final Widget Function(Color color, bool filled)? iconBuilder;
  final String label;
  final VoidCallback? onTap;
  final bool isDanger;
  final String? badgeText;

  const TelegramProfileActionItem({
    this.icon,
    this.iconBuilder,
    required this.label,
    required this.onTap,
    this.isDanger = false,
    this.badgeText,
  });
}

class TelegramProfileActionsRow extends StatelessWidget {
  final List<TelegramProfileActionItem> items;
  final double expandProgress;

  const TelegramProfileActionsRow({
    super.key,
    required this.items,
    this.expandProgress = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final nova = AppPalette.of(context);
    final dangerColor = AppPalette.danger(context);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _TelegramActionTile(
                item: items[i],
                nova: nova,
                dangerColor: dangerColor,
                expandProgress: expandProgress,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TelegramActionTile extends StatefulWidget {
  final TelegramProfileActionItem item;
  final NovaColors nova;
  final Color dangerColor;
  final double expandProgress;

  const _TelegramActionTile({
    required this.item,
    required this.nova,
    required this.dangerColor,
    required this.expandProgress,
  });

  @override
  State<_TelegramActionTile> createState() => _TelegramActionTileState();
}

class _TelegramActionTileState extends State<_TelegramActionTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _scale;

  static final ImageFilter _tileBlur = ImageFilter.blur(
    sigmaX: 16,
    sigmaY: 16,
    tileMode: TileMode.clamp,
  );

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 260),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(
        parent: _pressCtrl,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutBack,
      ),
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final nova = widget.nova;
    final dangerColor = widget.dangerColor;
    final expandProgress = widget.expandProgress;

    final baseFg = item.isDanger ? dangerColor : nova.accent;
    final fg = Color.lerp(baseFg, Colors.white, expandProgress)!;

    final defaultBg = item.isDanger
        ? dangerColor.withValues(alpha: nova.isDark ? 0.16 : 0.10)
        : (nova.blurEffect
            ? nova.bgSecondary.withValues(alpha: nova.isDark ? 0.72 : 0.80)
            : nova.bgSecondary);
    final expandedBg = item.isDanger
        ? Color.alphaBlend(
            dangerColor.withValues(alpha: 0.28),
            const Color(0x52000000),
          )
        : const Color(0x52000000);
    final bg = Color.lerp(defaultBg, expandedBg, expandProgress)!;

    final defaultBorder = item.isDanger
        ? dangerColor.withValues(alpha: 0.22)
        : (nova.isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.06));
    final expandedBorder = Colors.white.withValues(alpha: 0.15);
    final borderColor = Color.lerp(defaultBorder, expandedBorder, expandProgress)!;

    final radius = BorderRadius.circular(16);
    final backdropKey = BackdropGroup.of(context)?.backdropKey;

    final iconWidget = item.iconBuilder != null
        ? item.iconBuilder!(fg, true)
        : Icon(item.icon ?? Icons.circle_outlined, size: 22, color: fg);

    final tileMaterial = Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor, width: 0.7),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        splashColor: fg.withValues(alpha: 0.18),
        highlightColor: fg.withValues(alpha: 0.09),
        onHighlightChanged: (pressed) {
          if (item.onTap == null) return;
          if (pressed) {
            _pressCtrl.forward();
          } else if (_pressCtrl.isAnimating || _pressCtrl.value > 0) {
            _pressCtrl.reverse();
          }
        },
        onTap: item.onTap,
        child: SizedBox(
          height: 58,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    iconWidget,
                    if (item.badgeText != null && item.badgeText!.isNotEmpty)
                      Positioned(
                        top: -4,
                        right: -8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: fg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.badgeText!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final clipped = nova.blurEffect
        ? ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: _tileBlur,
              backdropGroupKey: backdropKey,
              child: tileMaterial,
            ),
          )
        : ClipRRect(borderRadius: radius, child: tileMaterial);

    return ScaleTransition(
      scale: _scale,
      child: clipped,
    );
  }
}

class TelegramProfileScaffold extends StatefulWidget {
  final String avatar;
  final String name;
  final bool verified;
  final bool isGroup;
  final bool isChessChampion;
  final String subtitle;
  final bool subtitleIsAccent;
  final String? secondarySubtitle;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget> trailingActions;
  final bool showCameraBadge;
  final bool updatingAvatar;
  final VoidCallback? onCameraTap;
  final VoidCallback? onEmptyAvatarTap;
  final void Function(Uint8List bytes)? onOpenFullScreenAvatar;
  final String? avatarHeroTag;
  final List<TelegramProfileActionItem> actionItems;
  final List<Widget> children;
  final double extraTopOffset;
  final double bottomPadding;
  final bool initialExpanded;
  final Listenable? scrollToTopListenable;

  const TelegramProfileScaffold({
    super.key,
    required this.avatar,
    required this.name,
    this.verified = false,
    this.isGroup = false,
    this.isChessChampion = false,
    required this.subtitle,
    this.subtitleIsAccent = false,
    this.secondarySubtitle,
    this.showBack = true,
    this.onBack,
    this.trailingActions = const [],
    this.showCameraBadge = false,
    this.updatingAvatar = false,
    this.onCameraTap,
    this.onEmptyAvatarTap,
    this.onOpenFullScreenAvatar,
    this.avatarHeroTag,
    this.actionItems = const [],
    required this.children,
    this.extraTopOffset = 0.0,
    this.bottomPadding = 32.0,
    this.initialExpanded = false,
    this.scrollToTopListenable,
  });

  @override
  State<TelegramProfileScaffold> createState() => _TelegramProfileScaffoldState();
}

class _TelegramProfileScaffoldState extends State<TelegramProfileScaffold>
    with SingleTickerProviderStateMixin {
  ScrollController? _scrollController;
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0.0);
  late final AnimationController _expandCtrl;
  late final Listenable _headerListenable;
  double _lastExpandedDelta = -1.0;

  bool _isExpanded = false;
  bool _expandedAtRest = false;
  bool _expandArmed = true;
  bool _openingByTap = false;
  bool _appliedInitialExpand = false;
  int _tapExpandSeq = 0;
  int _lastHapticMs = 0;

  Uint8List? _avatarBytes;
  String? _loadedAvatarKey;

  static final ImageFilter _badgeBlur = ImageFilter.blur(
    sigmaX: 14,
    sigmaY: 14,
    tileMode: TileMode.clamp,
  );

  bool get _hasAvatar => widget.avatar.trim().isNotEmpty;

  bool get _canExpand => _hasAvatar && _avatarBytes != null;

  @override
  void initState() {
    super.initState();
    _expandCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      reverseDuration: const Duration(milliseconds: 250),
    );
    _headerListenable = Listenable.merge([_scrollOffset, _expandCtrl]);
    widget.scrollToTopListenable?.addListener(_scrollToTop);
  }

  void _scrollToTop() {
    final ctrl = _scrollController;
    if (!mounted || ctrl == null || !ctrl.hasClients) return;
    final topOffset = _lastExpandedDelta > 0 ? _lastExpandedDelta : 0.0;
    if ((ctrl.offset - topOffset).abs() > 1.0) {
      if (AppScope.read(context).visualEffects) {
        ctrl.animateTo(
          topOffset,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );
      } else {
        ctrl.jumpTo(topOffset);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAvatar();
  }

  @override
  void didUpdateWidget(covariant TelegramProfileScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToTopListenable != widget.scrollToTopListenable) {
      oldWidget.scrollToTopListenable?.removeListener(_scrollToTop);
      widget.scrollToTopListenable?.addListener(_scrollToTop);
    }
    if (oldWidget.avatar != widget.avatar) {
      _loadAvatar();
    }
  }

  @override
  void dispose() {
    widget.scrollToTopListenable?.removeListener(_scrollToTop);
    _scrollController?.removeListener(_onScroll);
    _scrollController?.dispose();
    _scrollOffset.dispose();
    _expandCtrl.dispose();
    super.dispose();
  }

  void _ensureScrollController(double expandedDelta) {
    if (_scrollController == null) {
      _lastExpandedDelta = expandedDelta;
      final startExpanded =
          widget.initialExpanded && _canExpand && expandedDelta > 0;
      if (startExpanded) {
        _appliedInitialExpand = true;
        _isExpanded = true;
        _expandedAtRest = true;
        _expandArmed = false;
        _expandCtrl.value = 1.0;
      }
      final initialOffset = startExpanded ? 0.0 : expandedDelta;
      _scrollController = ScrollController(initialScrollOffset: initialOffset);
      _scrollController!.addListener(_onScroll);
      _scrollOffset.value = initialOffset;
    } else if ((_lastExpandedDelta - expandedDelta).abs() > 1.0) {
      final wasDefault = (_scrollOffset.value - _lastExpandedDelta).abs() < 2.0;
      _lastExpandedDelta = expandedDelta;
      if (wasDefault && _scrollController!.hasClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scrollController!.hasClients) {
            _scrollController!.jumpTo(expandedDelta);
            _scrollOffset.value = expandedDelta;
          }
        });
      }
    }
  }

  void _onScroll() {
    final ctrl = _scrollController;
    if (ctrl == null || !ctrl.hasClients) return;
    final offset = ctrl.offset;
    _scrollOffset.value = offset;
    if (!_canExpand || _lastExpandedDelta <= 0) {
      if (_isExpanded) {
        _setExpanded(false, haptic: false);
      }
      return;
    }
    final pullRatio =
        ((_lastExpandedDelta - offset) / _lastExpandedDelta).clamp(0.0, 1.0);
    if (pullRatio <= 0.25) {
      _expandArmed = true;
    }
    if (_isExpanded) {
      if (pullRatio >= 0.92) {
        _expandedAtRest = true;
        _openingByTap = false;
      }
      if (_openingByTap) return;
      final collapseThreshold = _expandedAtRest ? 0.72 : 0.22;
      if (pullRatio <= collapseThreshold) {
        _expandedAtRest = false;
        _expandArmed = pullRatio <= 0.25;
        _setExpanded(false, haptic: true);
      }
    } else {
      if ((_expandArmed && pullRatio >= 0.36) || pullRatio >= 0.88) {
        _expandArmed = false;
        _expandedAtRest = pullRatio >= 0.92;
        _setExpanded(true, haptic: true);
      }
    }
  }

  Future<void> _loadAvatar() async {
    final val = widget.avatar.trim();
    if (val.isEmpty) {
      if (_avatarBytes != null || _loadedAvatarKey != null) {
        setState(() {
          _avatarBytes = null;
          _loadedAvatarKey = null;
        });
      }
      if (_isExpanded) {
        _setExpanded(false, haptic: false);
      }
      return;
    }
    if (_loadedAvatarKey == val && _avatarBytes != null) return;
    _loadedAvatarKey = val;
    final state = AppScope.read(context);
    final syncBytes = state.files.getCachedAvatarSync(val);
    if (syncBytes != null) {
      if (_avatarBytes != syncBytes) {
        _avatarBytes = syncBytes;
        if (mounted) setState(() {});
      }
      return;
    }
    final data = await state.files.fetchAndDecryptAvatar(val);
    if (!mounted || _loadedAvatarKey != val) return;
    setState(() => _avatarBytes = data);
    if (data != null &&
        widget.initialExpanded &&
        !_appliedInitialExpand &&
        _lastExpandedDelta > 0 &&
        (_scrollOffset.value - _lastExpandedDelta).abs() < 4.0) {
      _appliedInitialExpand = true;
      _isExpanded = true;
      _expandedAtRest = true;
      _expandArmed = false;
      _expandCtrl.value = 1.0;
      if (_scrollController != null && _scrollController!.hasClients) {
        _scrollController!.jumpTo(0.0);
        _scrollOffset.value = 0.0;
      }
    }
    if (data == null && _isExpanded) {
      _setExpanded(false, haptic: false);
    }
  }

  void _setExpanded(bool expand, {bool haptic = true}) {
    if (expand && !_canExpand) return;
    if (_isExpanded == expand) return;
    _isExpanded = expand;
    if (!expand) {
      _expandedAtRest = false;
      _openingByTap = false;
      _tapExpandSeq++;
    }
    if (haptic) {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastHapticMs >= 180) {
        _lastHapticMs = now;
        if (expand) {
          HapticFeedback.mediumImpact();
        } else {
          HapticFeedback.selectionClick();
        }
      }
    }
    final visualEffects = AppScope.read(context).visualEffects;
    if (expand) {
      if (visualEffects) {
        _expandCtrl.forward();
      } else {
        _expandCtrl.value = 1.0;
      }
    } else {
      if (visualEffects) {
        _expandCtrl.reverse();
      } else {
        _expandCtrl.value = 0.0;
      }
    }
  }

  void _scheduleScrollToTop(int seq) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || seq != _tapExpandSeq || !_isExpanded) return;
      final ctrl = _scrollController;
      if (ctrl == null || !ctrl.hasClients) {
        _openingByTap = false;
        return;
      }
      final state = AppScope.read(context);
      if (state.visualEffects) {
        ctrl
            .animateTo(
              0.0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOutCubic,
            )
            .whenComplete(() {
          if (!mounted || seq != _tapExpandSeq) return;
          _openingByTap = false;
          if (ctrl.hasClients && ctrl.offset <= 1.0) {
            _expandedAtRest = true;
          }
        });
      } else {
        ctrl.jumpTo(0.0);
        _scrollOffset.value = 0.0;
        _expandedAtRest = true;
        _openingByTap = false;
      }
    });
  }

  void _handleAvatarTap(double expandedDelta) {
    if (!_isExpanded) {
      if (_canExpand && expandedDelta > 0) {
        final seq = ++_tapExpandSeq;
        _openingByTap = true;
        _expandArmed = false;
        _setExpanded(true, haptic: true);
        _scheduleScrollToTop(seq);
      } else if (widget.onEmptyAvatarTap != null) {
        widget.onEmptyAvatarTap!();
      }
    } else {
      final ctrl = _scrollController;
      if (ctrl != null && ctrl.hasClients && ctrl.offset > 1.0) {
        final seq = ++_tapExpandSeq;
        _openingByTap = true;
        _scheduleScrollToTop(seq);
      }
    }
  }

  void _handleAvatarLongPress() {
    if (_avatarBytes != null && widget.onOpenFullScreenAvatar != null) {
      HapticFeedback.mediumImpact();
      widget.onOpenFullScreenAvatar!.call(_avatarBytes!);
    }
  }

  String _initials(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return '?';
    final parts = clean.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return clean[0].toUpperCase();
  }

  bool _hasPersianOrArabic(String text) {
    return RegExp(r'[\u0590-\u08FF\uFB50-\uFEFF]').hasMatch(text);
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final topPad = pad.top + widget.extraTopOffset;
    final bottomPad = widget.bottomPadding + pad.bottom;

    final hasActions = widget.actionItems.isNotEmpty;
    final hasSecondary =
        widget.secondarySubtitle != null && widget.secondarySubtitle!.isNotEmpty;

    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final nameLineHeight = (25.0 * 1.42 * textScale).ceilToDouble();
    final subtitleLineHeight = (13.0 * 1.42 * textScale).ceilToDouble();
    final textBlockHeight = nameLineHeight + 4.0 + subtitleLineHeight;

    final circleTopBase = topPad + 54.0;
    final defaultTextTopBase = circleTopBase + 96.0 + 12.0;
    final defaultActionsTopBase = defaultTextTopBase + textBlockHeight + 14.0;
    final defaultHeaderHeight = hasActions
        ? (defaultActionsTopBase + 58.0 + 12.0)
        : (defaultTextTopBase + textBlockHeight + 14.0);

    final grad = avatarGradientForName(widget.name);
    final nameIsRtl = _hasPersianOrArabic(widget.name) || !isLtrText(widget.name);
    final subtitleIsRtl = _hasPersianOrArabic(widget.subtitle);

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : size.width;
        final viewportHeight =
            constraints.hasBoundedHeight ? constraints.maxHeight : size.height;

        final rawExpandedPhotoHeight = math.max(
          defaultHeaderHeight + 110.0,
          (screenWidth + (hasActions ? 26.0 : 0.0)).clamp(360.0, 480.0),
        );
        final expandedPhotoHeight =
            _hasAvatar ? rawExpandedPhotoHeight : defaultHeaderHeight;
        final expandedDelta =
            math.max(0.0, expandedPhotoHeight - defaultHeaderHeight);

        _ensureScrollController(expandedDelta);

        final minBodyHeight = math.max(
          0.0,
          viewportHeight - defaultHeaderHeight - 12.0 - bottomPad + 1.0,
        );

        return _ProfileHeaderPassThroughStack(
          children: [
            Positioned.fill(
              child: ListView(
                controller: _scrollController,
                physics: TelegramProfileSnapScrollPhysics(
                  expandedDelta: expandedDelta,
                  canExpand: () => _canExpand,
                  isExpanded: () => _isExpanded,
                  expandedAtRest: () => _expandedAtRest,
                ),
                padding: EdgeInsets.fromLTRB(
                  16,
                  expandedPhotoHeight + 12.0,
                  16,
                  bottomPad,
                ),
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minBodyHeight),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.children,
                    ),
                  ),
                ],
              ),
            ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AnimatedBuilder(
            animation: _headerListenable,
            builder: (context, _) {
              final offset = _scrollOffset.value;
              final expandProgress =
                  Curves.easeInOutCubic.transform(_expandCtrl.value);

              final collapseOffset = math.max(0.0, offset - expandedDelta);
              final pullOffset =
                  expandedDelta > 0 ? math.max(0.0, expandedDelta - offset) : 0.0;
              final pullRatio = expandedDelta > 0
                  ? (pullOffset / expandedDelta).clamp(0.0, 1.0)
                  : 0.0;
              final headerFadeProgress = expandProgress > 0.01
                  ? 0.0
                  : (collapseOffset / 28.0).clamp(0.0, 1.0);

              final headerHeight =
                  (expandedPhotoHeight - offset).clamp(0.0, expandedPhotoHeight + 80.0);
              final headerVisible =
                  (defaultHeaderHeight - collapseOffset) > -40.0 ||
                      expandProgress > 0.01;

              final pullScale = 1.0 +
                  (pullRatio.clamp(0.0, 0.33) / 0.33) *
                      0.08 *
                      (1.0 - expandProgress);
              final scrollShift = expandedDelta - offset;
              final circleSize = 96.0 * pullScale;
              final circleLeft = (screenWidth - circleSize) / 2.0;
              final circleTop = circleTopBase + scrollShift;

              final avatarLeft = lerpDouble(circleLeft, 0.0, expandProgress)!;
              final avatarTop = lerpDouble(circleTop, 0.0, expandProgress)!;
              final avatarWidth = lerpDouble(circleSize, screenWidth, expandProgress)!;
              final avatarHeight =
                  lerpDouble(circleSize, headerHeight, expandProgress)!;
              final avatarRadius = lerpDouble(circleSize / 2.0, 0.0, expandProgress)!;

              final defaultTextTop = defaultTextTopBase + scrollShift;
              final expandedActionsTop = headerHeight - 68.0;
              final expandedTextTop = hasActions
                  ? (expandedActionsTop - textBlockHeight - 14.0)
                  : (headerHeight - textBlockHeight - 18.0);
              final textTop = lerpDouble(defaultTextTop, expandedTextTop, expandProgress)!;

              final defaultActionsTop = defaultActionsTopBase + scrollShift;
              final actionsTop = lerpDouble(defaultActionsTop, expandedActionsTop, expandProgress)!;

              final defaultSubtitleColor =
                  widget.subtitleIsAccent ? nova.accent : nova.textSecondary;
              final subtitleColor = Color.lerp(
                defaultSubtitleColor,
                Colors.white.withValues(alpha: 0.90),
                expandProgress,
              )!;
              final titleColor = Color.lerp(
                nova.textPrimary,
                Colors.white,
                expandProgress,
              )!;

              final nameFontSize = lerpDouble(22.0, 25.0, expandProgress)!;
              final textAlignX = lerpDouble(0.0, -1.0, expandProgress)!;
              final cameraLeft = lerpDouble(
                avatarLeft + avatarWidth - 32.0,
                screenWidth - 62.0,
                expandProgress,
              )!;
              final cameraTop = lerpDouble(
                avatarTop + avatarHeight - 32.0,
                expandedTextTop + 6.0,
                expandProgress,
              )!;

              Widget avatarCore;
              if (_avatarBytes != null) {
                avatarCore = Image.memory(
                  _avatarBytes!,
                  width: avatarWidth,
                  height: avatarHeight,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                );
              } else {
                avatarCore = Container(
                  width: avatarWidth,
                  height: avatarHeight,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: grad,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      _initials(widget.name),
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: lerpDouble(
                          circleSize * 0.36,
                          82.0,
                          expandProgress,
                        )!,
                        fontFamily:
                            _hasPersianOrArabic(widget.name) ? 'Vazir' : 'Nunito',
                        fontFamilyFallback: const ['Vazir', 'Nunito', 'sans-serif'],
                      ),
                    ),
                  ),
                );
              }

              final avatarDisplay = ClipRRect(
                borderRadius: BorderRadius.circular(avatarRadius),
                child: SizedBox(
                  width: avatarWidth,
                  height: avatarHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      avatarCore,
                      if (expandProgress > 0.02)
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          height: hasActions ? 156.0 : 96.0,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: expandProgress,
                              child: nova.blurEffect
                                  ? EdgeBlur(
                                      edge: BlurEdge.bottom,
                                      sigma: 24 * expandProgress,
                                      curve: Curves.easeOut,
                                      tint: Colors.black.withValues(alpha: 0.36 * expandProgress),
                                      fallbackColor:
                                          Colors.black.withValues(alpha: 0.68 * expandProgress),
                                    )
                                  : DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: [
                                            Colors.black.withValues(alpha: 0.72 * expandProgress),
                                            Colors.transparent,
                                          ],
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      if (widget.updatingAvatar)
                        Container(
                          color: Colors.black.withValues(alpha: 0.45),
                          child: const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );

              final badgeBackdropKey = BackdropGroup.of(context)?.backdropKey;

              return BackdropGroup(
                child: SizedBox(
                  width: screenWidth,
                  height: math.max(headerHeight, topPad + 64.0),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (headerVisible) ...[
                        Positioned(
                          left: avatarLeft,
                          top: avatarTop,
                          width: avatarWidth,
                          height: avatarHeight,
                          child: GestureDetector(
                            onTap: () => _handleAvatarTap(expandedDelta),
                            onLongPress: _handleAvatarLongPress,
                            child: widget.avatarHeroTag != null && _avatarBytes != null
                                ? Hero(
                                    tag: widget.avatarHeroTag!,
                                    child: avatarDisplay,
                                  )
                                : avatarDisplay,
                          ),
                        ),
                        if (widget.showCameraBadge)
                          Positioned(
                            left: cameraLeft,
                            top: cameraTop,
                            child: NovaTapButton(
                              onPressed: widget.updatingAvatar
                                  ? null
                                  : (widget.onCameraTap ?? widget.onEmptyAvatarTap),
                              borderRadius: BorderRadius.circular(999),
                              child: ClipOval(
                                child: BackdropFilter(
                                  filter: _badgeBlur,
                                  backdropGroupKey: badgeBackdropKey,
                                  child: Container(
                                    width: lerpDouble(32.0, 42.0, expandProgress)!,
                                    height: lerpDouble(32.0, 42.0, expandProgress)!,
                                    decoration: BoxDecoration(
                                      color: Color.lerp(
                                        nova.accent,
                                        const Color(0x5A000000),
                                        expandProgress,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Color.lerp(
                                          nova.bgPrimary,
                                          Colors.white.withValues(alpha: 0.25),
                                          expandProgress,
                                        )!,
                                        width: 2.0,
                                      ),
                                    ),
                                    child: Center(
                                      child: TgProfilePhotoIcon(
                                        size: lerpDouble(16.0, 20.0, expandProgress)!,
                                        color: Colors.white,
                                        filled: true,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: 20.0,
                          right: lerpDouble(
                            20.0,
                            widget.showCameraBadge ? 72.0 : 20.0,
                            expandProgress,
                          )!,
                          top: textTop,
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                  alignment: Alignment(textAlignX, 0.0),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: IgnorePointer(
                                          child: EmojiText(
                                            widget.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textDirection: nameIsRtl
                                                ? TextDirection.rtl
                                                : TextDirection.ltr,
                                            style: TextStyle(
                                              fontSize: nameFontSize,
                                              fontWeight: FontWeight.w800,
                                              color: titleColor,
                                              fontFamily: nameIsRtl ? 'Vazir' : 'Nunito',
                                              fontFamilyFallback: const [
                                                'Vazir',
                                                'Nunito',
                                                'sans-serif',
                                              ],
                                              shadows: expandProgress > 0.01
                                                  ? [
                                                      Shadow(
                                                        color: Colors.black.withValues(
                                                          alpha: 0.45 * expandProgress,
                                                        ),
                                                        blurRadius: 8.0 * expandProgress,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (widget.verified) ...[
                                        const SizedBox(width: 6),
                                        const IgnorePointer(
                                          child: VerifiedBadge(size: 19),
                                        ),
                                      ],
                                      if (widget.isChessChampion) ...[
                                        const SizedBox(width: 6),
                                        ChessChampionProfileBadge(
                                          size: 27,
                                          showEntranceHint: true,
                                          onTap: () => showChessChampionSheet(
                                            context,
                                            ownerName: widget.name,
                                            ownerAvatar: widget.avatar,
                                            ownerVerified: widget.verified,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 3),
                                IgnorePointer(
                                  child: Align(
                                    alignment: Alignment(textAlignX, 0.0),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            widget.subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textDirection: subtitleIsRtl
                                                ? TextDirection.rtl
                                                : TextDirection.ltr,
                                            style: TextStyle(
                                              fontSize:
                                                  lerpDouble(12.2, 12.6, expandProgress)!,
                                              fontWeight: FontWeight.w500,
                                              color: subtitleColor,
                                              shadows: expandProgress > 0.01
                                                  ? [
                                                      Shadow(
                                                        color: Colors.black.withValues(
                                                          alpha: 0.40 * expandProgress,
                                                        ),
                                                        blurRadius: 6.0 * expandProgress,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                          ),
                                        ),
                                        if (hasSecondary) ...[
                                          Text(
                                            ' • ',
                                            style: TextStyle(
                                              fontSize: 12.2,
                                              color: subtitleColor.withValues(alpha: 0.7),
                                            ),
                                          ),
                                          Text(
                                            widget.secondarySubtitle!,
                                            textDirection: TextDirection.ltr,
                                            style: TextStyle(
                                              fontSize: 12.2,
                                              fontFamily: 'Nunito',
                                              color: Color.lerp(
                                                nova.textSecondary,
                                                Colors.white.withValues(alpha: 0.85),
                                                expandProgress,
                                              )!,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (hasActions)
                          Positioned(
                            left: 16.0,
                            right: 16.0,
                            top: actionsTop,
                            child: TelegramProfileActionsRow(
                              items: widget.actionItems,
                              expandProgress: expandProgress,
                            ),
                          ),
                      ],
                      if (headerFadeProgress > 0.005)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: TelegramTopScrollFade(
                            progress: headerFadeProgress,
                            height: topPad + 48.0,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AnimatedBuilder(
            animation: _expandCtrl,
            builder: (context, _) {
              final expandProgress =
                  Curves.easeInOutCubic.transform(_expandCtrl.value);
              final defaultGlassFill = nova.blurEffect
                  ? Color.alphaBlend(
                      nova.bgSecondary.withValues(alpha: nova.isDark ? 0.80 : 0.84),
                      nova.bgPrimary.withValues(alpha: 0.55),
                    )
                  : nova.bgSecondary;
              final headerBarColor = expandProgress > 0.01
                  ? Color.lerp(defaultGlassFill, const Color(0x52000000), expandProgress)
                  : null;
              final headerIconColor = Color.lerp(
                nova.textPrimary,
                Colors.white,
                expandProgress,
              )!;

              return BackdropGroup(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(8, topPad + 5, 8, 5),
                  child: SizedBox(
                    height: 46,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        children: [
                          if (widget.showBack)
                            NovaHeaderBackButton(
                              color: headerBarColor,
                              iconColor: headerIconColor,
                              onPressed: widget.onBack,
                            )
                          else
                            const SizedBox(width: 44),
                          const Spacer(),
                          if (widget.trailingActions.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 0; i < widget.trailingActions.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 6),
                                  _AdaptiveHeaderButton(
                                    color: headerBarColor,
                                    iconColor: headerIconColor,
                                    child: widget.trailingActions[i],
                                  ),
                                ],
                              ],
                            )
                          else
                            const SizedBox(width: 44),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
      },
    );
  }
}

class _ProfileHeaderPassThroughStack extends Stack {
  const _ProfileHeaderPassThroughStack({required super.children});

  @override
  RenderStack createRenderObject(BuildContext context) {
    return _RenderProfileHeaderPassThroughStack(
      alignment: alignment,
      textDirection: textDirection ?? Directionality.maybeOf(context),
      fit: fit,
      clipBehavior: clipBehavior,
    );
  }
}

class _RenderProfileHeaderPassThroughStack extends RenderStack {
  _RenderProfileHeaderPassThroughStack({
    super.alignment,
    super.textDirection,
    super.fit,
    super.clipBehavior,
  });

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final topBar = lastChild;
    if (topBar != null) {
      final topBarData = topBar.parentData! as StackParentData;
      final topBarHit = result.addWithPaintOffset(
        offset: topBarData.offset,
        position: position,
        hitTest: (BoxHitTestResult result, Offset transformed) {
          return topBar.hitTest(result, position: transformed);
        },
      );
      if (topBarHit) return true;
    }

    var anyHit = false;
    RenderBox? child =
        topBar == null ? lastChild : (topBar.parentData! as StackParentData).previousSibling;
    while (child != null) {
      final childParentData = child.parentData! as StackParentData;
      final isHit = result.addWithPaintOffset(
        offset: childParentData.offset,
        position: position,
        hitTest: (BoxHitTestResult result, Offset transformed) {
          return child!.hitTest(result, position: transformed);
        },
      );
      if (isHit) {
        anyHit = true;
      }
      child = childParentData.previousSibling;
    }
    return anyHit;
  }
}

class _AdaptiveHeaderButton extends StatelessWidget {
  final Color? color;
  final Color iconColor;
  final Widget child;

  const _AdaptiveHeaderButton({
    required this.color,
    required this.iconColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return IconTheme(
      data: IconThemeData(color: iconColor, size: 20),
      child: TelegramHeaderGlassBox(
        width: 44,
        height: 44,
        color: color,
        child: child,
      ),
    );
  }
}

class TelegramBlurredMenuItem<T> {
  final T value;
  final Widget icon;
  final String label;
  final bool isDanger;

  const TelegramBlurredMenuItem({
    required this.value,
    required this.icon,
    required this.label,
    this.isDanger = false,
  });
}

Future<T?> showTelegramBlurredMenu<T>(
  BuildContext context, {
  required GlobalKey anchorKey,
  required List<TelegramBlurredMenuItem<T>> items,
}) async {
  final box = anchorKey.currentContext?.findRenderObject() as RenderBox?;
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (box == null || overlay == null || items.isEmpty) return null;

  final nova = AppPalette.of(context);
  final dangerColor = AppPalette.danger(context);
  final pos = box.localToGlobal(Offset.zero, ancestor: overlay);
  final top = pos.dy + box.size.height + 6;
  final isRight = (pos.dx + box.size.width / 2) >= overlay.size.width / 2;
  final left = isRight ? null : pos.dx.clamp(12.0, overlay.size.width - 230.0);
  final right = isRight
      ? (overlay.size.width - (pos.dx + box.size.width))
          .clamp(12.0, overlay.size.width - 230.0)
      : null;

  return ThemeRevealHost.showPopupMenu<T>(
    context,
    builder: (popupCtx, close, animation) {
      return Stack(
        children: [
          Positioned(
            top: top,
            left: left,
            right: right,
            child: BlurredPopupMenuBox(
              animation: animation,
              alignment: isRight ? Alignment.topRight : Alignment.topLeft,
              borderRadius: BorderRadius.circular(22),
              minWidth: 210,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) Divider(height: 0.6, thickness: 0.6, color: nova.borderPrimary),
                      InkWell(
                        onTap: () => close(items[i].value),
                        splashColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.12 : 0.07),
                        highlightColor: nova.textPrimary.withValues(alpha: nova.isDark ? 0.06 : 0.04),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          child: Row(
                            children: [
                              IconTheme(
                                data: IconThemeData(
                                  color: items[i].isDanger ? dangerColor : nova.textPrimary,
                                  size: 20,
                                ),
                                child: items[i].icon,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  items[i].label,
                                  style: TextStyle(
                                    color: items[i].isDanger ? dangerColor : nova.textPrimary,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

Widget buildTelegramProfileIsland(
  NovaColors nova, {
  required List<Widget> children,
  bool showBorder = true,
}) {
  return Material(
    color: nova.bgSecondary,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: showBorder
          ? BorderSide(color: nova.borderPrimary, width: 0.7)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

Widget telegramProfileDivider(NovaColors nova, {double indent = 18}) {
  return Divider(
    height: 0.7,
    thickness: 0.7,
    indent: indent,
    color: nova.borderPrimary,
  );
}

Widget buildTelegramProfileSectionHeader(
  NovaColors nova,
  String title, {
  String? trailing,
}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: nova.accent,
          ),
        ),
        if (trailing != null && trailing.isNotEmpty)
          Text(
            trailing,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: nova.textSecondary,
            ),
          ),
      ],
    ),
  );
}

Widget buildTelegramProfileSectionFooter(NovaColors nova, String text) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        height: 1.5,
        color: nova.textSecondary,
      ),
    ),
  );
}

Widget buildTelegramDetailCell(
  NovaColors nova, {
  required String value,
  required String label,
  IconData? icon,
  bool valueLtr = false,
  bool valueMono = false,
  bool alignLeft = false,
  bool isPlaceholder = false,
  bool isCopied = false,
  Widget? customValueWidget,
  VoidCallback? onTap,
  VoidCallback? onCopy,
}) {
  final valueText = EmojiText(
    value,
    textDirection: (valueLtr || alignLeft) ? TextDirection.ltr : TextDirection.rtl,
    textAlign: alignLeft ? TextAlign.left : null,
    style: TextStyle(
      fontSize: 15.5,
      fontWeight: isPlaceholder ? FontWeight.w400 : FontWeight.w500,
      color: isPlaceholder ? nova.textTertiary : nova.textPrimary,
      fontFamily: valueMono
          ? 'monospace'
          : ((valueLtr || alignLeft) ? 'Nunito' : 'Vazir'),
      fontFamilyFallback: const ['Vazir', 'Nunito', 'sans-serif'],
      height: 1.38,
    ),
  );

  final rowContent = Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 21, color: nova.textSecondary),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (customValueWidget != null)
                customValueWidget
              else if (alignLeft)
                Align(
                  alignment: Alignment.centerLeft,
                  child: valueText,
                )
              else
                valueText,
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: nova.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (onCopy != null) ...[
          const SizedBox(width: 8),
          NovaTapButton(
            onPressed: onCopy,
            padding: const EdgeInsets.all(9),
            borderRadius: BorderRadius.circular(999),
            color: isCopied
                ? const Color(0xFF22C55E).withValues(alpha: 0.14)
                : Colors.transparent,
            child: AnimatedSwitcher(
              duration: MotionCurves.fast,
              child: isCopied
                  ? const Icon(
                      Icons.check_rounded,
                      key: ValueKey(true),
                      size: 19,
                      color: Color(0xFF22C55E),
                    )
                  : TgCopyIcon(
                      key: const ValueKey(false),
                      size: 19,
                      color: nova.textSecondary,
                    ),
            ),
          ),
        ],
      ],
    ),
  );

  if (onTap == null) return rowContent;
  return NovaTapButton(
    onPressed: onTap,
    borderRadius: BorderRadius.zero,
    minScale: 1.0,
    child: rowContent,
  );
}
