import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mime/mime.dart';

import '../../../services/media_gallery_service.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/persian_format.dart';
import '../../widgets/emoji_text.dart';
import '../../widgets/media_viewers.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/telegram_icons.dart';
import '../../widgets/telegram_video_editor.dart';
import 'chat_composer.dart';
import 'chat_theme.dart';

class TelegramPickedMediaResult {
  final PendingAttachment? attachment;
  final String caption;
  final bool sendImmediately;
  final bool startTicTacToe;

  const TelegramPickedMediaResult({
    this.attachment,
    this.caption = '',
    this.sendImmediately = false,
    this.startTicTacToe = false,
  });
}

Future<TelegramPickedMediaResult?> showTelegramMediaPickerSheet({
  required BuildContext context,
  required AppState state,
  required bool allowTicTacToe,
  bool imagesOnly = false,
}) {
  final nova = AppPalette.of(context);
  return showModalBottomSheet<TelegramPickedMediaResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.28),
    builder: (ctx) => _TelegramMediaPickerSheet(
      state: state,
      nova: nova,
      allowTicTacToe: allowTicTacToe,
      imagesOnly: imagesOnly,
    ),
  );
}

class _TelegramMediaPickerSheet extends StatefulWidget {
  final AppState state;
  final NovaColors nova;
  final bool allowTicTacToe;
  final bool imagesOnly;

  const _TelegramMediaPickerSheet({
    required this.state,
    required this.nova,
    required this.allowTicTacToe,
    this.imagesOnly = false,
  });

  @override
  State<_TelegramMediaPickerSheet> createState() => _TelegramMediaPickerSheetState();
}

class _TelegramMediaPickerSheetState extends State<_TelegramMediaPickerSheet> {
  final _gallery = MediaGalleryService.instance;
  final _captionCtrl = EmojiTextEditingController();
  final _audioSearchCtrl = EmojiTextEditingController();
  final _pageCtrl = PageController();
  final _sheetCtrl = DraggableScrollableController();
  final _sheetExtent = ValueNotifier<double>(0.64);

  int _tabIndex = 0;
  int? _animatingToTab;
  bool _hasPermission = false;
  bool _checkingPermission = true;
  bool _loadingMedia = false;
  bool _hasMoreMedia = true;
  String _mediaFilter = 'all';
  String? _selectedBucketId;
  String _selectedAlbumName = 'همه رسانه‌ها';
  bool _albumMenuOpen = false;
  bool _sending = false;

  List<DeviceMediaAlbum> _albums = const [];
  final List<DeviceMediaItem> _mediaItems = [];
  DeviceMediaItem? _selectedMedia;
  final Map<String, Uint8List> _editedImages = {};
  final Map<String, TelegramEditedVideoResult> _editedVideos = {};

  List<DeviceAudioItem> _audioItems = const [];
  bool _loadingAudio = false;
  Timer? _audioDebounce;

  @override
  void initState() {
    super.initState();
    _mediaFilter = widget.imagesOnly ? 'image' : 'all';
    _sheetCtrl.addListener(_onSheetChanged);
    unawaited(_initGallery());
  }

  void _onSheetChanged() {
    if (_sheetCtrl.isAttached) {
      _sheetExtent.value = _sheetCtrl.size;
    }
  }

