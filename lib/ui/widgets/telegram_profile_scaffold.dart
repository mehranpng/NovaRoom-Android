import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'edge_blur.dart';
import 'nova_icons.dart';
import 'nova_tap_button.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';

class TelegramProfileSnapScrollPhysics extends ClampingScrollPhysics {
  final double expandedDelta;

  const TelegramProfileSnapScrollPhysics({
    required this.expandedDelta,
    super.parent,
  });

  @override
  TelegramProfileSnapScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return TelegramProfileSnapScrollPhysics(
      expandedDelta: expandedDelta,
      parent: buildParent(ancestor),
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final pixels = position.pixels;
    if (expandedDelta > 0 && pixels > 0.0 && pixels < expandedDelta) {
      final double target;
      if (velocity < -240.0) {
        target = 0.0;
      } else if (velocity > 240.0) {
        target = expandedDelta;
      } else if (pixels < expandedDelta * 0.5) {
        target = 0.0;
      } else {
        target = expandedDelta;
      }
      return ScrollSpringSimulation(
        spring,
        pixels,
        target,
        velocity,
        tolerance: toleranceFor(position),
      );
    }

    final sim = super.createBallisticSimulation(position, velocity);
    if (sim != null && expandedDelta > 0 && pixels >= expandedDelta) {
      final projectedEnd = sim.x(0.35);
      if (projectedEnd > 0.0 && projectedEnd < expandedDelta) {
        final target = velocity < -750.0 ? 0.0 : expandedDelta;
        return ScrollSpringSimulation(
          spring,
          pixels,
          target,
          velocity,
          tolerance: toleranceFor(position),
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
    final filled = expandProgress > 0.45;

    final iconWidget = item.iconBuilder != null
        ? item.iconBuilder!(fg, filled)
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
        onTap: item.onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                item.onTap!();
              },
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
  final List<TelegramProfileActionItem> actionItems;
  final List<Widget> children;
  final double extraTopOffset;
  final double bottomPadding;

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
    this.actionItems = const [],
    required this.children,
    this.extraTopOffset = 0.0,
    this.bottomPadding = 32.0,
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

  Uint8List? _avatarBytes;
  String? _loadedAvatarKey;

  static const List<List<Color>> _gradients = [
    [Color(0xFF2563EB), Color(0xFF7C3AED)],
    [Color(0xFF16A34A), Color(0xFF0F766E)],
    [Color(0xFFEA580C), Color(0xFFDC2626)],
    [Color(0xFFC026D3), Color(0xFFDB2777)],
    [Color(0xFF0891B2), Color(0xFF2563EB)],
  ];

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
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAvatar();
  }

  @override
  void didUpdateWidget(covariant TelegramProfileScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatar != widget.avatar) {
      _loadAvatar();
    }
  }

  @override
  void dispose() {
    _scrollController?.removeListener(_onScroll);
    _scrollController?.dispose();
    _scrollOffset.dispose();
    _expandCtrl.dispose();
    super.dispose();
  }

  void _ensureScrollController(double expandedDelta) {
    if (_scrollController == null) {
      _lastExpandedDelta = expandedDelta;
      _scrollController = ScrollController(initialScrollOffset: expandedDelta);
      _scrollController!.addListener(_onScroll);
      _scrollOffset.value = expandedDelta;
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
    if (_canExpand && _lastExpandedDelta > 0) {
      final pullRatio = ((_lastExpandedDelta - offset) / _lastExpandedDelta).clamp(0.0, 1.0);
      if (!_isExpanded && pullRatio >= 0.33) {
        _setExpanded(true, haptic: true);
      } else if (_isExpanded && pullRatio < 0.67) {
        _setExpanded(false, haptic: true);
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
    if (data == null && _isExpanded) {
      _setExpanded(false, haptic: false);
    }
  }

  void _setExpanded(bool expand, {bool haptic = true}) {
    if (expand && !_canExpand) return;
    if (_isExpanded == expand) return;
    _isExpanded = expand;
    if (haptic) {
      if (expand) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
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

  void _handleAvatarTap(double expandedDelta) {
    if (!_isExpanded) {
      if (_canExpand && expandedDelta > 0) {
        _setExpanded(true, haptic: true);
        final ctrl = _scrollController;
        if (ctrl != null && ctrl.hasClients) {
          final state = AppScope.read(context);
          ctrl.animateTo(
            0.0,
            duration: state.visualEffects
                ? const Duration(milliseconds: 250)
                : Duration.zero,
            curve: Curves.easeInOutCubic,
          );
        }
      } else if (widget.onEmptyAvatarTap != null) {
        widget.onEmptyAvatarTap!();
      }
    }
  }

  void _handleAvatarLongPress() {
    if (!_isExpanded && _avatarBytes != null) {
      HapticFeedback.mediumImpact();
      widget.onOpenFullScreenAvatar?.call(_avatarBytes!);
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
    final screenWidth = size.width;
    final topPad = pad.top + widget.extraTopOffset;

    final hasActions = widget.actionItems.isNotEmpty;
    final hasSecondary =
        widget.secondarySubtitle != null && widget.secondarySubtitle!.isNotEmpty;

    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final nameLineHeight = (25.0 * 1.42 * textScale).ceilToDouble();
    final subtitleLineHeight = (14.5 * 1.42 * textScale).ceilToDouble();
    final textBlockHeight = nameLineHeight + 4.0 + subtitleLineHeight;

    final circleTopBase = topPad + 54.0;
    final defaultTextTopBase = circleTopBase + 96.0 + 12.0;
    final defaultActionsTopBase = defaultTextTopBase + textBlockHeight + 14.0;
    final defaultHeaderHeight = hasActions
        ? (defaultActionsTopBase + 58.0 + 12.0)
        : (defaultTextTopBase + textBlockHeight + 14.0);
    final rawExpandedPhotoHeight = math.max(
      defaultHeaderHeight + 110.0,
      (screenWidth + (hasActions ? 26.0 : 0.0)).clamp(360.0, 480.0),
    );
    final expandedPhotoHeight =
        _hasAvatar ? rawExpandedPhotoHeight : defaultHeaderHeight;
    final expandedDelta =
        math.max(0.0, expandedPhotoHeight - defaultHeaderHeight);

    _ensureScrollController(expandedDelta);

    final grad = _gradients[widget.name.hashCode.abs() % _gradients.length];
    final nameIsRtl = _hasPersianOrArabic(widget.name) || !isLtrText(widget.name);
    final subtitleIsRtl = _hasPersianOrArabic(widget.subtitle);

    return Stack(
      children: [
        Positioned.fill(
          child: ListView(
            controller: _scrollController,
            physics: expandedDelta > 0
                ? TelegramProfileSnapScrollPhysics(expandedDelta: expandedDelta)
                : const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16,
              expandedPhotoHeight + 12.0,
              16,
              widget.bottomPadding + pad.bottom,
            ),
            children: widget.children,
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
              final circleSize = 96.0 * pullScale;
              final circleLeft = (screenWidth - circleSize) / 2.0;
              final circleTop = circleTopBase - collapseOffset + pullOffset * 0.45;

              final avatarLeft = lerpDouble(circleLeft, 0.0, expandProgress)!;
              final avatarTop = lerpDouble(circleTop, 0.0, expandProgress)!;
              final avatarWidth = lerpDouble(circleSize, screenWidth, expandProgress)!;
              final avatarHeight =
                  lerpDouble(circleSize, headerHeight, expandProgress)!;
              final avatarRadius = lerpDouble(circleSize / 2.0, 0.0, expandProgress)!;

              final defaultTextTop =
                  defaultTextTopBase - collapseOffset + pullOffset * 0.65;
              final expandedActionsTop = headerHeight - 68.0;
              final expandedTextTop = hasActions
                  ? (expandedActionsTop - textBlockHeight - 14.0)
                  : (headerHeight - textBlockHeight - 18.0);
              final textTop = lerpDouble(defaultTextTop, expandedTextTop, expandProgress)!;

              final defaultActionsTop =
                  defaultActionsTopBase - collapseOffset + pullOffset;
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
                    child: widget.isGroup
                        ? TgGroupBadgeIcon(
                            size: lerpDouble(
                              circleSize * 0.5,
                              112.0,
                              expandProgress,
                            )!,
                            color: Colors.white,
                          )
                        : Text(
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
                            child: avatarDisplay,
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
                              haptic: true,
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
                          child: IgnorePointer(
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
                                          child: Text(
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
                                        if (widget.verified) ...[
                                          const SizedBox(width: 6),
                                          const VerifiedBadge(size: 19),
                                        ],
                                        if (widget.isChessChampion) ...[
                                          const SizedBox(width: 5),
                                          const ChessChampionBadge(size: 18),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Align(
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
                                                  lerpDouble(13.5, 14.0, expandProgress)!,
                                              fontWeight: FontWeight.w600,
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
                                              fontSize: 13,
                                              color: subtitleColor.withValues(alpha: 0.7),
                                            ),
                                          ),
                                          Text(
                                            widget.secondarySubtitle!,
                                            textDirection: TextDirection.ltr,
                                            style: TextStyle(
                                              fontSize: 13,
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
                                ],
                              ),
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
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(8, topPad + 5, 8, 5),
                          child: SizedBox(
                            height: 46,
                            child: Directionality(
                              textDirection: TextDirection.rtl,
                              child: Row(
                                children: [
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
                                  const Spacer(),
                                  if (widget.showBack)
                                    NovaHeaderIconButton(
                                      color: headerBarColor,
                                      onPressed: widget.onBack ?? () => Navigator.of(context).pop(),
                                      child: Icon(
                                        Icons.chevron_right_rounded,
                                        color: headerIconColor,
                                        size: 22,
                                      ),
                                    )
                                  else
                                    const SizedBox(width: 44),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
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
  final left = pos.dx.clamp(12.0, overlay.size.width - 230.0);

  return ThemeRevealHost.showPopupMenu<T>(
    context,
    builder: (popupCtx, close) {
      final radius = BorderRadius.circular(22);
      final menuContent = Material(
        color: nova.glassElevated.withValues(alpha: nova.blurEffect ? 0.76 : 0.98),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: nova.glassBorder, width: 0.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicWidth(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 210),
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
      );

      return Stack(
        children: [
          Positioned(
            top: top,
            left: left,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: nova.isDark ? 0.45 : 0.16),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: nova.blurEffect
                    ? BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: menuContent,
                      )
                    : menuContent,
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
  final valueText = Text(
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
            padding: const EdgeInsets.all(8),
            borderRadius: BorderRadius.circular(10),
            color: isCopied
                ? const Color(0xFF22C55E).withValues(alpha: 0.14)
                : Colors.transparent,
            child: AnimatedSwitcher(
              duration: MotionCurves.fast,
              child: Icon(
                isCopied ? Icons.check_rounded : Icons.copy_rounded,
                key: ValueKey(isCopied),
                size: 18,
                color: isCopied ? const Color(0xFF22C55E) : nova.accent,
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
