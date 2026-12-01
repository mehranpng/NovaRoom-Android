import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'telegram_photo_editor.dart';
import 'telegram_photo_viewer.dart';

export 'telegram_photo_editor.dart'
    show telegramPhotoEditorRoute, TelegramPhotoEditorScreen;
export 'telegram_photo_viewer.dart'
    show telegramPhotoViewerRoute, TelegramPhotoViewerScreen;

class ImageMediaViewerScreen extends StatelessWidget {
  final Uint8List bytes;
  final String title;
  final String? subtitle;
  final String? caption;
  final String? fileName;
  final String? heroTag;

  const ImageMediaViewerScreen({
    super.key,
    required this.bytes,
    this.title = 'تصویر',
    this.subtitle,
    this.caption,
    this.fileName,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    return TelegramPhotoViewerScreen(
      imageBytes: bytes,
      title: title,
      subtitle: subtitle,
      caption: caption,
      fileName: fileName,
      heroTag: heroTag,
    );
  }
}

class VideoMediaViewerScreen extends StatelessWidget {
  final File file;
  final String title;
  final String? subtitle;
  final String? caption;
  final String? fileName;
  final String? heroTag;
  final Uint8List? previewBytes;
  final double? aspectRatio;

  const VideoMediaViewerScreen({
    super.key,
    required this.file,
    this.title = 'ویدیو',
    this.subtitle,
    this.caption,
    this.fileName,
    this.heroTag,
    this.previewBytes,
    this.aspectRatio,
  });

  @override
  Widget build(BuildContext context) {
    return TelegramPhotoViewerScreen(
      videoFile: file,
      title: title,
      subtitle: subtitle,
      caption: caption,
      fileName: fileName,
      heroTag: heroTag,
      previewBytes: previewBytes,
      aspectRatio: aspectRatio,
    );
  }
}

class DrawingCanvasScreen extends StatelessWidget {
  final Uint8List? initialImageBytes;
  final bool squareCrop;

  const DrawingCanvasScreen({
    super.key,
    this.initialImageBytes,
    this.squareCrop = false,
  });

  @override
  Widget build(BuildContext context) {
    return TelegramPhotoEditorScreen(
      initialImageBytes: initialImageBytes,
      squareCrop: squareCrop,
    );
  }
}
