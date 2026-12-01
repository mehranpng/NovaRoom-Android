import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../services/media_gallery_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'nova_tap_button.dart';
import 'screen_transition.dart';
import 'telegram_icons.dart';
import 'telegram_photo_editor.dart';

PageRoute<T> telegramVideoEditorRoute<T>({
  required WidgetBuilder builder,
  bool visualEffects = true,
}) {
  return PageRouteBuilder<T>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration:
        visualEffects ? const Duration(milliseconds: 190) : Duration.zero,
    reverseTransitionDuration:
        visualEffects ? const Duration(milliseconds: 160) : Duration.zero,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (!visualEffects) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.035),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class TelegramVideoEditState {
  final double startProgress;
  final double endProgress;
  final Rect cropNorm;
  final double cropZoom;
  final Offset cropPan;
  final double? lockedAspect;
  final int selectedAspectIndex;
  final bool muted;

  const TelegramVideoEditState({
    this.startProgress = 0.0,
    this.endProgress = 1.0,
    this.cropNorm = const Rect.fromLTWH(0, 0, 1, 1),
    this.cropZoom = 1.0,
    this.cropPan = Offset.zero,
    this.lockedAspect,
    this.selectedAspectIndex = 0,
    this.muted = false,
  });
}

class TelegramEditedVideoResult {
  final File file;
  final Uint8List? thumbnailBytes;
  final int durationMs;
  final bool wasEdited;
  final TelegramVideoEditState editState;

  const TelegramEditedVideoResult({
    required this.file,
    required this.thumbnailBytes,
    required this.durationMs,
    required this.wasEdited,
    required this.editState,
  });
}

enum _VideoEditorMode { cut, crop }

enum _CropHandle {
  none,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  top,
  left,
  bottom,
  right,
}

class TelegramVideoEditorScreen extends StatefulWidget {
  final String sourceUri;
  final int initialDurationMs;
  final MediaGalleryService gallery;
  final TelegramVideoEditState? initialEditState;

  const TelegramVideoEditorScreen({
    super.key,
    required this.sourceUri,
    required this.initialDurationMs,
    required this.gallery,
    this.initialEditState,
  });

  @override
  State<TelegramVideoEditorScreen> createState() =>
      _TelegramVideoEditorScreenState();
}

