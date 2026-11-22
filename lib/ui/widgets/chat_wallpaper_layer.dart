import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'tg_default_pattern_data.dart';

class _TgPatternVectors {
  final Path fillPath;
  final Map<double, Path> strokePaths;

  const _TgPatternVectors({
    required this.fillPath,
    required this.strokePaths,
  });
}

class _TgSvgPatternCache {
  static final Map<String, _TgPatternVectors> _cached = {};

  static _TgPatternVectors? vectorsFor(String patternId) {
    final existing = _cached[patternId];
    if (existing != null) return existing;

    final encoded = tgOfficialPatternsGzipBase64Url[patternId];
    if (encoded == null || encoded.isEmpty) return null;

    final compressed = base64Url.decode(encoded);
    final raw = utf8.decode(gzip.decode(compressed));
    final fillPath = Path()..fillType = PathFillType.nonZero;
    final strokePaths = <double, Path>{};

    for (final entry in raw.split('|')) {
      if (entry.isEmpty) continue;
      final semi = entry.indexOf(';');
      if (semi <= 0) continue;

      final header = entry.substring(0, semi);
      final d = entry.substring(semi + 1);
      if (d.isEmpty) continue;

      final atIdx = header.indexOf('@');
      final styleTag = atIdx >= 0 ? header.substring(0, atIdx) : header;
      final matStr = atIdx >= 0 ? header.substring(atIdx + 1) : '';

      final isStroke = styleTag.startsWith('S');
      final strokeWidth = isStroke
          ? (double.tryParse(styleTag.substring(1)) ?? 3.0)
          : 0.0;

      final target = isStroke
          ? strokePaths.putIfAbsent(
              strokeWidth,
              () => Path()..fillType = PathFillType.nonZero,
            )
          : fillPath;

      if (matStr.isNotEmpty) {
        final parts = matStr.split(',');
        if (parts.length == 6) {
          final a = double.tryParse(parts[0]) ?? 1.0;
          final b = double.tryParse(parts[1]) ?? 0.0;
          final c = double.tryParse(parts[2]) ?? 0.0;
          final dd = double.tryParse(parts[3]) ?? 1.0;
          final e = double.tryParse(parts[4]) ?? 0.0;
          final f = double.tryParse(parts[5]) ?? 0.0;
          final sub = Path()..fillType = PathFillType.nonZero;
          _appendSvgPath(sub, d);
          final m = Float64List.fromList([
            a, b, 0, 0,
            c, dd, 0, 0,
            0, 0, 1, 0,
            e, f, 0, 1,
          ]);
          target.addPath(sub, Offset.zero, matrix4: m);
          continue;
        }
      }
      _appendSvgPath(target, d);
    }

    final result = _TgPatternVectors(
      fillPath: fillPath,
      strokePaths: strokePaths,
    );
    _cached[patternId] = result;
    return result;
  }

