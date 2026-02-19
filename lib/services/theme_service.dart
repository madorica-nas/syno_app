import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 테마 모드 타입
enum AppThemeMode {
  system,
  light,
  dark,
}

/// 테마 서비스
class ThemeService extends ChangeNotifier {
  AppThemeMode _themeMode = AppThemeMode.dark;
  
  AppThemeMode get themeMode => _themeMode;
  
  bool get isDarkMode => _themeMode == AppThemeMode.dark;
  bool get isLightMode => _themeMode == AppThemeMode.light;
  bool get isSystemMode => _themeMode == AppThemeMode.system;

  ThemeService() {
    _loadTheme();
  }

  /// 테마 설정 로드
  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeIndex = prefs.getInt('theme_mode') ?? 2; // 기본: 다크
      _themeMode = AppThemeMode.values[themeIndex];
      notifyListeners();
    } catch (e) {
      print('테마 로드 실패: $e');
    }
  }

  /// 테마 설정 저장
  Future<void> _saveTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('theme_mode', _themeMode.index);
    } catch (e) {
      print('테마 저장 실패: $e');
    }
  }

  /// 테마 모드 변경
  Future<void> setThemeMode(AppThemeMode mode) async {
    _themeMode = mode;
    await _saveTheme();
    notifyListeners();
  }

  /// 테마 토글 (다크 ↔ 라이트)
  Future<void> toggleTheme() async {
    if (_themeMode == AppThemeMode.dark) {
      _themeMode = AppThemeMode.light;
    } else {
      _themeMode = AppThemeMode.dark;
    }
    await _saveTheme();
    notifyListeners();
  }

  /// 현재 테마 가져오기
  ThemeMode get flutterThemeMode {
    switch (_themeMode) {
      case AppThemeMode.system:
        return ThemeMode.system;
      case AppThemeMode.light:
        return ThemeMode.light;
      case AppThemeMode.dark:
        return ThemeMode.dark;
    }
  }

  /// 테마 데이터 가져오기
  ThemeData getThemeData(bool isDark) {
    return isDark ? _darkTheme : _lightTheme;
  }

  /// 다크 테마 — Apple Music 스타일
  ThemeData get _darkTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary:    Color(0xFFFF2D55),   // Apple Music 레드
      secondary:  Color(0xFF0A84FF),   // iOS 블루
      surface:    Color(0xFF1C1C1E),   // Elevated surface
      onPrimary:  Colors.white,
      onSecondary: Colors.white,
      onSurface:  Colors.white,
    ),
    scaffoldBackgroundColor: Colors.black,
    cardTheme: CardThemeData(
      color: const Color(0xFF1C1C1E),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.black,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
      iconTheme: IconThemeData(color: Colors.white),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.transparent,
      selectedItemColor: Color(0xFFFF2D55),
      unselectedItemColor: Color(0x4DEBEBF5),
      elevation: 0,
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0x14FFFFFF),
      thickness: 0.5,
      space: 0,
    ),
    listTileTheme: const ListTileThemeData(
      tileColor: Colors.transparent,
      iconColor: Colors.white,
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: Color(0xFFFF2D55),
      unselectedLabelColor: Color(0x4DEBEBF5),
      indicatorColor: Color(0xFFFF2D55),
      labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w400, fontSize: 13),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: Color(0xFF2C2C2E),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF2C2C2E),
      contentTextStyle: TextStyle(color: Colors.white),
    ),
  );

  /// 라이트 테마
  ThemeData get _lightTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF00D4FF),
      brightness: Brightness.light,
      surface: Colors.white,
      primary: const Color(0xFF00D4FF),
      secondary: const Color(0xFF7B4FFF),
    ),
    scaffoldBackgroundColor: const Color(0xFFF5F5F5),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Colors.black87,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      iconTheme: IconThemeData(color: Colors.black87),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: Color(0xFF00D4FF),
      unselectedItemColor: Colors.black54,
    ),
  );
}
