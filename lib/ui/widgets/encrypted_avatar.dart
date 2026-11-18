import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../theme/app_theme.dart';
import 'screen_transition.dart';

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
    final data = await state.files.fetchAndDecryptAvatar(val);
    if (!mounted || _loadedKey != val) return;
    setState(() => _bytes = data);
  }

  static const List<List<Color>> _gradients = [
    [Color(0xFF007AFF), Color(0xFF5856D6)],
    [Color(0xFF34C759), Color(0xFF00A896)],
    [Color(0xFFFF9500), Color(0xFFFF3B30)],
    [Color(0xFFAF52DE), Color(0xFFFF2D55)],
    [Color(0xFF5AC8FA), Color(0xFF007AFF)],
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

  @override
  Widget build(BuildContext context) {
    final grad = _gradients[widget.name.hashCode.abs() % _gradients.length];
    final radius = BorderRadius.circular(widget.size / 2);

    Widget circle;
    if (widget.isSavedMessages) {
      circle = Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Icon(
          CupertinoIcons.bookmark_fill,
          color: CupertinoColors.white,
          size: widget.size * 0.48,
        ),
      );
    } else if (widget.isOfficialChannel) {
      circle = Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            colors: [Color(0xFF007AFF), Color(0xFF32ADE6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Icon(
          CupertinoIcons.speaker_2_fill,
          color: CupertinoColors.white,
          size: widget.size * 0.48,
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
          errorBuilder: (_, _, _) => _fallbackCircle(grad, radius),
        ),
      );
    } else {
      circle = _fallbackCircle(grad, radius);
    }

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          if (widget.isChessChampion)
            Positioned(
              top: -4,
              right: -2,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD60A),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppPalette.bgSecondary(context), width: 1.5),
                ),
                child: Icon(
                  CupertinoIcons.rosette,
                  size: widget.size * 0.24,
                  color: const Color(0xFF5C4300),
                ),
              ),
            ),
          if (widget.showOnlineDot && widget.online)
            Positioned(
              bottom: 0,
              left: 0,
              child: Container(
                width: widget.size * 0.28,
                height: widget.size * 0.28,
                decoration: BoxDecoration(
                  color: const Color(0xFF34C759),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppPalette.bgSecondary(context), width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fallbackCircle(List<Color> grad, BorderRadius radius) {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          colors: grad,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: widget.isGroup
          ? Icon(
              CupertinoIcons.person_2_fill,
              color: CupertinoColors.white,
              size: widget.size * 0.45,
            )
          : Text(
              _initials(widget.name),
              style: TextStyle(
                color: CupertinoColors.white,
                fontSize: widget.size * 0.38,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}

class VerifiedBadgeIcon extends StatelessWidget {
  final double size;

  const VerifiedBadgeIcon({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Icon(
      CupertinoIcons.checkmark_seal_fill,
      size: size,
      color: const Color(0xFF0A84FF),
    );
  }
}