  static void _appendSvgPath(Path path, String d) {
    final len = d.length;
    var i = 0;

    void skipSep() {
      while (i < len) {
        final ch = d.codeUnitAt(i);
        if (ch <= 32 || ch == 44) {
          i++;
        } else {
          break;
        }
      }
    }

    bool isLetter(int ch) => (ch >= 65 && ch <= 90) || (ch >= 97 && ch <= 122);

    bool hasNextNum() {
      skipSep();
      if (i >= len) return false;
      final ch = d.codeUnitAt(i);
      return (ch >= 48 && ch <= 57) || ch == 45 || ch == 43 || ch == 46;
    }

    double nextNum() {
      skipSep();
      final start = i;
      if (i < len && (d.codeUnitAt(i) == 45 || d.codeUnitAt(i) == 43)) {
        i++;
      }
      var hasDot = false;
      while (i < len) {
        final c = d.codeUnitAt(i);
        if (c >= 48 && c <= 57) {
          i++;
        } else if (c == 46 && !hasDot) {
          hasDot = true;
          i++;
        } else if ((c == 101 || c == 69) && i + 1 < len) {
          i++;
          if (i < len && (d.codeUnitAt(i) == 45 || d.codeUnitAt(i) == 43)) {
            i++;
          }
        } else {
          break;
        }
      }
      if (i <= start) return 0.0;
      return double.tryParse(d.substring(start, i)) ?? 0.0;
    }

    bool nextFlag() {
      skipSep();
      if (i >= len) return false;
      final ch = d.codeUnitAt(i);
      if (ch == 48 || ch == 49) {
        i++;
        return ch == 49;
      }
      return nextNum() != 0;
    }

    var curX = 0.0;
    var curY = 0.0;
    var startX = 0.0;
    var startY = 0.0;
    var lastCtrlX = 0.0;
    var lastCtrlY = 0.0;
    var prevCmd = '';
    var cmd = '';

    while (true) {
      skipSep();
      if (i >= len) break;
      if (isLetter(d.codeUnitAt(i))) {
        cmd = d[i++];
      } else if (cmd == 'M') {
        cmd = 'L';
      } else if (cmd == 'm') {
        cmd = 'l';
      } else if (cmd.isEmpty) {
        i++;
        continue;
      }

      switch (cmd) {
        case 'M':
          if (!hasNextNum()) break;
          curX = nextNum();
          curY = nextNum();
          startX = curX;
          startY = curY;
          path.moveTo(curX, curY);
          prevCmd = 'M';
          while (hasNextNum()) {
            curX = nextNum();
            curY = nextNum();
            path.lineTo(curX, curY);
            prevCmd = 'L';
          }
          break;
        case 'm':
          if (!hasNextNum()) break;
          curX += nextNum();
          curY += nextNum();
          startX = curX;
          startY = curY;
          path.moveTo(curX, curY);
          prevCmd = 'm';
          while (hasNextNum()) {
            curX += nextNum();
            curY += nextNum();
            path.lineTo(curX, curY);
            prevCmd = 'l';
          }
          break;
        case 'L':
          while (hasNextNum()) {
            curX = nextNum();
            curY = nextNum();
            path.lineTo(curX, curY);
          }
          prevCmd = 'L';
          break;
        case 'l':
          while (hasNextNum()) {
            curX += nextNum();
            curY += nextNum();
            path.lineTo(curX, curY);
          }
          prevCmd = 'l';
          break;
        case 'H':
          while (hasNextNum()) {
            curX = nextNum();
            path.lineTo(curX, curY);
          }
          prevCmd = 'H';
          break;
        case 'h':
          while (hasNextNum()) {
            curX += nextNum();
            path.lineTo(curX, curY);
          }
          prevCmd = 'h';
          break;
        case 'V':
          while (hasNextNum()) {
            curY = nextNum();
            path.lineTo(curX, curY);
          }
          prevCmd = 'V';
          break;
        case 'v':
          while (hasNextNum()) {
            curY += nextNum();
            path.lineTo(curX, curY);
          }
          prevCmd = 'v';
          break;
        case 'C':
          while (hasNextNum()) {
            final x1 = nextNum();
            final y1 = nextNum();
            final x2 = nextNum();
            final y2 = nextNum();
            final x = nextNum();
            final y = nextNum();
            path.cubicTo(x1, y1, x2, y2, x, y);
            lastCtrlX = x2;
            lastCtrlY = y2;
            curX = x;
            curY = y;
            prevCmd = 'C';
          }
          break;
        case 'c':
          while (hasNextNum()) {
            final x1 = curX + nextNum();
            final y1 = curY + nextNum();
            final x2 = curX + nextNum();
            final y2 = curY + nextNum();
            final x = curX + nextNum();
            final y = curY + nextNum();
            path.cubicTo(x1, y1, x2, y2, x, y);
            lastCtrlX = x2;
            lastCtrlY = y2;
            curX = x;
            curY = y;
            prevCmd = 'c';
          }
          break;
        case 'S':
          while (hasNextNum()) {
            final isCubic = prevCmd == 'C' || prevCmd == 'c' || prevCmd == 'S' || prevCmd == 's';
            final x1 = isCubic ? 2 * curX - lastCtrlX : curX;
            final y1 = isCubic ? 2 * curY - lastCtrlY : curY;
            final x2 = nextNum();
            final y2 = nextNum();
            final x = nextNum();
            final y = nextNum();
            path.cubicTo(x1, y1, x2, y2, x, y);
            lastCtrlX = x2;
            lastCtrlY = y2;
            curX = x;
            curY = y;
            prevCmd = 'S';
          }
          break;
        case 's':
          while (hasNextNum()) {
            final isCubic = prevCmd == 'C' || prevCmd == 'c' || prevCmd == 'S' || prevCmd == 's';
            final x1 = isCubic ? 2 * curX - lastCtrlX : curX;
            final y1 = isCubic ? 2 * curY - lastCtrlY : curY;
            final x2 = curX + nextNum();
            final y2 = curY + nextNum();
            final x = curX + nextNum();
            final y = curY + nextNum();
            path.cubicTo(x1, y1, x2, y2, x, y);
            lastCtrlX = x2;
            lastCtrlY = y2;
            curX = x;
            curY = y;
            prevCmd = 's';
          }
          break;
        case 'A':
          while (hasNextNum()) {
            final rx = nextNum();
            final ry = nextNum();
            final rot = nextNum();
            final largeArc = nextFlag();
            final sweep = nextFlag();
            final x = nextNum();
            final y = nextNum();
            path.arcToPoint(
              Offset(x, y),
              radius: Radius.elliptical(rx, ry),
              rotation: rot,
              largeArc: largeArc,
              clockwise: sweep,
            );
            curX = x;
            curY = y;
            prevCmd = 'A';
          }
          break;
        case 'a':
          while (hasNextNum()) {
            final rx = nextNum();
            final ry = nextNum();
            final rot = nextNum();
            final largeArc = nextFlag();
            final sweep = nextFlag();
            final x = curX + nextNum();
            final y = curY + nextNum();
            path.arcToPoint(
              Offset(x, y),
              radius: Radius.elliptical(rx, ry),
              rotation: rot,
              largeArc: largeArc,
              clockwise: sweep,
            );
            curX = x;
            curY = y;
            prevCmd = 'a';
          }
          break;
        case 'Z':
        case 'z':
          path.close();
          curX = startX;
          curY = startY;
          prevCmd = 'Z';
          break;
        default:
          if (hasNextNum()) {
            nextNum();
          } else {
            i++;
          }
          break;
      }
    }
  }
}

