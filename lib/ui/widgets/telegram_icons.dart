import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

class TgAssets {
  static const String listCheck = 'assets/images/tg/list_check.webp';
  static const String listHalfCheck = 'assets/images/tg/list_halfcheck.webp';
  static const String listPin = 'assets/images/tg/list_pin.webp';
  static const String listMute = 'assets/images/tg/list_mute.webp';
  static const String msgPin = 'assets/images/tg/msg_pin.webp';
  static const String msgUnpin = 'assets/images/tg/msg_unpin.webp';
  static const String msgMute = 'assets/images/tg/msg_mute.webp';
  static const String msgUnmute = 'assets/images/tg/msg_unmute.webp';
  static const String msgDelete = 'assets/images/tg/msg_delete.png';
  static const String back = 'assets/images/tg/ic_ab_back.webp';
  static const String chatsSaved = 'assets/images/tg/chats_saved.webp';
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

  const TgCloseIcon({super.key, this.size = 20, this.color});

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
