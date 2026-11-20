import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'nova_icons.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';

class EncryptedAvatar extends StatefulWidget {
  final String? avatar;
  final String name;
  final double size;
  final bool online;
  final bool showOnlineDot;
  final bool isGroup;
  final bool isSavedMessages;
  final bool isOfficialChannel;
  final bool isChessChampion;
  final String? heroTag;
  final Color? onlineBorderColor;

  const EncryptedAvatar({
    super.key,
    this.avatar,
    required this.name,
    this.size = 48,
    this.online = false,
    this.showOnlineDot = false,
    this.isGroup = false,
    this.isSavedMessages = false,
    this.isOfficialChannel = false,
    this.isChessChampion = false,
    this.heroTag,
    this.onlineBorderColor,
  });

  @override
  State<EncryptedAvatar> createState() => _EncryptedAvatarState();
}

class _EncryptedAvatarState extends State<EncryptedAvatar> {
  Uint8List? _bytes;
  String? _loadedKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAvatar();
  }

  @override
  void didUpdateWidget(covariant EncryptedAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatar != widget.avatar) {
      _loadAvatar();
    }
  }

  Future<void> _loadAvatar() async {
    final val = (widget.avatar ?? '').trim();
    if (val.isEmpty) {
      if (_bytes != null || _loadedKey != null) {
        setState(() {
          _bytes = null;
          _loadedKey = null;
        });
      }
      return;
    }
    if (_loadedKey == val && _bytes != null) return;
    _loadedKey = val;
    final state = AppScope.read(context);
    final syncBytes = state.files.getCachedAvatarSync(val);
    if (syncBytes != null) {
      if (_bytes != syncBytes) {
        _bytes = syncBytes;
        if (mounted) setState(() {});
      }
      return;
    }
    final data = await state.files.fetchAndDecryptAvatar(val);
    if (!mounted || _loadedKey != val) return;
    setState(() => _bytes = data);
  }

  static const List<List<Color>> _gradients = [
    [Color(0xFF2563EB), Color(0xFF7C3AED)],
    [Color(0xFF16A34A), Color(0xFF0F766E)],
    [Color(0xFFEA580C), Color(0xFFDC2626)],
    [Color(0xFFC026D3), Color(0xFFDB2777)],
    [Color(0xFF0891B2), Color(0xFF2563EB)],
  ];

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
    final grad = _gradients[widget.name.hashCode.abs() % _gradients.length];
    final radius = BorderRadius.circular(widget.size / 2);

    Widget circle;
    if (widget.isSavedMessages) {
      circle = Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppPalette.lighten(nova.accent, 0.08),
              AppPalette.darken(nova.accent, 0.14),
            ],
          ),
        ),
        child: Center(
          child: TgAssetIcon(
            TgAssets.chatsSaved,
            size: widget.size * 0.54,
            color: Colors.white,
          ),
        ),
      );
    } else if (_bytes != null) {
      circle = ClipRRect(
        borderRadius: radius,
        child: Image.memory(
          _bytes!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    } else if (widget.isOfficialChannel) {
      circle = Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [nova.accent, const Color(0xFF7C3AED)],
          ),
        ),
        child: Center(
          child: NovaLogoIcon(size: widget.size * 0.56, color: Colors.white),
        ),
      );
    } else {
      circle = Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: grad,
          ),
        ),
        child: Center(
          child: widget.isGroup
              ? TgGroupBadgeIcon(size: widget.size * 0.50, color: Colors.white)
              : Text(
                  _initials(widget.name),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: widget.size * 0.36,
                    fontFamily: _hasPersianOrArabic(widget.name) ? 'Vazir' : 'Nunito',
                    fontFamilyFallback: const ['Vazir', 'Nunito', 'sans-serif'],
                  ),
                ),
        ),
      );
    }

    if (widget.heroTag != null && widget.heroTag!.isNotEmpty) {
      circle = Hero(tag: widget.heroTag!, child: circle);
    }

    Widget core = circle;
    if (widget.isChessChampion) {
      core = ChessChampionDecoration(
        size: widget.size,
        animate: nova.visualEffects,
        child: circle,
      );
    }

    if (!widget.showOnlineDot && !widget.online) {
      return core;
    }

    final dotSize = (widget.size * 0.25).clamp(9.0, 14.0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        core,
        if (widget.online)
          Positioned(
            right: widget.isChessChampion ? widget.size * 0.2 : 0,
            bottom: widget.isChessChampion ? widget.size * 0.14 : 0,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: const Color(0xFF4CD964),
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.onlineBorderColor ?? nova.bgPrimary,
                  width: 2.2,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
