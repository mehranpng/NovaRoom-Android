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
import '../../widgets/media_viewers.dart';
import '../../widgets/nova_tap_button.dart';
import '../../widgets/screen_transition.dart';
import '../../widgets/telegram_icons.dart';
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
    ),
  );
}

class _TelegramMediaPickerSheet extends StatefulWidget {
  final AppState state;
  final NovaColors nova;
  final bool allowTicTacToe;

  const _TelegramMediaPickerSheet({
    required this.state,
    required this.nova,
    required this.allowTicTacToe,
  });

  @override
  State<_TelegramMediaPickerSheet> createState() => _TelegramMediaPickerSheetState();
}

class _TelegramMediaPickerSheetState extends State<_TelegramMediaPickerSheet> {
  final _gallery = MediaGalleryService.instance;
  final _captionCtrl = TextEditingController();
  final _audioSearchCtrl = TextEditingController();
  final _pageCtrl = PageController();
  final _audioScrollCtrl = ScrollController();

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

  List<DeviceAudioItem> _audioItems = const [];
  bool _loadingAudio = false;
  Timer? _audioDebounce;

  @override
  void initState() {
    super.initState();
    unawaited(_initGallery());
  }

  @override
  void dispose() {
    _audioDebounce?.cancel();
    _captionCtrl.dispose();
    _audioSearchCtrl.dispose();
    _pageCtrl.dispose();
    _audioScrollCtrl.dispose();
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

  Future<void> _sendSelectedMedia({required bool openEditor}) async {
    final item = _selectedMedia;
    if (item == null || _sending) return;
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
    if (openEditor && !item.isVideo) {
      final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List>(
        novaPageRoute(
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
    final edited = await Navigator.of(context, rootNavigator: true).push<Uint8List>(
      novaPageRoute(
        builder: (_) => DrawingCanvasScreen(initialImageBytes: bytes),
        visualEffects: widget.state.visualEffects,
      ),
    );
    if (!mounted || edited == null) return;
    final mime = lookupMimeType(picked.name) ?? 'image/jpeg';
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
          initialChildSize: 0.64,
          minChildSize: 0.42,
          maxChildSize: 0.94,
          snap: true,
          snapSizes: const [0.64, 0.94],
          builder: (context, scrollCtrl) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: Container(
                decoration: BoxDecoration(
                  color: palette.composerBg,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _buildTabBody(nova, palette, scrollCtrl),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: _buildBottomBar(nova, palette),
                      ),
                    ],
                  ),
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
          _buildGalleryTab(nova, palette, scrollCtrl),
          _buildFileTab(nova, palette),
          _buildAudioTab(nova, palette, _audioScrollCtrl),
        ],
      ),
    );
  }

