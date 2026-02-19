import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/file_service.dart';
import '../services/music_service.dart';
import 'music_screen.dart';
import 'file_screen.dart';
import 'video_screen.dart';
import 'search_screen.dart';
import 'favorites_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'playlist_screen.dart';
import '../widgets/mini_player.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentTab = 0;
  DateTime? _lastBackPressed;
  final _musicKey = GlobalKey<MusicScreenState>();

  final List<_TabItem> _tabs = [
    _TabItem(icon: Icons.music_note_outlined, filledIcon: Icons.music_note, label: '뮤직'),
    _TabItem(icon: Icons.folder_outlined, filledIcon: Icons.folder, label: '파일'),
    _TabItem(icon: Icons.play_circle_outline, filledIcon: Icons.play_circle, label: '영상'),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final music = context.watch<MusicService>();
    final colorScheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final auth = context.read<AuthService>();

        // ── 뮤직 탭: 폴더로 찾기에서 상위 폴더 이동 ──
        if (_currentTab == 0) {
          final handled = _musicKey.currentState?.handleBackPress(auth) ?? false;
          if (handled) return;
        }

        // ── 파일 탭: 폴더 안에 있으면 상위 폴더 이동 ──
        if (_currentTab == 1) {
          final files = context.read<FileService>();
          if (files.canGoBack) {
            files.goBack(auth.baseUrl!, auth.sid!);
            return;
          }
        }

        // ── 최상위에서만 두 번 눌러 종료 ──
        final now = DateTime.now();
        final isSecondPress = _lastBackPressed != null &&
            now.difference(_lastBackPressed!) < const Duration(seconds: 2);

        if (isSecondPress) {
          SystemNavigator.pop();
        } else {
          _lastBackPressed = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('한 번 더 누르면 종료됩니다'),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              margin: EdgeInsets.only(bottom: 80, left: 24, right: 24),
            ),
          );
        }
      },
      child: Scaffold(
      extendBody: true, // 바텀 네비 아래까지 body 확장 (frosted glass 효과)
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ── 메인 콘텐츠 ──
          IndexedStack(
            index: _currentTab,
            children: [
              MusicScreen(key: _musicKey),
              const FileScreen(),
              const VideoScreen(),
            ],
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(),
    ), // Scaffold
    ); // PopScope
  }

  Widget _buildBottomNav() {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xD91C1C1E), // 85% 불투명
            border: Border(
              top: BorderSide(color: Color(0x14FFFFFF), width: 0.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 미니 플레이어
                Consumer<MusicService>(
                  builder: (context, music, _) => music.currentSong != null
                      ? MiniPlayer(onTap: () => _openFullPlayer(context))
                      : const SizedBox(),
                ),
                // 탭 바
                SizedBox(
                  height: 56,
                  child: Row(
                    children: List.generate(_tabs.length, (i) {
                      final selected = i == _currentTab;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _currentTab = i),
                          behavior: HitTestBehavior.opaque,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 150),
                            opacity: 1.0,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  selected ? _tabs[i].filledIcon : _tabs[i].icon,
                                  color: selected
                                      ? const Color(0xFFFF2D55)
                                      : const Color(0x4DEBEBF5),
                                  size: 26,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _tabs[i].label,
                                  style: TextStyle(
                                    color: selected
                                        ? const Color(0xFFFF2D55)
                                        : const Color(0x4DEBEBF5),
                                    fontSize: 10,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openFullPlayer(BuildContext context) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const FullMusicPlayer(),
        transitionsBuilder: (_, anim, __, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          );
        },
      ),
    );
  }
}

class _TabItem {
  final IconData icon;
  final IconData filledIcon;
  final String label;
  _TabItem({required this.icon, required this.filledIcon, required this.label});
}
