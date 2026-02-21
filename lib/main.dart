import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'services/auth_service.dart';
import 'services/music_service.dart';
import 'services/file_service.dart';
import 'services/audio_station_service.dart';
import 'services/search_service.dart';
import 'services/favorites_service.dart';
import 'services/playback_history_service.dart';
import 'services/theme_service.dart';
import 'services/playlist_service.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';

// 자체 서명 인증서 허용 (헤놀로지 HTTPS 대응)
class _SelfSignedCertOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }
}

Future<void> main() async {
  HttpOverrides.global = _SelfSignedCertOverrides();
  WidgetsFlutterBinding.ensureInitialized();

  final audioHandler = await AudioService.init(
    builder: () => MusicService(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.synoapp.synology.channel.audio',
      androidNotificationChannelName: 'SynoApp Music',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  try {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  } catch (e) {
    debugPrint('화면 방향 설정 실패 (무시됨): $e');
  }

  runApp(SynoApp(audioHandler: audioHandler));
}

class SynoApp extends StatelessWidget {
  final MusicService audioHandler;

  const SynoApp({super.key, required this.audioHandler});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeService()),
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider<MusicService>.value(value: audioHandler),
        ChangeNotifierProvider(create: (_) => FileService()),
        Provider(create: (_) => AudioStationService()),
        ChangeNotifierProvider(create: (_) => SearchService()),
        ChangeNotifierProvider(create: (_) => FavoritesService()),
        ChangeNotifierProvider(create: (_) => PlaybackHistoryService()),
        ChangeNotifierProvider(create: (_) => PlaylistService()),
      ],
      child: Consumer<ThemeService>(
        builder: (context, themeService, _) {
          return MaterialApp(
            title: 'SynoApp',
            debugShowCheckedModeBanner: false,
            themeMode: themeService.flutterThemeMode,
            theme: themeService.getThemeData(false),
            darkTheme: themeService.getThemeData(true),
            home: const AppRouter(),
          );
        },
      ),
    );
  }
}

class AppRouter extends StatefulWidget {
  const AppRouter({super.key});

  @override
  State<AppRouter> createState() => _AppRouterState();
}

class _AppRouterState extends State<AppRouter> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await context.read<AuthService>().checkSavedSession();
      } catch (e) {
        debugPrint('세션 확인 실패: $e');
        context.read<AuthService>().setLoadingFalse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthService>(
      builder: (context, auth, _) {
        if (auth.isLoading) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          );
        }
        return auth.isLoggedIn ? const MainShell() : const LoginScreen();
      },
    );
  }
}