  Widget _buildGalleryTab(
    NovaColors nova,
    ChatBubblePalette palette,
    ScrollController scrollCtrl,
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
                  'انتخاب تصویر یا ویدیو',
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
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    NovaTapButton(
                      onPressed: () => setState(() => _albumMenuOpen = !_albumMenuOpen),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      borderRadius: BorderRadius.circular(14),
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
                          Icon(
                            _albumMenuOpen
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: nova.textSecondary,
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    for (final f in const [
                      (id: 'all', label: 'همه'),
                      (id: 'image', label: 'عکس'),
                      (id: 'video', label: 'ویدیو'),
                    ]) ...[
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: NovaTapButton(
                          onPressed: () {
                            if (_mediaFilter == f.id) return;
                            setState(() {
                              _mediaFilter = f.id;
                              _selectedMedia = null;
                            });
                            unawaited(_loadMediaPage(reset: true));
                          },
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          borderRadius: BorderRadius.circular(12),
                          color: _mediaFilter == f.id ? nova.accentSoft : Colors.transparent,
                          child: Text(
                            f.label,
                            style: TextStyle(
                              color: _mediaFilter == f.id ? nova.accent : nova.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.pixels >= n.metrics.maxScrollExtent - 320 &&
                      _hasMoreMedia &&
                      !_loadingMedia) {
                    unawaited(_loadMediaPage());
                  }
                  return false;
                },
                child: GridView.builder(
                  controller: scrollCtrl,
                  padding: EdgeInsets.fromLTRB(
                    2,
                    0,
                    2,
                    MediaQuery.paddingOf(context).bottom + 86,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 2,
                    mainAxisSpacing: 2,
                  ),
                  itemCount: _mediaItems.length,
                  itemBuilder: (context, index) {
                    final item = _mediaItems[index];
                    final isSelected = _selectedMedia?.id == item.id;
                    return _GalleryMediaTile(
                      item: item,
                      selected: isSelected,
                      accent: nova.accent,
                      gallery: _gallery,
                      onTap: () {
                        setState(() {
                          _selectedMedia = isSelected ? null : item;
                        });
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
        if (_albumMenuOpen)
          Positioned(
            top: 44,
            right: 12,
            left: 12,
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxHeight: 280),
                decoration: BoxDecoration(
                  color: palette.menuBg,
                  borderRadius: BorderRadius.circular(16),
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
      ],
    );
  }

  Widget _buildFileTab(NovaColors nova, ChatBubblePalette palette) {
    return Directionality(
      textDirection: TextDirection.rtl,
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
                onPressed: () =>
                    _pickFromSystemFile(FileType.any, 'application/octet-stream'),
                color: nova.bgTertiary,
                borderRadius: BorderRadius.circular(20),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
    );
  }

  Widget _buildAudioTab(
    NovaColors nova,
    ChatBubblePalette palette,
    ScrollController scrollCtrl,
  ) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        children: [
          Padding(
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
                        _audioDebounce = Timer(const Duration(milliseconds: 220), _loadAudioList);
                      },
                      style: TextStyle(color: nova.textPrimary, fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: 'جستجوی آهنگ...',
                        isDense: true,
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 42,
                          minHeight: 44,
                        ),
                        prefixIcon: Padding(
                          padding: const EdgeInsets.all(12),
                          child: TgHeaderSearchIcon(size: 18, color: nova.textSecondary),
                        ),
                        filled: true,
                        fillColor: nova.bgTertiary,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                NovaTapButton(
                  onPressed: () => _pickFromSystemFile(FileType.audio, 'audio/mpeg'),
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
          Expanded(
            child: _gallery.nativeBridgeUnavailable || !_hasPermission
                ? Center(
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
                            onPressed: () => _pickFromSystemFile(FileType.audio, 'audio/mpeg'),
                            color: nova.bgTertiary,
                            borderRadius: BorderRadius.circular(20),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TgMusicOutlineIcon(size: 19, color: nova.textPrimary),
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
                  )
                : _loadingAudio
                    ? const Center(child: CircularProgressIndicator(strokeWidth: 2.4))
                    : _audioItems.isEmpty
                        ? Center(
                            child: Text(
                              'آهنگی یافت نشد',
                              style: TextStyle(color: nova.textSecondary),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollCtrl,
                            padding: EdgeInsets.only(
                              bottom: MediaQuery.paddingOf(context).bottom + 86,
                            ),
                            itemCount: _audioItems.length,
                            itemBuilder: (context, i) {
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
                                      horizontal: 14, vertical: 9),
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
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(NovaColors nova, ChatBubblePalette palette) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final hasSelection = _selectedMedia != null && _tabIndex == 0;

    if (hasSelection) {
      return Container(
        padding: EdgeInsets.fromLTRB(12, 8, 12, bottomPad + 8),
        decoration: BoxDecoration(
          color: palette.composerBg,
          border: Border(
            top: BorderSide(color: palette.composerBorder, width: 0.6),
          ),
        ),
        child: Directionality(
          key: const ValueKey('caption_bar'),
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              if (!_selectedMedia!.isVideo) ...[
                NovaTapButton(
                  onPressed: _sending ? null : () => _sendSelectedMedia(openEditor: true),
                  color: nova.bgTertiary,
                  borderRadius: BorderRadius.circular(999),
                  padding: const EdgeInsets.all(10),
                  child: TgProfileEditIcon(size: 20, color: nova.textPrimary),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: nova.bgTertiary,
                    borderRadius: BorderRadius.circular(21),
                  ),
                  child: TextField(
                    controller: _captionCtrl,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: nova.textPrimary, fontSize: 14.5),
                    decoration: InputDecoration(
                      hintText: 'افزودن کپشن...',
                      hintTextDirection: TextDirection.rtl,
                      hintStyle: TextStyle(color: nova.textTertiary),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              NovaTapButton(
                onPressed: _sending ? null : () => _sendSelectedMedia(openEditor: false),
                color: nova.accent,
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  width: 42,
                  height: 42,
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
                        : const NovaWebSendIcon(size: 18, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad + 12),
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
    );
  }
}

class _GalleryMediaTile extends StatefulWidget {
  final DeviceMediaItem item;
  final bool selected;
  final Color accent;
  final MediaGalleryService gallery;
  final VoidCallback onTap;

  const _GalleryMediaTile({
    required this.item,
    required this.selected,
    required this.accent,
    required this.gallery,
    required this.onTap,
  });

  @override
  State<_GalleryMediaTile> createState() => _GalleryMediaTileState();
}

class _GalleryMediaTileState extends State<_GalleryMediaTile> {
  Uint8List? _thumb;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _GalleryMediaTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.uri != widget.item.uri) {
      _thumb = null;
      _load();
    }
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
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: widget.selected ? 0.90 : 1.0,
        duration: MotionCurves.fast,
        curve: MotionCurves.standard,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_thumb != null)
              Image.memory(_thumb!, fit: BoxFit.cover, gaplessPlayback: true)
            else
              Container(color: const Color(0xFF1E2026)),
            if (widget.item.isVideo && widget.item.durationMs > 0)
              Positioned(
                left: 5,
                bottom: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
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
                        formatDurationSec(widget.item.durationMs / 1000.0),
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
            Positioned(
              top: 6,
              right: 6,
              child: AnimatedContainer(
                duration: MotionCurves.fast,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: widget.selected ? widget.accent : const Color(0x44000000),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.6),
                ),
                child: widget.selected
                    ? const Center(child: TgCheckIcon(size: 12, color: Colors.white))
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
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
