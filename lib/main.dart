import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'ui/screens/auth_screen.dart';
import 'ui/screens/home_shell.dart';
import 'ui/widgets/screen_transition.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NovaRoomApp());
}

class NovaRoomApp extends StatefulWidget {
  const NovaRoomApp({super.key});

  @override
  State<NovaRoomApp> createState() => _NovaRoomAppState();
}

class _NovaRoomAppState extends State<NovaRoomApp> with WidgetsBindingObserver {
  final AppState _state = AppState();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state.init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appLifecycleState) {
    if (!_state.isAuthenticated) return;
    if (appLifecycleState == AppLifecycleState.resumed) {
      _state.ws.connect();
      _state.loadChats();
    } else if (appLifecycleState == AppLifecycleState.paused) {
      _state.api.post('/presence/offline').catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: AnimatedBuilder(
        animation: _state,
        builder: (context, _) {
          final systemDark =
              WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
          final isDark = _state.themeMode == AppThemeMode.dark ||
              (_state.themeMode == AppThemeMode.system && systemDark);
          final preset = AppPalette.accentById(_state.accentId);
          final primary = isDark ? preset.darkColor : preset.color;

          return CupertinoApp(
            title: 'NovaRoom',
            debugShowCheckedModeBanner: false,
            locale: const Locale('fa', 'IR'),
            supportedLocales: const [
              Locale('fa', 'IR'),
              Locale('en', 'US'),
            ],
            localizationsDelegates: const [
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            theme: CupertinoThemeData(
              brightness: isDark ? Brightness.dark : Brightness.light,
              primaryColor: primary,
              scaffoldBackgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
              barBackgroundColor: isDark ? const Color(0xD9161618) : const Color(0xD9F9F9FB),
            ),
            builder: (ctx, child) {
              return Directionality(
                textDirection: TextDirection.rtl,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: _buildRoot(),
          );
        },
      ),
    );
  }

  Widget _buildRoot() {
    if (_state.isAuthChecking) {
      return CupertinoPageScaffold(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.chat_bubble_2_fill, size: 52, color: _state.accentColor),
              const SizedBox(height: 16),
              const CupertinoActivityIndicator(radius: 13),
            ],
          ),
        ),
      );
    }
    if (!_state.isAuthenticated) {
      return const AuthScreen();
    }
    return const HomeShell();
  }
}
