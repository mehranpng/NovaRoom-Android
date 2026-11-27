import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

class TgAssets {
  static const String listCheck = 'assets/images/tg/list_check.webp';
  static const String listHalfCheck = 'assets/images/tg/list_halfcheck.webp';
  static const String listPin = 'assets/images/tg/list_pin.webp';
  static const String msgPinMini = 'assets/images/tg/msg_pin_mini.webp';
  static const String listMute = 'assets/images/tg/list_mute.webp';
  static const String msgPin = 'assets/images/tg/msg_pin.webp';
  static const String msgLimitPin = 'assets/images/tg/msg_limit_pin.webp';
  static const String msgUnpin = 'assets/images/tg/msg_unpin.webp';
  static const String msgMute = 'assets/images/tg/msg_mute.webp';
  static const String msgUnmute = 'assets/images/tg/msg_unmute.webp';
  static const String msgDelete = 'assets/images/tg/msg_delete.png';
  static const String msgGallery = 'assets/images/tg/msg_gallery.webp';
  static const String back = 'assets/images/tg/ic_ab_back.webp';
  static const String chatsSaved = 'assets/images/tg/chats_saved.webp';
  static const String deviceDesktopOsx = 'assets/images/tg/device_desktop_osx.webp';
  static const String deviceDesktopOther = 'assets/images/tg/device_desktop_other.webp';
  static const String deviceDesktopWin = 'assets/images/tg/device_desktop_win.webp';
  static const String devicePhoneAndroid = 'assets/images/tg/device_phone_android.webp';
  static const String devicePhoneIos = 'assets/images/tg/device_phone_ios.webp';
  static const String deviceTabletAndroid = 'assets/images/tg/device_tablet_android.webp';
  static const String deviceTabletIos = 'assets/images/tg/device_tablet_ios.webp';
  static const String deviceWebChrome = 'assets/images/tg/device_web_chrome.webp';
  static const String deviceWebEdge = 'assets/images/tg/device_web_edge.webp';
  static const String deviceWebFirefox = 'assets/images/tg/device_web_firefox.webp';
  static const String deviceWebOpera = 'assets/images/tg/device_web_opera.webp';
  static const String deviceWebOther = 'assets/images/tg/device_web_other.webp';
  static const String deviceWebSafari = 'assets/images/tg/device_web_safari.webp';
}

class TgAssetIcon extends StatelessWidget {
  final String assetPath;
  final double size;
  final double? width;
  final double? height;
  final Color? color;

  const TgAssetIcon(
    this.assetPath, {
    super.key,
    this.size = 24,
    this.width,
    this.height,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: width ?? size,
      height: height ?? size,
      color: color,
      colorBlendMode: color != null ? BlendMode.srcIn : null,
      filterQuality: FilterQuality.medium,
      fit: BoxFit.contain,
    );
  }
}

class _TgVectorIcon extends StatelessWidget {
  final Path path;
  final double size;
  final Color? color;

  const _TgVectorIcon({
    required this.path,
    required this.size,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgPathPainter(path, color ?? AppPalette.textPrimary(context)),
      ),
    );
  }
}

class _TgPathPainter extends CustomPainter {
  final Path path;
  final Color color;

  const _TgPathPainter(this.path, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 72.0, size.height / 72.0);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgPathPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.path != path;
}

class TgFabComposeIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgFabComposeIcon({super.key, this.size = 28, this.color});

  static final Path _path = Path()
    ..moveTo(37, 11)
    ..cubicTo(50.255, 11, 61, 21.745, 61, 35)
    ..cubicTo(61, 48.255, 50.255, 59, 37, 59)
    ..cubicTo(32.548, 59, 28.379, 57.788, 24.805, 55.675)
    ..lineTo(16.648, 58.237)
    ..cubicTo(15.763, 58.506, 14.994, 58.314, 14.34, 57.66)
    ..cubicTo(13.686, 57.006, 13.494, 56.237, 13.763, 55.352)
    ..lineTo(16.325, 47.195)
    ..cubicTo(14.212, 43.621, 13, 39.452, 13, 35)
    ..cubicTo(13, 21.745, 23.745, 11, 37, 11)
    ..close()
    ..moveTo(37, 23.923)
    ..cubicTo(36.215, 23.923, 35.558, 24.188, 35.027, 24.719)
    ..cubicTo(34.496, 25.25, 34.231, 25.908, 34.231, 26.692)
    ..lineTo(34.231, 32.231)
    ..lineTo(28.692, 32.231)
    ..cubicTo(27.908, 32.231, 27.25, 32.496, 26.719, 33.027)
    ..cubicTo(26.188, 33.558, 25.923, 34.215, 25.923, 35)
    ..cubicTo(25.923, 35.785, 26.188, 36.442, 26.719, 36.973)
    ..cubicTo(27.25, 37.504, 27.908, 37.769, 28.692, 37.769)
    ..lineTo(34.231, 37.769)
    ..lineTo(34.231, 43.308)
    ..cubicTo(34.231, 44.092, 34.496, 44.75, 35.027, 45.281)
    ..cubicTo(35.558, 45.812, 36.215, 46.077, 37, 46.077)
    ..cubicTo(37.785, 46.077, 38.442, 45.812, 38.973, 45.281)
    ..cubicTo(39.504, 44.75, 39.769, 44.092, 39.769, 43.308)
    ..lineTo(39.769, 37.769)
    ..lineTo(45.308, 37.769)
    ..cubicTo(46.092, 37.769, 46.75, 37.504, 47.281, 36.973)
    ..cubicTo(47.812, 36.442, 48.077, 35.785, 48.077, 35)
    ..cubicTo(48.077, 34.215, 47.812, 33.558, 47.281, 33.027)
    ..cubicTo(46.75, 32.496, 46.092, 32.231, 45.308, 32.231)
    ..lineTo(39.769, 32.231)
    ..lineTo(39.769, 26.692)
    ..cubicTo(39.769, 25.908, 39.504, 25.25, 38.973, 24.719)
    ..cubicTo(38.442, 24.188, 37.785, 23.923, 37, 23.923)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgHeaderSearchIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgHeaderSearchIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..moveTo(30.7291667, 10.1)
    ..cubicTo(42.1223408, 10.1, 51.3583333, 19.3359925, 51.3583333, 30.7291667)
    ..cubicTo(51.3583333, 35.3798942, 49.819343, 39.6711713, 47.222854, 43.1215062)
    ..lineTo(61.0506097, 56.9493903)
    ..cubicTo(62.1831301, 58.0819108, 62.1831301, 59.9180892, 61.0506097, 61.0506097)
    ..cubicTo(59.9180892, 62.1831301, 58.0819108, 62.1831301, 56.9493903, 61.0506097)
    ..lineTo(43.1215062, 47.222854)
    ..cubicTo(39.6711713, 49.819343, 35.3798942, 51.3583333, 30.7291667, 51.3583333)
    ..cubicTo(19.3359925, 51.3583333, 10.1, 42.1223408, 10.1, 30.7291667)
    ..cubicTo(10.1, 19.3359925, 19.3359925, 10.1, 30.7291667, 10.1)
    ..close()
    ..moveTo(30.7291667, 15.9)
    ..cubicTo(22.5392441, 15.9, 15.9, 22.5392441, 15.9, 30.7291667)
    ..cubicTo(15.9, 38.9190893, 22.5392441, 45.5583333, 30.7291667, 45.5583333)
    ..cubicTo(38.9190893, 45.5583333, 45.5583333, 38.9190893, 45.5583333, 30.7291667)
    ..cubicTo(45.5583333, 22.5392441, 38.9190893, 15.9, 30.7291667, 15.9)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgSavedMessagesIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSavedMessagesIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..moveTo(50.286, 7)
    ..cubicTo(56.203, 7, 61, 11.797, 61, 17.714)
    ..lineTo(61, 60.029)
    ..cubicTo(61, 62.002, 59.401, 63.601, 57.429, 63.601)
    ..cubicTo(56.839, 63.601, 56.259, 63.455, 55.739, 63.176)
    ..lineTo(37.422, 53.343)
    ..cubicTo(36.839, 53.029, 36.139, 53.024, 35.55, 53.327)
    ..lineTo(16.21, 63.311)
    ..cubicTo(14.457, 64.216, 12.303, 63.528, 11.398, 61.775)
    ..cubicTo(11.136, 61.269, 11, 60.707, 11, 60.137)
    ..lineTo(11, 17.714)
    ..cubicTo(11, 11.797, 15.797, 7, 21.714, 7)
    ..lineTo(50.286, 7)
    ..close()
    ..moveTo(50.286, 11.6)
    ..lineTo(21.714, 11.6)
    ..lineTo(21.089, 11.632)
    ..cubicTo(18.006, 11.945, 15.6, 14.549, 15.6, 17.714)
    ..lineTo(15.6, 58.449)
    ..lineTo(33.44, 49.24)
    ..cubicTo(35.376, 48.241, 37.679, 48.26, 39.598, 49.29)
    ..lineTo(56.4, 58.31)
    ..lineTo(56.4, 17.714)
    ..cubicTo(56.4, 14.337, 53.663, 11.6, 50.286, 11.6)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgCloseIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgCloseIcon({super.key, this.size = 30, this.color});

  static final Path _path = Path()
    ..moveTo(52.1213, 19.8787)
    ..cubicTo(53.2929, 21.0503, 53.2929, 22.9497, 52.1213, 24.1213)
    ..lineTo(40.2426, 36)
    ..lineTo(52.1213, 47.8787)
    ..cubicTo(53.2929, 49.0503, 53.2929, 50.9497, 52.1213, 52.1213)
    ..cubicTo(50.9497, 53.2929, 49.0503, 53.2929, 47.8787, 52.1213)
    ..lineTo(36, 40.2426)
    ..lineTo(24.1213, 52.1213)
    ..cubicTo(22.9497, 53.2929, 21.0503, 53.2929, 19.8787, 52.1213)
    ..cubicTo(18.7071, 50.9497, 18.7071, 49.0503, 19.8787, 47.8787)
    ..lineTo(31.7574, 36)
    ..lineTo(19.8787, 24.1213)
    ..cubicTo(18.7071, 22.9497, 18.7071, 21.0503, 19.8787, 19.8787)
    ..cubicTo(21.0503, 18.7071, 22.9497, 18.7071, 24.1213, 19.8787)
    ..lineTo(36, 31.7574)
    ..lineTo(47.8787, 19.8787)
    ..cubicTo(49.0503, 18.7071, 50.9497, 18.7071, 52.1213, 19.8787)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgChatlistMentionIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgChatlistMentionIcon({super.key, this.size = 14, this.color});

  static final Path _path = Path()
    ..moveTo(36, 7.944)
    ..cubicTo(51.495, 7.944, 64.056, 20.505, 64.056, 36)
    ..cubicTo(64.056, 45.408, 60.571, 50.853, 53.537, 50.413)
    ..cubicTo(50.103, 50.199, 47.613, 48.762, 46.074, 46.315)
    ..cubicTo(43.545, 48.787, 40.11, 50.335, 36.314, 50.416)
    ..lineTo(36, 50.419)
    ..cubicTo(28.037, 50.419, 21.581, 43.964, 21.581, 36)
    ..cubicTo(21.581, 28.037, 28.037, 21.581, 36, 21.581)
    ..cubicTo(43.964, 21.581, 50.419, 28.037, 50.419, 36)
    ..lineTo(50.416, 36.323)
    ..cubicTo(50.422, 36.453, 50.419, 36.586, 50.408, 36.719)
    ..cubicTo(49.934, 42.172, 51.08, 44.137, 53.918, 44.314)
    ..cubicTo(56.581, 44.48, 57.944, 42.35, 57.944, 36)
    ..cubicTo(57.944, 23.88, 48.12, 14.056, 36, 14.056)
    ..cubicTo(23.88, 14.056, 14.056, 23.88, 14.056, 36)
    ..cubicTo(14.056, 48.12, 23.88, 57.944, 36, 57.944)
    ..lineTo(46.455, 57.944)
    ..cubicTo(48.142, 57.944, 49.51, 59.312, 49.51, 61)
    ..cubicTo(49.51, 62.688, 48.142, 64.056, 46.455, 64.056)
    ..lineTo(36, 64.056)
    ..cubicTo(20.505, 64.056, 7.944, 51.495, 7.944, 36)
    ..cubicTo(7.944, 20.505, 20.505, 7.944, 36, 7.944)
    ..close()
    ..moveTo(36, 27.692)
    ..cubicTo(31.412, 27.692, 27.692, 31.412, 27.692, 36)
    ..cubicTo(27.692, 40.588, 31.412, 44.308, 36, 44.308)
    ..cubicTo(40.588, 44.308, 44.308, 40.588, 44.308, 36)
    ..cubicTo(44.308, 31.412, 40.588, 27.692, 36, 27.692)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgChatlistReactionIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgChatlistReactionIcon({super.key, this.size = 13, this.color});

  static final Path _path = Path()
    ..moveTo(39.778, 60.029)
    ..cubicTo(37.651, 61.995, 34.376, 61.995, 32.249, 60.001)
    ..lineTo(31.941, 59.716)
    ..cubicTo(17.246, 46.182, 7.646, 36.918, 8.01, 25.863)
    ..cubicTo(8.178, 21.02, 10.613, 16.376, 14.559, 13.64)
    ..cubicTo(21.593, 8.759, 30.199, 13.087, 35.259, 18.479)
    ..cubicTo(35.515, 18.752, 36.476, 18.76, 36.728, 18.491)
    ..cubicTo(41.787, 13.089, 50.4, 8.728, 57.439, 13.64)
    ..cubicTo(61.385, 16.376, 63.821, 21.02, 63.988, 25.863)
    ..cubicTo(64.38, 36.918, 54.752, 46.182, 40.058, 59.773)
    ..lineTo(39.778, 60.029)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgChannelBadgeIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgChannelBadgeIcon({super.key, this.size = 16, this.color});

  static final Path _path = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(35.3849015, 46.2014236)
    ..cubicTo(36.1370659, 46.76087, 36.5396055, 47.1685633, 36.5925206, 47.4245034)
    ..lineTo(37.7528954, 52.9963108)
    ..cubicTo(37.8979965, 53.6856114, 38.0276737, 54.2974193, 38.1419272, 54.8317346)
    ..cubicTo(38.4450224, 57.8183591, 37.5887646, 60.5418174, 35.1614254, 60.914749)
    ..cubicTo(35.077055, 60.9277115, 34.9923988, 60.9376821, 34.907562, 60.9446485)
    ..lineTo(34.434223, 60.9835165)
    ..cubicTo(31.9094759, 61.1908351, 29.5504213, 59.4268951, 28.5371082, 56.5740566)
    ..lineTo(27.9867591, 55.6961795)
    ..cubicTo(25.6647632, 51.9612115, 24.1598214, 49.1254024, 23.4719335, 47.1887524)
    ..cubicTo(23.3940016, 46.969346, 23.6484003, 46.6402364, 24.2351298, 46.2014236)
    ..lineTo(35.3849015, 46.2014236)
    ..close()
    ..moveTo(18.9262573, 23.8182775)
    ..lineTo(33.7722925, 23.8182775)
    ..cubicTo(35.1362194, 23.8182775, 36.2419006, 24.9239587, 36.2419006, 26.2878857)
    ..lineTo(36.2419006, 40.4997682)
    ..cubicTo(36.2419006, 41.8636951, 35.1362194, 42.9693763, 33.7722925, 42.9693763)
    ..lineTo(18.9262573, 42.9693763)
    ..cubicTo(15.100991, 42.9693763, 12, 39.8683853, 12, 36.043119)
    ..lineTo(12, 30.7445348)
    ..cubicTo(12, 26.9192685, 15.100991, 23.8182775, 18.9262573, 23.8182775)
    ..close()
    ..moveTo(41.3521257, 22.1703941)
    ..lineTo(51.2591173, 15.5229988)
    ..cubicTo(53.2444147, 14.1909036, 55.9336929, 14.7204285, 57.2657881, 16.705726)
    ..cubicTo(57.7444206, 17.4190592, 58, 18.2586673, 58, 19.1176978)
    ..lineTo(58, 46.0803346)
    ..cubicTo(58, 48.4711261, 56.0618806, 50.4092455, 53.6710892, 50.4092455)
    ..cubicTo(52.8983318, 50.4092455, 52.1396612, 50.2023913, 51.4738471, 49.8101599)
    ..lineTo(41.5239095, 43.9486462)
    ..cubicTo(40.4672203, 43.32615, 39.8185745, 42.1912009, 39.8185745, 40.964786)
    ..lineTo(39.8185745, 25.0461533)
    ..cubicTo(39.8185745, 23.8919013, 40.3936425, 22.8135174, 41.3521257, 22.1703941)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgGroupBadgeIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgGroupBadgeIcon({super.key, this.size = 16, this.color});

  static final Path _path = Path()
    ..moveTo(37.8519595, 55.9901058)
    ..lineTo(12.721202, 55.9901058)
    ..cubicTo(10.9567905, 55.9901058, 9.72882062, 55.6937689, 9.03729237, 55.1010952)
    ..cubicTo(8.34576412, 54.5084214, 8, 53.6705918, 8, 52.5876063)
    ..cubicTo(8, 51.1691958, 8.40371843, 49.6771286, 9.21115528, 48.1114047)
    ..cubicTo(10.0185921, 46.5456808, 11.1756044, 45.083174, 12.6821921, 43.7238842)
    ..cubicTo(14.1887799, 42.3645945, 16.0058771, 41.2577897, 18.1334839, 40.4034698)
    ..cubicTo(20.2610906, 39.5491498, 22.6449518, 39.1219899, 25.2850674, 39.1219899)
    ..cubicTo(27.9251831, 39.1219899, 30.3074749, 39.5491498, 32.4319429, 40.4034698)
    ..cubicTo(34.556411, 41.2577897, 36.375526, 42.3645945, 37.8892879, 43.7238842)
    ..cubicTo(39.4030498, 45.083174, 40.5621359, 46.5456808, 41.3665462, 48.1114047)
    ..cubicTo(42.1709564, 49.6771286, 42.5731615, 51.1691958, 42.5731615, 52.5876063)
    ..cubicTo(42.5731615, 53.6705918, 42.2273413, 54.5084214, 41.535701, 55.1010952)
    ..cubicTo(40.8440606, 55.6937689, 39.6161468, 55.9901058, 37.8519595, 55.9901058)
    ..close()
    ..moveTo(24.5707386, 35.2383399)
    ..cubicTo(22.9441021, 35.2383399, 21.4612492, 34.8051733, 20.1221797, 33.9388401)
    ..cubicTo(18.7831101, 33.072507, 17.7140307, 31.905829, 16.9149414, 30.4388063)
    ..cubicTo(16.115852, 28.9717836, 15.7163074, 27.3235967, 15.7163074, 25.4942457)
    ..cubicTo(15.7163074, 23.7307072, 16.1196783, 22.1312815, 16.9264201, 20.6959685)
    ..cubicTo(17.733162, 19.2606555, 18.8077417, 18.1191658, 20.1501591, 17.2714995)
    ..cubicTo(21.4925766, 16.4238332, 22.9661031, 16, 24.5707386, 16)
    ..cubicTo(26.1753741, 16, 27.6488408, 16.4282606, 28.9911387, 17.2847817)
    ..cubicTo(30.3334366, 18.1413028, 31.4080163, 19.2909891, 32.2148777, 20.7338406)
    ..cubicTo(33.0217391, 22.1766922, 33.4251698, 23.7755795, 33.4251698, 25.5305024)
    ..cubicTo(33.4184739, 27.3356823, 33.0155813, 28.9717836, 32.2164919, 30.4388063)
    ..cubicTo(31.4174026, 31.905829, 30.3461111, 33.072507, 29.0026175, 33.9388401)
    ..cubicTo(27.6591239, 34.8051733, 26.1818309, 35.2383399, 24.5707386, 35.2383399)
    ..close()
    ..moveTo(60.001153, 56)
    ..lineTo(45.0075786, 56)
    ..cubicTo(45.5691861, 55.1381067, 45.8683177, 54.1102111, 45.9049735, 52.916313)
    ..cubicTo(45.9416293, 51.7224149, 45.7426006, 50.4576696, 45.3078872, 49.1220771)
    ..cubicTo(44.8731739, 47.7864846, 44.2320334, 46.4733066, 43.3844657, 45.1825433)
    ..cubicTo(42.536898, 43.89178, 41.5086855, 42.7183421, 40.2998283, 41.6622297)
    ..cubicTo(41.3965882, 40.9205324, 42.6701257, 40.3033064, 44.1204405, 39.8105517)
    ..cubicTo(45.5707554, 39.317797, 47.1795759, 39.0714196, 48.9469019, 39.0714196)
    ..cubicTo(51.193556, 39.0714196, 53.2382668, 39.4701796, 55.0810343, 40.2676996)
    ..cubicTo(56.9238019, 41.0652196, 58.5113238, 42.1123539, 59.8436002, 43.4091026)
    ..cubicTo(61.1758767, 44.7058514, 62.2016791, 46.1210249, 62.9210074, 47.6546232)
    ..cubicTo(63.6403358, 49.1882216, 64, 50.6843808, 64, 52.1431009)
    ..cubicTo(64, 53.3641164, 63.7023256, 54.3121868, 63.1069769, 54.9873121)
    ..cubicTo(62.5116281, 55.6624374, 61.4763535, 56, 60.001153, 56)
    ..close()
    ..moveTo(48.8634231, 35.7209561)
    ..cubicTo(47.4577528, 35.7209561, 46.1711747, 35.3756832, 45.0036888, 34.6851375)
    ..cubicTo(43.8362029, 33.9945917, 42.9026566, 33.061349, 42.2030498, 31.8854093)
    ..cubicTo(41.5034431, 30.7094695, 41.1536398, 29.3936836, 41.1536398, 27.9380514)
    ..cubicTo(41.1536398, 26.520679, 41.5051171, 25.237106, 42.2080718, 24.0873325)
    ..cubicTo(42.9110265, 22.937559, 43.8462468, 22.0239409, 45.0137327, 21.3464782)
    ..cubicTo(46.1812186, 20.6690156, 47.4644487, 20.3302842, 48.8634231, 20.3302842)
    ..cubicTo(50.2626365, 20.3302842, 51.5476004, 20.6730284, 52.7183147, 21.3585169)
    ..cubicTo(53.889029, 22.0440053, 54.8264016, 22.9636702, 55.5304324, 24.1175116)
    ..cubicTo(56.2344632, 25.271353, 56.5832503, 26.5559704, 56.5769671, 27.9713638)
    ..cubicTo(56.5769671, 29.4127035, 56.2263922, 30.7193643, 55.5255898, 31.8913461)
    ..cubicTo(54.8247874, 33.0633279, 53.8906432, 33.9945917, 52.7231573, 34.6851375)
    ..cubicTo(51.5556714, 35.3756832, 50.2690933, 35.7209561, 48.8634231, 35.7209561)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgSendingClockIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSendingClockIcon({super.key, this.size = 12, this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgSendingClockPainter(color ?? AppPalette.textPrimary(context)),
      ),
    );
  }
}

