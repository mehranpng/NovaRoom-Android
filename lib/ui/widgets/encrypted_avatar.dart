import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'emoji_text.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';

const List<List<Color>> webAvatarGradients = [
  [Color(0xFF8B5CF6), Color(0xFF9333EA)],
  [Color(0xFF2563EB), Color(0xFF0891B2)],
  [Color(0xFF10B981), Color(0xFF0D9488)],
  [Color(0xFFF97316), Color(0xFFDC2626)],
  [Color(0xFFEC4899), Color(0xFFE11D48)],
  [Color(0xFF6366F1), Color(0xFF3B82F6)],
  [Color(0xFFF59E0B), Color(0xFFCA8A04)],
  [Color(0xFF14B8A6), Color(0xFF16A34A)],
];

int avatarColorIndexForName(String name) {
  var hash = 0;
  for (var i = 0; i < name.length; i++) {
    final shifted = (hash << 5).toSigned(32);
    hash = name.codeUnitAt(i) + (shifted - hash);
  }
  return hash.abs() % webAvatarGradients.length;
}

List<Color> avatarGradientForName(String name) {
  return webAvatarGradients[avatarColorIndexForName(name)];
}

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

  String _initials(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return '?';
    final parts = clean.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0].characters.first}${parts[1].characters.first}'.toUpperCase();
    }
    return clean.characters.first.toUpperCase();
  }

  bool _hasPersianOrArabic(String text) {
    return RegExp(r'[\u0590-\u08FF\uFB50-\uFEFF]').hasMatch(text);
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final grad = avatarGradientForName(widget.name);
    final radius = BorderRadius.circular(widget.size / 2);

    Widget circle;
    if (widget.isSavedMessages) {
      circle = Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: nova.accent,
        ),
        child: Center(
          child: TgSavedMessagesFilledIcon(
            size: widget.size * 0.50,
            color: Colors.white,
          ),
        ),
      );
    } else if (widget.isOfficialChannel) {
      circle = ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/images/ch.png',
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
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
          child: EmojiText(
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

    final Widget core = circle;

    if (!widget.showOnlineDot && !widget.online) {
      return core;
    }

    final dotSize = (widget.size * 0.26).clamp(11.0, 15.0);
    final ringWidth = (dotSize * 0.145).clamp(1.8, 2.2);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        core,
        Positioned(
          right: 0,
          bottom: 1,
          child: AnimatedScale(
            scale: widget.online ? 1.0 : 0.0,
            duration: nova.visualEffects
                ? const Duration(milliseconds: 150)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: nova.accent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.onlineBorderColor ?? nova.bgPrimary,
                  width: ringWidth,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
