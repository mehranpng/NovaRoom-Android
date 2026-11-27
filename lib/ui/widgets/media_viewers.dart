import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:video_player/video_player.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'nova_tap_button.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';

class ImageMediaViewerScreen extends StatefulWidget {
  final Uint8List bytes;
  final String title;
  final String? heroTag;

  const ImageMediaViewerScreen({
    super.key,
    required this.bytes,
    this.title = 'تصویر',
    this.heroTag,
  });

  @override
  State<ImageMediaViewerScreen> createState() => _ImageMediaViewerScreenState();
}

class _ImageMediaViewerScreenState extends State<ImageMediaViewerScreen>
    with SingleTickerProviderStateMixin {
  final _transformCtrl = TransformationController();
  late final AnimationController _zoomAnimCtrl;
  Animation<Matrix4>? _zoomAnim;
  bool _showControls = true;
  bool _saving = false;
  bool _saved = false;
  TapDownDetails? _doubleTapDetails;

  @override
  void initState() {
    super.initState();
    _zoomAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        if (_zoomAnim != null) {
          _transformCtrl.value = _zoomAnim!.value;
        }
      });
  }

  @override
  void dispose() {
    _zoomAnimCtrl.dispose();
    _transformCtrl.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    final Matrix4 target;
    if (currentScale > 1.2) {
      target = Matrix4.identity();
    } else {
      final pos = _doubleTapDetails?.localPosition ?? Offset.zero;
      const scale = 2.5;
      target = Matrix4.identity()
        ..translateByDouble(-pos.dx * (scale - 1), -pos.dy * (scale - 1), 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
    }
    _zoomAnim = Matrix4Tween(begin: _transformCtrl.value, end: target).animate(
      CurvedAnimation(parent: _zoomAnimCtrl, curve: MotionCurves.easeOutQuint),
    );
    _zoomAnimCtrl.forward(from: 0);
  }

  Future<void> _saveImage() async {
    if (_saving) return;
    setState(() => _saving = true);
    final ok = await AppScope.read(context).files.saveImageToGallery(
          widget.bytes,
          fileName: widget.title,
        );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    Widget img = Image.memory(widget.bytes, fit: BoxFit.contain);
    if (widget.heroTag != null && widget.heroTag!.isNotEmpty) {
      img = Hero(tag: widget.heroTag!, child: img);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _showControls = !_showControls),
              onDoubleTapDown: (d) => _doubleTapDetails = d,
              onDoubleTap: _handleDoubleTap,
              child: SafeArea(
                child: Center(
                  child: InteractiveViewer(
                    transformationController: _transformCtrl,
                    minScale: 0.8,
                    maxScale: 5.0,
                    child: img,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_showControls,
              child: AnimatedOpacity(
                opacity: _showControls ? 1.0 : 0.0,
                duration: MotionCurves.fast,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(6, topPad + 5, 6, 5),
                  child: SizedBox(
                    height: 46,
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Row(
                        children: [
                          NovaHeaderIconButton(
                            color: const Color(0x88141417),
                            onPressed: _saveImage,
                            child: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : (_saved
                                    ? const TgCheckIcon(size: 20, color: Color(0xFF4ADE80))
                                    : const TgDownloadIcon(size: 20, color: Colors.white)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          NovaHeaderIconButton(
                            color: const Color(0x88141417),
                            onPressed: () => Navigator.of(context).pop(),
                            child: const TgCloseIcon(size: 30, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class VideoMediaViewerScreen extends StatefulWidget {
  final File file;
  final String title;

  const VideoMediaViewerScreen({
    super.key,
    required this.file,
    this.title = 'ویدیو',
  });

  @override
  State<VideoMediaViewerScreen> createState() => _VideoMediaViewerScreenState();
}

class _VideoMediaViewerScreenState extends State<VideoMediaViewerScreen> {
  late final VideoPlayerController _controller;
  bool _ready = false;
  bool _failed = false;
  bool _showControls = true;
  String? _seekBadge;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(widget.file);
    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _controller.play();
    }).catchError((_) {
      if (!mounted) return;
      setState(() => _failed = true);
    });
    _controller.addListener(_onTick);
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  Future<void> _seekBySeconds(int delta) async {
    if (!_ready) return;
    final current = _controller.value.position;
    final total = _controller.value.duration;
    var next = current + Duration(seconds: delta);
    if (next < Duration.zero) next = Duration.zero;
    if (next > total) next = total;
    await _controller.seekTo(next);
    if (!mounted) return;
    setState(() {
      _seekBadge = delta < 0 ? '-۵ ثانیه' : '+۵ ثانیه';
    });
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _seekBadge = null);
    });
  }

  Future<void> _saveVideo() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final bytes = await widget.file.readAsBytes();
      if (!mounted) return;
      final savedPath = await AppScope.read(context).files.saveFileToDevice(
            bytes,
            fileName: widget.title,
            mimeType: 'video/mp4',
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = savedPath != null;
      });
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pos = _controller.value.position.inSeconds.toDouble();
    final dur = _controller.value.duration.inSeconds.toDouble().clamp(1.0, 86400.0);
    final nova = AppPalette.of(context);
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(
              child: _failed
                  ? const Center(
                      child: Text(
                        'پخش این ویدیو در دستگاه پشتیبانی نمی‌شود',
                        style: TextStyle(color: Colors.white, fontSize: 15),
                      ),
                    )
                  : !_ready
                      ? const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        )
                      : Column(
                          children: [
                            Expanded(
                              child: Center(
                                child: GestureDetector(
                                  onTap: () => setState(() => _showControls = !_showControls),
                                  onDoubleTapDown: (d) {
                                    final w = MediaQuery.sizeOf(context).width;
                                    _seekBySeconds(d.globalPosition.dx < w / 2 ? -5 : 5);
                                  },
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      AspectRatio(
                                        aspectRatio: _controller.value.aspectRatio > 0
                                            ? _controller.value.aspectRatio
                                            : 16 / 9,
                                        child: VideoPlayer(_controller),
                                      ),
                                      if (_seekBadge != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: const Color(0xAA000000),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            _seekBadge!,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            AnimatedOpacity(
                              opacity: _showControls ? 1.0 : 0.0,
                              duration: MotionCurves.fast,
                              child: IgnorePointer(
                                ignoring: !_showControls,
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                                  color: const Color(0xCC111113),
                                  child: Row(
                                    children: [
                                      NovaTapButton(
                                        onPressed: () {
                                          if (_controller.value.isPlaying) {
                                            _controller.pause();
                                          } else {
                                            _controller.play();
                                          }
                                        },
                                        padding: const EdgeInsets.all(8),
                                        color: Colors.white.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(20),
                                        child: _controller.value.isPlaying
                                            ? const TgPauseFilledIcon(size: 20, color: Colors.white)
                                            : const TgPlayFilledIcon(size: 20, color: Colors.white),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: SliderTheme(
                                          data: SliderTheme.of(context).copyWith(
                                            activeTrackColor: nova.accent,
                                            inactiveTrackColor: Colors.white24,
                                            thumbColor: Colors.white,
                                            trackHeight: 3,
                                          ),
                                          child: Slider(
                                            value: pos.clamp(0.0, dur),
                                            min: 0.0,
                                            max: dur,
                                            onChanged: (val) {
                                              _controller.seekTo(Duration(seconds: val.round()));
                                            },
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${formatDurationSec(pos)} / ${formatDurationSec(dur)}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontFamily: 'Nunito',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Padding(
              padding: EdgeInsets.fromLTRB(6, topPad + 5, 6, 5),
              child: SizedBox(
                height: 46,
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Row(
                    children: [
                      NovaHeaderIconButton(
                        color: const Color(0x88141417),
                        onPressed: _saveVideo,
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : (_saved
                                ? const TgCheckIcon(size: 20, color: Color(0xFF4ADE80))
                                : const TgDownloadIcon(size: 20, color: Colors.white)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      NovaHeaderIconButton(
                        color: const Color(0x88141417),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Icon(Icons.close_rounded, color: Colors.white, size: 21),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawStroke {
  final Color color;
  final double width;
  final List<Offset> points;

  _DrawStroke({
    required this.color,
    required this.width,
    required this.points,
  });
}

class DrawingCanvasScreen extends StatefulWidget {
  final Uint8List? initialImageBytes;
  final bool squareCrop;

  const DrawingCanvasScreen({
    super.key,
    this.initialImageBytes,
    this.squareCrop = false,
  });

  @override
  State<DrawingCanvasScreen> createState() => _DrawingCanvasScreenState();
}

class _DrawingCanvasScreenState extends State<DrawingCanvasScreen> {
  final GlobalKey _boundaryKey = GlobalKey();
  final List<_DrawStroke> _strokes = [];
  Color _selectedColor = const Color(0xFFEF4444);
  double _strokeWidth = 5.0;
  bool _saving = false;

  static const List<Color> _palette = [
    Color(0xFF111827),
    Color(0xFFFFFFFF),
    Color(0xFFEF4444),
    Color(0xFFF59E0B),
    Color(0xFF22C55E),
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
  ];

  Future<void> _exportImage() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final img = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted) return;
      Navigator.of(context).pop(byteData?.buffer.asUint8List());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(6, topPad + 5, 6, 5),
            child: SizedBox(
              height: 46,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        NovaHeaderPillButton(
                          onPressed: _saving ? null : _exportImage,
                          color: nova.accent,
                          child: Text(
                            _saving ? '...' : 'ارسال',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        NovaHeaderIconButton(
                          onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.clear()),
                          child: Icon(Icons.delete_outline_rounded, color: nova.textPrimary, size: 20),
                        ),
                        const SizedBox(width: 6),
                        NovaHeaderIconButton(
                          onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
                          child: Icon(Icons.undo_rounded, color: nova.textPrimary, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ویرایشگر تصویر',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: nova.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    NovaHeaderIconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Icon(Icons.close_rounded, color: nova.textPrimary, size: 21),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Builder(
                  builder: (context) {
                    final canvasBox = ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: Container(
                          width: double.infinity,
                          height: double.infinity,
                          color: widget.initialImageBytes != null ? Colors.black : Colors.white,
                          child: GestureDetector(
                            onPanStart: (details) {
                              setState(() {
                                _strokes.add(_DrawStroke(
                                  color: _selectedColor,
                                  width: _strokeWidth,
                                  points: [details.localPosition],
                                ));
                              });
                            },
                            onPanUpdate: (details) {
                              if (_strokes.isEmpty) return;
                              setState(() {
                                _strokes.last.points.add(details.localPosition);
                              });
                            },
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (widget.initialImageBytes != null)
                                  Image.memory(
                                    widget.initialImageBytes!,
                                    fit: widget.squareCrop ? BoxFit.cover : BoxFit.contain,
                                  ),
                                CustomPaint(painter: _StrokePainter(List.of(_strokes))),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                    if (widget.squareCrop) {
                      return AspectRatio(aspectRatio: 1.0, child: canvasBox);
                    }
                    return canvasBox;
                  },
                ),
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.paddingOf(context).bottom + 12),
            decoration: BoxDecoration(
              color: nova.bgSecondary,
              border: Border(top: BorderSide(color: nova.borderPrimary)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _palette.map((c) {
                    final selected = c == _selectedColor;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedColor = c),
                      child: AnimatedContainer(
                        duration: MotionCurves.fast,
                        width: selected ? 30 : 24,
                        height: selected ? 30 : 24,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? nova.accent : nova.borderSecondary,
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('ضخامت', style: TextStyle(color: nova.textSecondary, fontSize: 12.5)),
                    Expanded(
                      child: Slider(
                        value: _strokeWidth,
                        min: 2,
                        max: 18,
                        activeColor: nova.accent,
                        onChanged: (v) => setState(() => _strokeWidth = v),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  final List<_DrawStroke> strokes;
  const _StrokePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (s.points.length == 1) {
        canvas.drawCircle(s.points.first, s.width / 2, Paint()..color = s.color);
        continue;
      }
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (var i = 1; i < s.points.length; i++) {
        path.lineTo(s.points[i].dx, s.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StrokePainter oldDelegate) => true;
}
