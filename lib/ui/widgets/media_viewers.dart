import 'dart:io';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:video_player/video_player.dart';

import '../../theme/app_theme.dart';
import '../../utils/persian_format.dart';
import 'ios_tap_button.dart';

class ImageMediaViewerScreen extends StatelessWidget {
  final Uint8List bytes;
  final String title;

  const ImageMediaViewerScreen({
    super.key,
    required this.bytes,
    this.title = 'تصویر',
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: const Color(0xCC000000),
        border: null,
        middle: Text(
          title,
          style: const TextStyle(color: CupertinoColors.white, fontSize: 15),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        leading: IosTapButton(
          onPressed: () => Navigator.of(context).pop(),
          padding: const EdgeInsets.all(6),
          child: const Icon(CupertinoIcons.xmark, color: CupertinoColors.white, size: 20),
        ),
      ),
      child: SafeArea(
        child: Center(
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4.5,
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
            ),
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

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: const Color(0xCC000000),
        border: null,
        middle: Text(
          widget.title,
          style: const TextStyle(color: CupertinoColors.white, fontSize: 15),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        leading: IosTapButton(
          onPressed: () => Navigator.of(context).pop(),
          padding: const EdgeInsets.all(6),
          child: const Icon(CupertinoIcons.xmark, color: CupertinoColors.white, size: 20),
        ),
      ),
      child: SafeArea(
        child: _failed
            ? const Center(
                child: Text(
                  'پخش این ویدیو در دستگاه پشتیبانی نمی‌شود',
                  style: TextStyle(color: CupertinoColors.white, fontSize: 15),
                ),
              )
            : !_ready
                ? const Center(child: CupertinoActivityIndicator(radius: 14))
                : Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: _controller.value.aspectRatio > 0
                                ? _controller.value.aspectRatio
                                : 16 / 9,
                            child: VideoPlayer(_controller),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                        color: const Color(0xCC111113),
                        child: Row(
                          children: [
                            IosTapButton(
                              onPressed: () {
                                if (_controller.value.isPlaying) {
                                  _controller.pause();
                                } else {
                                  _controller.play();
                                }
                              },
                              padding: const EdgeInsets.all(8),
                              backgroundColor: AppPalette.bgTertiary(context).withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(20),
                              child: Icon(
                                _controller.value.isPlaying
                                    ? CupertinoIcons.pause_fill
                                    : CupertinoIcons.play_fill,
                                color: CupertinoColors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: CupertinoSlider(
                                value: pos.clamp(0.0, dur),
                                min: 0.0,
                                max: dur,
                                onChanged: (val) {
                                  _controller.seekTo(Duration(seconds: val.round()));
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${formatDurationSec(pos)} / ${formatDurationSec(dur)}',
                              style: const TextStyle(color: CupertinoColors.white, fontSize: 12),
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
