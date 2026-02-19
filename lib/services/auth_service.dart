import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService extends ChangeNotifier {
  bool _isLoggedIn = false;
  bool _isLoading = true;
  String? _sid;
  String? _baseUrl;
  String? _username;
  String? _nasName;

  /// 자동 로그인 실패 시 LoginScreen에 전달할 오류 메시지
  String? _autoLoginError;

  bool get isLoggedIn => _isLoggedIn;
  bool get isLoading => _isLoading;
  String? get sid => _sid;
  String? get baseUrl => _baseUrl;
  String? get username => _username;
  String? get nasName => _nasName;
  String? get autoLoginError => _autoLoginError;

  /// 자동 로그인 오류 메시지 소비 (읽은 후 초기화)
  void consumeAutoLoginError() {
    _autoLoginError = null;
  }

  void setLoadingFalse() {
    _isLoading = false;
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────────
  // 앱 시작 시: 저장된 세션/자격증명 복원
  // ─────────────────────────────────────────────────────────
  Future<void> checkSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl   = prefs.getString('nas_url');
      final savedSid   = prefs.getString('sid');
      final savedUser  = prefs.getString('username');
      final savedName  = prefs.getString('nas_name');
      final savedPass  = prefs.getString('password');
      final rememberMe = prefs.getBool('remember_me') ?? false;

      if (savedUrl == null) return; // 저장된 정보 없음

      // 1) 저장된 SID가 아직 유효한지 확인
      if (savedSid != null) {
        final valid = await _validateSession(savedUrl, savedSid);
        if (valid) {
          _baseUrl  = savedUrl;
          _sid      = savedSid;
          _username = savedUser;
          _nasName  = savedName;
          _isLoggedIn = true;
          return;
        }
      }

      // 2) SID 만료 + 로그인 유지 체크됨 → 저장된 비밀번호로 자동 재로그인
      if (rememberMe && savedPass != null && savedUser != null) {
        final result = await login(
          url: savedUrl,
          username: savedUser,
          password: savedPass,
          rememberMe: true,
        );
        if (!result['success']) {
          _autoLoginError = '자동 로그인에 실패했습니다. 비밀번호를 다시 입력해주세요.';
        }
        // 성공 여부와 무관하게 login() 내부에서 notifyListeners() 호출됨
        return;
      }
    } catch (e) {
      debugPrint('세션 복원 실패: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ─────────────────────────────────────────────────────────
  // 저장된 자격증명 읽기 (LoginScreen 폼 자동 채움용)
  // ─────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> getSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'url':         prefs.getString('nas_url'),
      'username':    prefs.getString('username'),
      'password':    prefs.getString('password'),
      'remember_me': prefs.getBool('remember_me') ?? false,
    };
  }

  // ─────────────────────────────────────────────────────────
  // SID 유효성 검사
  // ─────────────────────────────────────────────────────────
  Future<bool> _validateSession(String url, String sid) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$url/webapi/auth.cgi?api=SYNO.API.Auth&version=3&method=check&_sid=$sid',
        ),
      ).timeout(const Duration(seconds: 5));
      final data = json.decode(response.body);
      return data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  // ─────────────────────────────────────────────────────────
  // 로그인
  // ─────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> login({
    required String url,
    required String username,
    required String password,
    bool rememberMe = true,
  }) async {
    try {
      final cleanUrl = url.trimRight().replaceAll(RegExp(r'/+$'), '');

      final response = await http.get(
        Uri.parse(
          '$cleanUrl/webapi/auth.cgi'
          '?api=SYNO.API.Auth'
          '&version=6'
          '&method=login'
          '&account=${Uri.encodeComponent(username)}'
          '&passwd=${Uri.encodeComponent(password)}'
          '&session=SynoApp'
          '&format=sid',
        ),
      ).timeout(const Duration(seconds: 15));

      final data = json.decode(response.body);

      if (data['success'] == true) {
        _sid      = data['data']['sid'];
        _baseUrl  = cleanUrl;
        _username = username;
        _isLoggedIn = true;

        await _fetchNasInfo();

        final prefs = await SharedPreferences.getInstance();
        if (rememberMe) {
          // 로그인 유지 체크: URL·아이디·비밀번호·SID 모두 저장
          await prefs.setString('nas_url',    cleanUrl);
          await prefs.setString('sid',        _sid!);
          await prefs.setString('username',   username);
          await prefs.setString('password',   password);
          await prefs.setBool  ('remember_me', true);
          if (_nasName != null) {
            await prefs.setString('nas_name', _nasName!);
          }
        } else {
          // 체크 해제: 비밀번호·remember_me 삭제, SID만 유지
          await prefs.remove('password');
          await prefs.remove('remember_me');
          await prefs.setString('nas_url',  cleanUrl);
          await prefs.setString('sid',      _sid!);
          await prefs.setString('username', username);
        }

        notifyListeners();
        return {'success': true};
      } else {
        final errorCode = data['error']?['code'];
        return {'success': false, 'error': _getErrorMessage(errorCode)};
      }
    } on Exception catch (e) {
      return {'success': false, 'error': '연결 실패: 주소와 포트를 확인해주세요.\n$e'};
    }
  }

  // NAS 모델명 가져오기
  Future<void> _fetchNasInfo() async {
    try {
      final response = await http.get(
        Uri.parse(
          '$_baseUrl/webapi/entry.cgi'
          '?api=SYNO.Core.System'
          '&version=3'
          '&method=info'
          '&_sid=$_sid',
        ),
      ).timeout(const Duration(seconds: 10));
      final data = json.decode(response.body);
      if (data['success'] == true) {
        _nasName = data['data']['model'] ?? 'Synology NAS';
      }
    } catch (_) {}
  }

  // ─────────────────────────────────────────────────────────
  // 로그아웃 (저장된 자격증명 포함 전체 삭제)
  // ─────────────────────────────────────────────────────────
  Future<void> logout() async {
    try {
      if (_baseUrl != null && _sid != null) {
        await http.get(
          Uri.parse(
            '$_baseUrl/webapi/auth.cgi?api=SYNO.API.Auth&version=6&method=logout&_sid=$_sid',
          ),
        ).timeout(const Duration(seconds: 5));
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    _isLoggedIn = false;
    _sid        = null;
    _baseUrl    = null;
    _username   = null;
    _nasName    = null;
    _autoLoginError = null;
    notifyListeners();
  }

  String _getErrorMessage(dynamic code) {
    switch (code) {
      case 400: return '계정 또는 비밀번호가 잘못되었습니다.';
      case 401: return '계정이 비활성화되었습니다.';
      case 402: return '계정 권한이 없습니다.';
      case 403: return '2단계 인증이 필요합니다.';
      case 404: return '2단계 인증 코드가 잘못되었습니다.';
      default:  return '로그인 실패 (오류코드: $code)';
    }
  }
}
