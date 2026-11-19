import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:video_player/video_player.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'nova_tap_button.dart';

class ImageMediaViewerScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    Widget img = Image.memory(bytes, fit: BoxFit.contain);
    if (heroTag != null && heroTag!.isNotEmpty) {
      img = Hero(tag: heroTag!, child: img);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: const Color(0xCC000000),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded, color: Colors.white),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 5.0,
            child: img,
          ),
        ),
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

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: const Color(0xCC000000),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded, color: Colors.white),
        ),
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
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
                            onTap: () {
                              if (_controller.value.isPlaying) {
                                _controller.pause();
                              } else {
                                _controller.play();
                              }
                            },
                            child: AspectRatio(
                              aspectRatio: _controller.value.aspectRatio > 0
                                  ? _controller.value.aspectRatio
                                  : 16 / 9,
                              child: VideoPlayer(_controller),
                            ),
                          ),
                        ),
                      ),
                      Container(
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
                              child: Icon(
                                _controller.value.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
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
                    ],
                  ),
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

  const DrawingCanvasScreen({super.key, this.initialImageBytes});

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

    return Scaffold(
      backgroundColor: nova.bgPrimary,
      appBar: AppBar(
        backgroundColor: nova.bgSecondary,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
        title: const Text('ویرایشگر تصویر', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
            icon: const Icon(Icons.undo_rounded),
            tooltip: 'بازگردانی',
          ),
          IconButton(
            onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.clear()),
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: 'پاک کردن',
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilledButton(
              onPressed: _saving ? null : _exportImage,
              style: FilledButton.styleFrom(backgroundColor: nova.accent),
              child: Text(_saving ? '...' : 'ارسال'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: ClipRRect(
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
                              Image.memory(widget.initialImageBytes!, fit: BoxFit.contain),
                            CustomPaint(painter: _StrokePainter(List.of(_strokes))),
                          ],
                        ),
                      ),
                    ),
                  ),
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
