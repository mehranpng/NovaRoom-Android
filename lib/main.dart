import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'services/emoji_service.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'ui/screens/auth_screen.dart';
import 'ui/screens/home_shell.dart';
import 'ui/widgets/edge_blur.dart';
import 'ui/widgets/nova_icons.dart';
import 'ui/widgets/screen_transition.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EdgeBlur.precache();
  await EmojiService.instance.init();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const NovaRoomBootstrap());
}

class NovaRoomBootstrap extends StatefulWidget {
  const NovaRoomBootstrap({super.key});

  @override
  State<NovaRoomBootstrap> createState() => _NovaRoomBootstrapState();
}

class _NovaRoomBootstrapState extends State<NovaRoomBootstrap> with WidgetsBindingObserver {
  final AppState _state = AppState();
  ThemeData? _cachedLightTheme;
  ThemeData? _cachedDarkTheme;
  String? _cachedAccentId;
  AccentIntensity? _cachedAccentIntensity;
  bool? _cachedUltraDark;
  bool? _cachedBlurEffect;
  bool? _cachedVisualEffects;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_state.init());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _state.handleAppLifecycleState(state);
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: AnimatedBuilder(
        animation: _state,
        builder: (context, _) {
          final platformBrightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
          final effectiveDark = _state.themeMode == AppThemeMode.dark ||
              (_state.themeMode == AppThemeMode.system && platformBrightness == Brightness.dark);

          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: effectiveDark ? Brightness.light : Brightness.dark,
              statusBarBrightness: effectiveDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: effectiveDark ? Brightness.light : Brightness.dark,
            ),
          );

          final materialThemeMode = switch (_state.themeMode) {
            AppThemeMode.light => ThemeMode.light,
            AppThemeMode.dark => ThemeMode.dark,
            AppThemeMode.system => ThemeMode.system,
          };

          if (_cachedLightTheme == null ||
              _cachedDarkTheme == null ||
              _cachedAccentId != _state.accentId ||
              _cachedAccentIntensity != _state.accentIntensity ||
              _cachedUltraDark != _state.ultraDarkMode ||
              _cachedBlurEffect != _state.blurEffect ||
              _cachedVisualEffects != _state.visualEffects) {
            _cachedAccentId = _state.accentId;
            _cachedAccentIntensity = _state.accentIntensity;
            _cachedUltraDark = _state.ultraDarkMode;
            _cachedBlurEffect = _state.blurEffect;
            _cachedVisualEffects = _state.visualEffects;
            _cachedLightTheme = AppPalette.buildThemeData(
              isDark: false,
              accentId: _state.accentId,
              accentIntensity: _state.accentIntensity,
              ultraDark: _state.ultraDarkMode,
              blurEffect: _state.blurEffect,
              visualEffects: _state.visualEffects,
            );
            _cachedDarkTheme = AppPalette.buildThemeData(
              isDark: true,
              accentId: _state.accentId,
              accentIntensity: _state.accentIntensity,
              ultraDark: _state.ultraDarkMode,
              blurEffect: _state.blurEffect,
              visualEffects: _state.visualEffects,
            );
          }

          return MaterialApp(
            title: 'NovaRoom',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const _NovaScrollBehavior(),
            themeMode: materialThemeMode,
            theme: _cachedLightTheme,
            darkTheme: _cachedDarkTheme,
            locale: const Locale('fa', 'IR'),
            supportedLocales: const [
              Locale('fa', 'IR'),
              Locale('en', 'US'),
            ],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) {
              return ThemeRevealHost(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: _state.isAuthChecking
                ? const _SplashScreen()
                : (_state.isAuthenticated ? const HomeShell() : const AuthScreen()),
          );
        },
      ),
    );
  }
}

class _NovaScrollBehavior extends MaterialScrollBehavior {
  const _NovaScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
      };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const NovaBouncingScrollPhysics();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    return Scaffold(
      backgroundColor: nova.bgPrimary,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.86, end: 1.0),
              duration: const Duration(milliseconds: 520),
              curve: MotionCurves.easeOutBack,
              builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
              child: NovaLogoIcon(size: 68, color: nova.textPrimary),
            ),
            const SizedBox(height: 18),
            Text(
              'NovaRoom',
              style: TextStyle(
                color: nova.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                fontFamily: 'Nunito',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: nova.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