class ChatWallpaperLayer extends StatefulWidget {
  final String patternId;
  final double intensity;
  final double scale;
  final String tintId;
  final bool blur;
  final Color? baseColor;
  final Color? accentTint;

  const ChatWallpaperLayer({
    super.key,
    required this.patternId,
    this.intensity = 50.0,
    this.scale = 60.0,
    this.tintId = 'theme',
    this.blur = false,
    this.baseColor,
    this.accentTint,
  });

  @override
  State<ChatWallpaperLayer> createState() => _ChatWallpaperLayerState();
}

class _ChatWallpaperLayerState extends State<ChatWallpaperLayer> {
  ui.Image? _tileImage;
  double _tileDpr = 2.0;
  String? _cacheKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rebuildTile();
  }

  @override
  void didUpdateWidget(covariant ChatWallpaperLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.patternId != widget.patternId ||
        oldWidget.intensity != widget.intensity ||
        oldWidget.scale != widget.scale ||
        oldWidget.accentTint != widget.accentTint ||
        oldWidget.tintId != widget.tintId) {
      _rebuildTile();
    }
  }

  @override
  void dispose() {
    _tileImage?.dispose();
    super.dispose();
  }

  Future<void> _rebuildTile() async {
    final nova = AppPalette.of(context);
    final pattern = AppPalette.wallpaperById(widget.patternId).id;
    final clampedIntensity = widget.intensity.clamp(0.0, 100.0);
    if (pattern == 'none' || clampedIntensity <= 0.01) {
      if (_tileImage != null) {
        _tileImage?.dispose();
        setState(() {
          _tileImage = null;
          _cacheKey = null;
        });
      }
      return;
    }

    final vectors = _TgSvgPatternCache.vectorsFor(pattern);
    if (vectors == null) return;

    final useMeshTint = widget.tintId != 'theme';
    final tint = widget.accentTint ??
        (useMeshTint
            ? (nova.isDark ? Colors.white : Colors.black)
            : nova.accent);
    final opacity = (0.44 * (clampedIntensity / 100.0)).clamp(0.0, 0.48);
    final scaleFactor = (widget.scale.clamp(50.0, 200.0)) / 100.0;
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(2.0, 4.0);
    final key = '$pattern|${tint.toARGB32()}|${opacity.toStringAsFixed(3)}|${scaleFactor.toStringAsFixed(2)}|${dpr.toStringAsFixed(2)}';
    if (_cacheKey == key && _tileImage != null) return;
    _cacheKey = key;

    const svgWidth = 1440.0;
    const svgHeight = 2960.0;
    final logicalTileW = (420.0 * scaleFactor).clamp(180.0, 960.0);
    final logicalTileH = logicalTileW * (svgHeight / svgWidth);
    final pixelW = (logicalTileW * dpr).round().clamp(360, 2880);
    final pixelH = (logicalTileH * dpr).round().clamp(720, 5920);

    final color = tint.withValues(alpha: opacity);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.save();
    canvas.scale(pixelW / svgWidth, pixelH / svgHeight);

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(vectors.fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    vectors.strokePaths.forEach((sw, path) {
      strokePaint.strokeWidth = sw;
      canvas.drawPath(path, strokePaint);
    });

    canvas.restore();

    final picture = recorder.endRecording();
    final image = await picture.toImage(pixelW, pixelH);
    picture.dispose();
    if (!mounted || _cacheKey != key) {
      image.dispose();
      return;
    }
    final old = _tileImage;
    setState(() {
      _tileImage = image;
      _tileDpr = dpr;
    });
    old?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final base = widget.baseColor ?? nova.bgPrimary;
    final tintPreset = AppPalette.wallpaperTintById(widget.tintId);
    final useMesh = widget.baseColor == null && tintPreset.id != 'theme';
    final colors = nova.isDark ? tintPreset.darkColors : tintPreset.lightColors;
    final topColor = nova.isDark ? tintPreset.darkTop : tintPreset.lightTop;
    final bottomColor = nova.isDark ? tintPreset.darkBottom : tintPreset.lightBottom;

    Widget? patternLayer;
    if (_tileImage != null) {
      patternLayer = IgnorePointer(
        child: CustomPaint(
          painter: _TiledImagePainter(_tileImage!, _tileDpr),
          size: Size.infinite,
        ),
      );
      if (widget.blur) {
        patternLayer = ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
          child: patternLayer,
        );
      }
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (useMesh && colors.length >= 4)
          AnimatedContainer(
            duration: MotionCurves.standardDuration,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors[0], colors[1]],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.85, -0.75),
                      radius: 1.15,
                      colors: [
                        colors[2].withValues(alpha: 0.72),
                        colors[2].withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.85, 0.8),
                      radius: 1.2,
                      colors: [
                        colors[3].withValues(alpha: 0.75),
                        colors[3].withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          AnimatedContainer(
            duration: MotionCurves.standardDuration,
            decoration: useMesh
                ? BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [topColor, bottomColor],
                    ),
                  )
                : BoxDecoration(color: base),
          ),
        ?patternLayer,
      ],
    );
  }
}

class _TiledImagePainter extends CustomPainter {
  final ui.Image tile;
  final double dpr;

  const _TiledImagePainter(this.tile, this.dpr);

  @override
  void paint(Canvas canvas, Size size) {
    final inv = 1.0 / dpr;
    final matrix = Matrix4.diagonal3Values(inv, inv, 1.0);
    final shader = ImageShader(
      tile,
      TileMode.repeated,
      TileMode.repeated,
      matrix.storage,
      filterQuality: FilterQuality.high,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..filterQuality = FilterQuality.high
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _TiledImagePainter oldDelegate) =>
      oldDelegate.tile != tile || oldDelegate.dpr != dpr;
}