class _TelegramVideoEditorScreenState extends State<TelegramVideoEditorScreen>
    with TickerProviderStateMixin {
  VideoPlayerController? _controller;
  String? _localInputPath;
  Uint8List? _fallbackFrameBytes;
  Size? _fallbackVideoSize;
  bool _loading = true;
  bool _loadFailed = false;
  bool _exporting = false;
  bool _muted = false;
  bool _isPlaying = false;

  _VideoEditorMode _mode = _VideoEditorMode.cut;

  int _totalDurationMs = 0;
  double _startProgress = 0.0;
  double _endProgress = 1.0;
  double _playProgress = 0.0;
  bool _isScrubbing = false;
  List<Uint8List> _timelineFrames = const [];

  double _cropZoom = 1.0;
  Offset _cropPan = Offset.zero;
  Rect _cropNorm = const Rect.fromLTWH(0, 0, 1, 1);
  double? _lockedAspect;
  int _selectedAspectIndex = 0;

  TgCropGridType _gridType = TgCropGridType.none;
  late final AnimationController _gridAnimCtrl;
  _CropHandle _activeHandle = _CropHandle.none;
  Rect _dragStartCropPx = Rect.zero;
  Offset _dragStartPoint = Offset.zero;
  double _pinchStartZoom = 1.0;
  Offset _pinchStartPan = Offset.zero;
  Offset _pinchStartFocal = Offset.zero;

  Size _canvasAreaSize = Size.zero;
  EdgeInsets _mediaSafeInsets = EdgeInsets.zero;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    _totalDurationMs = widget.initialDurationMs;
    final init = widget.initialEditState;
    if (init != null) {
      _startProgress = init.startProgress.clamp(0.0, 0.99);
      _endProgress = init.endProgress.clamp((_startProgress + 0.01).clamp(0.01, 1.0), 1.0);
      _playProgress = _startProgress;
      _cropNorm = init.cropNorm;
      _cropZoom = init.cropZoom.clamp(1.0, 4.0);
      _cropPan = init.cropPan;
      _lockedAspect = init.lockedAspect;
      _selectedAspectIndex = init.selectedAspectIndex;
      _muted = init.muted;
    }
    _gridAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    unawaited(_initVideo());
  }

  Future<void> _initVideo() async {
    try {
      final path = await widget.gallery.copyContentUriToTempFile(widget.sourceUri);
      if (!mounted) return;
      if (path == null || path.isEmpty) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
        return;
      }
      _localInputPath = path;

      unawaited(
        widget.gallery
            .getVideoTimelineFrames(path, count: 9, width: 72, height: 96)
            .then((frames) {
          if (mounted && frames.isNotEmpty) {
            setState(() => _timelineFrames = frames);
          }
        }),
      );

      final ctrl = VideoPlayerController.file(File(path));
      _controller = ctrl;
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      final durMs = ctrl.value.duration.inMilliseconds;
      if (durMs > 0) {
        _totalDurationMs = durMs;
      }
      if (_startProgress > 0.001) {
        await ctrl.seekTo(Duration(milliseconds: _startMs));
      }
      if (_muted) {
        await ctrl.setVolume(0.0);
      }
      ctrl.addListener(_onVideoTick);
      await ctrl.setLooping(false);
      await ctrl.play();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _isPlaying = true;
      });
    } catch (_) {
      if (Platform.isLinux && _localInputPath != null) {
        await _initLinuxFallback(_localInputPath!);
        return;
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Future<void> _initLinuxFallback(String path) async {
    final thumb = await widget.gallery.loadThumbnail(path, isVideo: true, size: 960);
    Size? decodedSize;
    if (thumb != null) {
      try {
        final codec = await ui.instantiateImageCodec(thumb);
        final frame = await codec.getNextFrame();
        decodedSize = Size(
          frame.image.width.toDouble(),
          frame.image.height.toDouble(),
        );
        frame.image.dispose();
        codec.dispose();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _controller = null;
      _fallbackFrameBytes = thumb;
      _fallbackVideoSize = decodedSize;
      _loading = false;
      _loadFailed = thumb == null;
    });
  }

  void _onVideoTick() {
    final ctrl = _controller;
    if (!mounted || ctrl == null || !ctrl.value.isInitialized) return;
    final total = _totalDurationMs > 0
        ? _totalDurationMs
        : ctrl.value.duration.inMilliseconds;
    if (total <= 0) return;

    final posMs = ctrl.value.position.inMilliseconds;
    final endMs = (_endProgress * total).round();
    final startMs = (_startProgress * total).round();

    if (!_isScrubbing && ctrl.value.isPlaying && posMs >= endMs) {
      unawaited(ctrl.seekTo(Duration(milliseconds: startMs)));
    }

    final p = (posMs / total).clamp(0.0, 1.0);
    final playing = ctrl.value.isPlaying;
    if ((p - _playProgress).abs() > 0.002 || playing != _isPlaying) {
      setState(() {
        _playProgress = p.clamp(_startProgress, _endProgress);
        _isPlaying = playing;
      });
    }
  }

  @override
  void dispose() {
    _gridAnimCtrl.dispose();
    final ctrl = _controller;
    _controller = null;
    if (ctrl != null) {
      ctrl.removeListener(_onVideoTick);
      unawaited(ctrl.dispose());
    }
    super.dispose();
  }

  int get _startMs => (_startProgress * _totalDurationMs).round();
  int get _endMs => (_endProgress * _totalDurationMs).round();
  int get _trimmedDurationMs => math.max(200, _endMs - _startMs);

  bool get _hasCutChanges => _startProgress > 0.002 || _endProgress < 0.998;
  bool get _hasCropChanges {
    final eff = _effectiveCropNorm();
    return eff.left > 0.005 ||
        eff.top > 0.005 ||
        eff.right < 0.995 ||
        eff.bottom < 0.995;
  }

  Size _effectiveVideoSize() {
    final sz = _controller?.value.size;
    if (sz != null && sz.width > 0 && sz.height > 0) {
      return sz;
    }
    if (_fallbackVideoSize != null) {
      return _fallbackVideoSize!;
    }
    return const Size(1080, 1920);
  }

  Rect _fittedVideoRect(Size viewport) {
    final vidSz = _effectiveVideoSize();
    final availW = math.max(
        1.0, viewport.width - _mediaSafeInsets.left - _mediaSafeInsets.right);
    final availH = math.max(
        1.0, viewport.height - _mediaSafeInsets.top - _mediaSafeInsets.bottom);
    final s = math.min(availW / vidSz.width, availH / vidSz.height);
    final w = vidSz.width * s;
    final h = vidSz.height * s;
    final left = _mediaSafeInsets.left + (availW - w) / 2.0;
    final top = _mediaSafeInsets.top + (availH - h) / 2.0;
    return Rect.fromLTWH(left, top, w, h);
  }

  Rect _cropRectPx(Rect baseRect) {
    return Rect.fromLTRB(
      baseRect.left + _cropNorm.left * baseRect.width,
      baseRect.top + _cropNorm.top * baseRect.height,
      baseRect.left + _cropNorm.right * baseRect.width,
      baseRect.top + _cropNorm.bottom * baseRect.height,
    );
  }

  Offset _screenToVideoNorm(Offset local, Rect baseRect) {
    final rel = (local - baseRect.center - _cropPan) / _cropZoom;
    return Offset(
      ((rel.dx / baseRect.width) + 0.5).clamp(0.0, 1.0),
      ((rel.dy / baseRect.height) + 0.5).clamp(0.0, 1.0),
    );
  }

  Rect _effectiveCropNorm() {
    if (_canvasAreaSize.isEmpty) return _cropNorm;
    final baseRect = _fittedVideoRect(_canvasAreaSize);
    final cropPx = _cropRectPx(baseRect);
    final tl = _screenToVideoNorm(cropPx.topLeft, baseRect);
    final br = _screenToVideoNorm(cropPx.bottomRight, baseRect);
    return Rect.fromLTRB(
      tl.dx.clamp(0.0, 0.95),
      tl.dy.clamp(0.0, 0.95),
      br.dx.clamp(tl.dx + 0.05, 1.0),
      br.dy.clamp(tl.dy + 0.05, 1.0),
    );
  }

  void _setGrid(TgCropGridType type) {
    if (_gridType == type &&
        (type != TgCropGridType.none || _gridAnimCtrl.value == 0)) {
      return;
    }
    setState(() => _gridType = type);
    if (type == TgCropGridType.none) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted && _gridType == TgCropGridType.none) {
          _gridAnimCtrl.reverse();
        }
      });
    } else {
      _gridAnimCtrl.forward();
    }
  }

  void _applyAspectLock(double? aspect) {
    _lockedAspect = aspect;
    if (aspect == null) return;
    final oriented = _effectiveVideoSize();
    final vidAspect = oriented.width / oriented.height;
    double nw;
    double nh;
    if (aspect > vidAspect) {
      nw = 1.0;
      nh = (vidAspect / aspect).clamp(0.15, 1.0);
    } else {
      nh = 1.0;
      nw = (aspect / vidAspect).clamp(0.15, 1.0);
    }
    _cropNorm = Rect.fromLTWH((1.0 - nw) / 2.0, (1.0 - nh) / 2.0, nw, nh);
  }

  void _resetCurrentMode() {
    setState(() {
      if (_mode == _VideoEditorMode.cut) {
        _startProgress = 0.0;
        _endProgress = 1.0;
        _playProgress = 0.0;
        unawaited(_controller?.seekTo(Duration.zero));
      } else {
        _cropZoom = 1.0;
        _cropPan = Offset.zero;
        _lockedAspect = null;
        _selectedAspectIndex = 0;
        _cropNorm = const Rect.fromLTWH(0, 0, 1, 1);
      }
    });
  }

  _CropHandle _hitTestHandle(Offset p, Rect r) {
    const pad = 22.0;
    if ((p - r.topLeft).distance <= pad) return _CropHandle.topLeft;
    if ((p - r.topRight).distance <= pad) return _CropHandle.topRight;
    if ((p - r.bottomLeft).distance <= pad) return _CropHandle.bottomLeft;
    if ((p - r.bottomRight).distance <= pad) return _CropHandle.bottomRight;
    if (p.dx >= r.left + pad &&
        p.dx <= r.right - pad &&
        (p.dy - r.top).abs() <= pad) {
      return _CropHandle.top;
    }
    if (p.dx >= r.left + pad &&
        p.dx <= r.right - pad &&
        (p.dy - r.bottom).abs() <= pad) {
      return _CropHandle.bottom;
    }
    if (p.dy >= r.top + pad &&
        p.dy <= r.bottom - pad &&
        (p.dx - r.left).abs() <= pad) {
      return _CropHandle.left;
    }
    if (p.dy >= r.top + pad &&
        p.dy <= r.bottom - pad &&
        (p.dx - r.right).abs() <= pad) {
      return _CropHandle.right;
    }
    return _CropHandle.none;
  }

  void _onCropScaleStart(ScaleStartDetails details) {
    if (_canvasAreaSize.isEmpty) return;
    final baseRect = _fittedVideoRect(_canvasAreaSize);
    final cropPx = _cropRectPx(baseRect);
    if (details.pointerCount == 1) {
      _activeHandle = _hitTestHandle(details.localFocalPoint, cropPx);
      if (_activeHandle != _CropHandle.none) {
        _dragStartCropPx = cropPx;
        _dragStartPoint = details.localFocalPoint;
        _setGrid(TgCropGridType.major);
        return;
      }
    }
    _activeHandle = _CropHandle.none;
    _pinchStartZoom = _cropZoom;
    _pinchStartPan = _cropPan;
    _pinchStartFocal = details.localFocalPoint;
    _setGrid(TgCropGridType.major);
  }

  void _onCropScaleUpdate(ScaleUpdateDetails details) {
    if (_canvasAreaSize.isEmpty) return;
    final baseRect = _fittedVideoRect(_canvasAreaSize);

    if (_activeHandle != _CropHandle.none && details.pointerCount == 1) {
      final d = details.localFocalPoint - _dragStartPoint;
      const minPx = 48.0;
      var l = _dragStartCropPx.left;
      var t = _dragStartCropPx.top;
      var r = _dragStartCropPx.right;
      var b = _dragStartCropPx.bottom;

      switch (_activeHandle) {
        case _CropHandle.topLeft:
          l = (l + d.dx).clamp(baseRect.left, r - minPx);
          t = (t + d.dy).clamp(baseRect.top, b - minPx);
          break;
        case _CropHandle.topRight:
          r = (r + d.dx).clamp(l + minPx, baseRect.right);
          t = (t + d.dy).clamp(baseRect.top, b - minPx);
          break;
        case _CropHandle.bottomLeft:
          l = (l + d.dx).clamp(baseRect.left, r - minPx);
          b = (b + d.dy).clamp(t + minPx, baseRect.bottom);
          break;
        case _CropHandle.bottomRight:
          r = (r + d.dx).clamp(l + minPx, baseRect.right);
          b = (b + d.dy).clamp(t + minPx, baseRect.bottom);
          break;
        case _CropHandle.top:
          t = (t + d.dy).clamp(baseRect.top, b - minPx);
          break;
        case _CropHandle.bottom:
          b = (b + d.dy).clamp(t + minPx, baseRect.bottom);
          break;
        case _CropHandle.left:
          l = (l + d.dx).clamp(baseRect.left, r - minPx);
          break;
        case _CropHandle.right:
          r = (r + d.dx).clamp(l + minPx, baseRect.right);
          break;
        case _CropHandle.none:
          break;
      }

      final locked = _lockedAspect;
      if (locked != null && locked > 0) {
        final w = r - l;
        final h = w / locked;
        if (_activeHandle == _CropHandle.topLeft ||
            _activeHandle == _CropHandle.topRight ||
            _activeHandle == _CropHandle.top) {
          t = (b - h).clamp(baseRect.top, b - minPx);
          final actualW = (b - t) * locked;
          if (_activeHandle == _CropHandle.topLeft) {
            l = r - actualW;
          } else {
            r = l + actualW;
          }
        } else {
          b = (t + h).clamp(t + minPx, baseRect.bottom);
          final actualW = (b - t) * locked;
          if (_activeHandle == _CropHandle.bottomLeft) {
            l = r - actualW;
          } else {
            r = l + actualW;
          }
        }
        l = l.clamp(baseRect.left, baseRect.right - minPx);
        r = r.clamp(baseRect.left + minPx, baseRect.right);
      }

      setState(() {
        _cropNorm = Rect.fromLTRB(
          ((l - baseRect.left) / baseRect.width).clamp(0.0, 1.0),
          ((t - baseRect.top) / baseRect.height).clamp(0.0, 1.0),
          ((r - baseRect.left) / baseRect.width).clamp(0.0, 1.0),
          ((b - baseRect.top) / baseRect.height).clamp(0.0, 1.0),
        );
      });
      return;
    }

    final nextZoom = (_pinchStartZoom * details.scale).clamp(1.0, 4.0);
    final focalDelta = details.localFocalPoint - _pinchStartFocal;
    final maxPanX = math.max(0.0, (baseRect.width * (nextZoom - 1.0)) / 2.0);
    final maxPanY = math.max(0.0, (baseRect.height * (nextZoom - 1.0)) / 2.0);
    final nextPan = Offset(
      (_pinchStartPan.dx + focalDelta.dx).clamp(-maxPanX, maxPanX),
      (_pinchStartPan.dy + focalDelta.dy).clamp(-maxPanY, maxPanY),
    );
    setState(() {
      _cropZoom = nextZoom;
      _cropPan = nextPan;
    });
  }

  void _onCropScaleEnd(ScaleEndDetails details) {
    _activeHandle = _CropHandle.none;
    _setGrid(TgCropGridType.none);
  }

  Future<void> _togglePlayPause() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (ctrl.value.isPlaying) {
      await ctrl.pause();
    } else {
      final posMs = ctrl.value.position.inMilliseconds;
      if (posMs < _startMs || posMs >= _endMs - 40) {
        await ctrl.seekTo(Duration(milliseconds: _startMs));
      }
      await ctrl.play();
    }
    if (mounted) {
      setState(() => _isPlaying = ctrl.value.isPlaying);
    }
  }

  Future<void> _toggleMute() async {
    final ctrl = _controller;
    final next = !_muted;
    setState(() => _muted = next);
    await ctrl?.setVolume(next ? 0.0 : 1.0);
  }

  Future<void> _exportAndPop() async {
    if (_exporting || _localInputPath == null) return;
    setState(() => _exporting = true);
    await _controller?.pause();
    try {
      final crop = _effectiveCropNorm();
      final res = await widget.gallery.exportEditedVideo(
        inputPath: _localInputPath!,
        startMs: _startMs,
        endMs: _endMs,
        cropLeft: crop.left,
        cropTop: crop.top,
        cropRight: crop.right,
        cropBottom: crop.bottom,
      );
      if (!mounted) return;
      if (res == null || res['path'] == null) {
        setState(() => _exporting = false);
        return;
      }
      final outPath = res['path'].toString();
      final outDuration = (res['durationMs'] is num)
          ? (res['durationMs'] as num).toInt()
          : _trimmedDurationMs;
      final outThumb =
          res['thumbnail'] is Uint8List ? res['thumbnail'] as Uint8List : null;
      final wasEdited = res['wasEdited'] == true;
      Navigator.of(context).pop(
        TelegramEditedVideoResult(
          file: File(outPath),
          thumbnailBytes: outThumb,
          durationMs: outDuration,
          wasEdited: wasEdited,
          editState: TelegramVideoEditState(
            startProgress: _startProgress,
            endProgress: _endProgress,
            cropNorm: _cropNorm,
            cropZoom: _cropZoom,
            cropPan: _cropPan,
            lockedAspect: _lockedAspect,
            selectedAspectIndex: _selectedAspectIndex,
            muted: _muted,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final nova = Theme.of(context).extension<NovaColors>()!;
    final pad = MediaQuery.paddingOf(context);
    final isCut = _mode == _VideoEditorMode.cut;

    _mediaSafeInsets = EdgeInsets.only(
      top: pad.top + 60,
      bottom: pad.bottom + (isCut ? 156 : 124),
      left: 8,
      right: 8,
    );

    final showReset = isCut ? _hasCutChanges : _hasCropChanges;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                _canvasAreaSize =
                    Size(constraints.maxWidth, constraints.maxHeight);
                if (_loading) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  );
                }
                final hasPlayer =
                    _controller != null && _controller!.value.isInitialized;
                final hasFallback = _fallbackFrameBytes != null;
                if (_loadFailed || (!hasPlayer && !hasFallback)) {
                  return Center(
                    child: Text(
                      'امکان باز کردن ویدیو وجود ندارد',
                      style: TextStyle(
                        color: nova.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  );
                }

                Widget buildVideoSurface() {
                  if (hasPlayer) return VideoPlayer(_controller!);
                  return Image.memory(
                    _fallbackFrameBytes!,
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                  );
                }

                final baseRect = _fittedVideoRect(_canvasAreaSize);
                final cropPx = _cropRectPx(baseRect);
                final effCrop = _effectiveCropNorm();

                if (isCut) {
                  final cropW =
                      math.max(1.0, baseRect.width * effCrop.width);
                  final cropH =
                      math.max(1.0, baseRect.height * effCrop.height);
                  final availW = math.max(
                      1.0,
                      _canvasAreaSize.width -
                          _mediaSafeInsets.left -
                          _mediaSafeInsets.right);
                  final availH = math.max(
                      1.0,
                      _canvasAreaSize.height -
                          _mediaSafeInsets.top -
                          _mediaSafeInsets.bottom);
                  final previewScale = math.min(availW / cropW, availH / cropH);
                  final boxW = cropW * previewScale;
                  final boxH = cropH * previewScale;
                  final vidW = baseRect.width * previewScale;
                  final vidH = baseRect.height * previewScale;
                  final offsetX = -effCrop.left * vidW;
                  final offsetY = -effCrop.top * vidH;

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _togglePlayPause,
                    child: Stack(
                      children: [
                        Positioned(
                          left: _mediaSafeInsets.left + (availW - boxW) / 2.0,
                          top: _mediaSafeInsets.top + (availH - boxH) / 2.0,
                          width: boxW,
                          height: boxH,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                Positioned(
                                  left: offsetX,
                                  top: offsetY,
                                  width: vidW,
                                  height: vidH,
                                  child: buildVideoSurface(),
                                ),
                                Center(
                                  child: IgnorePointer(
                                    child: AnimatedOpacity(
                                      opacity: _isPlaying ? 0.0 : 1.0,
                                      duration: nova.visualEffects
                                          ? const Duration(milliseconds: 180)
                                          : Duration.zero,
                                      child: AnimatedScale(
                                        scale: _isPlaying ? 0.8 : 1.0,
                                        duration: nova.visualEffects
                                            ? const Duration(milliseconds: 200)
                                            : Duration.zero,
                                        curve: Curves.easeOutCubic,
                                        child: Container(
                                          width: 56,
                                          height: 56,
                                          decoration: const BoxDecoration(
                                            color: Color(0x88000000),
                                            shape: BoxShape.circle,
                                          ),
                                          alignment: Alignment.center,
                                          child: const TgPlayFilledIcon(
                                            size: 26,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: _onCropScaleStart,
                  onScaleUpdate: _onCropScaleUpdate,
                  onScaleEnd: _onCropScaleEnd,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned(
                        left: baseRect.left,
                        top: baseRect.top,
                        width: baseRect.width,
                        height: baseRect.height,
                        child: ClipRect(
                          child: Transform.translate(
                            offset: _cropPan,
                            child: Transform.scale(
                              scale: _cropZoom,
                              child: buildVideoSurface(),
                            ),
                          ),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _gridAnimCtrl,
                        builder: (context, _) {
                          return CustomPaint(
                            painter: TgCropOverlayPainter(
                              cropRect: cropPx,
                              squareCrop: false,
                              gridType: _gridType,
                              gridOpacity: _gridAnimCtrl.value,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: pad.top + 68,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x66000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: pad.bottom + 190,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xB8000000)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: pad.top + 5,
            left: 8,
            right: 8,
            child: BackdropGroup(
              child: SizedBox(
                height: 46,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                children: [
                  NovaHeaderIconButton(
                    onPressed: _toggleMute,
                    child: Icon(
                      _muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      size: 22,
                      color: nova.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  if (showReset)
                    NovaHeaderPillButton(
                      onPressed: _resetCurrentMode,
                      child: Text(
                        'بازنشانی',
                        style: TextStyle(
                          color: nova.accent,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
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
          Positioned(
            left: 0,
            right: 0,
            bottom: pad.bottom + 10,
            child: _buildFloatingBottomControls(nova),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingBottomControls(NovaColors nova) {
    final isCut = _mode == _VideoEditorMode.cut;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isCut && _totalDurationMs > 0) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatDurationSec(_startMs / 1000.0),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      fontFamily: 'Nunito',
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    formatDurationSec(_endMs / 1000.0),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      fontFamily: 'Nunito',
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          _TgVideoTimeline(
            frames: _timelineFrames,
            startProgress: _startProgress,
            endProgress: _endProgress,
            playProgress: _playProgress,
            minSpan: _totalDurationMs > 0
                ? (1000.0 / _totalDurationMs).clamp(0.02, 0.5)
                : 0.05,
            onDragStateChanged: (dragging) {
              _isScrubbing = dragging;
              if (dragging) {
                unawaited(_controller?.pause());
              }
            },
            onStartChanged: (val) {
              setState(() {
                _startProgress = val;
                _playProgress = val;
              });
              final ms = (val * _totalDurationMs).round();
              unawaited(_controller?.seekTo(Duration(milliseconds: ms)));
            },
            onEndChanged: (val) {
              setState(() {
                _endProgress = val;
                _playProgress = val;
              });
              final ms = (val * _totalDurationMs).round();
              unawaited(_controller?.seekTo(Duration(milliseconds: ms)));
            },
            onPlayProgressChanged: (val) {
              setState(() => _playProgress = val);
              final ms = (val * _totalDurationMs).round();
              unawaited(_controller?.seekTo(Duration(milliseconds: ms)));
            },
          ),
          const SizedBox(height: 4),
        ] else if (!isCut) ...[
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                for (final item in const [
                  (0, 'آزاد', null),
                  (1, 'اصلی', -1.0),
                  (2, '1:1', 1.0),
                  (3, '3:2', 1.5),
                  (4, '4:3', 4 / 3),
                  (5, '5:4', 1.25),
                  (6, '16:9', 16 / 9),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: NovaTapButton(
                      borderRadius: BorderRadius.circular(18),
                      minScale: 0.94,
                      splashColor: nova.accent,
                      onPressed: () {
                        setState(() {
                          _selectedAspectIndex = item.$1;
                          if (item.$3 == null) {
                            _lockedAspect = null;
                          } else if (item.$3 == -1.0) {
                            final sz = _effectiveVideoSize();
                            _applyAspectLock(sz.width / sz.height);
                          } else {
                            _applyAspectLock(item.$3);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _selectedAspectIndex == item.$1
                              ? nova.accent.withValues(alpha: 0.20)
                              : nova.bgSecondary.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _selectedAspectIndex == item.$1
                                ? nova.accent
                                : nova.borderPrimary,
                            width: 0.65,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          item.$2,
                          style: TextStyle(
                            color: _selectedAspectIndex == item.$1
                                ? nova.accent
                                : nova.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFamily: item.$2.contains(':') ? 'Nunito' : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                NovaHeaderIconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: TgCloseIcon(size: 30, color: nova.textPrimary),
                ),
                const Spacer(),
                _TgVideoModeSwitchPill(
                  mode: _mode,
                  visualEffects: nova.visualEffects,
                  nova: nova,
                  onChanged: (m) => setState(() => _mode = m),
                ),
                const Spacer(),
                NovaTapButton(
                  onPressed: (_exporting || _loading || _loadFailed)
                      ? null
                      : _exportAndPop,
                  borderRadius: BorderRadius.circular(999),
                  minScale: 0.92,
                  splashColor: Colors.white,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          nova.accent,
                          AppPalette.darken(nova.accent, 0.09),
                        ],
                      ),
                    ),
                    alignment: Alignment.center,
                    child: _exporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TgVideoModeSwitchPill extends StatelessWidget {
  final _VideoEditorMode mode;
  final bool visualEffects;
  final NovaColors nova;
  final ValueChanged<_VideoEditorMode> onChanged;

  const _TgVideoModeSwitchPill({
    required this.mode,
    required this.visualEffects,
    required this.nova,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final unselectedColor = nova.textPrimary.withValues(alpha: 0.85);
    final selectedPillColor =
        nova.accent.withValues(alpha: nova.isDark ? 0.18 : 0.12);

    return TelegramHeaderGlassBox(
      height: 46,
      width: 116,
      borderRadius: BorderRadius.circular(23),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Stack(
            children: [
              AnimatedAlign(
                duration: visualEffects
                    ? const Duration(milliseconds: 280)
                    : Duration.zero,
                curve: Curves.easeOutCubic,
                alignment: mode == _VideoEditorMode.cut
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: selectedPillColor,
                      borderRadius: BorderRadius.circular(19),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TgEditorDynamicTabItem(
                      isActive: mode == _VideoEditorMode.cut,
                      visualEffects: visualEffects,
                      unselectedColor: unselectedColor,
                      accentColor: nova.accent,
                      onTap: () => onChanged(_VideoEditorMode.cut),
                      iconBuilder: (color, fillProgress) => SizedBox(
                        width: 22,
                        height: 22,
                        child: CustomPaint(
                          painter: _TgTrimIconPainter(
                            color: color,
                            fillProgress: fillProgress,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: TgEditorDynamicTabItem(
                      isActive: mode == _VideoEditorMode.crop,
                      visualEffects: visualEffects,
                      unselectedColor: unselectedColor,
                      accentColor: nova.accent,
                      onTap: () => onChanged(_VideoEditorMode.crop),
                      iconBuilder: (color, fillProgress) => SizedBox(
                        width: 22,
                        height: 22,
                        child: CustomPaint(
                          painter: TgCropIconPainter(
                            color: color,
                            fillProgress: fillProgress,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TgTrimIconPainter extends CustomPainter {
  final Color color;
  final double fillProgress;

  const _TgTrimIconPainter({
    required this.color,
    required this.fillProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    if (fillProgress > 0.02) {
      canvas.drawRRect(
        RRect.fromLTRBR(5.0, 5.5, 19.0, 18.5, const Radius.circular(2.5)),
        Paint()
          ..color = color.withValues(alpha: 0.22 * fillProgress)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
    }

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85 + 0.25 * fillProgress
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.drawRRect(
      RRect.fromLTRBR(4.0, 5.5, 20.0, 18.5, const Radius.circular(2.5)),
      stroke,
    );
    canvas.drawLine(const Offset(9.0, 5.5), const Offset(9.0, 18.5), stroke);
    canvas.drawLine(const Offset(15.0, 5.5), const Offset(15.0, 18.5), stroke);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgTrimIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fillProgress != fillProgress;
}

enum _TimelineDragTarget { none, leftHandle, rightHandle, playhead }

class _TgVideoTimeline extends StatefulWidget {
  final List<Uint8List> frames;
  final double startProgress;
  final double endProgress;
  final double playProgress;
  final double minSpan;
  final ValueChanged<bool> onDragStateChanged;
  final ValueChanged<double> onStartChanged;
  final ValueChanged<double> onEndChanged;
  final ValueChanged<double> onPlayProgressChanged;

  const _TgVideoTimeline({
    required this.frames,
    required this.startProgress,
    required this.endProgress,
    required this.playProgress,
    required this.minSpan,
    required this.onDragStateChanged,
    required this.onStartChanged,
    required this.onEndChanged,
    required this.onPlayProgressChanged,
  });

  @override
  State<_TgVideoTimeline> createState() => _TgVideoTimelineState();
}

class _TgVideoTimelineState extends State<_TgVideoTimeline> {
  static const double _handleW = 12.0;
  static const double _hPad = 14.0;

  _TimelineDragTarget _dragTarget = _TimelineDragTarget.none;
  double _dragOffsetDx = 0.0;

  double _trackWidth(double totalWidth) =>
      math.max(1.0, totalWidth - _hPad * 2 - _handleW * 2);

  double _progressToX(double p, double totalWidth) =>
      _hPad + _handleW + p * _trackWidth(totalWidth);

  double _xToProgress(double x, double totalWidth) =>
      ((x - _hPad - _handleW) / _trackWidth(totalWidth)).clamp(0.0, 1.0);

  void _onDragStart(DragStartDetails d, double totalWidth) {
    final x = d.localPosition.dx;
    final startX = _progressToX(widget.startProgress, totalWidth);
    final endX = _progressToX(widget.endProgress, totalWidth);
    final playX = _progressToX(widget.playProgress, totalWidth);

    const hitPad = 20.0;
    if ((x - (startX - _handleW / 2)).abs() <= hitPad) {
      _dragTarget = _TimelineDragTarget.leftHandle;
      _dragOffsetDx = x - startX;
    } else if ((x - (endX + _handleW / 2)).abs() <= hitPad) {
      _dragTarget = _TimelineDragTarget.rightHandle;
      _dragOffsetDx = x - endX;
    } else if ((x - playX).abs() <= hitPad || (x >= startX && x <= endX)) {
      _dragTarget = _TimelineDragTarget.playhead;
      _dragOffsetDx = 0.0;
      final p = _xToProgress(x, totalWidth)
          .clamp(widget.startProgress, widget.endProgress);
      widget.onDragStateChanged(true);
      widget.onPlayProgressChanged(p);
      return;
    } else {
      _dragTarget = _TimelineDragTarget.none;
      return;
    }
    widget.onDragStateChanged(true);
  }

  void _onDragUpdate(DragUpdateDetails d, double totalWidth) {
    if (_dragTarget == _TimelineDragTarget.none) return;
    final rawP = _xToProgress(d.localPosition.dx - _dragOffsetDx, totalWidth);
    switch (_dragTarget) {
      case _TimelineDragTarget.leftHandle:
        final clamped = rawP
            .clamp(0.0, math.max(0.0, widget.endProgress - widget.minSpan))
            .toDouble();
        widget.onStartChanged(clamped);
        break;
      case _TimelineDragTarget.rightHandle:
        final clamped = rawP
            .clamp(math.min(1.0, widget.startProgress + widget.minSpan), 1.0)
            .toDouble();
        widget.onEndChanged(clamped);
        break;
      case _TimelineDragTarget.playhead:
        final clamped = rawP.clamp(widget.startProgress, widget.endProgress);
        widget.onPlayProgressChanged(clamped);
        break;
      case _TimelineDragTarget.none:
        break;
    }
  }

  void _onDragEnd() {
    if (_dragTarget != _TimelineDragTarget.none) {
      _dragTarget = _TimelineDragTarget.none;
      widget.onDragStateChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 48,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final totalW = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => _onDragStart(d, totalW),
              onHorizontalDragUpdate: (d) => _onDragUpdate(d, totalW),
              onHorizontalDragEnd: (_) => _onDragEnd(),
              onHorizontalDragCancel: _onDragEnd,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    left: _hPad + _handleW,
                    right: _hPad + _handleW,
                    top: 4,
                    bottom: 4,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: widget.frames.isEmpty
                          ? Container(color: const Color(0xFF1F2229))
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final frameBytes in widget.frames)
                                  Expanded(
                                    child: Image.memory(
                                      frameBytes,
                                      fit: BoxFit.cover,
                                      gaplessPlayback: true,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                  CustomPaint(
                    painter: _TgTimelineOverlayPainter(
                      hPad: _hPad,
                      handleW: _handleW,
                      startProgress: widget.startProgress,
                      endProgress: widget.endProgress,
                      playProgress: widget.playProgress,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TgTimelineOverlayPainter extends CustomPainter {
  final double hPad;
  final double handleW;
  final double startProgress;
  final double endProgress;
  final double playProgress;

  const _TgTimelineOverlayPainter({
    required this.hPad,
    required this.handleW,
    required this.startProgress,
    required this.endProgress,
    required this.playProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final trackLeft = hPad + handleW;
    final trackRight = size.width - hPad - handleW;
    final trackW = math.max(1.0, trackRight - trackLeft);
    final top = 4.0;
    final bottom = size.height - 4.0;

    final startX = trackLeft + startProgress * trackW;
    final endX = trackLeft + endProgress * trackW;
    final playX = trackLeft + playProgress.clamp(startProgress, endProgress) * trackW;

    final dimPaint = Paint()..color = const Color(0x99000000);
    if (startX > trackLeft) {
      canvas.drawRect(
        Rect.fromLTRB(trackLeft, top, startX, bottom),
        dimPaint,
      );
    }
    if (endX < trackRight) {
      canvas.drawRect(
        Rect.fromLTRB(endX, top, trackRight, bottom),
        dimPaint,
      );
    }

    final framePaint = Paint()..color = Colors.white;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(startX - handleW, top, startX, bottom),
        topLeft: const Radius.circular(6),
        bottomLeft: const Radius.circular(6),
      ),
      framePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(endX, top, endX + handleW, bottom),
        topRight: const Radius.circular(6),
        bottomRight: const Radius.circular(6),
      ),
      framePaint,
    );

    canvas.drawRect(
      Rect.fromLTRB(startX, top, endX, top + 2.5),
      framePaint,
    );
    canvas.drawRect(
      Rect.fromLTRB(startX, bottom - 2.5, endX, bottom),
      framePaint,
    );

    final gripPaint = Paint()..color = const Color(0xFF1A1A1E);
    final gripH = 12.0;
    final gripW = 2.2;
    final gripTop = (top + bottom - gripH) / 2.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          startX - handleW / 2 - gripW / 2,
          gripTop,
          gripW,
          gripH,
        ),
        const Radius.circular(2),
      ),
      gripPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          endX + handleW / 2 - gripW / 2,
          gripTop,
          gripW,
          gripH,
        ),
        const Radius.circular(2),
      ),
      gripPaint,
    );

    final playShadow = Paint()
      ..color = const Color(0x55000000)
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;
    final playBar = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(playX, 1.5),
      Offset(playX, size.height - 1.5),
      playShadow,
    );
    canvas.drawLine(
      Offset(playX, 1.5),
      Offset(playX, size.height - 1.5),
      playBar,
    );
  }

  @override
  bool shouldRepaint(covariant _TgTimelineOverlayPainter oldDelegate) =>
      oldDelegate.startProgress != startProgress ||
      oldDelegate.endProgress != endProgress ||
      oldDelegate.playProgress != playProgress;
}