class _TgSendingClockPainter extends CustomPainter {
  final Color color;

  const _TgSendingClockPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 12.0;
    canvas.save();
    canvas.scale(s, s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawCircle(const Offset(6, 6), 4.75, paint);
    canvas.drawLine(const Offset(6, 6), const Offset(6, 3.0), paint);
    canvas.drawLine(const Offset(6, 6), const Offset(8.3, 6), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgSendingClockPainter oldDelegate) =>
      oldDelegate.color != color;
}

class TgSettingsChatIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSettingsChatIcon({super.key, this.size = 20, this.color});

  static final Path _path = Path()
    ..moveTo(37, 10.5)
    ..cubicTo(51.9116882, 10.5, 64, 21.5336458, 64, 35.1443377)
    ..cubicTo(64, 48.7550296, 51.9116882, 59.7886755, 37, 59.7886755)
    ..cubicTo(32.9373498, 59.7886755, 29.0842719, 58.9696748, 25.6281322, 57.5026921)
    ..cubicTo(24.5962632, 58.3181165, 23.6686095, 58.9358881, 22.8452502, 59.3570726)
    ..lineTo(22.3020946, 59.6280004)
    ..cubicTo(20.0852871, 60.7030681, 18.3853474, 61.1218474, 14.8625755, 61.4912843)
    ..cubicTo(13.8315923, 61.5994047, 13.1452722, 60.6809798, 13.948451, 59.8798765)
    ..cubicTo(15.7272821, 58.105642, 16.6871721, 54.9282281, 17.1758539, 51.8746196)
    ..cubicTo(12.7215027, 47.480265, 10, 41.6023931, 10, 35.1443377)
    ..cubicTo(10, 21.5336458, 22.0883118, 10.5, 37, 10.5)
    ..close()
    ..moveTo(43.5421053, 39.1315789)
    ..lineTo(25.9578947, 39.1315789)
    ..cubicTo(24.3519088, 39.1315789, 23.05, 40.4334878, 23.05, 42.0394737)
    ..cubicTo(23.05, 43.6454596, 24.3519088, 44.9473684, 25.9578947, 44.9473684)
    ..lineTo(43.5421053, 44.9473684)
    ..cubicTo(45.1480912, 44.9473684, 46.45, 43.6454596, 46.45, 42.0394737)
    ..cubicTo(46.45, 40.4334878, 45.1480912, 39.1315789, 43.5421053, 39.1315789)
    ..close()
    ..moveTo(48.0421053, 28.3947368)
    ..lineTo(25.9578947, 28.3947368)
    ..cubicTo(24.3519088, 28.3947368, 23.05, 29.6966457, 23.05, 31.3026316)
    ..cubicTo(23.05, 32.9086175, 24.3519088, 34.2105263, 25.9578947, 34.2105263)
    ..lineTo(48.0421053, 34.2105263)
    ..cubicTo(49.6480912, 34.2105263, 50.95, 32.9086175, 50.95, 31.3026316)
    ..cubicTo(50.95, 29.6966457, 49.6480912, 28.3947368, 48.0421053, 28.3947368)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgSettingsSoundsIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSettingsSoundsIcon({super.key, this.size = 20, this.color});

  static final Path _path = Path()
    ..moveTo(14.1064639, 45.4198379)
    ..lineTo(22.8897338, 45.4198379)
    ..lineTo(32.6471483, 55.1825697)
    ..cubicTo(34.5155894, 57.052029, 37.7186312, 55.716701, 37.7186312, 53.0757188)
    ..lineTo(37.7186312, 19.9299089)
    ..cubicTo(37.7186312, 17.2889267, 34.5155894, 15.9535987, 32.6471483, 17.823058)
    ..lineTo(22.8897338, 27.6154638)
    ..lineTo(14.1064639, 27.6154638)
    ..cubicTo(11.8385265, 27.6154638, 10, 29.4503157, 10, 31.7137203)
    ..lineTo(10, 41.3215813)
    ..cubicTo(10, 43.5849859, 11.8385265, 45.4198379, 14.1064639, 45.4198379)
    ..close()
    ..moveTo(47.2123874, 11.2051421)
    ..cubicTo(56.5979444, 15.2844501, 64, 24.9499756, 64, 35.9999887)
    ..cubicTo(64, 47.1079781, 56.3772118, 56.9140313, 46.8682565, 60.8147253)
    ..cubicTo(45.6096658, 61.3310152, 44.1700027, 60.7313006, 43.6526789, 59.4752254)
    ..cubicTo(43.1353551, 58.2191502, 43.7362707, 56.7823644, 44.9948614, 56.2660746)
    ..cubicTo(52.7661008, 53.0782136, 59.0722433, 44.9659104, 59.0722433, 35.9999887)
    ..cubicTo(59.0722433, 27.0616007, 52.9451, 19.0608421, 45.2448094, 15.7140128)
    ..cubicTo(43.9972257, 15.171767, 43.4263166, 13.7228449, 43.9696483, 12.4777547)
    ..cubicTo(44.5129799, 11.2326644, 45.9648037, 10.6628964, 47.2123874, 11.2051421)
    ..close()
    ..moveTo(45.076906, 22.5813884)
    ..cubicTo(49.7667961, 25.1874073, 53.0152091, 30.3830889, 53.0152091, 35.9999887)
    ..cubicTo(53.0152091, 41.5003452, 49.8769427, 46.722944, 45.3691502, 49.386172)
    ..cubicTo(44.1981877, 50.0779829, 42.6869883, 49.691451, 41.993792, 48.5228288)
    ..cubicTo(41.3005956, 47.3542066, 41.6879016, 45.8460276, 42.8588641, 45.1542167)
    ..cubicTo(45.9023133, 43.3561306, 48.0874525, 39.7196945, 48.0874525, 35.9999887)
    ..cubicTo(48.0874525, 32.2194927, 45.8490315, 28.6392451, 42.679748, 26.8781777)
    ..cubicTo(41.4908462, 26.2175438, 41.063673, 24.7201251, 41.7256299, 23.5335995)
    ..cubicTo(42.3875868, 22.3470739, 43.8880043, 21.9207545, 45.076906, 22.5813884)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgSettingsPrivacyIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSettingsPrivacyIcon({super.key, this.size = 20, this.color});

  static final Path _path = Path()
    ..moveTo(45.0344828, 12)
    ..cubicTo(54.4042792, 12, 62, 19.6071258, 62, 28.990991)
    ..cubicTo(62, 38.3748562, 54.4042792, 45.981982, 45.0344828, 45.981982)
    ..cubicTo(42.7466901, 45.981982, 40.5646633, 45.528465, 38.5731454, 44.7063014)
    ..cubicTo(38.3355524, 44.6082152, 37.4936309, 44.4692916, 37.3254604, 45.0025465)
    ..lineTo(37.07207, 45.7703609)
    ..cubicTo(36.7432209, 46.7370274, 36.2269607, 48.1762204, 35.5232893, 50.0879398)
    ..cubicTo(35.4573946, 50.2969196, 35.1851865, 50.462725, 34.706665, 50.585356)
    ..lineTo(28.1929984, 50.5405405)
    ..cubicTo(27.9022849, 50.5405405, 27.6358094, 50.6929524, 27.4868919, 50.937039)
    ..lineTo(27.4367406, 51.0327501)
    ..lineTo(24.5632594, 57.5077904)
    ..cubicTo(24.4451895, 57.7738467, 24.1978966, 57.9558204, 23.9147007, 57.9929743)
    ..lineTo(23.8070016, 58)
    ..lineTo(15.6551724, 58)
    ..cubicTo(14.7825971, 58, 14.0677254, 57.323777, 14.0045399, 56.4660553)
    ..lineTo(14, 56.3423423)
    ..lineTo(14, 49.8944911)
    ..cubicTo(14, 49.0491564, 14.3222943, 48.2383584, 14.8966794, 47.6255559)
    ..lineTo(15.0336729, 47.487729)
    ..lineTo(28.9182017, 34.3140603)
    ..cubicTo(28.3671371, 32.6396811, 28.0689655, 30.8502092, 28.0689655, 28.990991)
    ..cubicTo(28.0689655, 19.6071258, 35.6646863, 12, 45.0344828, 12)
    ..close()
    ..moveTo(47.7777778, 21.7307692)
    ..cubicTo(45.3231789, 21.7307692, 43.3333333, 23.7110482, 43.3333333, 26.1538462)
    ..cubicTo(43.3333333, 28.5966441, 45.3231789, 30.5769231, 47.7777778, 30.5769231)
    ..cubicTo(50.2323767, 30.5769231, 52.2222222, 28.5966441, 52.2222222, 26.1538462)
    ..cubicTo(52.2222222, 23.7110482, 50.2323767, 21.7307692, 47.7777778, 21.7307692)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgSettingsDataIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSettingsDataIcon({super.key, this.size = 20, this.color});

  static final Path _path = Path()
    ..moveTo(33.5957822, 12.6581573)
    ..lineTo(33.5957822, 59.3418427)
    ..cubicTo(33.5957822, 61.0355818, 32.0489476, 62.3058862, 30.4234603, 61.9353808)
    ..cubicTo(18.7042219, 59.2889133, 10, 48.676579, 10, 36)
    ..cubicTo(10, 23.323421, 18.7042219, 12.7110867, 30.4234603, 10.0646192)
    ..cubicTo(32.0489476, 9.69411379, 33.5957822, 10.9644182, 33.5957822, 12.6581573)
    ..close()
    ..moveTo(38.9179419, 12.6581573)
    ..lineTo(38.9179419, 30.6806005)
    ..cubicTo(38.9179419, 32.1361576, 40.097731, 33.3270679, 41.5396955, 33.3270679)
    ..lineTo(59.3414023, 33.3270679)
    ..cubicTo(61.0193246, 33.3270679, 62.2777663, 31.7656521, 61.9107208, 30.0983776)
    ..cubicTo(59.6822302, 20.1476601, 51.9480572, 12.3141165, 42.1164813, 10.0646192)
    ..cubicTo(40.4647765, 9.69411379, 38.9179419, 10.9644182, 38.9179419, 12.6581573)
    ..close()
    ..moveTo(38.9179419, 41.3193995)
    ..lineTo(38.9179419, 59.3418427)
    ..cubicTo(38.9179419, 61.0355818, 40.4647765, 62.3058862, 42.1164813, 61.9353808)
    ..cubicTo(51.9742747, 59.6858835, 59.7084478, 51.8258752, 61.9369383, 41.8751577)
    ..cubicTo(62.3039838, 40.2343479, 61.0193246, 38.6464674, 59.3676198, 38.6464674)
    ..lineTo(41.565913, 38.6464674)
    ..cubicTo(40.097731, 38.6729321, 38.9179419, 39.8638424, 38.9179419, 41.3193995)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgSettingsDevicesIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSettingsDevicesIcon({super.key, this.size = 20, this.color});

  static final Path _path = Path()
    ..moveTo(20.7241379, 16)
    ..lineTo(50.7241379, 16)
    ..cubicTo(53.4855617, 16, 55.7241379, 18.2385763, 55.7241379, 21)
    ..lineTo(55.7241379, 43)
    ..cubicTo(55.7241379, 44.6568542, 54.3809922, 46, 52.7241379, 46)
    ..lineTo(18.7241379, 46)
    ..cubicTo(17.0672837, 46, 15.7241379, 44.6568542, 15.7241379, 43)
    ..lineTo(15.7241379, 21)
    ..cubicTo(15.7241379, 18.2385763, 17.9627142, 16, 20.7241379, 16)
    ..close()
    ..moveTo(11.1418324, 50)
    ..lineTo(60.8581676, 50)
    ..cubicTo(62.1355532, 50, 63.1710789, 51.0355257, 63.1710789, 52.3129114)
    ..cubicTo(63.1710789, 52.5458925, 63.1358776, 52.7775364, 63.0666667, 53)
    ..lineTo(62.7667814, 53.9639169)
    ..cubicTo(62.3900232, 55.1749255, 61.2692514, 56, 60.0009894, 56)
    ..lineTo(11.9990106, 56)
    ..cubicTo(10.7307486, 56, 9.60997682, 55.1749255, 9.23321859, 53.9639169)
    ..lineTo(8.93333333, 53)
    ..cubicTo(8.55386477, 51.7802796, 9.23502345, 50.4838808, 10.4547438, 50.1044123)
    ..cubicTo(10.6772074, 50.0352014, 10.9088513, 50, 11.1418324, 50)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgSettingsFeaturesIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSettingsFeaturesIcon({super.key, this.size = 20, this.color});

  static final Path _path = Path()
    ..moveTo(24.414, 47)
    ..lineTo(24.414, 43.24)
    ..cubicTo(21.566, 41.42, 19.284, 39.017, 17.571, 36.03)
    ..cubicTo(15.857, 33.043, 15, 29.8, 15, 26.3)
    ..cubicTo(15, 20.653, 17.04, 15.858, 21.119, 11.915)
    ..cubicTo(25.198, 7.972, 30.159, 6, 36, 6)
    ..cubicTo(41.841, 6, 46.802, 7.972, 50.881, 11.915)
    ..cubicTo(54.96, 15.858, 57, 20.653, 57, 26.3)
    ..cubicTo(57, 29.893, 56.143, 33.16, 54.429, 36.1)
    ..cubicTo(52.716, 39.04, 50.434, 41.42, 47.586, 43.24)
    ..lineTo(47.586, 47)
    ..cubicTo(47.586, 48.657, 46.243, 50, 44.586, 50)
    ..lineTo(27.414, 50)
    ..cubicTo(25.757, 50, 24.414, 48.657, 24.414, 47)
    ..close()
    ..moveTo(38.406, 36.594)
    ..lineTo(38.406, 31.398)
    ..lineTo(43.778, 26.062)
    ..cubicTo(44.259, 25.584, 44.5, 25.027, 44.5, 24.389)
    ..cubicTo(44.5, 23.752, 44.259, 23.195, 43.778, 22.717)
    ..cubicTo(43.297, 22.239, 42.736, 22, 42.094, 22)
    ..cubicTo(41.453, 22, 40.892, 22.239, 40.41, 22.717)
    ..lineTo(36, 27.097)
    ..lineTo(31.59, 22.717)
    ..cubicTo(31.108, 22.239, 30.547, 22, 29.906, 22)
    ..cubicTo(29.264, 22, 28.703, 22.239, 28.222, 22.717)
    ..cubicTo(27.741, 23.195, 27.5, 23.752, 27.5, 24.389)
    ..cubicTo(27.5, 25.027, 27.741, 25.584, 28.222, 26.062)
    ..lineTo(33.594, 31.398)
    ..lineTo(33.594, 36.594)
    ..cubicTo(33.594, 37.923, 34.671, 39, 36, 39)
    ..cubicTo(37.329, 39, 38.406, 37.923, 38.406, 36.594)
    ..close()
    ..moveTo(27.5, 53)
    ..lineTo(44.5, 53)
    ..cubicTo(45.881, 53, 47, 54.119, 47, 55.5)
    ..cubicTo(47, 56.881, 45.881, 58, 44.5, 58)
    ..lineTo(27.5, 58)
    ..cubicTo(26.119, 58, 25, 56.881, 25, 55.5)
    ..cubicTo(25, 54.119, 26.119, 53, 27.5, 53)
    ..close()
    ..moveTo(36, 65)
    ..cubicTo(40.64, 65, 42, 63.068, 42, 61)
    ..lineTo(30, 61)
    ..cubicTo(30, 63.068, 31.36, 65, 36, 65)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class _TgMorphIcon extends StatelessWidget {
  final Path outlinePath;
  final Path filledPath;
  final double fillProgress;
  final double size;
  final Color color;
  final double? outlineStrokeWidth;

  const _TgMorphIcon({
    required this.outlinePath,
    required this.filledPath,
    required this.fillProgress,
    required this.size,
    required this.color,
    this.outlineStrokeWidth,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgMorphPainter(
          outlinePath: outlinePath,
          filledPath: filledPath,
          fillProgress: fillProgress.clamp(0.0, 1.0),
          color: color,
          outlineStrokeWidth: outlineStrokeWidth,
        ),
      ),
    );
  }
}

class _TgMorphPainter extends CustomPainter {
  final Path outlinePath;
  final Path filledPath;
  final double fillProgress;
  final Color color;
  final double? outlineStrokeWidth;