  @override
  void dispose() {
    _audioDebounce?.cancel();
    _sheetCtrl.removeListener(_onSheetChanged);
    _sheetCtrl.dispose();
    _sheetExtent.dispose();
    _captionCtrl.dispose();
    _audioSearchCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _initGallery() async {
    final granted = await _gallery.hasPermission();
    if (!mounted) return;
    setState(() {
      _hasPermission = granted;
      _checkingPermission = false;
    });
    if (granted && !_gallery.nativeBridgeUnavailable) {
      unawaited(_loadAlbums());
      unawaited(_loadMediaPage(reset: true));
    }
  }

  Future<void> _requestPermission() async {
    final granted = await _gallery.requestPermissions();
    if (!mounted) return;
    setState(() => _hasPermission = granted);
    if (granted && !_gallery.nativeBridgeUnavailable) {
      unawaited(_loadAlbums());
      unawaited(_loadMediaPage(reset: true));
    }
  }

  Future<void> _loadAlbums() async {
    final albums = await _gallery.queryAlbums();
    if (mounted) setState(() => _albums = albums);
  }

  Future<void> _loadMediaPage({bool reset = false}) async {
    if (_loadingMedia) return;
    if (!reset && !_hasMoreMedia) return;
    setState(() => _loadingMedia = true);
    final offset = reset ? 0 : _mediaItems.length;
    final page = await _gallery.queryGalleryMedia(
      limit: 60,
      offset: offset,
      filter: _mediaFilter,
      bucketId: _selectedBucketId,
    );
    if (!mounted) return;
    setState(() {
      if (reset) _mediaItems.clear();
      _mediaItems.addAll(page);
      _hasMoreMedia = page.length >= 60;
      _loadingMedia = false;
    });
  }

  Future<void> _loadAudioList() async {
    if (_gallery.nativeBridgeUnavailable) return;
    setState(() => _loadingAudio = true);
    final items = await _gallery.queryAudioFiles(
      limit: 80,
      offset: 0,
      query: _audioSearchCtrl.text.trim(),
    );
    if (mounted) {
      setState(() {
        _audioItems = items;
        _loadingAudio = false;
      });
    }
  }

  void _showSizeError() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حجم فایل زیاد است'),
          content: const Text('حداکثر حجم مجاز برای ارسال فایل ۲۰ مگابایت است.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('باشه'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAvatarImage(DeviceMediaItem item) async {
    if (_sending || item.isVideo) return;
    if (item.size > 20 * 1024 * 1024) {
      _showSizeError();
      return;
    }
    setState(() => _sending = true);
    final bytes = await _gallery.readUriBytes(item.uri, maxBytes: 20 * 1024 * 1024);
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _sending = false);
      _showSizeError();
      return;
    }
    Navigator.of(context).pop(
      TelegramPickedMediaResult(
        attachment: PendingAttachment(
          bytes: bytes,
          fileName: item.displayName,
          mimeType: item.mimeType,
          isImage: true,
        ),
        sendImmediately: false,
      ),
    );
  }

  Future<void> _openPhotoEditor(DeviceMediaItem item) async {
    if (_sending || item.isVideo) return;
    if (item.size > 20 * 1024 * 1024) {
      _showSizeError();
      return;
    }
    setState(() => _sending = true);
    final bytes = _editedImages[item.id] ??
        await _gallery.readUriBytes(item.uri, maxBytes: 20 * 1024 * 1024);
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _sending = false);
      _showSizeError();
      return;
    }
    final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List>(
      telegramPhotoEditorRoute(
        builder: (_) => DrawingCanvasScreen(initialImageBytes: bytes),
        visualEffects: widget.state.visualEffects,
      ),
    );
    if (!mounted) return;
    if (edited == null) {
      setState(() => _sending = false);
      return;
    }
    setState(() {
      _sending = false;
      _editedImages[item.id] = edited;
      _selectedMedia = item;
    });
  }

  Future<void> _openVideoEditor(DeviceMediaItem item) async {
    if (_sending || !item.isVideo) return;
    final edited = await Navigator.of(context, rootNavigator: true)
        .push<TelegramEditedVideoResult>(
      telegramVideoEditorRoute(
        builder: (_) => TelegramVideoEditorScreen(
          sourceUri: item.uri,
          initialDurationMs: item.durationMs,
          gallery: _gallery,
          initialEditState: _editedVideos[item.id]?.editState,
        ),
        visualEffects: widget.state.visualEffects,
      ),
    );
    if (!mounted || edited == null) return;
    setState(() {
      _editedVideos[item.id] = edited;
      _selectedMedia = item;
    });
  }

  void _toggleSelectMedia(DeviceMediaItem item) {
    setState(() {
      _selectedMedia = _selectedMedia?.id == item.id ? null : item;
    });
  }

  Future<void> _sendSelectedMedia({required bool openEditor}) async {
    final item = _selectedMedia;
    if (item == null || _sending) return;
    final editedVideo = item.isVideo ? _editedVideos[item.id] : null;
    if (editedVideo != null) {
      setState(() => _sending = true);
      final fileSize = await editedVideo.file.length();
      if (!mounted) return;
      if (fileSize > 20 * 1024 * 1024) {
        setState(() => _sending = false);
        _showSizeError();
        return;
      }
      final bytes = await editedVideo.file.readAsBytes();
      if (!mounted) return;
      Navigator.of(context).pop(
        TelegramPickedMediaResult(
          attachment: PendingAttachment(
            bytes: bytes,
            fileName: item.displayName,
            mimeType: 'video/mp4',
            isImage: false,
          ),
          caption: _captionCtrl.text.trim(),
          sendImmediately: true,
        ),
      );
      return;
    }
    if (item.size > 20 * 1024 * 1024) {
      _showSizeError();
      return;
    }
    setState(() => _sending = true);
    final bytes = _editedImages[item.id] ??
        await _gallery.readUriBytes(item.uri, maxBytes: 20 * 1024 * 1024);
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _sending = false);
      _showSizeError();
      return;
    }
    if (openEditor && !item.isVideo) {
      final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List>(
        telegramPhotoEditorRoute(
          builder: (_) => DrawingCanvasScreen(initialImageBytes: bytes),
          visualEffects: widget.state.visualEffects,
        ),
      );
      if (!mounted) return;
      if (edited == null) {
        setState(() => _sending = false);
        return;
      }
      Navigator.of(context).pop(
        TelegramPickedMediaResult(
          attachment: PendingAttachment(
            bytes: edited,
            fileName: item.displayName,
            mimeType: item.mimeType,
            isImage: true,
          ),
          caption: _captionCtrl.text.trim(),
          sendImmediately: false,
        ),
      );
      return;
    }

    Navigator.of(context).pop(
      TelegramPickedMediaResult(
        attachment: PendingAttachment(
          bytes: bytes,
          fileName: item.displayName,
          mimeType: item.mimeType,
          isImage: !item.isVideo,
        ),
        caption: _captionCtrl.text.trim(),
        sendImmediately: true,
      ),
    );
  }

  Future<void> _pickFromSystemImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    final size = await File(picked.path).length();
    if (size > 20 * 1024 * 1024) {
      if (mounted) _showSizeError();
      return;
    }
    final bytes = await File(picked.path).readAsBytes();
    if (!mounted) return;
    final mime = lookupMimeType(picked.name) ?? 'image/jpeg';
    if (widget.imagesOnly) {
      Navigator.of(context).pop(
        TelegramPickedMediaResult(
          attachment: PendingAttachment(
            bytes: bytes,
            fileName: picked.name,
            mimeType: mime,
            isImage: true,
          ),
        ),
      );
      return;
    }
    final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List>(
      telegramPhotoEditorRoute(
        builder: (_) => DrawingCanvasScreen(initialImageBytes: bytes),
        visualEffects: widget.state.visualEffects,
      ),
    );
    if (!mounted || edited == null) return;
    Navigator.of(context).pop(
      TelegramPickedMediaResult(
        attachment: PendingAttachment(
          bytes: edited,
          fileName: picked.name,
          mimeType: mime,
          isImage: true,
        ),
      ),
    );
  }

  Future<void> _pickFromSystemFile(FileType type, String fallbackMime) async {
    final res = await FilePicker.platform.pickFiles(type: type, withData: false);
    if (res == null || res.files.isEmpty || !mounted) return;
    final pf = res.files.first;
    final path = pf.path;
    if (path == null) return;
    final size = await File(path).length();
    if (size > 20 * 1024 * 1024) {
      if (mounted) _showSizeError();
      return;
    }
    final bytes = await File(path).readAsBytes();
    if (!mounted) return;
    final mime = lookupMimeType(pf.name) ?? fallbackMime;
    Navigator.of(context).pop(
      TelegramPickedMediaResult(
        attachment: PendingAttachment(
          bytes: bytes,
          fileName: pf.name,
          mimeType: mime,
          isImage: mime.startsWith('image/'),
        ),
        sendImmediately: true,
      ),
    );
  }

  Future<void> _sendAudioItem(DeviceAudioItem item) async {
    if (item.size > 20 * 1024 * 1024) {
      _showSizeError();
      return;
    }
    setState(() => _sending = true);
    final bytes = await _gallery.readUriBytes(item.uri, maxBytes: 20 * 1024 * 1024);
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _sending = false);
      _showSizeError();
      return;
    }
    Navigator.of(context).pop(
      TelegramPickedMediaResult(
        attachment: PendingAttachment(
          bytes: bytes,
          fileName: item.displayName,
          mimeType: item.mimeType,
          isImage: false,
        ),
        sendImmediately: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nova = widget.nova;
    final palette = ChatBubblePalette.fromNova(nova);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
        DraggableScrollableSheet(
          controller: _sheetCtrl,
          initialChildSize: 0.64,
          minChildSize: 0.42,
          maxChildSize: 1.0,
          snap: true,
          snapSizes: const [0.64, 1.0],
          builder: (context, scrollCtrl) {
            final topInset = MediaQuery.paddingOf(context).top;
            final bottomPad = MediaQuery.paddingOf(context).bottom;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_albumMenuOpen) {
                  setState(() => _albumMenuOpen = false);
                }
              },
              child: ValueListenableBuilder<double>(
                valueListenable: _sheetExtent,
                builder: (context, extent, child) {
                  final expandT = ((extent - 0.88) / 0.12).clamp(0.0, 1.0);
                  final topRadius = lerpDouble(22.0, 0.0, expandT)!;
                  final topPad = topInset * expandT;
                  final showTopFade = extent >= 0.96;
                  return Container(
                    decoration: BoxDecoration(
                      color: palette.composerBg,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(topRadius),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(topRadius),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Padding(
                              padding: EdgeInsets.only(top: topPad),
                              child: child!,
                            ),
                          ),
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: topInset + 52,
                            child: IgnorePointer(
                              child: AnimatedOpacity(
                                opacity: showTopFade ? 1.0 : 0.0,
                                duration: widget.state.visualEffects
                                    ? const Duration(milliseconds: 220)
                                    : Duration.zero,
                                curve: Curves.easeOut,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      stops: const [0.0, 0.48, 1.0],
                                      colors: [
                                        palette.composerBg.withValues(alpha: 0.88),
                                        palette.composerBg.withValues(alpha: 0.42),
                                        palette.composerBg.withValues(alpha: 0.0),
                                      ],
                                    ),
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
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _buildTabBody(nova, palette, scrollCtrl),
                    ),
                    if (!widget.imagesOnly)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 82 + bottomPad,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                stops: const [0.0, 0.48, 1.0],
                                colors: [
                                  palette.composerBg.withValues(alpha: 0.88),
                                  palette.composerBg.withValues(alpha: 0.42),
                                  palette.composerBg.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (!widget.imagesOnly)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: _buildBottomBar(nova, palette),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildTabBody(
    NovaColors nova,
    ChatBubblePalette palette,
    ScrollController scrollCtrl,
  ) {
    if (widget.imagesOnly) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: _buildGalleryTab(nova, palette, scrollCtrl),
      );
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: PageView(
        controller: _pageCtrl,
        physics: const ClampingScrollPhysics(),
        onPageChanged: (page) {
          if (_animatingToTab != null && page != _animatingToTab) {
            return;
          }
          if (_tabIndex != page) {
            setState(() => _tabIndex = page);
          }
          if (page == 2 && _audioItems.isEmpty) {
            unawaited(_loadAudioList());
          }
        },
        children: [
          _buildGalleryTab(nova, palette, _tabIndex == 0 ? scrollCtrl : null),
          _buildFileTab(nova, palette, _tabIndex == 1 ? scrollCtrl : null),
          _buildAudioTab(nova, palette, _tabIndex == 2 ? scrollCtrl : null),
        ],
      ),
    );
  }

  Widget _buildGalleryTab(
    NovaColors nova,
    ChatBubblePalette palette,
    ScrollController? scrollCtrl,
  ) {
    if (_checkingPermission) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
    }

    if (_gallery.nativeBridgeUnavailable) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 72),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TgGalleryPhotoIcon(size: 46, color: nova.textSecondary),
                const SizedBox(height: 12),
                Text(
                  widget.imagesOnly ? 'انتخاب تصویر' : 'انتخاب تصویر یا ویدیو',
                  style: TextStyle(
                    color: nova.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NovaTapButton(
                      onPressed: _pickFromSystemImage,
                      color: nova.bgTertiary,
                      borderRadius: BorderRadius.circular(20),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TgGalleryPhotoIcon(size: 19, color: nova.textPrimary),
                          const SizedBox(width: 8),
                          Text(
                            'انتخاب تصویر',
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!widget.imagesOnly) ...[
                      const SizedBox(width: 10),
                      NovaTapButton(
                        onPressed: () => _pickFromSystemFile(FileType.video, 'video/mp4'),
                        color: nova.bgTertiary,
                        borderRadius: BorderRadius.circular(20),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TgVideoOutlineIcon(size: 19, color: nova.textPrimary),
                            const SizedBox(width: 8),
                            Text(
                              'انتخاب ویدیو',
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_hasPermission) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 72),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TgGalleryPhotoIcon(size: 46, color: nova.textSecondary),
                const SizedBox(height: 12),
                Text(
                  'برای نمایش گالری دستگاه، دسترسی لازم است',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: nova.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                NovaTapButton(
                  onPressed: _requestPermission,
                  color: nova.bgTertiary,
                  borderRadius: BorderRadius.circular(20),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Text(
                    'دسترسی به گالری',
                    style: TextStyle(
                      color: nova.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                NovaTapButton(
                  onPressed: _pickFromSystemImage,
                  borderRadius: BorderRadius.circular(16),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(
                    'انتخاب از گالری سیستم',
                    style: TextStyle(
                      color: nova.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n is ScrollStartNotification && _albumMenuOpen) {
              setState(() => _albumMenuOpen = false);
            }
            if (n.metrics.pixels >= n.metrics.maxScrollExtent - 320 &&
                _hasMoreMedia &&
                !_loadingMedia) {
              unawaited(_loadMediaPage());
            }
            return false;
          },
          child: CustomScrollView(
            controller: scrollCtrl,
            physics: const ClampingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Row(
                      children: [
                        NovaTapButton(
                          onPressed: () =>
                              setState(() => _albumMenuOpen = !_albumMenuOpen),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 7),
                          borderRadius: BorderRadius.circular(999),
                          color: nova.bgTertiary,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _selectedAlbumName,
                                style: TextStyle(
                                  color: nova.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 4),
                              AnimatedRotation(
                                turns: _albumMenuOpen ? 0.5 : 0.0,
                                duration: widget.state.visualEffects
                                    ? MotionCurves.fast
                                    : Duration.zero,
                                curve: MotionCurves.standard,
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: nova.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (!widget.imagesOnly)
                          _MediaFilterSegmentedControl(
                            selectedFilter: _mediaFilter,
                            visualEffects: widget.state.visualEffects,
                            nova: nova,
                            onSelect: (id) {
                              if (_mediaFilter == id) return;
                              setState(() {
                                _mediaFilter = id;
                                _selectedMedia = null;
                              });
                              unawaited(_loadMediaPage(reset: true));
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  2,
                  0,
                  2,
                  MediaQuery.paddingOf(context).bottom +
                      (widget.imagesOnly ? 12 : 86),
                ),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 2,
                    mainAxisSpacing: 2,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = _mediaItems[index];
                      final isSelected = _selectedMedia?.id == item.id;
                      return _GalleryMediaTile(
                        item: item,
                        editedBytes: item.isVideo
                            ? _editedVideos[item.id]?.thumbnailBytes
                            : _editedImages[item.id],
                        overrideDurationMs: item.isVideo
                            ? _editedVideos[item.id]?.durationMs
                            : null,
                        selected: isSelected,
                        accent: nova.accent,
                        bgColor: palette.composerBg,
                        visualEffects: widget.state.visualEffects,
                        showCheckmark: !widget.imagesOnly,
                        gallery: _gallery,
                        onTapPhoto: () => widget.imagesOnly
                            ? _pickAvatarImage(item)
                            : (item.isVideo
                                ? _openVideoEditor(item)
                                : _openPhotoEditor(item)),
                        onTapCheck: () => _toggleSelectMedia(item),
                      );
                    },
                    childCount: _mediaItems.length,
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 52,
          right: 12,
          left: 12,
          child: IgnorePointer(
            ignoring: !_albumMenuOpen,
            child: AnimatedOpacity(
              opacity: _albumMenuOpen ? 1.0 : 0.0,
              duration: widget.state.visualEffects
                  ? const Duration(milliseconds: 180)
                  : Duration.zero,
              curve: Curves.easeOut,
              child: AnimatedSlide(
                offset: _albumMenuOpen ? Offset.zero : const Offset(0, -0.06),
                duration: widget.state.visualEffects
                    ? const Duration(milliseconds: 220)
                    : Duration.zero,
                curve: MotionCurves.standard,
                child: AnimatedScale(
                  scale: _albumMenuOpen ? 1.0 : 0.94,
                  alignment: Alignment.topRight,
                  duration: widget.state.visualEffects
                      ? const Duration(milliseconds: 220)
                      : Duration.zero,
                  curve: MotionCurves.standard,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 280),
                      decoration: BoxDecoration(
                        color: palette.menuBg,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x36000000),
                            blurRadius: 18,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          children: [
                            _AlbumMenuRow(
                              name: 'همه رسانه‌ها',
                              count: null,
                              selected: _selectedBucketId == null,
                              nova: nova,
                              onTap: () {
                                setState(() {
                                  _selectedBucketId = null;
                                  _selectedAlbumName = 'همه رسانه‌ها';
                                  _albumMenuOpen = false;
                                });
                                unawaited(_loadMediaPage(reset: true));
                              },
                            ),
                            for (final a in _albums)
                              _AlbumMenuRow(
                                name: a.name,
                                count: a.count,
                                selected: _selectedBucketId == a.id,
                                nova: nova,
                                onTap: () {
                                  setState(() {
                                    _selectedBucketId = a.id;
                                    _selectedAlbumName = a.name;
                                    _albumMenuOpen = false;
                                  });
                                  unawaited(_loadMediaPage(reset: true));
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFileTab(
    NovaColors nova,
    ChatBubblePalette palette,
    ScrollController? scrollCtrl,
  ) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: CustomScrollView(
        controller: scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 72),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TgFileOutlineIcon(size: 46, color: nova.textSecondary),
                    const SizedBox(height: 12),
                    Text(
                      'انتخاب فایل',
                      style: TextStyle(
                        color: nova.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    NovaTapButton(
                      onPressed: () => _pickFromSystemFile(
                        FileType.any,
                        'application/octet-stream',
                      ),
                      color: nova.bgTertiary,
                      borderRadius: BorderRadius.circular(20),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TgFileOutlineIcon(size: 19, color: nova.textPrimary),
                          const SizedBox(width: 8),
                          Text(
                            'انتخاب فایل از حافظه',
                            style: TextStyle(
                              color: nova.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioTab(
    NovaColors nova,
    ChatBubblePalette palette,
    ScrollController? scrollCtrl,
  ) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: CustomScrollView(
        controller: scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: TextField(
                        controller: _audioSearchCtrl,
                        onChanged: (_) {
                          _audioDebounce?.cancel();
                          _audioDebounce = Timer(
                            const Duration(milliseconds: 220),
                            _loadAudioList,
                          );
                        },
                        style: TextStyle(
                          color: nova.textPrimary,
                          fontSize: 14.5,
                        ),
                        decoration: InputDecoration(
                          hintText: 'جستجوی آهنگ...',
                          isDense: true,
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 42,
                            minHeight: 44,
                          ),
                          prefixIcon: Padding(
                            padding: const EdgeInsets.all(12),
                            child: TgHeaderSearchIcon(
                              size: 18,
                              color: nova.textSecondary,
                            ),
                          ),
                          filled: true,
                          fillColor: nova.bgTertiary,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  NovaTapButton(
                    onPressed: () =>
                        _pickFromSystemFile(FileType.audio, 'audio/mpeg'),
                    color: nova.bgTertiary,
                    borderRadius: BorderRadius.circular(999),
                    padding: EdgeInsets.zero,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: TgFolderIcon(size: 20, color: nova.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_gallery.nativeBridgeUnavailable || !_hasPermission)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 72),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TgMusicOutlineIcon(size: 46, color: nova.textSecondary),
                      const SizedBox(height: 12),
                      Text(
                        'انتخاب آهنگ',
                        style: TextStyle(
                          color: nova.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      NovaTapButton(
                        onPressed: () =>
                            _pickFromSystemFile(FileType.audio, 'audio/mpeg'),
                        color: nova.bgTertiary,
                        borderRadius: BorderRadius.circular(20),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TgMusicOutlineIcon(
                              size: 19,
                              color: nova.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'انتخاب آهنگ از حافظه',
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (_loadingAudio)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else if (_audioItems.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'آهنگی یافت نشد',
                  style: TextStyle(color: nova.textSecondary),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 86,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final item = _audioItems[i];
                    final tooBig = item.size > 20 * 1024 * 1024;
                    final title = item.title.isNotEmpty
                        ? item.title
                        : item.displayName.replaceFirst(RegExp(r'\.[^/.]+$'), '');
                    final dur = formatDurationSec(item.durationMs / 1000.0);
                    final sub = item.artist.isNotEmpty
                        ? '$dur • ${item.artist} • ${formatFileSize(item.size)}'
                        : '$dur • ${formatFileSize(item.size)}';
                    return Opacity(
                      opacity: tooBig ? 0.45 : 1.0,
                      child: NovaTapButton(
                        onPressed: _sending ? null : () => _sendAudioItem(item),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: nova.bgTertiary,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: TgMusicOutlineIcon(
                                  size: 20,
                                  color: nova.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: nova.textPrimary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    tooBig ? 'بیشتر از ۲۰ مگابایت • $sub' : sub,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: nova.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  childCount: _audioItems.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(NovaColors nova, ChatBubblePalette palette) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final hasSelection = _selectedMedia != null && _tabIndex == 0;

    return AnimatedSwitcher(
      duration: widget.state.visualEffects
          ? const Duration(milliseconds: 280)
          : Duration.zero,
      reverseDuration: widget.state.visualEffects
          ? const Duration(milliseconds: 280)
          : Duration.zero,
      transitionBuilder: (child, anim) {
        final phased = CurvedAnimation(
          parent: anim,
          curve: const Interval(0.48, 1.0, curve: Curves.easeOutCubic),
          reverseCurve: const Interval(0.48, 1.0, curve: Curves.easeInCubic),
        );
        return FadeTransition(
          opacity: phased,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.35),
              end: Offset.zero,
            ).animate(phased),
            child: child,
          ),
        );
      },
      child: hasSelection
          ? Padding(
              key: const ValueKey('caption_bar'),
              padding: EdgeInsets.fromLTRB(10, 4, 10, bottomPad + 6),
              child: Container(
                decoration: BoxDecoration(
                  color: palette.composerBg,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: palette.composerBorder, width: 0.8),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x20000000),
                      blurRadius: 14,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Align(
                            alignment: Alignment.center,
                            child: TextField(
                              controller: _captionCtrl,
                              minLines: 1,
                              maxLines: 4,
                              textDirection: TextDirection.rtl,
                              textAlign: TextAlign.right,
                              textAlignVertical: TextAlignVertical.center,
                              strutStyle: const StrutStyle(
                                fontSize: 15,
                                height: 1.3,
                                forceStrutHeight: true,
                              ),
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 15,
                                height: 1.3,
                              ),
                              decoration: InputDecoration(
                                hintText: 'افزودن کپشن...',
                                hintTextDirection: TextDirection.rtl,
                                hintStyle: TextStyle(
                                  color: nova.textTertiary,
                                  fontSize: 15,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding:
                                    const EdgeInsets.fromLTRB(16, 10, 12, 10),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: NovaTapButton(
                          onPressed: _sending
                              ? null
                              : () => _sendSelectedMedia(openEditor: false),
                          minScale: 0.90,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            width: 40,
                            height: 40,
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
                            child: Center(
                              child: _sending
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const NovaWebSendIcon(
                                      size: 18,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Padding(
              key: const ValueKey('picker_nav_bar'),
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad + 6),
              child: Center(
                child: _PickerGlassNavBar(
                  activeTab: _tabIndex,
                  allowTicTacToe: widget.allowTicTacToe,
                  visualEffects: widget.state.visualEffects,
                  nova: nova,
                  onSelectTab: (tab) {
                    if (tab == 3) {
                      Navigator.of(context).pop(
                        const TelegramPickedMediaResult(startTicTacToe: true),
                      );
                      return;
                    }
                    if (tab == _tabIndex) return;
                    setState(() => _tabIndex = tab);
                    if (_pageCtrl.hasClients) {
                      if (!widget.state.visualEffects) {
                        _animatingToTab = null;
                        _pageCtrl.jumpToPage(tab);
                      } else {
                        _animatingToTab = tab;
                        _pageCtrl
                            .animateToPage(
                              tab,
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                            )
                            .whenComplete(() {
                          if (_animatingToTab == tab) {
                            _animatingToTab = null;
                          }
                        });
                      }
                    }
                    if (tab == 2 && _audioItems.isEmpty) {
                      unawaited(_loadAudioList());
                    }
                  },
                ),
              ),
            ),
    );
  }
}

class _MediaFilterSegmentedControl extends StatelessWidget {
  final String selectedFilter;
  final bool visualEffects;
  final NovaColors nova;
  final ValueChanged<String> onSelect;

  const _MediaFilterSegmentedControl({
    required this.selectedFilter,
    required this.visualEffects,
    required this.nova,
    required this.onSelect,
  });

  static const _options = [
    (id: 'all', label: 'همه'),
    (id: 'image', label: 'عکس'),
    (id: 'video', label: 'ویدیو'),
  ];

  @override
  Widget build(BuildContext context) {
    final activeIdx = _options
        .indexWhere((o) => o.id == selectedFilter)
        .clamp(0, _options.length - 1);
    final alignX = activeIdx == 0
        ? -1.0
        : activeIdx == 1
            ? 0.0
            : 1.0;

    return Container(
      width: 162,
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: nova.bgTertiary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: AlignmentDirectional(alignX, 0),
            duration: visualEffects ? const Duration(milliseconds: 240) : Duration.zero,
            curve: MotionCurves.standard,
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              heightFactor: 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: nova.accent.withValues(alpha: nova.isDark ? 0.22 : 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final opt in _options)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(opt.id),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: visualEffects
                            ? const Duration(milliseconds: 200)
                            : Duration.zero,
                        style: TextStyle(
                          fontFamily: 'Vazir',
                          color: selectedFilter == opt.id
                              ? nova.accent
                              : nova.textSecondary,
                          fontSize: 12,
                          fontWeight: selectedFilter == opt.id
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        child: Text(opt.label),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GalleryMediaTile extends StatefulWidget {
  final DeviceMediaItem item;
  final Uint8List? editedBytes;
  final int? overrideDurationMs;
  final bool selected;
  final Color accent;
  final Color bgColor;
  final bool visualEffects;
  final bool showCheckmark;
  final MediaGalleryService gallery;
  final VoidCallback onTapPhoto;
  final VoidCallback onTapCheck;

  const _GalleryMediaTile({
    required this.item,
    this.editedBytes,
    this.overrideDurationMs,
    required this.selected,
    required this.accent,
    required this.bgColor,
    required this.visualEffects,
    this.showCheckmark = true,
    required this.gallery,
    required this.onTapPhoto,
    required this.onTapCheck,
  });

  @override
  State<_GalleryMediaTile> createState() => _GalleryMediaTileState();
}

class _GalleryMediaTileState extends State<_GalleryMediaTile>
    with SingleTickerProviderStateMixin {
  Uint8List? _thumb;
  late final AnimationController _selectCtrl;

  @override
  void initState() {
    super.initState();
    _selectCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: widget.selected ? 1.0 : 0.0,
    );
    _load();
  }

  @override
  void didUpdateWidget(covariant _GalleryMediaTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.uri != widget.item.uri) {
      _thumb = null;
      _load();
    }
    if (oldWidget.selected != widget.selected) {
      if (!widget.visualEffects) {
        _selectCtrl.value = widget.selected ? 1.0 : 0.0;
      } else if (widget.selected) {
        _selectCtrl.forward();
      } else {
        _selectCtrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _selectCtrl.dispose();
    super.dispose();
  }

  void _load() {
    final cached = widget.gallery.getCachedThumbnailSync(widget.item.uri);
    if (cached != null) {
      _thumb = cached;
      return;
    }
    unawaited(
      widget.gallery
          .loadThumbnail(widget.item.uri, isVideo: widget.item.isVideo)
          .then((bytes) {
        if (mounted && bytes != null) {
          setState(() => _thumb = bytes);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.bgColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTapPhoto,
            child: AnimatedBuilder(
              animation: _selectCtrl,
              builder: (context, child) {
                final t = Curves.easeOutCubic.transform(_selectCtrl.value);
                final scale = lerpDouble(1.0, 0.787, t)!;
                final radius = lerpDouble(0.0, 12.0, t)!;
                return Transform.scale(
                  scale: scale,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: child,
                  ),
                );
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.editedBytes != null)
                    Image.memory(
                      widget.editedBytes!,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  else if (_thumb != null)
                    Image.memory(_thumb!, fit: BoxFit.cover, gaplessPlayback: true)
                  else
                    Container(color: const Color(0xFF1E2026)),
                  if (widget.item.isVideo &&
                      (widget.overrideDurationMs ?? widget.item.durationMs) > 0)
                    Positioned(
                      left: 5,
                      bottom: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0x88000000),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const TgPlayFilledIcon(size: 10, color: Colors.white),
                            const SizedBox(width: 3),
                            Text(
                              formatDurationSec(
                                (widget.overrideDurationMs ??
                                        widget.item.durationMs) /
                                    1000.0,
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontFamily: 'Nunito',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.showCheckmark)
            Positioned(
              top: 0,
              right: 0,
              width: 38,
              height: 38,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTapCheck,
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5, right: 5),
                    child: AnimatedBuilder(
                      animation: _selectCtrl,
                      builder: (context, _) {
                        final p = Curves.easeOut.transform(_selectCtrl.value);
                        return SizedBox(
                          width: 24,
                          height: 24,
                          child: CustomPaint(
                            painter: _TelegramPhotoCheckPainter(
                              progress: p,
                              accent: widget.accent,
                              sheetBg: widget.bgColor,
                            ),
                          ),
                        );
                      },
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

class _TelegramPhotoCheckPainter extends CustomPainter {
  final double progress;
  final Color accent;
  final Color sheetBg;

  const _TelegramPhotoCheckPainter({
    required this.progress,
    required this.accent,
    required this.sheetBg,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    final roundProgress = p >= 0.5 ? 1.0 : p / 0.5;
    final checkProgress = p < 0.5 ? 0.0 : (p - 0.5) / 0.5;

    final cx = size.width / 2.0;
    final cy = size.height / 2.0;
    final center = Offset(cx, cy);
    final rad = size.width / 2.0 - 1.5;

    canvas.drawCircle(
      center,
      rad - 0.5,
      Paint()
        ..color = const Color(0x38000000)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.drawCircle(
      center,
      rad - 0.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..isAntiAlias = true,
    );

    if (roundProgress > 0.001) {
      final fillRad = rad - 1.0;
      canvas.saveLayer(
        Rect.fromCircle(center: center, radius: size.width / 2.0),
        Paint(),
      );
      canvas.drawCircle(
        center,
        fillRad,
        Paint()
          ..color = accent
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      final holeRad = fillRad * (1.0 - roundProgress);
      if (holeRad > 0.01) {
        canvas.drawCircle(
          center,
          holeRad,
          Paint()
            ..blendMode = BlendMode.clear
            ..isAntiAlias = true,
        );
      }
      canvas.restore();
    }

    if (p > 0.001) {
      final arcRect = Rect.fromCircle(center: center, radius: rad - 0.3);
      canvas.drawArc(
        arcRect,
        0,
        -2.0 * math.pi * p,
        false,
        Paint()
          ..color = sheetBg.withValues(alpha: p)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.1
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true,
      );
    }

    if (checkProgress > 0.001) {
      final checkSide = 8.5 * checkProgress;
      final smallCheckSide = 4.0 * checkProgress;
      final vx = cx - 1.2;
      final vy = cy + 3.4;
      final s1 = math.sqrt(smallCheckSide * smallCheckSide / 2.0);
      final s2 = math.sqrt(checkSide * checkSide / 2.0);

      final path = Path()
        ..moveTo(vx - s1, vy - s1)
        ..lineTo(vx, vy)
        ..lineTo(vx + s2, vy - s2);

      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TelegramPhotoCheckPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accent != accent ||
      oldDelegate.sheetBg != sheetBg;
}

class _AlbumMenuRow extends StatelessWidget {
  final String name;
  final int? count;
  final bool selected;
  final NovaColors nova;
  final VoidCallback onTap;

  const _AlbumMenuRow({
    required this.name,
    required this.count,
    required this.selected,
    required this.nova,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NovaTapButton(
      onPressed: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? nova.accent : nova.textPrimary,
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          if (count != null)
            Text(
              toPersianDigits(count!),
              style: TextStyle(color: nova.textSecondary, fontSize: 12.5),
            ),
        ],
      ),
    );
  }
}

class _PickerGlassNavBar extends StatelessWidget {
  final int activeTab;
  final bool allowTicTacToe;
  final bool visualEffects;
  final NovaColors nova;
  final ValueChanged<int> onSelectTab;

  const _PickerGlassNavBar({
    required this.activeTab,
    required this.allowTicTacToe,
    required this.visualEffects,
    required this.nova,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    final tabCount = allowTicTacToe ? 4 : 3;
    final totalWidth = math.min(
      MediaQuery.sizeOf(context).width - 40,
      tabCount == 4 ? 316.0 : 256.0,
    );
    const innerPadding = 4.0;
    final innerWidth = totalWidth - innerPadding * 2;
    const innerHeight = 46.0;

    final glassBg = nova.blurEffect
        ? (nova.ultraDark
            ? const Color(0xCC141417)
            : (nova.isDark ? const Color(0xCC1E2026) : const Color(0xD9FFFFFF)))
        : (nova.ultraDark
            ? const Color(0xFF141417)
            : (nova.isDark ? const Color(0xFF1F2229) : const Color(0xFFFFFFFF)));
    final glassBorder = nova.isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.08);
    final unselectedColor = nova.textPrimary.withValues(alpha: 0.88);
    final selectedPillColor = nova.accent.withValues(alpha: nova.isDark ? 0.16 : 0.10);

    final items = <({int tab, String label})>[
      if (allowTicTacToe) (tab: 3, label: 'دوز'),
      (tab: 2, label: 'آهنگ'),
      (tab: 1, label: 'فایل'),
      (tab: 0, label: 'گالری'),
    ];

    final barContent = Container(
      width: totalWidth,
      height: 54,
      padding: const EdgeInsets.all(innerPadding),
      decoration: BoxDecoration(
        color: glassBg,
        borderRadius: BorderRadius.circular(27),
        border: Border.all(color: glassBorder, width: 0.5),
      ),
      child: SizedBox(
        width: innerWidth,
        height: innerHeight,
        child: Row(
          children: [
            for (final item in items)
              Expanded(
                child: _PickerNavTabItem(
                  tabIndex: item.tab,
                  isActive: activeTab == item.tab,
                  visualEffects: visualEffects,
                  label: item.label,
                  unselectedColor: unselectedColor,
                  accentColor: nova.accent,
                  selectedPillColor: selectedPillColor,
                  onTap: () => onSelectTab(item.tab),
                ),
              ),
          ],
        ),
      ),
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(27),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: nova.isDark ? 0.22 : 0.12),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          child: nova.blurEffect
              ? BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: barContent,
                )
              : barContent,
        ),
      ),
    );
  }
}

class _PickerNavTabItem extends StatefulWidget {
  final int tabIndex;
  final bool isActive;
  final bool visualEffects;
  final String label;
  final Color unselectedColor;
  final Color accentColor;
  final Color selectedPillColor;
  final VoidCallback onTap;

  const _PickerNavTabItem({
    required this.tabIndex,
    required this.isActive,
    required this.visualEffects,
    required this.label,
    required this.unselectedColor,
    required this.accentColor,
    required this.selectedPillColor,
    required this.onTap,
  });

  @override
  State<_PickerNavTabItem> createState() => _PickerNavTabItemState();
}

class _PickerNavTabItemState extends State<_PickerNavTabItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: widget.isActive ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant _PickerNavTabItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (!widget.visualEffects) {
        _ctrl.value = widget.isActive ? 1.0 : 0.0;
      } else {
        _ctrl.animateTo(
          widget.isActive ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final progress = _ctrl.value;
          final color = Color.lerp(
            widget.unselectedColor,
            widget.accentColor,
            progress,
          )!;

          Widget icon;
          switch (widget.tabIndex) {
            case 0:
              icon = TgAttachGalleryMorphIcon(
                size: 21,
                color: color,
                fillProgress: progress,
              );
              break;
            case 1:
              icon = TgAttachFileMorphIcon(
                size: 21,
                color: color,
                fillProgress: progress,
              );
              break;
            case 2:
              icon = TgAttachMusicMorphIcon(
                size: 21,
                color: color,
                fillProgress: progress,
              );
              break;
            default:
              icon = TgTicTacToeIcon(
                size: 21,
                color: color,
              );
          }

          final selectorAlpha = Curves.decelerate.transform(progress);
          final selectorScale = lerpDouble(0.6, 1.0, progress)!;

          return Stack(
            alignment: Alignment.center,
            children: [
              if (progress > 0.001)
                Positioned.fill(
                  child: Transform.scale(
                    scale: selectorScale,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.selectedPillColor.withValues(
                          alpha: widget.selectedPillColor.a * selectorAlpha,
                        ),
                        borderRadius: BorderRadius.circular(23),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 5,
                child: SizedBox(
                  width: 21,
                  height: 21,
                  child: Center(child: icon),
                ),
              ),
              Positioned(
                bottom: 4,
                left: 2,
                right: 2,
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight:
                        widget.isActive ? FontWeight.w600 : FontWeight.w500,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