  const _TgMorphPainter({
    required this.outlinePath,
    required this.filledPath,
    required this.fillProgress,
    required this.color,
    this.outlineStrokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 72.0;
    final sy = size.height / 72.0;
    canvas.save();
    canvas.scale(sx, sy);

    final eased = Curves.easeOutCubic.transform(fillProgress);

    if (eased < 0.999) {
      final outlineAlpha = (1.0 - eased * 0.45).clamp(0.0, 1.0);
      final p = Paint()
        ..color = color.withValues(alpha: color.a * outlineAlpha)
        ..isAntiAlias = true;
      if (outlineStrokeWidth != null) {
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = outlineStrokeWidth!
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
      } else {
        p.style = PaintingStyle.fill;
      }
      canvas.drawPath(outlinePath, p);
    }

    if (eased > 0.001) {
      final fillAlpha = (eased / 0.18).clamp(0.0, 1.0);
      final fillPaint = Paint()
        ..color = color.withValues(alpha: color.a * fillAlpha)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      if (eased < 0.999) {
        final holeRadius = 46.0 * (1.0 - eased);
        final edgeMask = Path()
          ..addRect(const Rect.fromLTWH(0, 0, 72, 72))
          ..addOval(Rect.fromCircle(center: const Offset(36, 36), radius: holeRadius))
          ..fillType = PathFillType.evenOdd;
        canvas.save();
        canvas.clipPath(filledPath);
        canvas.drawPath(edgeMask, fillPaint);
        canvas.restore();
      } else {
        canvas.drawPath(filledPath, fillPaint);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgMorphPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.fillProgress != fillProgress ||
      oldDelegate.outlinePath != outlinePath ||
      oldDelegate.filledPath != filledPath ||
      oldDelegate.outlineStrokeWidth != outlineStrokeWidth;
}

class TgMainTabsChatsIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double fillProgress;

  const TgMainTabsChatsIcon({
    super.key,
    this.size = 24,
    required this.color,
    this.fillProgress = 1.0,
  });

  static final Path _outlinePath = Path()
    ..moveTo(30.308, 50.291)
    ..cubicTo(24.471, 50.212, 19.941, 48.074, 19.941, 48.074)
    ..cubicTo(19.941, 48.074, 14.909, 51.891, 10.511, 52.244)
    ..cubicTo(12.621, 48.201, 12.922, 43.002, 12.922, 43.002)
    ..cubicTo(12.922, 43.002, 8.121, 38.004, 7.718, 30.032)
    ..cubicTo(7.156, 18.915, 17.780, 9.772, 30.308, 9.772)
    ..cubicTo(42.837, 9.772, 52.899, 18.901, 52.899, 30.032)
    ..cubicTo(52.899, 41.163, 42.709, 50.460, 30.308, 50.291)
    ..close()
    ..moveTo(30.308, 4.672)
    ..cubicTo(15.068, 4.672, 2.618, 15.968, 2.618, 30.032)
    ..cubicTo(2.618, 35.310, 4.384, 40.341, 7.621, 44.542)
    ..cubicTo(7.238, 46.719, 6.134, 49.794, 4.299, 53.690)
    ..cubicTo(4.090, 54.130, 3.996, 54.627, 4.031, 55.122)
    ..cubicTo(4.142, 56.713, 5.521, 57.912, 7.112, 57.801)
    ..cubicTo(7.112, 57.801, 14.809, 57.668, 20.475, 53.744)
    ..cubicTo(23.587, 54.829, 26.906, 55.391, 30.308, 55.391)
    ..cubicTo(45.549, 55.391, 57.999, 44.096, 57.999, 30.032)
    ..cubicTo(57.999, 15.968, 45.549, 4.672, 30.308, 4.672)
    ..close()
    ..moveTo(62.061, 24.432)
    ..cubicTo(71.016, 31.047, 73.261, 44.793, 66.143, 53.643)
    ..cubicTo(66.483, 55.449, 67.411, 58.002, 68.932, 61.221)
    ..cubicTo(69.141, 61.663, 69.231, 62.148, 69.197, 62.633)
    ..cubicTo(69.084, 64.453, 67.328, 65.567, 65.601, 65.221)
    ..cubicTo(60.951, 64.794, 58.062, 63.902, 54.679, 61.828)
    ..cubicTo(47.724, 64.300, 39.014, 63.344, 32.963, 59.545)
    ..cubicTo(36.130, 59.315, 39.174, 58.674, 42.020, 57.677)
    ..cubicTo(46.398, 58.612, 51.187, 57.979, 55.213, 56.166)
    ..cubicTo(57.830, 57.790, 59.640, 59.049, 62.692, 59.654)
    ..cubicTo(61.464, 56.536, 60.988, 54.577, 60.831, 52.110)
    ..cubicTo(65.920, 46.871, 66.814, 38.412, 62.639, 32.464)
    ..cubicTo(62.854, 29.785, 62.652, 27.010, 62.061, 24.432)
    ..close()
    ..fillType = PathFillType.evenOdd;

  static final Path _filledPath = Path()
    ..moveTo(29.246, 4)
    ..cubicTo(44.845, 4, 57.491, 15.394, 57.491, 29.448)
    ..cubicTo(57.491, 43.503, 44.845, 54.897, 29.246, 54.897)
    ..cubicTo(24.950, 54.897, 20.878, 54.033, 17.233, 52.487)
    ..cubicTo(15.767, 53.862, 14.389, 54.874, 13.099, 55.526)
    ..cubicTo(10.484, 56.846, 8.973, 57.277, 4.993, 57.689)
    ..cubicTo(3.915, 57.800, 3.197, 56.852, 4.037, 56.025)
    ..cubicTo(6.342, 53.755, 7.412, 49.551, 7.839, 46.050)
    ..cubicTo(3.577, 41.595, 1, 35.793, 1, 29.448)
    ..cubicTo(1, 15.394, 13.646, 4, 29.246, 4)
    ..close()
    ..moveTo(61.565, 25.337)
    ..cubicTo(67.290, 29.219, 71, 35.440, 71, 42.452)
    ..cubicTo(71, 47.689, 68.931, 52.484, 65.498, 56.193)
    ..cubicTo(66.285, 58.877, 67.538, 61.779, 69.366, 63.260)
    ..lineTo(69.597, 63.437)
    ..cubicTo(70.391, 64.013, 69.929, 64.890, 69.035, 64.937)
    ..cubicTo(65.733, 65.110, 64.239, 64.947, 61.932, 64.193)
    ..cubicTo(60.718, 63.796, 59.207, 63.006, 57.401, 61.821)
    ..cubicTo(54.438, 63.064, 51.141, 63.758, 47.667, 63.758)
    ..cubicTo(42.460, 63.758, 37.652, 62.201, 33.771, 59.569)
    ..cubicTo(49.762, 58.605, 62.404, 46.548, 62.404, 31.816)
    ..cubicTo(62.404, 29.665, 62.134, 27.571, 61.624, 25.561)
    ..lineTo(61.565, 25.337)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgMorphIcon(
      outlinePath: _outlinePath,
      filledPath: _filledPath,
      fillProgress: fillProgress,
      size: size,
      color: color,
    );
  }
}

class TgMainTabsSettingsIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double fillProgress;

  const TgMainTabsSettingsIcon({
    super.key,
    this.size = 24,
    required this.color,
    this.fillProgress = 1.0,
  });

  static final Path _outlinePath = Path()
    ..moveTo(38.706, 4.45)
    ..cubicTo(42.662, 4.45, 46.042, 7.258, 46.772, 11.111)
    ..lineTo(47.575, 13.387)
    ..lineTo(49.962, 14.672)
    ..cubicTo(50.582, 14.474, 51.151, 14.273, 51.670, 14.071)
    ..cubicTo(55.452, 12.595, 59.748, 14.096, 61.781, 17.606)
    ..lineTo(64.446, 22.208)
    ..cubicTo(66.356, 25.506, 65.736, 29.668, 62.983, 32.269)
    ..lineTo(62.876, 32.365)
    ..lineTo(60.459, 34.871)
    ..lineTo(60.510, 36.161)
    ..lineTo(62.699, 38.458)
    ..lineTo(62.924, 38.685)
    ..cubicTo(65.688, 41.296, 66.294, 45.459, 64.388, 48.747)
    ..lineTo(61.634, 53.502)
    ..cubicTo(59.634, 56.951, 55.449, 58.456, 51.718, 57.098)
    ..lineTo(49.354, 56.422)
    ..lineTo(47.543, 57.866)
    ..cubicTo(47.237, 58.522, 46.980, 59.198, 46.771, 59.896)
    ..lineTo(46.623, 60.423)
    ..cubicTo(45.676, 64.035, 42.405, 66.552, 38.667, 66.550)
    ..lineTo(33.397, 66.550)
    ..cubicTo(29.961, 66.548, 26.829, 64.216, 25.637, 61.041)
    ..cubicTo(25.221, 59.933, 24.803, 58.829, 24.385, 57.729)
    ..lineTo(22.414, 56.651)
    ..cubicTo(21.672, 56.768, 21.036, 56.915, 20.505, 57.088)
    ..lineTo(20.248, 57.177)
    ..cubicTo(16.495, 58.554, 12.292, 57.037, 10.291, 53.581)
    ..lineTo(7.552, 48.852)
    ..cubicTo(5.651, 45.567, 6.259, 41.424, 8.990, 38.821)
    ..lineTo(9.092, 38.726)
    ..lineTo(11.277, 36.421)
    ..lineTo(11.277, 34.274)
    ..cubicTo(10.747, 33.761, 10.263, 33.326, 9.829, 32.971)
    ..lineTo(9.616, 32.800)
    ..cubicTo(6.411, 30.277, 5.547, 25.788, 7.589, 22.258)
    ..lineTo(10.320, 17.541)
    ..cubicTo(12.181, 14.332, 15.959, 12.777, 19.529, 13.715)
    ..lineTo(19.665, 13.753)
    ..lineTo(22.463, 14.344)
    ..lineTo(24.076, 13.404)
    ..lineTo(25.262, 10.445)
    ..cubicTo(26.246, 6.910, 29.475, 4.452, 33.170, 4.450)
    ..lineTo(38.706, 4.450)
    ..close()
    ..moveTo(38.706, 9.550)
    ..lineTo(33.171, 9.550)
    ..cubicTo(31.734, 9.551, 30.484, 10.527, 30.142, 11.913)
    ..lineTo(30.099, 12.086)
    ..lineTo(28.723, 15.517)
    ..cubicTo(28.356, 16.431, 27.696, 17.197, 26.845, 17.692)
    ..lineTo(24.807, 18.881)
    ..cubicTo(23.858, 19.435, 22.737, 19.615, 21.663, 19.388)
    ..lineTo(18.535, 18.727)
    ..lineTo(18.334, 18.676)
    ..cubicTo(16.946, 18.262, 15.455, 18.852, 14.733, 20.098)
    ..lineTo(12.003, 24.813)
    ..cubicTo(11.232, 26.145, 11.558, 27.838, 12.771, 28.792)
    ..cubicTo(13.470, 29.343, 14.230, 30.023, 15.053, 30.833)
    ..cubicTo(15.901, 31.666, 16.378, 32.804, 16.377, 33.990)
    ..lineTo(16.377, 36.690)
    ..cubicTo(16.377, 37.822, 15.943, 38.911, 15.164, 39.733)
    ..lineTo(12.741, 42.290)
    ..lineTo(12.587, 42.440)
    ..cubicTo(11.490, 43.418, 11.231, 45.027, 11.966, 46.296)
    ..lineTo(14.705, 51.026)
    ..cubicTo(15.432, 52.282, 16.931, 52.864, 18.312, 52.449)
    ..lineTo(18.491, 52.390)
    ..cubicTo(19.475, 52.028, 20.610, 51.758, 21.906, 51.569)
    ..cubicTo(22.851, 51.433, 23.814, 51.606, 24.657, 52.065)
    ..lineTo(27.052, 53.375)
    ..cubicTo(27.977, 53.881, 28.691, 54.700, 29.065, 55.686)
    ..lineTo(29.970, 58.070)
    ..lineTo(30.411, 59.248)
    ..cubicTo(30.880, 60.496, 32.160, 61.449, 33.398, 61.450)
    ..lineTo(38.668, 61.450)
    ..cubicTo(40.090, 61.451, 41.332, 60.495, 41.690, 59.130)
    ..cubicTo(42.015, 57.889, 42.451, 56.692, 42.998, 55.540)
    ..cubicTo(43.287, 54.934, 43.709, 54.401, 44.234, 53.982)
    ..lineTo(46.447, 52.217)
    ..cubicTo(47.566, 51.325, 49.047, 51.029, 50.422, 51.423)
    ..lineTo(53.253, 52.233)
    ..lineTo(53.368, 52.278)
    ..cubicTo(54.809, 52.846, 56.449, 52.276, 57.222, 50.944)
    ..lineTo(59.975, 46.190)
    ..cubicTo(60.662, 45.005, 60.485, 43.521, 59.558, 42.529)
    ..lineTo(58.946, 41.912)
    ..cubicTo(58.486, 41.439, 57.733, 40.647, 56.629, 39.479)
    ..cubicTo(55.895, 38.702, 55.467, 37.686, 55.424, 36.616)
    ..lineTo(55.352, 34.784)
    ..cubicTo(55.304, 33.579, 55.751, 32.406, 56.589, 31.538)
    ..lineTo(59.254, 28.775)
    ..lineTo(59.401, 28.635)
    ..cubicTo(60.508, 27.656, 60.772, 26.040, 60.033, 24.764)
    ..lineTo(57.368, 20.162)
    ..cubicTo(56.597, 18.832, 54.963, 18.261, 53.522, 18.822)
    ..cubicTo(52.813, 19.099, 52.045, 19.366, 51.211, 19.627)
    ..cubicTo(50.078, 19.980, 48.851, 19.863, 47.801, 19.300)
    ..lineTo(44.930, 17.755)
    ..cubicTo(43.960, 17.233, 43.219, 16.369, 42.853, 15.330)
    ..lineTo(41.828, 12.427)
    ..lineTo(41.792, 12.189)
    ..cubicTo(41.561, 10.673, 40.251, 9.550, 38.706, 9.550)
    ..close()
    ..moveTo(36, 25.007)
    ..cubicTo(42.038, 25.007, 46.929, 29.916, 46.929, 35.967)
    ..cubicTo(46.929, 42.018, 42.038, 46.927, 36, 46.927)
    ..cubicTo(29.962, 46.927, 25.071, 42.018, 25.071, 35.967)
    ..cubicTo(25.071, 29.916, 29.962, 25.007, 36, 25.007)
    ..close()
    ..moveTo(36, 30.107)
    ..cubicTo(32.783, 30.107, 30.171, 32.729, 30.171, 35.967)
    ..cubicTo(30.171, 39.206, 32.783, 41.827, 36, 41.827)
    ..cubicTo(39.217, 41.827, 41.829, 39.206, 41.829, 35.967)
    ..cubicTo(41.829, 32.729, 39.217, 30.107, 36, 30.107)
    ..close()
    ..fillType = PathFillType.evenOdd;

  static final Path _filledPath = Path()
    ..moveTo(38.356, 6)
    ..cubicTo(41.316, 6, 43.831, 8.150, 44.275, 11.058)
    ..lineTo(45.270, 13.870)
    ..cubicTo(45.435, 14.337, 45.768, 14.724, 46.203, 14.958)
    ..lineTo(49.232, 16.585)
    ..cubicTo(49.698, 16.834, 50.244, 16.887, 50.749, 16.730)
    ..cubicTo(51.570, 16.475, 52.326, 16.213, 53.019, 15.944)
    ..cubicTo(55.774, 14.872, 58.904, 15.962, 60.384, 18.509)
    ..lineTo(63.198, 23.354)
    ..cubicTo(64.620, 25.803, 64.112, 28.909, 61.983, 30.785)
    ..lineTo(59.175, 33.688)
    ..cubicTo(58.797, 34.078, 58.595, 34.607, 58.617, 35.151)
    ..lineTo(58.692, 37.062)
    ..cubicTo(58.712, 37.544, 58.905, 38.003, 59.236, 38.352)
    ..lineTo(61.399, 40.619)
    ..cubicTo(61.584, 40.811, 61.734, 40.965, 61.848, 41.082)
    ..lineTo(62.071, 41.303)
    ..cubicTo(64.082, 43.197, 64.522, 46.215, 63.136, 48.599)
    ..lineTo(60.230, 53.603)
    ..cubicTo(58.745, 56.155, 55.604, 57.242, 52.846, 56.158)
    ..lineTo(49.977, 55.340)
    ..cubicTo(49.365, 55.165, 48.707, 55.297, 48.208, 55.693)
    ..lineTo(45.876, 57.546)
    ..cubicTo(45.641, 57.733, 45.452, 57.971, 45.322, 58.241)
    ..cubicTo(44.815, 59.302, 44.411, 60.406, 44.110, 61.554)
    ..cubicTo(43.420, 64.174, 41.039, 66.001, 38.315, 66)
    ..lineTo(32.753, 66)
    ..cubicTo(30.182, 65.999, 27.917, 64.163, 27.081, 61.941)
    ..cubicTo(26.610, 60.690, 26.137, 59.444, 25.663, 58.202)
    ..cubicTo(25.494, 57.762, 25.175, 57.396, 24.763, 57.171)
    ..lineTo(22.236, 55.791)
    ..cubicTo(21.863, 55.588, 21.435, 55.511, 21.015, 55.571)
    ..cubicTo(19.954, 55.724, 19.028, 55.933, 18.237, 56.197)
    ..lineTo(17.946, 56.298)
    ..cubicTo(15.211, 57.299, 12.149, 56.197, 10.692, 53.687)
    ..lineTo(7.801, 48.710)
    ..cubicTo(6.386, 46.271, 6.884, 43.179, 8.995, 41.302)
    ..lineTo(11.548, 38.615)
    ..cubicTo(11.899, 38.245, 12.095, 37.754, 12.095, 37.243)
    ..lineTo(12.095, 34.420)
    ..cubicTo(12.095, 33.884, 11.880, 33.370, 11.498, 32.996)
    ..cubicTo(10.693, 32.207, 9.965, 31.558, 9.315, 31.048)
    ..cubicTo(6.984, 29.218, 6.355, 25.965, 7.839, 23.406)
    ..lineTo(10.722, 18.442)
    ..cubicTo(12.110, 16.056, 14.964, 14.928, 17.621, 15.718)
    ..lineTo(20.927, 16.415)
    ..cubicTo(21.405, 16.516, 21.903, 16.435, 22.326, 16.190)
    ..lineTo(24.479, 14.937)
    ..cubicTo(24.860, 14.716, 25.157, 14.372, 25.322, 13.962)
    ..lineTo(26.703, 10.528)
    ..cubicTo(27.361, 7.870, 29.759, 6.001, 32.513, 6)
    ..lineTo(38.356, 6)
    ..close()
    ..moveTo(35.5, 27.231)
    ..cubicTo(30.423, 27.231, 26.306, 31.364, 26.306, 36.462)
    ..cubicTo(26.306, 41.560, 30.423, 45.692, 35.5, 45.692)
    ..cubicTo(40.577, 45.692, 44.694, 41.560, 44.694, 36.462)
    ..cubicTo(44.694, 31.364, 40.577, 27.231, 35.5, 27.231)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgMorphIcon(
      outlinePath: _outlinePath,
      filledPath: _filledPath,
      fillProgress: fillProgress,
      size: size,
      color: color,
    );
  }
}

class TgMainTabsChessIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double fillProgress;

  const TgMainTabsChessIcon({
    super.key,
    this.size = 24,
    required this.color,
    this.fillProgress = 1.0,
  });

  static final Path _outlinePath = Path()
    ..moveTo(18, 59)
    ..lineTo(54, 59)
    ..moveTo(21, 50)
    ..lineTo(21, 29)
    ..cubicTo(21, 17, 29, 9, 40, 8)
    ..lineTo(40, 13)
    ..lineTo(51, 21)
    ..cubicTo(53, 22.5, 52.5, 27, 48.5, 27)
    ..lineTo(39, 27)
    ..cubicTo(39, 34, 46, 39, 50, 44)
    ..cubicTo(51.5, 46, 51.5, 48, 51, 50)
    ..close();

  static final Path _filledPath = Path()
    ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(15, 55.5, 42, 7), const Radius.circular(3.5)))
    ..moveTo(19, 51.5)
    ..lineTo(19, 29)
    ..cubicTo(19, 15.5, 28, 6.5, 41, 5.5)
    ..cubicTo(42.2, 5.4, 43, 6.3, 43, 7.5)
    ..lineTo(43, 11.5)
    ..lineTo(52.5, 18.8)
    ..cubicTo(55.5, 21.2, 54.5, 29, 48.5, 29)
    ..lineTo(41, 29)
    ..cubicTo(41, 34.5, 47.5, 39, 51.5, 44)
    ..cubicTo(53.5, 46.5, 53.5, 49.5, 52.5, 51.5)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgMorphIcon(
      outlinePath: _outlinePath,
      filledPath: _filledPath,
      fillProgress: fillProgress,
      size: size,
      color: color,
      outlineStrokeWidth: 4.8,
    );
  }
}

class TgMainTabsUserIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double fillProgress;

  const TgMainTabsUserIcon({
    super.key,
    this.size = 24,
    required this.color,
    this.fillProgress = 1.0,
  });

  static final Path _outlinePath = Path()
    ..addOval(Rect.fromCircle(center: const Offset(36, 22), radius: 12))
    ..moveTo(14, 60)
    ..cubicTo(14, 47.8, 23.8, 41, 36, 41)
    ..cubicTo(48.2, 41, 58, 47.8, 58, 60)
    ..close();

  static final Path _filledPath = Path()
    ..addOval(Rect.fromCircle(center: const Offset(36, 22), radius: 13.5))
    ..moveTo(12, 61.5)
    ..cubicTo(12, 48.0, 22.8, 40.5, 36, 40.5)
    ..cubicTo(49.2, 40.5, 60, 48.0, 60, 61.5)
    ..cubicTo(60, 63.4, 58.4, 65, 56.5, 65)
    ..lineTo(15.5, 65)
    ..cubicTo(13.6, 65, 12, 63.4, 12, 61.5)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgMorphIcon(
      outlinePath: _outlinePath,
      filledPath: _filledPath,
      fillProgress: fillProgress,
      size: size,
      color: color,
      outlineStrokeWidth: 5.0,
    );
  }
}

class _TgGlyph24 extends StatelessWidget {
  final double size;
  final Color color;
  final void Function(Canvas canvas) draw;

  const _TgGlyph24({
    required this.size,
    required this.color,
    required this.draw,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgGlyph24Painter(color, draw),
      ),
    );
  }
}

class _TgGlyph24Painter extends CustomPainter {
  final Color color;
  final void Function(Canvas canvas) draw;

  const _TgGlyph24Painter(this.color, this.draw);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    draw(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgGlyph24Painter oldDelegate) => oldDelegate.color != color;
}

class TgWallpaperGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgWallpaperGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..fillType = PathFillType.evenOdd
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(3, 3.5, 18, 17), const Radius.circular(4.5)))
          ..addOval(Rect.fromCircle(center: const Offset(8.5, 8.8), radius: 1.7))
          ..moveTo(5.6, 17.5)
          ..lineTo(9.4, 12.6)
          ..cubicTo(9.8, 12.1, 10.5, 12.1, 10.9, 12.6)
          ..lineTo(13.0, 15.2)
          ..lineTo(15.2, 11.8)
          ..cubicTo(15.6, 11.2, 16.4, 11.2, 16.8, 11.8)
          ..lineTo(18.6, 17.5)
          ..close();
        c.drawPath(p, f);
      },
    );
  }
}

class TgMoonGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgMoonGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..moveTo(19.2, 14.6)
          ..cubicTo(17.9, 15.1, 16.5, 15.3, 15.0, 15.1)
          ..cubicTo(11.3, 14.5, 8.6, 11.1, 9.0, 7.3)
          ..cubicTo(9.1, 6.0, 9.6, 4.8, 10.3, 3.8)
          ..cubicTo(6.3, 4.5, 3.5, 8.1, 3.9, 12.3)
          ..cubicTo(4.3, 16.8, 8.2, 20.2, 12.8, 20.0)
          ..cubicTo(15.7, 19.9, 18.1, 18.1, 19.4, 15.5)
          ..cubicTo(19.6, 15.0, 19.5, 14.5, 19.2, 14.6)
          ..close();
        c.drawPath(p, f);
      },
    );
  }
}

class TgEnterGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgEnterGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..fillType = PathFillType.evenOdd
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(3, 4, 18, 16), const Radius.circular(4.5)))
          ..moveTo(16.6, 7.5)
          ..cubicTo(17.15, 7.5, 17.6, 7.95, 17.6, 8.5)
          ..lineTo(17.6, 12.6)
          ..cubicTo(17.6, 13.7, 16.7, 14.6, 15.6, 14.6)
          ..lineTo(9.9, 14.6)
          ..lineTo(11.3, 16.0)
          ..cubicTo(11.7, 16.4, 11.7, 17.0, 11.3, 17.4)
          ..cubicTo(10.9, 17.8, 10.3, 17.8, 9.9, 17.4)
          ..lineTo(6.8, 14.3)
          ..cubicTo(6.4, 13.9, 6.4, 13.3, 6.8, 12.9)
          ..lineTo(9.9, 9.8)
          ..cubicTo(10.3, 9.4, 10.9, 9.4, 11.3, 9.8)
          ..cubicTo(11.7, 10.2, 11.7, 10.8, 11.3, 11.2)
          ..lineTo(9.9, 12.6)
          ..lineTo(15.6, 12.6)
          ..lineTo(15.6, 8.5)
          ..cubicTo(15.6, 7.95, 16.05, 7.5, 16.6, 7.5)
          ..close();
        c.drawPath(p, f);
      },
    );
  }
}

class TgKeyGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgKeyGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return TgSettingsPrivacyIcon(size: size * 1.15, color: color);
  }
}

class TgShieldKeyGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgShieldKeyGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..fillType = PathFillType.evenOdd
          ..moveTo(12.0, 2.2)
          ..cubicTo(12.4, 2.2, 12.8, 2.3, 13.2, 2.5)
          ..lineTo(19.2, 5.1)
          ..cubicTo(19.9, 5.4, 20.3, 6.1, 20.3, 6.9)
          ..lineTo(20.3, 11.4)
          ..cubicTo(20.3, 16.4, 16.9, 20.4, 12.4, 21.8)
          ..cubicTo(12.15, 21.88, 11.85, 21.88, 11.6, 21.8)
          ..cubicTo(7.1, 20.4, 3.7, 16.4, 3.7, 11.4)
          ..lineTo(3.7, 6.9)
          ..cubicTo(3.7, 6.1, 4.1, 5.4, 4.8, 5.1)
          ..lineTo(10.8, 2.5)
          ..cubicTo(11.2, 2.3, 11.6, 2.2, 12.0, 2.2)
          ..close()
          ..moveTo(12.0, 6.4)
          ..cubicTo(10.35, 6.4, 9.0, 7.75, 9.0, 9.4)
          ..lineTo(9.0, 10.6)
          ..lineTo(8.5, 10.6)
          ..cubicTo(7.95, 10.6, 7.5, 11.05, 7.5, 11.6)
          ..lineTo(7.5, 15.6)
          ..cubicTo(7.5, 16.43, 8.17, 17.1, 9.0, 17.1)
          ..lineTo(15.0, 17.1)
          ..cubicTo(15.83, 17.1, 16.5, 16.43, 16.5, 15.6)
          ..lineTo(16.5, 11.6)
          ..cubicTo(16.5, 11.05, 16.05, 10.6, 15.5, 10.6)
          ..lineTo(15.0, 10.6)
          ..lineTo(15.0, 9.4)
          ..cubicTo(15.0, 7.75, 13.65, 6.4, 12.0, 6.4)
          ..close()
          ..moveTo(12.0, 8.0)
          ..cubicTo(12.77, 8.0, 13.4, 8.63, 13.4, 9.4)
          ..lineTo(13.4, 10.6)
          ..lineTo(10.6, 10.6)
          ..lineTo(10.6, 9.4)
          ..cubicTo(10.6, 8.63, 11.23, 8.0, 12.0, 8.0)
          ..close();
        c.drawPath(p, f);
      },
    );
  }
}

class TgTrashGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgTrashGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final lid = Path()
          ..moveTo(9.2, 4.4)
          ..cubicTo(9.2, 3.63, 9.83, 3.0, 10.6, 3.0)
          ..lineTo(13.4, 3.0)
          ..cubicTo(14.17, 3.0, 14.8, 3.63, 14.8, 4.4)
          ..lineTo(14.8, 5.2)
          ..lineTo(18.6, 5.2)
          ..cubicTo(19.26, 5.2, 19.8, 5.74, 19.8, 6.4)
          ..cubicTo(19.8, 7.06, 19.26, 7.6, 18.6, 7.6)
          ..lineTo(5.4, 7.6)
          ..cubicTo(4.74, 7.6, 4.2, 7.06, 4.2, 6.4)
          ..cubicTo(4.2, 5.74, 4.74, 5.2, 5.4, 5.2)
          ..lineTo(9.2, 5.2)
          ..close();
        c.drawPath(lid, f);
        final body = Path()
          ..fillType = PathFillType.evenOdd
          ..moveTo(5.8, 8.8)
          ..lineTo(18.2, 8.8)
          ..lineTo(17.35, 18.8)
          ..cubicTo(17.24, 20.05, 16.2, 21.0, 14.95, 21.0)
          ..lineTo(9.05, 21.0)
          ..cubicTo(7.8, 21.0, 6.76, 20.05, 6.65, 18.8)
          ..close()
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(9.1, 11.2, 1.8, 6.6), const Radius.circular(0.9)))
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(13.1, 11.2, 1.8, 6.6), const Radius.circular(0.9)));
        c.drawPath(body, f);
      },
    );
  }
}

class TgClockGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgClockGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9.2))
          ..moveTo(12.0, 6.6)
          ..cubicTo(12.55, 6.6, 13.0, 7.05, 13.0, 7.6)
          ..lineTo(13.0, 11.5)
          ..lineTo(15.9, 13.2)
          ..cubicTo(16.38, 13.48, 16.54, 14.09, 16.26, 14.57)
          ..cubicTo(15.98, 15.05, 15.37, 15.21, 14.89, 14.93)
          ..lineTo(11.5, 12.95)
          ..cubicTo(11.19, 12.77, 11.0, 12.44, 11.0, 12.08)
          ..lineTo(11.0, 7.6)
          ..cubicTo(11.0, 7.05, 11.45, 6.6, 12.0, 6.6)
          ..close();
        c.drawPath(p, f);
      },
    );
  }
}

class TgInfoGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgInfoGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9.2))
          ..addOval(Rect.fromCircle(center: const Offset(12, 7.9), radius: 1.25))
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10.95, 10.6, 2.1, 6.6), const Radius.circular(1.05)));
        c.drawPath(p, f);
      },
    );
  }
}

class TgSoundGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgSoundGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return TgSettingsSoundsIcon(size: size * 1.1, color: color);
  }
}

class TgSparkleGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgSparkleGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..moveTo(12, 3.2)
          ..quadraticBezierTo(12.6, 11.4, 20.8, 12)
          ..quadraticBezierTo(12.6, 12.6, 12, 20.8)
          ..quadraticBezierTo(11.4, 12.6, 3.2, 12)
          ..quadraticBezierTo(11.4, 11.4, 12, 3.2)
          ..close();
        c.drawPath(p, f);
      },
    );
  }
}

class TgMusicGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgMusicGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..moveTo(17.8, 3.8)
          ..cubicTo(18.7, 3.6, 19.5, 4.3, 19.5, 5.2)
          ..lineTo(19.5, 15.2)
          ..cubicTo(19.5, 17.0, 18.0, 18.4, 16.2, 18.4)
          ..cubicTo(14.4, 18.4, 13.0, 17.0, 13.0, 15.3)
          ..cubicTo(13.0, 13.6, 14.4, 12.2, 16.2, 12.2)
          ..cubicTo(16.7, 12.2, 17.2, 12.3, 17.6, 12.5)
          ..lineTo(17.6, 8.2)
          ..lineTo(10.4, 9.7)
          ..lineTo(10.4, 17.2)
          ..cubicTo(10.4, 19.0, 8.9, 20.4, 7.1, 20.4)
          ..cubicTo(5.3, 20.4, 3.9, 19.0, 3.9, 17.3)
          ..cubicTo(3.9, 15.6, 5.3, 14.2, 7.1, 14.2)
          ..cubicTo(7.6, 14.2, 8.1, 14.3, 8.5, 14.5)
          ..lineTo(8.5, 6.8)
          ..cubicTo(8.5, 5.9, 9.1, 5.2, 10.0, 5.0)
          ..close();
        c.drawPath(p, f);
      },
    );
  }
}

class TgVideoGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgVideoGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  static final Path _path = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(16.313, 14)
    ..lineTo(36.313, 14)
    ..cubicTo(42.94, 14, 48.313, 19.373, 48.313, 26)
    ..lineTo(48.313, 46)
    ..cubicTo(48.313, 52.627, 42.94, 58, 36.313, 58)
    ..lineTo(16.313, 58)
    ..cubicTo(9.685, 58, 4.313, 52.627, 4.313, 46)
    ..lineTo(4.313, 26)
    ..cubicTo(4.313, 19.475, 9.521, 14.166, 16.008, 14.004)
    ..lineTo(16.313, 14)
    ..close()
    ..moveTo(56.172, 24.388)
    ..lineTo(62.879, 18.864)
    ..cubicTo(64.735, 17.336, 67.479, 17.601, 69.007, 19.457)
    ..cubicTo(69.649, 20.237, 70, 21.215, 70, 22.225)
    ..lineTo(70, 49.775)
    ..cubicTo(70, 52.18, 68.051, 54.129, 65.647, 54.129)
    ..cubicTo(64.637, 54.129, 63.659, 53.778, 62.879, 53.136)
    ..lineTo(56.172, 47.612)
    ..cubicTo(54.163, 45.958, 53, 43.493, 53, 40.891)
    ..lineTo(53, 31.109)
    ..cubicTo(53, 28.507, 54.163, 26.042, 56.172, 24.388)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgFileGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgFileGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  static final Path _path = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(43.15125, 14.3808511)
    ..cubicTo(42.24875, 13.4914894, 41.0375, 13, 39.77875, 13)
    ..lineTo(24.7, 13)
    ..cubicTo(21.1375, 13, 18, 16.106383, 18, 19.6170213)
    ..lineTo(18, 50.3829787)
    ..cubicTo(18, 53.893617, 21.11375, 57, 24.67625, 57)
    ..lineTo(49.3, 57)
    ..cubicTo(52.8625, 57, 56, 53.893617, 56, 50.3829787)
    ..lineTo(56, 28.9851064)
    ..cubicTo(56, 27.7446809, 55.50125, 26.5510638, 54.59875, 25.6851064)
    ..lineTo(43.15125, 14.3808511)
    ..close()
    ..moveTo(39.375, 27.0425532)
    ..lineTo(39.375, 16.5106383)
    ..lineTo(52.4375, 29.3829787)
    ..lineTo(41.75, 29.3829787)
    ..cubicTo(40.44375, 29.3829787, 39.375, 28.3297872, 39.375, 27.0425532)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgGlobeGlyphIcon extends StatelessWidget {
  final double size;
  final Color color;
  const TgGlobeGlyphIcon({super.key, this.size = 18, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return _TgGlyph24(
      size: size,
      color: color,
      draw: (c) {
        final f = Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final p = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9.2))
          ..addOval(const Rect.fromLTWH(8.4, 3.4, 7.2, 17.2))
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(3.4, 11.2, 17.2, 1.6), const Radius.circular(0.8)));
        c.drawPath(p, f);
      },
    );
  }
}

class TgMenuDayIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgMenuDayIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..moveTo(36.09, 55.551)
    ..cubicTo(37.36, 55.551, 38.39, 56.581, 38.39, 57.851)
    ..lineTo(38.39, 63.5)
    ..cubicTo(38.39, 64.77, 37.36, 65.8, 36.09, 65.8)
    ..cubicTo(34.82, 65.8, 33.79, 64.77, 33.79, 63.5)
    ..lineTo(33.79, 57.851)
    ..cubicTo(33.79, 56.581, 34.82, 55.551, 36.09, 55.551)
    ..close()
    ..moveTo(22.409, 49.168)
    ..cubicTo(23.304, 50.069, 23.301, 51.525, 22.4, 52.421)
    ..lineTo(18.343, 56.456)
    ..cubicTo(17.443, 57.352, 15.986, 57.348, 15.091, 56.447)
    ..cubicTo(14.195, 55.547, 14.199, 54.09, 15.099, 53.194)
    ..lineTo(19.156, 49.16)
    ..cubicTo(20.057, 48.264, 21.513, 48.268, 22.409, 49.168)
    ..close()
    ..moveTo(53.1, 49.16)
    ..lineTo(57.156, 53.194)
    ..cubicTo(58.057, 54.09, 58.061, 55.547, 57.165, 56.447)
    ..cubicTo(56.269, 57.348, 54.813, 57.352, 53.912, 56.456)
    ..lineTo(49.856, 52.421)
    ..cubicTo(48.955, 51.525, 48.951, 50.069, 49.847, 49.168)
    ..cubicTo(50.743, 48.268, 52.199, 48.264, 53.1, 49.16)
    ..close()
    ..moveTo(36.09, 20.752)
    ..cubicTo(44.515, 20.752, 51.35, 27.55, 51.35, 35.942)
    ..cubicTo(51.35, 44.334, 44.515, 51.132, 36.09, 51.132)
    ..cubicTo(27.665, 51.132, 20.831, 44.334, 20.831, 35.942)
    ..cubicTo(20.831, 27.55, 27.665, 20.752, 36.09, 20.752)
    ..close()
    ..moveTo(36.09, 25.352)
    ..cubicTo(30.2, 25.352, 25.431, 30.096, 25.431, 35.942)
    ..cubicTo(25.431, 41.788, 30.2, 46.532, 36.09, 46.532)
    ..cubicTo(41.98, 46.532, 46.75, 41.788, 46.75, 35.942)
    ..cubicTo(46.75, 30.096, 41.98, 25.352, 36.09, 25.352)
    ..close()
    ..moveTo(64, 33.165)
    ..cubicTo(65.27, 33.165, 66.3, 34.194, 66.3, 35.465)
    ..cubicTo(66.3, 36.735, 65.27, 37.764, 64, 37.764)
    ..lineTo(57.918, 37.764)
    ..cubicTo(56.648, 37.764, 55.618, 36.735, 55.618, 35.465)
    ..cubicTo(55.618, 34.194, 56.648, 33.165, 57.918, 33.165)
    ..lineTo(64, 33.165)
    ..close()
    ..moveTo(14.082, 33.165)
    ..cubicTo(15.352, 33.165, 16.382, 34.194, 16.382, 35.465)
    ..cubicTo(16.382, 36.735, 15.352, 37.764, 14.082, 37.764)
    ..lineTo(8, 37.764)
    ..cubicTo(6.73, 37.764, 5.7, 36.735, 5.7, 35.465)
    ..cubicTo(5.7, 34.194, 6.73, 33.165, 8, 33.165)
    ..lineTo(14.082, 33.165)
    ..close()
    ..moveTo(17.553, 15.215)
    ..lineTo(21.537, 19.177)
    ..cubicTo(22.438, 20.073, 22.441, 21.529, 21.546, 22.43)
    ..cubicTo(20.65, 23.331, 19.194, 23.334, 18.293, 22.439)
    ..lineTo(14.309, 18.476)
    ..cubicTo(13.408, 17.58, 13.404, 16.124, 14.3, 15.223)
    ..cubicTo(15.196, 14.323, 16.652, 14.319, 17.553, 15.215)
    ..close()
    ..moveTo(56.534, 14.074)
    ..cubicTo(57.402, 15.002, 57.353, 16.458, 56.425, 17.325)
    ..lineTo(52.165, 21.308)
    ..cubicTo(51.237, 22.176, 49.782, 22.127, 48.914, 21.199)
    ..cubicTo(48.047, 20.271, 48.096, 18.816, 49.023, 17.948)
    ..lineTo(53.283, 13.965)
    ..cubicTo(54.211, 13.098, 55.667, 13.146, 56.534, 14.074)
    ..close()
    ..moveTo(36.09, 6.2)
    ..cubicTo(37.36, 6.2, 38.39, 7.23, 38.39, 8.5)
    ..lineTo(38.39, 14.535)
    ..cubicTo(38.39, 15.805, 37.36, 16.835, 36.09, 16.835)
    ..cubicTo(34.82, 16.835, 33.79, 15.805, 33.79, 14.535)
    ..lineTo(33.79, 8.5)
    ..cubicTo(33.79, 7.23, 34.82, 6.2, 36.09, 6.2)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgMenuNightIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgMenuNightIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..moveTo(18.181, 10.401)
    ..cubicTo(20.903, 8.42, 24.137, 11.539, 23.836, 14.281)
    ..cubicTo(23.723, 15.314, 23.666, 16.357, 23.666, 17.408)
    ..cubicTo(23.666, 32.848, 36.008, 45.352, 51.217, 45.352)
    ..cubicTo(52.643, 45.352, 55.069, 44.861, 57.412, 44.121)
    ..cubicTo(59.826, 43.358, 61.808, 44.645, 62.084, 46.927)
    ..cubicTo(62.233, 48.151, 61.868, 49.622, 61.252, 50.654)
    ..cubicTo(55.871, 59.669, 46.228, 65.3, 35.623, 65.3)
    ..cubicTo(19.09, 65.3, 5.7, 51.733, 5.7, 35.013)
    ..cubicTo(5.7, 25.756, 9.835, 17.194, 16.759, 11.5)
    ..lineTo(18.181, 10.401)
    ..close()
    ..moveTo(19.119, 15.544)
    ..cubicTo(13.582, 20.36, 10.3, 27.405, 10.3, 35.013)
    ..cubicTo(10.3, 49.206, 21.644, 60.7, 35.623, 60.7)
    ..cubicTo(44.273, 60.7, 52.168, 56.266, 56.799, 49.081)
    ..cubicTo(54.721, 49.621, 52.723, 49.952, 51.217, 49.952)
    ..cubicTo(33.454, 49.952, 19.066, 35.375, 19.066, 17.408)
    ..cubicTo(19.066, 16.784, 19.083, 16.163, 19.119, 15.544)
    ..close()
    ..moveTo(40.915, 21.621)
    ..cubicTo(41.128, 21.563, 41.348, 21.688, 41.407, 21.901)
    ..lineTo(42.36, 25.376)
    ..cubicTo(42.397, 25.512, 42.504, 25.618, 42.64, 25.656)
    ..lineTo(46.115, 26.609)
    ..cubicTo(46.251, 26.647, 46.358, 26.753, 46.395, 26.889)
    ..cubicTo(46.453, 27.102, 46.328, 27.322, 46.115, 27.381)
    ..lineTo(42.64, 28.334)
    ..cubicTo(42.504, 28.372, 42.397, 28.478, 42.36, 28.614)
    ..lineTo(41.407, 32.089)
    ..cubicTo(41.369, 32.226, 41.263, 32.332, 41.127, 32.369)
    ..cubicTo(40.914, 32.428, 40.694, 32.302, 40.635, 32.089)
    ..lineTo(39.682, 28.614)
    ..cubicTo(39.644, 28.478, 39.538, 28.372, 39.402, 28.334)
    ..lineTo(35.927, 27.381)
    ..cubicTo(35.79, 27.344, 35.684, 27.237, 35.647, 27.101)
    ..cubicTo(35.588, 26.888, 35.714, 26.668, 35.927, 26.609)
    ..lineTo(39.402, 25.656)
    ..cubicTo(39.538, 25.618, 39.644, 25.512, 39.682, 25.376)
    ..lineTo(40.635, 21.901)
    ..cubicTo(40.672, 21.765, 40.779, 21.658, 40.915, 21.621)
    ..close()
    ..moveTo(55.402, 9.266)
    ..cubicTo(55.617, 9.212, 55.834, 9.342, 55.888, 9.556)
    ..lineTo(57.152, 14.574)
    ..cubicTo(57.188, 14.717, 57.299, 14.828, 57.442, 14.864)
    ..lineTo(62.46, 16.128)
    ..cubicTo(62.603, 16.164, 62.714, 16.275, 62.75, 16.418)
    ..cubicTo(62.804, 16.632, 62.674, 16.85, 62.46, 16.904)
    ..lineTo(57.442, 18.168)
    ..cubicTo(57.299, 18.204, 57.188, 18.315, 57.152, 18.458)
    ..lineTo(55.888, 23.476)
    ..cubicTo(55.852, 23.618, 55.74, 23.73, 55.598, 23.766)
    ..cubicTo(55.383, 23.82, 55.166, 23.69, 55.112, 23.476)
    ..lineTo(53.848, 18.458)
    ..cubicTo(53.812, 18.315, 53.701, 18.204, 53.558, 18.168)
    ..lineTo(48.54, 16.904)
    ..cubicTo(48.397, 16.868, 48.286, 16.756, 48.25, 16.614)
    ..cubicTo(48.196, 16.399, 48.326, 16.182, 48.54, 16.128)
    ..lineTo(53.558, 14.864)
    ..cubicTo(53.701, 14.828, 53.812, 14.717, 53.848, 14.574)
    ..lineTo(55.112, 9.556)
    ..cubicTo(55.148, 9.413, 55.26, 9.302, 55.402, 9.266)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}


class TgProfilePhotoIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final bool filled;

  const TgProfilePhotoIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  static final Path _filledPath = Path()
    ..moveTo(60.5, 48)
    ..cubicTo(61.881, 48, 63, 49.119, 63, 50.5)
    ..lineTo(63, 57)
    ..lineTo(69.5, 57)
    ..cubicTo(70.881, 57, 72, 58.119, 72, 59.5)
    ..cubicTo(72, 60.881, 70.881, 62, 69.5, 62)
    ..lineTo(63, 62)
    ..lineTo(63, 68.5)
    ..cubicTo(63, 69.881, 61.881, 71, 60.5, 71)
    ..cubicTo(59.119, 71, 58, 69.881, 58, 68.5)
    ..lineTo(58, 62)
    ..lineTo(51.5, 62)
    ..cubicTo(50.119, 62, 49, 60.881, 49, 59.5)
    ..cubicTo(49, 58.119, 50.119, 57, 51.5, 57)
    ..lineTo(58, 57)
    ..lineTo(58, 50.5)
    ..cubicTo(58, 49.119, 59.119, 48, 60.5, 48)
    ..close()
    ..moveTo(39.823, 7)
    ..cubicTo(41.837, 7, 43.743, 7.909, 45.01, 9.474)
    ..lineTo(48.004, 13.172)
    ..cubicTo(49.06, 14.476, 50.648, 15.234, 52.326, 15.234)
    ..lineTo(55.284, 15.234)
    ..cubicTo(60.65, 15.234, 65, 19.584, 65, 24.95)
    ..lineTo(65, 45.809)
    ..cubicTo(63.832, 44.689, 62.246, 44, 60.5, 44)
    ..cubicTo(56.91, 44, 54, 46.91, 54, 50.5)
    ..lineTo(54, 53)
    ..lineTo(51.5, 53)
    ..cubicTo(47.91, 53, 45, 55.91, 45, 59.5)
    ..cubicTo(45, 60.3, 45.145, 61.066, 45.409, 61.774)
    ..cubicTo(41.962, 61.925, 38.492, 62, 35, 62)
    ..cubicTo(28.769, 62, 22.607, 61.761, 16.514, 61.284)
    ..lineTo(14.689, 61.133)
    ..cubicTo(9.208, 60.661, 5, 56.074, 5, 50.573)
    ..lineTo(5, 24.95)
    ..cubicTo(5, 19.584, 9.35, 15.234, 14.716, 15.234)
    ..lineTo(17.674, 15.234)
    ..cubicTo(19.352, 15.234, 20.94, 14.476, 21.996, 13.172)
    ..lineTo(24.99, 9.474)
    ..cubicTo(26.257, 7.909, 28.163, 7, 30.177, 7)
    ..lineTo(39.823, 7)
    ..close()
    ..moveTo(35, 20.863)
    ..cubicTo(26.409, 20.863, 19.444, 27.92, 19.444, 36.626)
    ..cubicTo(19.444, 45.331, 26.409, 52.388, 35, 52.388)
    ..cubicTo(43.591, 52.388, 50.556, 45.331, 50.556, 36.626)
    ..cubicTo(50.556, 27.92, 43.591, 20.863, 35, 20.863)
    ..close()
    ..moveTo(35, 26.493)
    ..cubicTo(40.523, 26.493, 45, 31.03, 45, 36.626)
    ..cubicTo(45, 42.222, 40.523, 46.759, 35, 46.759)
    ..cubicTo(29.477, 46.759, 25, 42.222, 25, 36.626)
    ..cubicTo(25, 31.03, 29.477, 26.493, 35, 26.493)
    ..close()
    ..fillType = PathFillType.evenOdd;

  static final Path _outlinePath = Path()
    ..moveTo(58.833, 47.611)
    ..cubicTo(60.242, 47.611, 61.383, 48.753, 61.383, 50.161)
    ..lineTo(61.383, 56.351)
    ..lineTo(67, 56.352)
    ..cubicTo(68.408, 56.352, 69.55, 57.493, 69.55, 58.902)
    ..cubicTo(69.55, 60.31, 68.408, 61.452, 67, 61.452)
    ..lineTo(61.383, 61.451)
    ..lineTo(61.383, 67)
    ..cubicTo(61.383, 68.408, 60.242, 69.55, 58.833, 69.55)
    ..cubicTo(57.425, 69.55, 56.283, 68.408, 56.283, 67)
    ..lineTo(56.283, 61.451)
    ..lineTo(50.125, 61.452)
    ..cubicTo(48.717, 61.452, 47.575, 60.31, 47.575, 58.902)
    ..cubicTo(47.575, 57.493, 48.717, 56.352, 50.125, 56.352)
    ..lineTo(56.283, 56.351)
    ..lineTo(56.283, 50.161)
    ..cubicTo(56.283, 48.753, 57.425, 47.611, 58.833, 47.611)
    ..close()
    ..moveTo(39.65, 6.45)
    ..cubicTo(42.304, 6.45, 44.816, 7.646, 46.487, 9.705)
    ..lineTo(49.298, 13.169)
    ..cubicTo(49.802, 13.791, 50.562, 14.153, 51.366, 14.153)
    ..lineTo(54.151, 14.153)
    ..cubicTo(60.583, 14.153, 65.8, 19.358, 65.8, 25.782)
    ..lineTo(65.8, 42.235)
    ..cubicTo(65.8, 43.644, 64.658, 44.785, 63.25, 44.785)
    ..cubicTo(61.842, 44.785, 60.7, 43.644, 60.7, 42.235)
    ..lineTo(60.7, 25.782)
    ..cubicTo(60.7, 22.177, 57.769, 19.253, 54.151, 19.253)
    ..lineTo(51.366, 19.253)
    ..cubicTo(49.026, 19.253, 46.811, 18.198, 45.338, 16.383)
    ..lineTo(42.527, 12.919)
    ..cubicTo(41.825, 12.053, 40.767, 11.55, 39.65, 11.55)
    ..lineTo(30.6, 11.55)
    ..cubicTo(29.483, 11.55, 28.425, 12.053, 27.723, 12.919)
    ..lineTo(24.912, 16.383)
    ..cubicTo(23.439, 18.198, 21.224, 19.253, 18.884, 19.253)
    ..lineTo(16.099, 19.253)
    ..cubicTo(12.481, 19.253, 9.55, 22.177, 9.55, 25.782)
    ..lineTo(9.55, 50.708)
    ..cubicTo(9.55, 54.522, 12.476, 57.705, 16.289, 58.034)
    ..cubicTo(22.488, 58.57, 28.767, 58.837, 35.125, 58.837)
    ..cubicTo(37.132, 58.837, 39.131, 58.81, 41.122, 58.757)
    ..cubicTo(42.53, 58.719, 43.702, 59.83, 43.739, 61.238)
    ..cubicTo(43.777, 62.646, 42.666, 63.818, 41.258, 63.855)
    ..cubicTo(39.222, 63.91, 37.177, 63.937, 35.125, 63.937)
    ..cubicTo(28.622, 63.937, 22.197, 63.663, 15.85, 63.116)
    ..cubicTo(9.402, 62.558, 4.45, 57.17, 4.45, 50.708)
    ..lineTo(4.45, 25.782)
    ..cubicTo(4.45, 19.358, 9.667, 14.153, 16.099, 14.153)
    ..lineTo(18.884, 14.153)
    ..cubicTo(19.688, 14.153, 20.448, 13.791, 20.952, 13.169)
    ..lineTo(23.763, 9.705)
    ..cubicTo(25.434, 7.646, 27.946, 6.45, 30.6, 6.45)
    ..lineTo(39.65, 6.45)
    ..close()
    ..moveTo(35.125, 23.289)
    ..cubicTo(42.745, 23.289, 48.925, 29.455, 48.925, 37.065)
    ..cubicTo(48.925, 44.674, 42.745, 50.84, 35.125, 50.84)
    ..cubicTo(27.505, 50.84, 21.325, 44.674, 21.325, 37.065)
    ..cubicTo(21.325, 29.455, 27.505, 23.289, 35.125, 23.289)
    ..close()
    ..moveTo(35.125, 28.389)
    ..cubicTo(30.319, 28.389, 26.425, 32.274, 26.425, 37.065)
    ..cubicTo(26.425, 41.855, 30.319, 45.74, 35.125, 45.74)
    ..cubicTo(39.931, 45.74, 43.825, 41.855, 43.825, 37.065)
    ..cubicTo(43.825, 32.274, 39.931, 28.389, 35.125, 28.389)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(
      path: filled ? _filledPath : _outlinePath,
      size: size,
      color: color,
    );
  }
}

class TgProfileEditIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final bool filled;

  const TgProfileEditIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  static final Path _filledPath = Path()
    ..moveTo(43.933, 20.267)
    ..lineTo(52.733, 29.067)
    ..cubicTo(53.138, 29.472, 53.138, 30.128, 52.733, 30.533)
    ..lineTo(24.96, 58.307)
    ..cubicTo(24.427, 58.84, 23.719, 59.161, 22.967, 59.211)
    ..lineTo(14.907, 59.748)
    ..cubicTo(14.05, 59.806, 13.309, 59.157, 13.252, 58.3)
    ..cubicTo(13.247, 58.231, 13.247, 58.162, 13.252, 58.093)
    ..lineTo(13.789, 50.033)
    ..cubicTo(13.839, 49.281, 14.16, 48.573, 14.693, 48.04)
    ..lineTo(42.467, 20.267)
    ..cubicTo(42.872, 19.862, 43.528, 19.862, 43.933, 20.267)
    ..close()
    ..moveTo(54.933, 12.2)
    ..lineTo(60.8, 18.067)
    ..cubicTo(62.015, 19.282, 62.015, 21.252, 60.8, 22.467)
    ..lineTo(57.133, 26.133)
    ..cubicTo(56.728, 26.538, 56.072, 26.538, 55.667, 26.133)
    ..lineTo(46.867, 17.333)
    ..cubicTo(46.462, 16.928, 46.462, 16.272, 46.867, 15.867)
    ..lineTo(50.533, 12.2)
    ..cubicTo(51.748, 10.985, 53.718, 10.985, 54.933, 12.2)
    ..close()
    ..fillType = PathFillType.evenOdd;

  static final Path _outlinePath = Path()
    ..moveTo(55.713, 10.923)
    ..lineTo(62.077, 17.287)
    ..cubicTo(64.811, 20.02, 64.811, 24.453, 62.077, 27.186)
    ..lineTo(28.533, 60.73)
    ..cubicTo(27.45, 61.813, 25.993, 62.441, 24.462, 62.485)
    ..lineTo(14.338, 62.774)
    ..cubicTo(12.13, 62.837, 10.289, 61.098, 10.226, 58.89)
    ..lineTo(10.226, 58.662)
    ..lineTo(10.515, 48.538)
    ..cubicTo(10.559, 47.007, 11.187, 45.55, 12.27, 44.467)
    ..lineTo(45.814, 10.923)
    ..cubicTo(48.547, 8.189, 52.98, 8.189, 55.713, 10.923)
    ..close()
    ..moveTo(41.07, 22.737)
    ..lineTo(15.805, 48.002)
    ..cubicTo(15.625, 48.183, 15.52, 48.425, 15.513, 48.681)
    ..lineTo(15.254, 57.746)
    ..lineTo(24.319, 57.487)
    ..cubicTo(24.575, 57.48, 24.817, 57.375, 24.998, 57.195)
    ..lineTo(50.262, 31.929)
    ..lineTo(41.07, 22.737)
    ..close()
    ..moveTo(49.349, 14.458)
    ..lineTo(44.605, 19.202)
    ..lineTo(53.797, 28.394)
    ..lineTo(58.542, 23.651)
    ..cubicTo(59.323, 22.87, 59.323, 21.603, 58.542, 20.822)
    ..lineTo(52.178, 14.458)
    ..lineTo(52.026, 14.321)
    ..cubicTo(51.24, 13.68, 50.081, 13.726, 49.349, 14.458)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(
      path: filled ? _filledPath : _outlinePath,
      size: size,
      color: color,
    );
  }
}

class TgProfileMessageIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final bool filled;

  const TgProfileMessageIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  static final Path _filledPath = Path()
    ..moveTo(36, 9)
    ..cubicTo(52.016, 9, 65, 20.899, 65, 35.577)
    ..cubicTo(65, 50.255, 52.016, 62.154, 36, 62.154)
    ..cubicTo(31.637, 62.154, 27.498, 61.271, 23.786, 59.689)
    ..cubicTo(22.677, 60.569, 21.681, 61.235, 20.797, 61.689)
    ..cubicTo(18.112, 63.068, 16.309, 63.56, 12.223, 63.991)
    ..cubicTo(11.115, 64.107, 10.233, 63.018, 11.095, 62.154)
    ..cubicTo(12.359, 60.889, 13.867, 57.69, 14.255, 55.329)
    ..cubicTo(14.453, 54.119, 14.045, 52.94, 13.963, 52.852)
    ..cubicTo(9.622, 48.207, 7, 42.173, 7, 35.577)
    ..cubicTo(7, 20.899, 19.984, 9, 36, 9)
    ..close()
    ..fillType = PathFillType.evenOdd;

  static final Path _outlinePath = Path()
    ..moveTo(66.05, 34.066)
    ..cubicTo(66.05, 49.373, 52.546, 61.682, 36, 61.682)
    ..cubicTo(33.213, 61.682, 30.474, 61.333, 27.842, 60.652)
    ..cubicTo(26.53, 61.461, 25.364, 62.125, 24.336, 62.65)
    ..cubicTo(21.289, 64.207, 17.193, 65.141, 12.014, 65.506)
    ..lineTo(11.411, 65.546)
    ..cubicTo(9.809, 65.629, 8.442, 64.396, 8.36, 62.793)
    ..cubicTo(8.334, 62.294, 8.438, 61.797, 8.645, 61.381)
    ..cubicTo(10.638, 57.233, 11.96, 53.876, 12.608, 51.361)
    ..cubicTo(8.329, 46.525, 5.95, 40.468, 5.95, 34.066)
    ..cubicTo(5.95, 18.759, 19.454, 6.45, 36, 6.45)
    ..cubicTo(52.546, 6.45, 66.05, 18.759, 66.05, 34.066)
    ..close()
    ..moveTo(11.05, 34.066)
    ..cubicTo(11.05, 39.585, 13.258, 44.799, 17.217, 48.881)
    ..lineTo(18.142, 49.834)
    ..lineTo(17.89, 51.138)
    ..cubicTo(17.43, 53.526, 16.419, 56.495, 14.846, 60.094)
    ..cubicTo(17.856, 59.681, 20.249, 59.011, 22.016, 58.108)
    ..cubicTo(23.135, 57.537, 24.491, 56.747, 26.078, 55.741)
    ..lineTo(27.059, 55.119)
    ..lineTo(28.172, 55.451)
    ..cubicTo(30.674, 56.197, 33.307, 56.582, 36, 56.582)
    ..cubicTo(49.83, 56.582, 60.95, 46.446, 60.95, 34.066)
    ..cubicTo(60.95, 21.686, 49.83, 11.55, 36, 11.55)
    ..cubicTo(22.17, 11.55, 11.05, 21.686, 11.05, 34.066)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(
      path: filled ? _filledPath : _outlinePath,
      size: size,
      color: color,
    );
  }
}

class TgProfileMuteIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final bool filled;

  const TgProfileMuteIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  static final Path _filledPath = Path()
    ..moveTo(36, 7)
    ..cubicTo(37.933, 7, 39.5, 8.567, 39.5, 10.5)
    ..lineTo(39.5, 12.5)
    ..cubicTo(39.5, 12.689, 39.485, 12.875, 39.456, 13.057)
    ..lineTo(39.569, 13.059)
    ..cubicTo(48.667, 15.198, 55.091, 22.8, 55.091, 32.459)
    ..lineTo(55.091, 45.283)
    ..cubicTo(55.091, 45.72, 55.25, 46.141, 55.539, 46.469)
    ..lineTo(59.195, 50.62)
    ..cubicTo(61.2, 52.602, 59.165, 56, 56.333, 56)
    ..lineTo(15.641, 56)
    ..cubicTo(12.81, 56, 10.807, 52.602, 12.811, 50.62)
    ..lineTo(16.467, 46.469)
    ..cubicTo(16.756, 46.141, 16.915, 45.72, 16.915, 45.283)
    ..lineTo(16.915, 32.459)
    ..cubicTo(16.915, 22.769, 23.307, 15.198, 32.438, 13.059)
    ..lineTo(32.546, 13.056)
    ..cubicTo(32.515, 12.875, 32.5, 12.689, 32.5, 12.5)
    ..lineTo(32.5, 10.5)
    ..cubicTo(32.5, 8.567, 34.067, 7, 36, 7)
    ..close()
    ..moveTo(41.533, 59.726)
    ..cubicTo(41.533, 62.639, 39.026, 65, 35.933, 65)
    ..cubicTo(32.841, 65, 30.333, 62.639, 30.333, 59.726)
    ..lineTo(41.533, 59.726)
    ..close();

  static final Path _outlinePath = Path()
    ..moveTo(36, 6)
    ..cubicTo(37.795, 6, 39.25, 7.455, 39.25, 9.25)
    ..lineTo(39.25, 10.192)
    ..lineTo(39.245, 10.374)
    ..cubicTo(48.463, 11.919, 55.488, 19.936, 55.488, 29.594)
    ..lineTo(55.488, 41.912)
    ..cubicTo(55.488, 41.976, 55.512, 42.038, 55.555, 42.085)
    ..lineTo(61.033, 48.096)
    ..cubicTo(63.165, 50.435, 62.997, 54.06, 60.658, 56.192)
    ..cubicTo(59.603, 57.154, 58.226, 57.687, 56.798, 57.687)
    ..lineTo(15.202, 57.687)
    ..cubicTo(12.037, 57.687, 9.471, 55.121, 9.471, 51.956)
    ..cubicTo(9.471, 50.528, 10.005, 49.151, 10.967, 48.096)
    ..lineTo(16.445, 42.085)
    ..cubicTo(16.488, 42.038, 16.512, 41.976, 16.512, 41.912)
    ..lineTo(16.512, 29.594)
    ..cubicTo(16.512, 19.936, 23.537, 11.919, 32.755, 10.374)
    ..lineTo(32.75, 10.192)
    ..lineTo(32.75, 9.25)
    ..cubicTo(32.75, 7.455, 34.205, 6, 36, 6)
    ..close()
    ..moveTo(36, 15.205)
    ..cubicTo(28.054, 15.205, 21.612, 21.647, 21.612, 29.594)
    ..lineTo(21.612, 41.912)
    ..cubicTo(21.612, 43.247, 21.113, 44.534, 20.214, 45.52)
    ..lineTo(14.736, 51.531)
    ..lineTo(14.699, 51.576)
    ..cubicTo(14.616, 51.685, 14.571, 51.819, 14.571, 51.956)
    ..cubicTo(14.571, 52.304, 14.854, 52.587, 15.202, 52.587)
    ..lineTo(56.798, 52.587)
    ..cubicTo(56.955, 52.587, 57.107, 52.528, 57.223, 52.422)
    ..cubicTo(57.48, 52.188, 57.499, 51.789, 57.264, 51.531)
    ..lineTo(51.786, 45.52)
    ..cubicTo(50.887, 44.534, 50.388, 43.247, 50.388, 41.912)
    ..lineTo(50.388, 29.594)
    ..cubicTo(50.388, 21.647, 43.946, 15.205, 36, 15.205)
    ..close()
    ..moveTo(41.533, 60.726)
    ..cubicTo(41.533, 63.639, 39.026, 66, 35.933, 66)
    ..cubicTo(32.841, 66, 30.333, 63.639, 30.333, 60.726)
    ..lineTo(41.533, 60.726)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(
      path: filled ? _filledPath : _outlinePath,
      size: size,
      color: color,
    );
  }
}

class TgProfileUnmuteIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final bool filled;

  const TgProfileUnmuteIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  static final Path _filledPath = Path()
    ..moveTo(41.533, 59.726)
    ..cubicTo(41.533, 62.639, 39.026, 65, 35.933, 65)
    ..cubicTo(32.841, 65, 30.333, 62.639, 30.333, 59.726)
    ..lineTo(41.533, 59.726)
    ..close()
    ..moveTo(14.07, 13.241)
    ..lineTo(60.078, 57.205)
    ..cubicTo(61.116, 58.197, 61.153, 59.843, 60.161, 60.881)
    ..cubicTo(59.169, 61.919, 57.524, 61.957, 56.485, 60.965)
    ..lineTo(10.478, 17.001)
    ..cubicTo(9.439, 16.009, 9.402, 14.363, 10.394, 13.325)
    ..cubicTo(11.386, 12.287, 13.032, 12.249, 14.07, 13.241)
    ..close()
    ..moveTo(17.12, 29.496)
    ..lineTo(45.145, 55.999)
    ..lineTo(15.641, 56)
    ..cubicTo(12.81, 56, 10.807, 52.602, 12.811, 50.62)
    ..lineTo(16.467, 46.469)
    ..cubicTo(16.756, 46.141, 16.915, 45.72, 16.915, 45.283)
    ..lineTo(16.915, 32.459)
    ..cubicTo(16.915, 31.447, 16.985, 30.458, 17.12, 29.496)
    ..close()
    ..moveTo(36, 7)
    ..cubicTo(37.933, 7, 39.5, 8.567, 39.5, 10.5)
    ..lineTo(39.5, 12.5)
    ..cubicTo(39.5, 12.689, 39.485, 12.875, 39.456, 13.057)
    ..lineTo(39.569, 13.059)
    ..cubicTo(48.667, 15.198, 55.091, 22.8, 55.091, 32.459)
    ..lineTo(55.091, 45.614)
    ..cubicTo(55.092, 45.842, 55.135, 46.068, 55.22, 46.279)
    ..lineTo(55.259, 46.379)
    ..lineTo(24.2, 17.009)
    ..cubicTo(26.531, 15.149, 29.325, 13.788, 32.438, 13.059)
    ..lineTo(32.546, 13.056)
    ..cubicTo(32.515, 12.875, 32.5, 12.689, 32.5, 12.5)
    ..lineTo(32.5, 10.5)
    ..cubicTo(32.5, 8.567, 34.067, 7, 36, 7)
    ..close();

  static final Path _outlinePath = Path()
    ..moveTo(41.533, 60.726)
    ..cubicTo(41.533, 63.639, 39.026, 66, 35.933, 66)
    ..cubicTo(32.841, 66, 30.333, 63.639, 30.333, 60.726)
    ..lineTo(41.533, 60.726)
    ..close()
    ..moveTo(14.003, 13.315)
    ..lineTo(62.011, 59.279)
    ..cubicTo(63.008, 60.234, 63.042, 61.817, 62.087, 62.814)
    ..cubicTo(61.133, 63.811, 59.55, 63.846, 58.553, 62.891)
    ..lineTo(10.545, 16.927)
    ..cubicTo(9.548, 15.972, 9.513, 14.389, 10.468, 13.392)
    ..cubicTo(11.423, 12.395, 13.005, 12.36, 14.003, 13.315)
    ..close()
    ..moveTo(16.6, 27.728)
    ..lineTo(21.611, 32.459)
    ..lineTo(21.612, 41.912)
    ..cubicTo(21.612, 43.247, 21.113, 44.534, 20.214, 45.52)
    ..lineTo(14.736, 51.531)
    ..lineTo(14.699, 51.576)
    ..cubicTo(14.616, 51.685, 14.571, 51.819, 14.571, 51.956)
    ..cubicTo(14.571, 52.304, 14.854, 52.587, 15.202, 52.587)
    ..lineTo(42.926, 52.586)
    ..lineTo(48.327, 57.686)
    ..lineTo(15.202, 57.687)
    ..cubicTo(12.037, 57.687, 9.471, 55.121, 9.471, 51.956)
    ..cubicTo(9.471, 50.528, 10.005, 49.151, 10.967, 48.096)
    ..lineTo(16.445, 42.085)
    ..cubicTo(16.488, 42.038, 16.512, 41.976, 16.512, 41.912)
    ..lineTo(16.512, 29.594)
    ..cubicTo(16.512, 29.174, 16.525, 28.758, 16.551, 28.345)
    ..lineTo(16.6, 27.728)
    ..close()
    ..moveTo(36, 6)
    ..cubicTo(37.795, 6, 39.25, 7.455, 39.25, 9.25)
    ..lineTo(39.25, 10.192)
    ..lineTo(39.245, 10.374)
    ..cubicTo(48.463, 11.919, 55.488, 19.936, 55.488, 29.594)
    ..lineTo(55.488, 41.912)
    ..cubicTo(55.488, 41.976, 55.512, 42.038, 55.555, 42.085)
    ..lineTo(61.033, 48.096)
    ..cubicTo(62.684, 49.907, 62.956, 52.488, 61.909, 54.551)
    ..lineTo(50.779, 43.921)
    ..cubicTo(50.523, 43.288, 50.388, 42.607, 50.388, 41.912)
    ..lineTo(50.388, 29.594)
    ..cubicTo(50.388, 21.647, 43.946, 15.205, 36, 15.205)
    ..cubicTo(31.854, 15.205, 28.118, 16.959, 25.493, 19.764)
    ..lineTo(21.804, 16.242)
    ..cubicTo(24.656, 13.21, 28.469, 11.093, 32.755, 10.374)
    ..lineTo(32.75, 10.192)
    ..lineTo(32.75, 9.25)
    ..cubicTo(32.75, 7.455, 34.205, 6, 36, 6)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(
      path: filled ? _filledPath : _outlinePath,
      size: size,
      color: color,
    );
  }
}

class TgProfileSettingsIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final bool filled;

  const TgProfileSettingsIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  static final Path _filledPath = Path()
    ..moveTo(38.356, 6)
    ..cubicTo(41.316, 6, 43.831, 8.15, 44.275, 11.058)
    ..lineTo(45.27, 13.87)
    ..cubicTo(45.435, 14.337, 45.768, 14.724, 46.203, 14.958)
    ..lineTo(49.232, 16.585)
    ..cubicTo(49.698, 16.834, 50.244, 16.887, 50.749, 16.73)
    ..cubicTo(51.57, 16.475, 52.326, 16.213, 53.019, 15.944)
    ..cubicTo(55.774, 14.872, 58.904, 15.962, 60.384, 18.509)
    ..lineTo(63.198, 23.354)
    ..cubicTo(64.62, 25.803, 64.112, 28.909, 61.983, 30.785)
    ..lineTo(59.175, 33.688)
    ..cubicTo(58.797, 34.078, 58.595, 34.607, 58.617, 35.151)
    ..lineTo(58.692, 37.062)
    ..cubicTo(58.712, 37.544, 58.905, 38.003, 59.236, 38.352)
    ..lineTo(61.399, 40.619)
    ..cubicTo(61.584, 40.811, 61.734, 40.965, 61.848, 41.082)
    ..lineTo(62.071, 41.303)
    ..cubicTo(64.082, 43.197, 64.522, 46.215, 63.136, 48.599)
    ..lineTo(60.23, 53.603)
    ..cubicTo(58.745, 56.155, 55.604, 57.242, 52.846, 56.158)
    ..lineTo(49.977, 55.34)
    ..cubicTo(49.365, 55.165, 48.707, 55.297, 48.208, 55.693)
    ..lineTo(45.876, 57.546)
    ..cubicTo(45.641, 57.733, 45.452, 57.971, 45.322, 58.241)
    ..cubicTo(44.815, 59.302, 44.411, 60.406, 44.11, 61.554)
    ..cubicTo(43.42, 64.174, 41.039, 66.001, 38.315, 66)
    ..lineTo(32.753, 66)
    ..cubicTo(30.182, 65.999, 27.917, 64.163, 27.081, 61.941)
    ..cubicTo(26.61, 60.69, 26.137, 59.444, 25.663, 58.202)
    ..cubicTo(25.494, 57.762, 25.175, 57.396, 24.763, 57.171)
    ..lineTo(22.236, 55.791)
    ..cubicTo(21.863, 55.588, 21.435, 55.511, 21.015, 55.571)
    ..cubicTo(19.954, 55.724, 19.028, 55.933, 18.237, 56.197)
    ..lineTo(17.946, 56.298)
    ..cubicTo(15.211, 57.299, 12.149, 56.197, 10.692, 53.687)
    ..lineTo(7.801, 48.71)
    ..cubicTo(6.386, 46.271, 6.884, 43.179, 8.995, 41.302)
    ..lineTo(11.548, 38.615)
    ..cubicTo(11.899, 38.245, 12.095, 37.754, 12.095, 37.243)
    ..lineTo(12.095, 34.42)
    ..cubicTo(12.095, 33.884, 11.88, 33.37, 11.498, 32.996)
    ..cubicTo(10.693, 32.207, 9.965, 31.558, 9.315, 31.048)
    ..cubicTo(6.984, 29.218, 6.355, 25.965, 7.839, 23.406)
    ..lineTo(10.722, 18.442)
    ..cubicTo(12.11, 16.056, 14.964, 14.928, 17.621, 15.718)
    ..lineTo(20.927, 16.415)
    ..cubicTo(21.405, 16.516, 21.903, 16.435, 22.326, 16.19)
    ..lineTo(24.479, 14.937)
    ..cubicTo(24.86, 14.716, 25.157, 14.372, 25.322, 13.962)
    ..lineTo(26.703, 10.528)
    ..cubicTo(27.361, 7.87, 29.759, 6.001, 32.513, 6)
    ..lineTo(38.356, 6)
    ..close()
    ..moveTo(35.5, 27.231)
    ..cubicTo(30.423, 27.231, 26.306, 31.364, 26.306, 36.462)
    ..cubicTo(26.306, 41.56, 30.423, 45.692, 35.5, 45.692)
    ..cubicTo(40.577, 45.692, 44.694, 41.56, 44.694, 36.462)
    ..cubicTo(44.694, 31.364, 40.577, 27.231, 35.5, 27.231)
    ..close()
    ..fillType = PathFillType.evenOdd;

  static final Path _outlinePath = Path()
    ..moveTo(38.706, 4.45)
    ..cubicTo(42.662, 4.45, 46.042, 7.258, 46.772, 11.111)
    ..lineTo(47.575, 13.387)
    ..lineTo(49.962, 14.672)
    ..cubicTo(50.582, 14.474, 51.151, 14.273, 51.67, 14.071)
    ..cubicTo(55.452, 12.595, 59.748, 14.096, 61.781, 17.606)
    ..lineTo(64.446, 22.208)
    ..cubicTo(66.356, 25.506, 65.736, 29.668, 62.983, 32.269)
    ..lineTo(62.876, 32.365)
    ..lineTo(60.459, 34.871)
    ..lineTo(60.51, 36.161)
    ..lineTo(62.699, 38.458)
    ..lineTo(62.924, 38.685)
    ..cubicTo(65.688, 41.296, 66.294, 45.459, 64.388, 48.747)
    ..lineTo(61.634, 53.502)
    ..cubicTo(59.634, 56.951, 55.449, 58.456, 51.718, 57.098)
    ..lineTo(49.354, 56.422)
    ..lineTo(47.543, 57.866)
    ..cubicTo(47.237, 58.522, 46.98, 59.198, 46.771, 59.896)
    ..lineTo(46.623, 60.423)
    ..cubicTo(45.676, 64.035, 42.405, 66.552, 38.667, 66.55)
    ..lineTo(33.397, 66.55)
    ..cubicTo(29.961, 66.548, 26.829, 64.216, 25.637, 61.041)
    ..cubicTo(25.221, 59.933, 24.803, 58.829, 24.385, 57.729)
    ..lineTo(22.414, 56.651)
    ..cubicTo(21.672, 56.768, 21.036, 56.915, 20.505, 57.088)
    ..lineTo(20.248, 57.177)
    ..cubicTo(16.495, 58.554, 12.292, 57.037, 10.291, 53.581)
    ..lineTo(7.552, 48.852)
    ..cubicTo(5.651, 45.567, 6.259, 41.424, 8.99, 38.821)
    ..lineTo(9.092, 38.726)
    ..lineTo(11.277, 36.421)
    ..lineTo(11.277, 34.274)
    ..cubicTo(10.747, 33.761, 10.263, 33.326, 9.829, 32.971)
    ..lineTo(9.616, 32.8)
    ..cubicTo(6.411, 30.277, 5.547, 25.788, 7.589, 22.258)
    ..lineTo(10.32, 17.541)
    ..cubicTo(12.181, 14.332, 15.959, 12.777, 19.529, 13.715)
    ..lineTo(19.665, 13.753)
    ..lineTo(22.463, 14.344)
    ..lineTo(24.076, 13.404)
    ..lineTo(25.262, 10.445)
    ..cubicTo(26.246, 6.91, 29.475, 4.452, 33.17, 4.45)
    ..lineTo(38.706, 4.45)
    ..close()
    ..moveTo(38.706, 9.55)
    ..lineTo(33.171, 9.55)
    ..cubicTo(31.734, 9.551, 30.484, 10.527, 30.142, 11.913)
    ..lineTo(30.099, 12.086)
    ..lineTo(28.723, 15.517)
    ..cubicTo(28.356, 16.431, 27.696, 17.197, 26.845, 17.692)
    ..lineTo(24.807, 18.881)
    ..cubicTo(23.858, 19.435, 22.737, 19.615, 21.663, 19.388)
    ..lineTo(18.535, 18.727)
    ..lineTo(18.334, 18.676)
    ..cubicTo(16.946, 18.262, 15.455, 18.852, 14.733, 20.098)
    ..lineTo(12.003, 24.813)
    ..cubicTo(11.232, 26.145, 11.558, 27.838, 12.771, 28.792)
    ..cubicTo(13.47, 29.343, 14.23, 30.023, 15.053, 30.833)
    ..cubicTo(15.901, 31.666, 16.378, 32.804, 16.377, 33.99)
    ..lineTo(16.377, 36.69)
    ..cubicTo(16.377, 37.822, 15.943, 38.911, 15.164, 39.733)
    ..lineTo(12.741, 42.29)
    ..lineTo(12.587, 42.44)
    ..cubicTo(11.49, 43.418, 11.231, 45.027, 11.966, 46.296)
    ..lineTo(14.705, 51.026)
    ..cubicTo(15.432, 52.282, 16.931, 52.864, 18.312, 52.449)
    ..lineTo(18.491, 52.39)
    ..cubicTo(19.475, 52.028, 20.61, 51.758, 21.906, 51.569)
    ..cubicTo(22.851, 51.433, 23.814, 51.606, 24.657, 52.065)
    ..lineTo(27.052, 53.375)
    ..cubicTo(27.977, 53.881, 28.691, 54.7, 29.065, 55.686)
    ..lineTo(29.97, 58.07)
    ..lineTo(30.411, 59.248)
    ..cubicTo(30.88, 60.496, 32.16, 61.449, 33.398, 61.45)
    ..lineTo(38.668, 61.45)
    ..cubicTo(40.09, 61.451, 41.332, 60.495, 41.69, 59.13)
    ..cubicTo(42.015, 57.889, 42.451, 56.692, 42.998, 55.54)
    ..cubicTo(43.287, 54.934, 43.709, 54.401, 44.234, 53.982)
    ..lineTo(46.447, 52.217)
    ..cubicTo(47.566, 51.325, 49.047, 51.029, 50.422, 51.423)
    ..lineTo(53.253, 52.233)
    ..lineTo(53.368, 52.278)
    ..cubicTo(54.809, 52.846, 56.449, 52.276, 57.222, 50.944)
    ..lineTo(59.975, 46.19)
    ..cubicTo(60.662, 45.005, 60.485, 43.521, 59.558, 42.529)
    ..lineTo(58.946, 41.912)
    ..cubicTo(58.486, 41.439, 57.733, 40.647, 56.629, 39.479)
    ..cubicTo(55.895, 38.702, 55.467, 37.686, 55.424, 36.616)
    ..lineTo(55.352, 34.784)
    ..cubicTo(55.304, 33.579, 55.751, 32.406, 56.589, 31.538)
    ..lineTo(59.254, 28.775)
    ..lineTo(59.401, 28.635)
    ..cubicTo(60.508, 27.656, 60.772, 26.04, 60.033, 24.764)
    ..lineTo(57.368, 20.162)
    ..cubicTo(56.597, 18.832, 54.963, 18.261, 53.522, 18.822)
    ..cubicTo(52.813, 19.099, 52.045, 19.366, 51.211, 19.627)
    ..cubicTo(50.078, 19.98, 48.851, 19.863, 47.801, 19.3)
    ..lineTo(44.93, 17.755)
    ..cubicTo(43.96, 17.233, 43.219, 16.369, 42.853, 15.33)
    ..lineTo(41.828, 12.427)
    ..lineTo(41.792, 12.189)
    ..cubicTo(41.561, 10.673, 40.251, 9.55, 38.706, 9.55)
    ..close()
    ..moveTo(36, 25.007)
    ..cubicTo(42.038, 25.007, 46.929, 29.916, 46.929, 35.967)
    ..cubicTo(46.929, 42.018, 42.038, 46.927, 36, 46.927)
    ..cubicTo(29.962, 46.927, 25.071, 42.018, 25.071, 35.967)
    ..cubicTo(25.071, 29.916, 29.962, 25.007, 36, 25.007)
    ..close()
    ..moveTo(36, 30.107)
    ..cubicTo(32.783, 30.107, 30.171, 32.729, 30.171, 35.967)
    ..cubicTo(30.171, 39.206, 32.783, 41.827, 36, 41.827)
    ..cubicTo(39.217, 41.827, 41.829, 39.206, 41.829, 35.967)
    ..cubicTo(41.829, 32.729, 39.217, 30.107, 36, 30.107)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(
      path: filled ? _filledPath : _outlinePath,
      size: size,
      color: color,
    );
  }
}

class TgProfileStopIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final bool filled;

  const TgProfileStopIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  static final Path _filledPath = Path()
    ..moveTo(36, 9)
    ..cubicTo(50.912, 9, 63, 21.088, 63, 36)
    ..cubicTo(63, 50.912, 50.912, 63, 36, 63)
    ..cubicTo(21.088, 63, 9, 50.912, 9, 36)
    ..cubicTo(9, 21.088, 21.088, 9, 36, 9)
    ..close()
    ..moveTo(46.8, 32.4)
    ..lineTo(25.2, 32.4)
    ..cubicTo(23.709, 32.4, 22.5, 33.609, 22.5, 35.1)
    ..lineTo(22.5, 36.9)
    ..cubicTo(22.5, 38.391, 23.709, 39.6, 25.2, 39.6)
    ..lineTo(46.8, 39.6)
    ..cubicTo(48.291, 39.6, 49.5, 38.391, 49.5, 36.9)
    ..lineTo(49.5, 35.1)
    ..cubicTo(49.5, 33.609, 48.291, 32.4, 46.8, 32.4)
    ..close()
    ..fillType = PathFillType.evenOdd;

  static final Path _outlinePath = Path()
    ..moveTo(36, 6.5)
    ..cubicTo(52.292, 6.5, 65.5, 19.708, 65.5, 36)
    ..cubicTo(65.5, 52.292, 52.292, 65.5, 36, 65.5)
    ..cubicTo(19.708, 65.5, 6.5, 52.292, 6.5, 36)
    ..cubicTo(6.5, 19.708, 19.708, 6.5, 36, 6.5)
    ..close()
    ..moveTo(36, 11.5)
    ..cubicTo(22.469, 11.5, 11.5, 22.469, 11.5, 36)
    ..cubicTo(11.5, 49.531, 22.469, 60.5, 36, 60.5)
    ..cubicTo(49.531, 60.5, 60.5, 49.531, 60.5, 36)
    ..cubicTo(60.5, 22.469, 49.531, 11.5, 36, 11.5)
    ..close()
    ..moveTo(46.8, 33)
    ..cubicTo(48.291, 33, 49.5, 34.007, 49.5, 35.25)
    ..lineTo(49.5, 36.75)
    ..cubicTo(49.5, 37.993, 48.291, 39, 46.8, 39)
    ..lineTo(25.2, 39)
    ..cubicTo(23.709, 39, 22.5, 37.993, 22.5, 36.75)
    ..lineTo(22.5, 35.25)
    ..cubicTo(22.5, 34.007, 23.709, 33, 25.2, 33)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(
      path: filled ? _filledPath : _outlinePath,
      size: size,
      color: color,
    );
  }
}

class TgProfileLeaveIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgProfileLeaveIcon({
    super.key,
    this.size = 24,
    this.color,
  });

  static final Path _path = Path()
    ..moveTo(36.987, 10.722)
    ..cubicTo(41.82, 10.722, 45.735, 14.64, 45.735, 19.473)
    ..lineTo(45.735, 22.389)
    ..cubicTo(45.735, 24, 44.43, 25.305, 42.819, 25.305)
    ..cubicTo(41.208, 25.305, 39.903, 24, 39.903, 22.389)
    ..lineTo(39.903, 19.473)
    ..cubicTo(39.903, 17.862, 38.598, 16.557, 36.987, 16.557)
    ..lineTo(18.513, 16.557)
    ..cubicTo(16.902, 16.557, 15.597, 17.862, 15.597, 19.473)
    ..lineTo(15.597, 52.527)
    ..cubicTo(15.597, 54.138, 16.902, 55.443, 18.513, 55.443)
    ..lineTo(36.987, 55.443)
    ..cubicTo(38.598, 55.443, 39.903, 54.138, 39.903, 52.527)
    ..lineTo(39.903, 49.611)
    ..cubicTo(39.903, 48, 41.208, 46.695, 42.819, 46.695)
    ..cubicTo(44.43, 46.695, 45.735, 48, 45.735, 49.611)
    ..lineTo(45.735, 52.527)
    ..cubicTo(45.735, 57.36, 41.82, 61.278, 36.987, 61.278)
    ..lineTo(18.513, 61.278)
    ..cubicTo(13.68, 61.278, 9.765, 57.36, 9.765, 52.527)
    ..lineTo(9.765, 19.473)
    ..cubicTo(9.765, 14.64, 13.68, 10.722, 18.513, 10.722)
    ..lineTo(36.987, 10.722)
    ..close()
    ..moveTo(57.135, 23.835)
    ..lineTo(65.781, 33.39)
    ..cubicTo(67.122, 34.872, 67.122, 37.128, 65.781, 38.61)
    ..lineTo(57.135, 48.165)
    ..cubicTo(56.055, 49.359, 54.21, 49.452, 53.016, 48.372)
    ..cubicTo(51.822, 47.289, 51.729, 45.447, 52.809, 44.253)
    ..lineTo(57.636, 38.916)
    ..lineTo(30.18, 38.916)
    ..cubicTo(28.569, 38.916, 27.264, 37.611, 27.264, 36)
    ..cubicTo(27.264, 34.389, 28.569, 33.084, 30.18, 33.084)
    ..lineTo(57.636, 33.084)
    ..lineTo(52.809, 27.747)
    ..cubicTo(51.771, 26.601, 51.816, 24.855, 52.878, 23.763)
    ..lineTo(53.016, 23.628)
    ..cubicTo(54.21, 22.548, 56.055, 22.641, 57.135, 23.835)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgGroupsOutlineIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgGroupsOutlineIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(31.75, 43.617)
    ..cubicTo(39.801, 43.617, 46.328, 50.143, 46.328, 58.194)
    ..cubicTo(46.328, 59.465, 45.298, 60.494, 44.028, 60.494)
    ..cubicTo(42.758, 60.494, 41.728, 59.465, 41.728, 58.194)
    ..cubicTo(41.728, 52.684, 37.261, 48.217, 31.75, 48.217)
    ..lineTo(15.847, 48.217)
    ..cubicTo(10.774, 48.217, 6.661, 52.329, 6.661, 57.402)
    ..cubicTo(6.661, 58.673, 5.631, 59.702, 4.361, 59.702)
    ..cubicTo(3.091, 59.702, 2.061, 58.673, 2.061, 57.402)
    ..cubicTo(2.061, 49.789, 8.233, 43.617, 15.847, 43.617)
    ..lineTo(31.75, 43.617)
    ..close()
    ..moveTo(55.361, 43.617)
    ..cubicTo(63.412, 43.617, 69.939, 50.143, 69.939, 58.194)
    ..cubicTo(69.939, 59.465, 68.909, 60.494, 67.639, 60.494)
    ..cubicTo(66.369, 60.494, 65.339, 59.465, 65.339, 58.194)
    ..cubicTo(65.339, 52.684, 60.872, 48.217, 55.361, 48.217)
    ..lineTo(48.218, 48.217)
    ..cubicTo(47.354, 46.427, 46.006, 44.854, 44.277, 43.617)
    ..lineTo(55.361, 43.617)
    ..close()
    ..moveTo(22.778, 12.389)
    ..cubicTo(30.08, 12.389, 36, 18.309, 36, 25.611)
    ..cubicTo(36, 32.914, 30.08, 38.833, 22.778, 38.833)
    ..cubicTo(15.475, 38.833, 9.556, 32.914, 9.556, 25.611)
    ..cubicTo(9.556, 18.309, 15.475, 12.389, 22.778, 12.389)
    ..close()
    ..moveTo(22.778, 16.989)
    ..cubicTo(18.016, 16.989, 14.156, 20.849, 14.156, 25.611)
    ..cubicTo(14.156, 30.373, 18.016, 34.233, 22.778, 34.233)
    ..cubicTo(27.54, 34.233, 31.4, 30.373, 31.4, 25.611)
    ..cubicTo(31.4, 20.849, 27.54, 16.989, 22.778, 16.989)
    ..close()
    ..moveTo(51.583, 18.056)
    ..cubicTo(57.582, 18.056, 62.444, 22.918, 62.444, 28.917)
    ..cubicTo(62.444, 34.915, 57.582, 39.778, 51.583, 39.778)
    ..cubicTo(45.585, 39.778, 40.722, 34.915, 40.722, 28.917)
    ..cubicTo(40.722, 22.918, 45.585, 18.056, 51.583, 18.056)
    ..close()
    ..moveTo(51.583, 22.656)
    ..cubicTo(48.125, 22.656, 45.322, 25.459, 45.322, 28.917)
    ..cubicTo(45.322, 32.375, 48.125, 35.178, 51.583, 35.178)
    ..cubicTo(55.041, 35.178, 57.844, 32.375, 57.844, 28.917)
    ..cubicTo(57.844, 25.459, 55.041, 22.656, 51.583, 22.656)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgLinkIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgLinkIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(22.045, 27.409)
    ..cubicTo(23.119, 28.483, 23.119, 30.224, 22.045, 31.298)
    ..lineTo(18.217, 35.126)
    ..cubicTo(13.065, 40.278, 13.065, 48.631, 18.217, 53.783)
    ..cubicTo(23.369, 58.935, 31.722, 58.935, 36.874, 53.783)
    ..lineTo(40.702, 49.955)
    ..cubicTo(41.776, 48.881, 43.517, 48.881, 44.591, 49.955)
    ..cubicTo(45.665, 51.028, 45.665, 52.77, 44.591, 53.844)
    ..lineTo(40.763, 57.672)
    ..cubicTo(33.463, 64.972, 21.628, 64.972, 14.328, 57.672)
    ..cubicTo(7.028, 50.372, 7.028, 38.537, 14.328, 31.237)
    ..lineTo(18.156, 27.409)
    ..cubicTo(19.23, 26.335, 20.972, 26.335, 22.045, 27.409)
    ..close()
    ..moveTo(57.672, 14.328)
    ..cubicTo(64.972, 21.628, 64.972, 33.463, 57.672, 40.763)
    ..lineTo(53.844, 44.591)
    ..cubicTo(52.77, 45.665, 51.028, 45.665, 49.955, 44.591)
    ..cubicTo(48.881, 43.517, 48.881, 41.776, 49.955, 40.702)
    ..lineTo(53.783, 36.874)
    ..cubicTo(58.935, 31.722, 58.935, 23.369, 53.783, 18.217)
    ..cubicTo(48.631, 13.065, 40.278, 13.065, 35.126, 18.217)
    ..lineTo(31.298, 22.045)
    ..cubicTo(30.224, 23.119, 28.483, 23.119, 27.409, 22.045)
    ..cubicTo(26.335, 20.972, 26.335, 19.23, 27.409, 18.156)
    ..lineTo(31.237, 14.328)
    ..cubicTo(38.537, 7.028, 50.372, 7.028, 57.672, 14.328)
    ..close()
    ..moveTo(44.09, 27.265)
    ..cubicTo(45.164, 28.339, 45.164, 30.081, 44.09, 31.155)
    ..lineTo(31.155, 44.09)
    ..cubicTo(30.081, 45.164, 28.339, 45.164, 27.265, 44.09)
    ..cubicTo(26.191, 43.016, 26.191, 41.275, 27.265, 40.201)
    ..lineTo(40.201, 27.265)
    ..cubicTo(41.275, 26.191, 43.016, 26.191, 44.09, 27.265)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgNewContactIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgNewContactIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(45.156, 39.224)
    ..cubicTo(56.268, 39.224, 65.349, 44.209, 65.967, 50.49)
    ..lineTo(66, 50.49)
    ..lineTo(66, 54.574)
    ..cubicTo(66, 56.466, 64.466, 58, 62.574, 58)
    ..lineTo(27.739, 58)
    ..cubicTo(25.847, 58, 24.313, 56.466, 24.313, 54.574)
    ..lineTo(24.313, 50.49)
    ..lineTo(24.346, 50.49)
    ..cubicTo(24.964, 44.209, 34.044, 39.224, 45.156, 39.224)
    ..close()
    ..moveTo(17.063, 20.377)
    ..cubicTo(18.414, 20.377, 19.509, 21.472, 19.509, 22.824)
    ..lineTo(19.509, 29.396)
    ..lineTo(26.125, 29.396)
    ..cubicTo(27.476, 29.396, 28.572, 30.492, 28.572, 31.843)
    ..cubicTo(28.572, 33.195, 27.476, 34.29, 26.125, 34.29)
    ..lineTo(19.509, 34.29)
    ..lineTo(19.509, 40.863)
    ..cubicTo(19.509, 42.214, 18.414, 43.31, 17.063, 43.31)
    ..cubicTo(15.711, 43.31, 14.616, 42.214, 14.616, 40.863)
    ..lineTo(14.616, 34.29)
    ..lineTo(8, 34.29)
    ..cubicTo(6.649, 34.29, 5.553, 33.195, 5.553, 31.843)
    ..cubicTo(5.553, 30.492, 6.649, 29.396, 8, 29.396)
    ..lineTo(14.616, 29.396)
    ..lineTo(14.616, 22.824)
    ..cubicTo(14.616, 21.472, 15.711, 20.377, 17.063, 20.377)
    ..close()
    ..moveTo(45.156, 12)
    ..cubicTo(51.435, 12, 56.526, 17.044, 56.526, 23.265)
    ..cubicTo(56.526, 29.487, 51.435, 34.531, 45.156, 34.531)
    ..cubicTo(38.877, 34.531, 33.787, 29.487, 33.787, 23.265)
    ..cubicTo(33.787, 17.044, 38.877, 12, 45.156, 12)
    ..close();

  @override
  Widget build(BuildContext context) {
    return _TgVectorIcon(path: _path, size: size, color: color);
  }
}

class TgCopyIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgCopyIcon({super.key, this.size = 18, this.color});

  static final Path _path = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(9.25586, 4.5)
    ..cubicTo(10.6008, 4.50017, 11.6914, 5.59053, 11.6914, 6.93555)
    ..lineTo(11.6914, 7.63672)
    ..lineTo(12.3252, 7.63672)
    ..cubicTo(13.6326, 7.63704, 14.6924, 8.69738, 14.6924, 10.0049)
    ..lineTo(14.6924, 13.4502)
    ..cubicTo(14.6921, 14.7574, 13.6324, 15.8171, 12.3252, 15.8174)
    ..lineTo(8.87988, 15.8174)
    ..cubicTo(7.57238, 15.8174, 6.51203, 14.7576, 6.51172, 13.4502)
    ..lineTo(6.51172, 12.8164)
    ..lineTo(5.81055, 12.8164)
    ..cubicTo(4.46553, 12.8164, 3.37517, 11.7258, 3.375, 10.3809)
    ..lineTo(3.375, 6.93555)
    ..cubicTo(3.37504, 5.59045, 4.46545, 4.50004, 5.81055, 4.5)
    ..lineTo(9.25586, 4.5)
    ..close()
    ..moveTo(8.87988, 8.99805)
    ..cubicTo(8.32362, 8.99805, 7.87305, 9.44862, 7.87305, 10.0049)
    ..lineTo(7.87305, 13.4502)
    ..cubicTo(7.87336, 14.0062, 8.32381, 14.457, 8.87988, 14.457)
    ..lineTo(12.3252, 14.457)
    ..cubicTo(12.881, 14.4567, 13.3317, 14.006, 13.332, 13.4502)
    ..lineTo(13.332, 10.0049)
    ..cubicTo(13.332, 9.44882, 12.8812, 8.99837, 12.3252, 8.99805)
    ..lineTo(8.87988, 8.99805)
    ..close()
    ..moveTo(5.81055, 5.99609)
    ..cubicTo(5.29181, 5.99613, 4.87114, 6.4168, 4.87109, 6.93555)
    ..lineTo(4.87109, 10.3809)
    ..cubicTo(4.87126, 10.8995, 5.29188, 11.3203, 5.81055, 11.3203)
    ..lineTo(6.51172, 11.3203)
    ..lineTo(6.51172, 10.0049)
    ..cubicTo(6.51172, 8.69719, 7.57219, 7.63672, 8.87988, 7.63672)
    ..lineTo(10.1953, 7.63672)
    ..lineTo(10.1953, 6.93555)
    ..cubicTo(10.1953, 6.41689, 9.77449, 5.99626, 9.25586, 5.99609)
    ..lineTo(5.81055, 5.99609)
    ..close();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgScaledPathPainter(
          _path,
          color ?? AppPalette.textPrimary(context),
          18.0,
        ),
      ),
    );
  }
}

class _TgScaledPathPainter extends CustomPainter {
  final Path path;
  final Color color;
  final double viewport;

  const _TgScaledPathPainter(this.path, this.color, this.viewport);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / viewport, size.height / viewport);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgScaledPathPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.path != path ||
      oldDelegate.viewport != viewport;
}

class TgCheckIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgCheckIcon({super.key, this.size = 18, this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgCheckPainter(color ?? AppPalette.textPrimary(context)),
      ),
    );
  }
}

class _TgCheckPainter extends CustomPainter {
  final Color color;

  const _TgCheckPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final path = Path()
      ..moveTo(5.5, 12.5)
      ..lineTo(9.8, 16.8)
      ..lineTo(18.5, 7.5);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgCheckPainter oldDelegate) =>
      oldDelegate.color != color;
}

class TgSavedMessagesFilledIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSavedMessagesFilledIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(5.333, 13.07)
    ..cubicTo(5.333, 10.083, 5.333, 8.59, 5.915, 7.45)
    ..arcToPoint(
      const Offset(8.245, 5.118),
      radius: const Radius.circular(5.33),
      clockwise: true,
    )
    ..cubicTo(9.386, 4.538, 10.88, 4.538, 13.867, 4.538)
    ..lineTo(18.133, 4.538)
    ..cubicTo(21.12, 4.538, 22.613, 4.538, 23.755, 5.118)
    ..arcToPoint(
      const Offset(26.085, 7.449),
      radius: const Radius.circular(5.33),
      clockwise: true,
    )
    ..cubicTo(26.667, 8.59, 26.667, 10.083, 26.667, 13.07)
    ..lineTo(26.667, 22.818)
    ..cubicTo(26.667, 25.058, 26.667, 26.178, 26.213, 26.731)
    ..arcToPoint(
      const Offset(24.603, 27.461),
      radius: const Radius.circular(2.0),
      clockwise: true,
    )
    ..cubicTo(23.888, 27.439, 23.045, 26.701, 21.359, 25.227)
    ..lineTo(18.107, 22.381)
    ..cubicTo(17.361, 21.728, 16.987, 21.401, 16.567, 21.277)
    ..arcToPoint(
      const Offset(15.433, 21.277),
      radius: const Radius.circular(2.0),
      clockwise: false,
    )
    ..cubicTo(15.013, 21.401, 14.639, 21.727, 13.893, 22.381)
    ..lineTo(10.641, 25.227)
    ..cubicTo(8.955, 26.701, 8.112, 27.439, 7.397, 27.462)
    ..arcToPoint(
      const Offset(5.787, 26.731),
      radius: const Radius.circular(2.0),
      clockwise: true,
    )
    ..cubicTo(5.333, 26.178, 5.333, 25.058, 5.333, 22.818)
    ..close();

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgSavedMessagesFilledPainter(_path, c),
      ),
    );
  }
}

class _TgSavedMessagesFilledPainter extends CustomPainter {
  final Path path;
  final Color color;

  const _TgSavedMessagesFilledPainter(this.path, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32.0, size.height / 32.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgSavedMessagesFilledPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.path != path;
}

class TgReplyIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgReplyIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..moveTo(29.591, 46.409)
    ..cubicTo(30.428, 47.246, 30.468, 48.578, 29.711, 49.462)
    ..lineTo(29.591, 49.591)
    ..cubicTo(28.712, 50.47, 27.288, 50.47, 26.409, 49.591)
    ..lineTo(11.823, 35.005)
    ..cubicTo(10.163, 33.345, 10.163, 30.655, 11.823, 28.995)
    ..lineTo(26.409, 14.409)
    ..cubicTo(27.288, 13.53, 28.712, 13.53, 29.591, 14.409)
    ..cubicTo(30.47, 15.288, 30.47, 16.712, 29.591, 17.591)
    ..lineTo(17.431, 29.75)
    ..lineTo(48.5, 29.75)
    ..cubicTo(55.818, 29.75, 61.75, 35.682, 61.75, 43)
    ..lineTo(61.75, 55)
    ..cubicTo(61.75, 56.243, 60.743, 57.25, 59.5, 57.25)
    ..cubicTo(58.257, 57.25, 57.25, 56.243, 57.25, 55)
    ..lineTo(57.25, 43)
    ..cubicTo(57.25, 38.168, 53.332, 34.25, 48.5, 34.25)
    ..lineTo(17.431, 34.25)
    ..lineTo(29.591, 46.409)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgForwardIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgForwardIcon({super.key, this.size = 22, this.color});

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scaleX: -1,
      child: TgReplyIcon(size: size, color: color),
    );
  }
}

class TgSendPlaneIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSendPlaneIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..moveTo(6.232, 35.046)
    ..cubicTo(22.115, 28.147, 32.706, 23.599, 38.006, 21.401)
    ..cubicTo(53.136, 15.126, 56.28, 14.036, 58.329, 14)
    ..cubicTo(58.78, 13.992, 59.788, 14.104, 60.441, 14.632)
    ..cubicTo(60.992, 15.078, 61.143, 15.68, 61.216, 16.103)
    ..cubicTo(61.289, 16.526, 61.379, 17.489, 61.307, 18.241)
    ..cubicTo(60.487, 26.831, 56.939, 47.675, 55.134, 57.295)
    ..cubicTo(54.371, 61.366, 52.867, 62.731, 51.411, 62.865)
    ..cubicTo(48.247, 63.155, 45.844, 60.78, 42.78, 58.777)
    ..cubicTo(37.985, 55.643, 35.276, 53.692, 30.621, 50.634)
    ..cubicTo(25.242, 47.1, 28.729, 45.157, 31.795, 41.983)
    ..cubicTo(32.597, 41.152, 46.537, 28.51, 46.807, 27.363)
    ..cubicTo(46.841, 27.22, 46.872, 26.685, 46.554, 26.403)
    ..cubicTo(46.235, 26.12, 45.765, 26.217, 45.426, 26.294)
    ..cubicTo(44.945, 26.402, 37.284, 31.451, 22.444, 41.438)
    ..cubicTo(20.27, 42.927, 18.3, 43.652, 16.536, 43.614)
    ..cubicTo(14.591, 43.572, 10.849, 42.518, 8.067, 41.616)
    ..cubicTo(4.655, 40.51, 2.448, 39.938, 2.684, 38.06)
    ..cubicTo(2.807, 37.082, 3.99, 36.077, 6.232, 35.046)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgAttachClipIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgAttachClipIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(15.239, 27.598)
    ..lineTo(27.782, 15.055)
    ..cubicTo(35.007, 7.83, 46.721, 7.83, 53.945, 15.055)
    ..cubicTo(61.17, 22.279, 61.17, 33.993, 53.945, 41.218)
    ..lineTo(37.365, 57.798)
    ..cubicTo(32.268, 62.895, 24.004, 62.895, 18.907, 57.798)
    ..cubicTo(13.904, 52.794, 13.904, 44.682, 18.907, 39.678)
    ..cubicTo(18.963, 39.622, 19.019, 39.567, 19.076, 39.512)
    ..lineTo(36.147, 23.058)
    ..cubicTo(38.831, 20.472, 43.081, 20.476, 45.76, 23.067)
    ..cubicTo(48.301, 25.525, 48.368, 29.578, 45.91, 32.119)
    ..cubicTo(45.846, 32.184, 45.782, 32.248, 45.715, 32.311)
    ..lineTo(28.37, 48.772);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 4.7),
      ),
    );
  }
}

class _TgStrokePathPainter extends CustomPainter {
  final Path path;
  final Color color;
  final double strokeWidth;

  const _TgStrokePathPainter(this.path, this.color, this.strokeWidth);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 72.0, size.height / 72.0);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TgStrokePathPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.path != path;
}

class NovaWebSendIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const NovaWebSendIcon({super.key, this.size = 20, this.color});

  static final Path _path = Path()
    ..moveTo(476.59, 227.05)
    ..lineTo(476.43, 226.98)
    ..lineTo(49.35, 49.84)
    ..arcToPoint(
      const Offset(27.14, 52.0),
      radius: const Radius.circular(23.56),
      clockwise: false,
    )
    ..arcToPoint(
      const Offset(16.0, 72.59),
      radius: const Radius.circular(24.65),
      clockwise: false,
    )
    ..lineTo(16.0, 185.88)
    ..arcToPoint(
      const Offset(35.52, 209.45),
      radius: const Radius.circular(24.0),
      clockwise: false,
    )
    ..lineTo(268.45, 252.52)
    ..arcToPoint(
      const Offset(268.45, 260.38),
      radius: const Radius.circular(4.0),
      clockwise: true,
    )
    ..lineTo(35.53, 303.45)
    ..arcToPoint(
      const Offset(16.0, 327.0),
      radius: const Radius.circular(24.0),
      clockwise: false,
    )
    ..lineTo(16.0, 440.31)
    ..arcToPoint(
      const Offset(26.59, 460.0),
      radius: const Radius.circular(23.57),
      clockwise: false,
    )
    ..arcToPoint(
      const Offset(39.81, 464.0),
      radius: const Radius.circular(23.94),
      clockwise: false,
    )
    ..arcToPoint(
      const Offset(49.33, 462.07),
      radius: const Radius.circular(24.55),
      clockwise: false,
    )
    ..lineTo(476.4, 285.94)
    ..lineTo(476.59, 285.85)
    ..arcToPoint(
      const Offset(476.59, 227.05),
      radius: const Radius.circular(32.0),
      clockwise: false,
    )
    ..close();

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NovaWebSendPainter(_path, c),
      ),
    );
  }
}

class _NovaWebSendPainter extends CustomPainter {
  final Path path;
  final Color color;

  const _NovaWebSendPainter(this.path, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 512.0, size.height / 512.0);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NovaWebSendPainter old) =>
      old.color != color || old.path != path;
}

class TgPlayFilledIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgPlayFilledIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(28.75, 14.104)
    ..lineTo(55.659, 31.824)
    ..cubicTo(57.965, 33.343, 58.604, 36.444, 57.085, 38.75)
    ..cubicTo(56.711, 39.317, 56.226, 39.802, 55.659, 40.176)
    ..lineTo(28.75, 57.896)
    ..cubicTo(26.444, 59.415, 23.343, 58.777, 21.824, 56.47)
    ..cubicTo(21.287, 55.654, 21, 54.698, 21, 53.721)
    ..lineTo(21, 18.279)
    ..cubicTo(21, 15.518, 23.239, 13.279, 26, 13.279)
    ..cubicTo(26.889, 13.279, 27.76, 13.516, 28.524, 13.963)
    ..lineTo(28.75, 14.104)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgPauseFilledIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgPauseFilledIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(23.556, 17.333)
    ..lineTo(28, 17.333)
    ..cubicTo(29.964, 17.333, 31.556, 18.925, 31.556, 20.889)
    ..lineTo(31.556, 51.111)
    ..cubicTo(31.556, 53.075, 29.964, 54.667, 28, 54.667)
    ..lineTo(23.556, 54.667)
    ..cubicTo(21.592, 54.667, 20, 53.075, 20, 51.111)
    ..lineTo(20, 20.889)
    ..cubicTo(20, 18.925, 21.592, 17.333, 23.556, 17.333)
    ..close()
    ..moveTo(44, 17.333)
    ..lineTo(48.444, 17.333)
    ..cubicTo(50.408, 17.333, 52, 18.925, 52, 20.889)
    ..lineTo(52, 51.111)
    ..cubicTo(52, 53.075, 50.408, 54.667, 48.444, 54.667)
    ..lineTo(44, 54.667)
    ..cubicTo(42.036, 54.667, 40.444, 53.075, 40.444, 51.111)
    ..lineTo(40.444, 20.889)
    ..cubicTo(40.444, 18.925, 42.036, 17.333, 44, 17.333)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgArrowDownIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgArrowDownIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(19, 29)
    ..lineTo(36, 46)
    ..lineTo(53, 29);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 5.2),
      ),
    );
  }
}

class TgMoreVertIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgMoreVertIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..addOval(const Rect.fromLTWH(31.5, 13.5, 9, 9))
    ..addOval(const Rect.fromLTWH(31.5, 31.5, 9, 9))
    ..addOval(const Rect.fromLTWH(31.5, 49.5, 9, 9));

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgSingleCheckIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSingleCheckIcon({super.key, this.size = 16, this.color});

  static final Path _path = Path()
    ..moveTo(16, 38.5)
    ..lineTo(29.5, 52)
    ..lineTo(56, 22);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 5.6),
      ),
    );
  }
}

class TgDoubleCheckIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgDoubleCheckIcon({super.key, this.size = 18, this.color});

  static final Path _path = Path()
    ..moveTo(9, 38.5)
    ..lineTo(22.5, 52)
    ..lineTo(48, 22)
    ..moveTo(26, 48.5)
    ..lineTo(29.5, 52)
    ..lineTo(62, 22);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 5.2),
      ),
    );
  }
}

class TgDownloadIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgDownloadIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..moveTo(36, 14)
    ..lineTo(36, 47)
    ..moveTo(23, 35)
    ..lineTo(36, 48)
    ..lineTo(49, 35)
    ..moveTo(18, 56)
    ..lineTo(54, 56);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 4.8),
      ),
    );
  }
}

class TgSelectCircleIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgSelectCircleIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..addOval(const Rect.fromLTWH(10, 10, 52, 52))
    ..moveTo(25, 37)
    ..lineTo(33, 45)
    ..lineTo(48, 28);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 4.6),
      ),
    );
  }
}

class TgEyeIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgEyeIcon({super.key, this.size = 14, this.color});

  static final Path _path = Path()
    ..moveTo(9, 36)
    ..cubicTo(15, 22, 25, 16, 36, 16)
    ..cubicTo(47, 16, 57, 22, 63, 36)
    ..cubicTo(57, 50, 47, 56, 36, 56)
    ..cubicTo(25, 56, 15, 50, 9, 36)
    ..close()
    ..addOval(const Rect.fromLTWH(27, 27, 18, 18));

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 4.8),
      ),
    );
  }
}

class TgMentionAtIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgMentionAtIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..addOval(const Rect.fromLTWH(24, 24, 24, 24))
    ..moveTo(48, 25)
    ..lineTo(48, 43)
    ..cubicTo(48, 49, 58, 49, 59, 37)
    ..cubicTo(60, 21, 49, 12, 36, 12)
    ..cubicTo(22, 12, 12, 22, 12, 36)
    ..cubicTo(12, 50, 22, 60, 36, 60)
    ..cubicTo(42, 60, 48, 58, 53, 54);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 4.8),
      ),
    );
  }
}

class TgHeartIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgHeartIcon({super.key, this.size = 22, this.color});

  static final Path _path = Path()
    ..moveTo(36, 59)
    ..cubicTo(36, 59, 12, 44, 12, 26.5)
    ..cubicTo(12, 18.5, 18, 13, 25, 13)
    ..cubicTo(29.8, 13, 33.8, 15.6, 36, 19.5)
    ..cubicTo(38.2, 15.6, 42.2, 13, 47, 13)
    ..cubicTo(54, 13, 60, 18.5, 60, 26.5)
    ..cubicTo(60, 44, 36, 59, 36, 59)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgQuoteIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgQuoteIcon({super.key, this.size = 18, this.color});

  static final Path _path = Path()
    ..moveTo(16, 20)
    ..lineTo(31, 20)
    ..lineTo(31, 35)
    ..lineTo(23, 35)
    ..cubicTo(23, 42, 26, 46, 31, 48)
    ..lineTo(27, 53)
    ..cubicTo(19, 49, 16, 42, 16, 34)
    ..close()
    ..moveTo(41, 20)
    ..lineTo(56, 20)
    ..lineTo(56, 35)
    ..lineTo(48, 35)
    ..cubicTo(48, 42, 51, 46, 56, 48)
    ..lineTo(52, 53)
    ..cubicTo(44, 49, 41, 42, 41, 34)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgTicTacToeIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgTicTacToeIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(36, 11)
    ..lineTo(36, 61)
    ..moveTo(11, 36)
    ..lineTo(61, 36)
    ..moveTo(14.5, 14.5)
    ..lineTo(26.5, 26.5)
    ..moveTo(26.5, 14.5)
    ..lineTo(14.5, 26.5)
    ..addOval(Rect.fromCircle(center: const Offset(51.5, 20.5), radius: 6.2))
    ..addOval(Rect.fromCircle(center: const Offset(20.5, 51.5), radius: 6.2))
    ..moveTo(45.5, 45.5)
    ..lineTo(57.5, 57.5)
    ..moveTo(57.5, 45.5)
    ..lineTo(45.5, 57.5);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 4.6),
      ),
    );
  }
}

class TgGalleryPhotoIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgGalleryPhotoIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(48.9231, 9.5)
    ..cubicTo(56.4214, 9.5, 62.5, 15.5786, 62.5, 23.0769)
    ..lineTo(62.5, 48.9231)
    ..cubicTo(62.5, 56.4214, 56.4214, 62.5, 48.9231, 62.5)
    ..lineTo(23.0769, 62.5)
    ..cubicTo(15.5786, 62.5, 9.5, 56.4214, 9.5, 48.9231)
    ..lineTo(9.5, 23.0769)
    ..cubicTo(9.5, 15.5786, 15.5786, 9.5, 23.0769, 9.5)
    ..lineTo(48.9231, 9.5)
    ..close()
    ..moveTo(46.564, 36.6044)
    ..lineTo(35.0578, 47.8901)
    ..cubicTo(33.4499, 49.4673, 30.9034, 49.5547, 29.1911, 48.0915)
    ..lineTo(24.7754, 44.3182)
    ..cubicTo(24.6776, 44.2346, 24.5343, 44.2319, 24.4334, 44.3118)
    ..lineTo(14.9884, 51.783)
    ..cubicTo(16.1661, 55.1137, 19.3428, 57.5, 23.0769, 57.5)
    ..lineTo(48.9231, 57.5)
    ..cubicTo(53.66, 57.5, 57.5, 53.66, 57.5, 48.9231)
    ..lineTo(57.5, 47.183)
    ..lineTo(46.9431, 36.6064)
    ..cubicTo(46.8387, 36.5018, 46.6695, 36.5009, 46.564, 36.6044)
    ..close()
    ..moveTo(23.0769, 14.5)
    ..cubicTo(18.34, 14.5, 14.4998, 18.34, 14.4998, 23.0769)
    ..lineTo(14.4998, 45.793)
    ..lineTo(21.3309, 40.3908)
    ..cubicTo(23.3054, 38.8284, 26.1094, 38.8813, 28.0236, 40.517)
    ..lineTo(31.9841, 43.9013)
    ..lineTo(43.0628, 33.0349)
    ..cubicTo(45.1276, 31.0096, 48.439, 31.0272, 50.4821, 33.0744)
    ..lineTo(57.5, 40.106)
    ..lineTo(57.5, 23.0769)
    ..cubicTo(57.5, 18.34, 53.66, 14.5, 48.9231, 14.5)
    ..lineTo(23.0769, 14.5)
    ..close()
    ..moveTo(25.3846, 21.2308)
    ..cubicTo(27.6787, 21.2308, 29.5385, 23.0905, 29.5385, 25.3846)
    ..cubicTo(29.5385, 27.6787, 27.6787, 29.5385, 25.3846, 29.5385)
    ..cubicTo(23.0905, 29.5385, 21.2308, 27.6787, 21.2308, 25.3846)
    ..cubicTo(21.2308, 23.0905, 23.0905, 21.2308, 25.3846, 21.2308)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgGalleryPhotoFilledIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgGalleryPhotoFilledIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(48, 12)
    ..cubicTo(54.627417, 12, 60, 17.372583, 60, 24)
    ..lineTo(60, 48)
    ..cubicTo(60, 54.627417, 54.627417, 60, 48, 60)
    ..lineTo(24, 60)
    ..cubicTo(17.372583, 60, 12, 54.627417, 12, 48)
    ..lineTo(12, 24)
    ..cubicTo(12, 17.372583, 17.372583, 12, 24, 12)
    ..lineTo(48, 12)
    ..close()
    ..moveTo(44.3651844, 34.6306685)
    ..cubicTo(43.8183724, 33.9010116, 42.7247485, 33.9010116, 42.1779366, 34.6036442)
    ..lineTo(33.7023513, 45.3863509)
    ..lineTo(27.9608258, 38.549196)
    ..cubicTo(27.3866733, 37.8735878, 26.3477306, 37.9006121, 25.8282592, 38.6032446)
    ..lineTo(19.9804504, 47.2510295)
    ..cubicTo(19.2695949, 48.1428323, 19.8984286, 50.4, 21.0467337, 50.4)
    ..lineTo(51.9081103, 50.4)
    ..cubicTo(52.9904208, 50.4, 53.639443, 48.3210078, 53.0676996, 47.374937)
    ..lineTo(44.3651844, 34.6306685)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgFileOutlineIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgFileOutlineIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(24.7, 13)
    ..lineTo(39.779, 13)
    ..cubicTo(41.038, 13, 42.249, 13.491, 43.151, 14.381)
    ..lineTo(54.599, 25.685)
    ..cubicTo(55.501, 26.551, 56, 27.745, 56, 28.985)
    ..lineTo(56, 50.383)
    ..cubicTo(56, 53.894, 52.863, 57, 49.3, 57)
    ..lineTo(24.676, 57)
    ..cubicTo(21.114, 57, 18, 53.894, 18, 50.383)
    ..lineTo(18, 19.617)
    ..cubicTo(18, 16.106, 21.138, 13, 24.7, 13)
    ..close()
    ..moveTo(39.5, 13.5)
    ..lineTo(39.5, 26.5)
    ..cubicTo(39.5, 28.1, 40.8, 29.4, 42.4, 29.4)
    ..lineTo(55.5, 29.4);

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppPalette.textPrimary(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TgStrokePathPainter(_path, c, 5.0),
      ),
    );
  }
}

class TgMusicOutlineIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgMusicOutlineIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(36, 6)
    ..cubicTo(52.5685, 6, 66, 19.4315, 66, 36)
    ..cubicTo(66, 52.5685, 52.5685, 66, 36, 66)
    ..cubicTo(19.4315, 66, 6, 52.5685, 6, 36)
    ..cubicTo(6, 19.4315, 19.4315, 6, 36, 6)
    ..close()
    ..moveTo(36, 11.1)
    ..cubicTo(22.2481, 11.1, 11.1, 22.2481, 11.1, 36)
    ..cubicTo(11.1, 49.7519, 22.2481, 60.9, 36, 60.9)
    ..cubicTo(49.7519, 60.9, 60.9, 49.7519, 60.9, 36)
    ..cubicTo(60.9, 22.2481, 49.7519, 11.1, 36, 11.1)
    ..close()
    ..moveTo(37.2475, 22.9798)
    ..lineTo(47.7933, 31.4164)
    ..cubicTo(50.7306, 33.7663, 50.7306, 38.2337, 47.7933, 40.5836)
    ..lineTo(37.2475, 49.0202)
    ..cubicTo(33.4042, 52.0949, 27.7108, 49.3585, 27.7108, 44.4366)
    ..lineTo(27.7108, 27.5634)
    ..cubicTo(27.7108, 22.6415, 33.4042, 19.9051, 37.2475, 22.9798)
    ..close()
    ..moveTo(32.6763, 27.5634)
    ..lineTo(32.6763, 44.4366)
    ..cubicTo(32.6763, 45.1949, 33.5535, 45.6165, 34.1456, 45.1428)
    ..lineTo(44.6913, 36.7062)
    ..cubicTo(45.1439, 36.3441, 45.1439, 35.6559, 44.6913, 35.2938)
    ..lineTo(34.1456, 26.8572)
    ..cubicTo(33.5535, 26.3835, 32.6763, 26.8051, 32.6763, 27.5634)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgMusicFilledIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgMusicFilledIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(36, 10)
    ..cubicTo(50.352, 10, 62, 21.648, 62, 36)
    ..cubicTo(62, 50.352, 50.352, 62, 36, 62)
    ..cubicTo(21.648, 62, 10, 50.352, 10, 36)
    ..cubicTo(10, 21.648, 21.648, 10, 36, 10)
    ..close()
    ..moveTo(33.1111111, 23.950754)
    ..cubicTo(31.5156218, 23.950754, 30.2222222, 25.2441536, 30.2222222, 26.8396429)
    ..lineTo(30.2222222, 45.6296296)
    ..cubicTo(30.2222222, 46.2546991, 30.4249583, 46.8629074, 30.8, 47.362963)
    ..cubicTo(31.7572936, 48.6393544, 33.568053, 48.8980343, 34.8444444, 47.9407407)
    ..lineTo(46.5881862, 39.1329344)
    ..cubicTo(46.7600033, 39.0040716, 46.9169145, 38.8564504, 47.0560109, 38.6928077)
    ..cubicTo(48.089327, 37.4771416, 47.9415032, 35.6539814, 46.7258372, 34.6206653)
    ..lineTo(34.9820954, 24.6384848)
    ..cubicTo(34.4597827, 24.194519, 33.7966155, 23.950754, 33.1111111, 23.950754)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}

class TgVideoOutlineIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgVideoOutlineIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(40, 13)
    ..cubicTo(45.695, 13, 50.464, 16.967, 51.693, 22.289)
    ..lineTo(57.602, 17.759)
    ..cubicTo(61.13, 15.054, 66.184, 15.721, 68.889, 19.249)
    ..cubicTo(69.966, 20.655, 70.55, 22.376, 70.55, 24.147)
    ..lineTo(70.55, 47.853)
    ..cubicTo(70.55, 52.299, 66.946, 55.903, 62.5, 55.903)
    ..cubicTo(60.729, 55.903, 59.008, 55.319, 57.602, 54.241)
    ..lineTo(51.693, 49.711)
    ..cubicTo(50.464, 55.033, 45.695, 59, 40, 59)
    ..lineTo(16, 59)
    ..cubicTo(9.373, 59, 4, 53.627, 4, 47)
    ..lineTo(4, 25)
    ..cubicTo(4, 18.373, 9.373, 13, 16, 13)
    ..lineTo(40, 13)
    ..close()
    ..moveTo(40, 18.1)
    ..lineTo(16, 18.1)
    ..lineTo(15.295, 18.136)
    ..cubicTo(11.815, 18.489, 9.1, 21.427, 9.1, 25)
    ..lineTo(9.1, 47)
    ..cubicTo(9.1, 50.811, 12.189, 53.9, 16, 53.9)
    ..lineTo(40, 53.9)
    ..cubicTo(43.811, 53.9, 46.9, 50.811, 46.9, 47)
    ..lineTo(46.9, 25)
    ..cubicTo(46.9, 21.189, 43.811, 18.1, 40, 18.1)
    ..close()
    ..moveTo(60.705, 21.806)
    ..lineTo(52.55, 28.058)
    ..lineTo(52.55, 43.942)
    ..lineTo(60.705, 50.194)
    ..cubicTo(61.22, 50.589, 61.851, 50.803, 62.5, 50.803)
    ..cubicTo(64.129, 50.803, 65.45, 49.482, 65.45, 47.853)
    ..lineTo(65.45, 24.147)
    ..cubicTo(65.45, 23.498, 65.236, 22.867, 64.841, 22.352)
    ..cubicTo(63.85, 21.059, 61.998, 20.815, 60.705, 21.806)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}


class TgFolderIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TgFolderIcon({super.key, this.size = 24, this.color});

  static final Path _path = Path()
    ..moveTo(31.6529498, 15)
    ..lineTo(18.094368, 15)
    ..cubicTo(15.2924656, 15, 13.0254718, 17.30625, 13.0254718, 20.125)
    ..lineTo(13, 47.3103859)
    ..cubicTo(12.9969599, 51.47557, 16.3060979, 54.8697036, 20.4398986, 55.0016331)
    ..lineTo(20.689612, 55.0056143)
    ..lineTo(52.310388, 55)
    ..cubicTo(56.5572434, 55, 60, 51.5572434, 60, 47.310388)
    ..lineTo(60, 28.4105422)
    ..cubicTo(60, 24.1636868, 56.5572434, 20.7209302, 52.310388, 20.7209302)
    ..lineTo(40.6274923, 20.7209302)
    ..cubicTo(39.2562019, 20.7209302, 37.9502179, 20.1351534, 37.0382728, 19.1110472)
    ..lineTo(34.5243254, 16.2879065)
    ..cubicTo(33.7947694, 15.4686214, 32.7499822, 15, 31.6529498, 15)
    ..close();

  @override
  Widget build(BuildContext context) =>
      _TgVectorIcon(path: _path, size: size, color: color);
}


class TgAttachGalleryMorphIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double fillProgress;

  const TgAttachGalleryMorphIcon({
    super.key,
    this.size = 24,
    required this.color,
    required this.fillProgress,
  });

  static final Path _outlinePath = Path()
    ..moveTo(48.9231, 9.5)
    ..cubicTo(56.4214, 9.5, 62.5, 15.5786, 62.5, 23.0769)
    ..lineTo(62.5, 48.9231)
    ..cubicTo(62.5, 56.4214, 56.4214, 62.5, 48.9231, 62.5)
    ..lineTo(23.0769, 62.5)
    ..cubicTo(15.5786, 62.5, 9.5, 56.4214, 9.5, 48.9231)
    ..lineTo(9.5, 23.0769)
    ..cubicTo(9.5, 15.5786, 15.5786, 9.5, 23.0769, 9.5)
    ..lineTo(48.9231, 9.5)
    ..close()
    ..moveTo(46.564, 36.6044)
    ..lineTo(35.0578, 47.8901)
    ..cubicTo(33.4499, 49.4673, 30.9034, 49.5547, 29.1911, 48.0915)
    ..lineTo(24.7754, 44.3182)
    ..cubicTo(24.6776, 44.2346, 24.5343, 44.2319, 24.4334, 44.3118)
    ..lineTo(14.9884, 51.783)
    ..cubicTo(16.1661, 55.1137, 19.3428, 57.5, 23.0769, 57.5)
    ..lineTo(48.9231, 57.5)
    ..cubicTo(53.66, 57.5, 57.5, 53.66, 57.5, 48.9231)
    ..lineTo(57.5, 47.183)
    ..lineTo(46.9431, 36.6064)
    ..cubicTo(46.8387, 36.5018, 46.6695, 36.5009, 46.564, 36.6044)
    ..close()
    ..moveTo(23.0769, 14.5)
    ..cubicTo(18.34, 14.5, 14.4998, 18.34, 14.4998, 23.0769)
    ..lineTo(14.4998, 45.793)
    ..lineTo(21.3309, 40.3908)
    ..cubicTo(23.3054, 38.8284, 26.1094, 38.8813, 28.0236, 40.517)
    ..lineTo(31.9841, 43.9013)
    ..lineTo(43.0628, 33.0349)
    ..cubicTo(45.1276, 31.0096, 48.439, 31.0272, 50.4821, 33.0744)
    ..lineTo(57.5, 40.106)
    ..lineTo(57.5, 23.0769)
    ..cubicTo(57.5, 18.34, 53.66, 14.5, 48.9231, 14.5)
    ..lineTo(23.0769, 14.5)
    ..close()
    ..moveTo(25.3846, 21.2308)
    ..cubicTo(27.6787, 21.2308, 29.5385, 23.0905, 29.5385, 25.3846)
    ..cubicTo(29.5385, 27.6787, 27.6787, 29.5385, 25.3846, 29.5385)
    ..cubicTo(23.0905, 29.5385, 21.2308, 27.6787, 21.2308, 25.3846)
    ..cubicTo(21.2308, 23.0905, 23.0905, 21.2308, 25.3846, 21.2308)
    ..close();

  static final Path _filledPath = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(48.9231, 9.5)
    ..cubicTo(56.4214, 9.5, 62.5, 15.5786, 62.5, 23.0769)
    ..lineTo(62.5, 48.9231)
    ..cubicTo(62.5, 56.4214, 56.4214, 62.5, 48.9231, 62.5)
    ..lineTo(23.0769, 62.5)
    ..cubicTo(15.5786, 62.5, 9.5, 56.4214, 9.5, 48.9231)
    ..lineTo(9.5, 23.0769)
    ..cubicTo(9.5, 15.5786, 15.5786, 9.5, 23.0769, 9.5)
    ..lineTo(48.9231, 9.5)
    ..close()
    ..moveTo(46.564, 36.6044)
    ..lineTo(35.0578, 47.8901)
    ..cubicTo(33.4499, 49.4673, 30.9034, 49.5547, 29.1911, 48.0915)
    ..lineTo(24.7754, 44.3182)
    ..cubicTo(24.6776, 44.2346, 24.5343, 44.2319, 24.4334, 44.3118)
    ..lineTo(14.9884, 51.783)
    ..cubicTo(16.1661, 55.1137, 19.3428, 57.5, 23.0769, 57.5)
    ..lineTo(48.9231, 57.5)
    ..cubicTo(53.66, 57.5, 57.5, 53.66, 57.5, 48.9231)
    ..lineTo(57.5, 47.183)
    ..lineTo(46.9431, 36.6064)
    ..cubicTo(46.8387, 36.5018, 46.6695, 36.5009, 46.564, 36.6044)
    ..close()
    ..moveTo(25.3846, 21.2308)
    ..cubicTo(27.6787, 21.2308, 29.5385, 23.0905, 29.5385, 25.3846)
    ..cubicTo(29.5385, 27.6787, 27.6787, 29.5385, 25.3846, 29.5385)
    ..cubicTo(23.0905, 29.5385, 21.2308, 27.6787, 21.2308, 25.3846)
    ..cubicTo(21.2308, 23.0905, 23.0905, 21.2308, 25.3846, 21.2308)
    ..close();

  @override
  Widget build(BuildContext context) => _TgMorphIcon(
        outlinePath: _outlinePath,
        filledPath: _filledPath,
        fillProgress: fillProgress,
        size: size,
        color: color,
      );
}

class TgAttachFileMorphIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double fillProgress;

  const TgAttachFileMorphIcon({
    super.key,
    this.size = 24,
    required this.color,
    required this.fillProgress,
  });

  static Path _normalizePath(Path raw) {
    const scale = 1.20;
    return raw.transform(
      Float64List.fromList([
        scale,
        0,
        0,
        0,
        0,
        scale,
        0,
        0,
        0,
        0,
        1,
        0,
        36.0 - 37.0 * scale,
        36.0 - 35.0 * scale,
        0,
        1,
      ]),
    );
  }

  static final Path _outlinePath = _normalizePath(
    Path()
      ..moveTo(24.7, 15.5)
      ..lineTo(39.779, 15.5)
      ..cubicTo(40.7, 15.5, 41.58, 15.86, 42.24, 16.51)
      ..lineTo(52.45, 26.58)
      ..cubicTo(53.12, 27.22, 53.5, 28.11, 53.5, 29.04)
      ..lineTo(53.5, 50.38)
      ..cubicTo(53.5, 52.66, 51.62, 54.5, 49.3, 54.5)
      ..lineTo(24.68, 54.5)
      ..cubicTo(22.36, 54.5, 20.5, 52.66, 20.5, 50.38)
      ..lineTo(20.5, 19.62)
      ..cubicTo(20.5, 17.34, 22.38, 15.5, 24.7, 15.5)
      ..close()
      ..moveTo(39.5, 15.5)
      ..lineTo(39.5, 26.5)
      ..cubicTo(39.5, 28.1, 40.8, 29.4, 42.4, 29.4)
      ..lineTo(53.5, 29.4),
  );

  static final Path _filledPath = _normalizePath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(43.15125, 14.3808511)
      ..cubicTo(42.24875, 13.4914894, 41.0375, 13, 39.77875, 13)
      ..lineTo(24.7, 13)
      ..cubicTo(21.1375, 13, 18, 16.106383, 18, 19.6170213)
      ..lineTo(18, 50.3829787)
      ..cubicTo(18, 53.893617, 21.11375, 57, 24.67625, 57)
      ..lineTo(49.3, 57)
      ..cubicTo(52.8625, 57, 56, 53.893617, 56, 50.3829787)
      ..lineTo(56, 28.9851064)
      ..cubicTo(56, 27.7446809, 55.50125, 26.5510638, 54.59875, 25.6851064)
      ..lineTo(43.15125, 14.3808511)
      ..close()
      ..moveTo(39.375, 27.0425532)
      ..lineTo(39.375, 16.5106383)
      ..lineTo(52.4375, 29.3829787)
      ..lineTo(41.75, 29.3829787)
      ..cubicTo(40.44375, 29.3829787, 39.375, 28.3297872, 39.375, 27.0425532)
      ..close(),
  );

  @override
  Widget build(BuildContext context) => _TgMorphIcon(
        outlinePath: _outlinePath,
        filledPath: _filledPath,
        fillProgress: fillProgress,
        size: size,
        color: color,
        outlineStrokeWidth: 5.4,
      );
}

class TgAttachMusicMorphIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double fillProgress;

  const TgAttachMusicMorphIcon({
    super.key,
    this.size = 24,
    required this.color,
    required this.fillProgress,
  });

  static final Path _outlinePath = Path()
    ..moveTo(36, 6)
    ..cubicTo(52.5685, 6, 66, 19.4315, 66, 36)
    ..cubicTo(66, 52.5685, 52.5685, 66, 36, 66)
    ..cubicTo(19.4315, 66, 6, 52.5685, 6, 36)
    ..cubicTo(6, 19.4315, 19.4315, 6, 36, 6)
    ..close()
    ..moveTo(36, 11.1)
    ..cubicTo(22.2481, 11.1, 11.1, 22.2481, 11.1, 36)
    ..cubicTo(11.1, 49.7519, 22.2481, 60.9, 36, 60.9)
    ..cubicTo(49.7519, 60.9, 60.9, 49.7519, 60.9, 36)
    ..cubicTo(60.9, 22.2481, 49.7519, 11.1, 36, 11.1)
    ..close()
    ..moveTo(37.2475, 22.9798)
    ..lineTo(47.7933, 31.4164)
    ..cubicTo(50.7306, 33.7663, 50.7306, 38.2337, 47.7933, 40.5836)
    ..lineTo(37.2475, 49.0202)
    ..cubicTo(33.4042, 52.0949, 27.7108, 49.3585, 27.7108, 44.4366)
    ..lineTo(27.7108, 27.5634)
    ..cubicTo(27.7108, 22.6415, 33.4042, 19.9051, 37.2475, 22.9798)
    ..close()
    ..moveTo(32.6763, 27.5634)
    ..lineTo(32.6763, 44.4366)
    ..cubicTo(32.6763, 45.1949, 33.5535, 45.6165, 34.1456, 45.1428)
    ..lineTo(44.6913, 36.7062)
    ..cubicTo(45.1439, 36.3441, 45.1439, 35.6559, 44.6913, 35.2938)
    ..lineTo(34.1456, 26.8572)
    ..cubicTo(33.5535, 26.3835, 32.6763, 26.8051, 32.6763, 27.5634)
    ..close();

  static final Path _filledPath = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(36, 6)
    ..cubicTo(52.5685, 6, 66, 19.4315, 66, 36)
    ..cubicTo(66, 52.5685, 52.5685, 66, 36, 66)
    ..cubicTo(19.4315, 66, 6, 52.5685, 6, 36)
    ..cubicTo(6, 19.4315, 19.4315, 6, 36, 6)
    ..close()
    ..moveTo(37.2475, 22.9798)
    ..lineTo(47.7933, 31.4164)
    ..cubicTo(50.7306, 33.7663, 50.7306, 38.2337, 47.7933, 40.5836)
    ..lineTo(37.2475, 49.0202)
    ..cubicTo(33.4042, 52.0949, 27.7108, 49.3585, 27.7108, 44.4366)
    ..lineTo(27.7108, 27.5634)
    ..cubicTo(27.7108, 22.6415, 33.4042, 19.9051, 37.2475, 22.9798)
    ..close();

  @override
  Widget build(BuildContext context) => _TgMorphIcon(
        outlinePath: _outlinePath,
        filledPath: _filledPath,
        fillProgress: fillProgress,
        size: size,
        color: color,
      );
}
