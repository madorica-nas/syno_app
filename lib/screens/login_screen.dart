import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController(text: 'http://192.168.1.240:5000');
  final _userController = TextEditingController(text: 'madorica');
  final _passController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isLoading = false;
  String? _errorMessage;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
    _loadSavedCredentials();
  }

  /// 저장된 자격증명 불러와 폼 자동 채움
  Future<void> _loadSavedCredentials() async {
    final auth = context.read<AuthService>();

    // 자동 로그인 실패 오류 메시지 가져오기
    final autoError = auth.autoLoginError;
    if (autoError != null) {
      auth.consumeAutoLoginError();
      setState(() => _errorMessage = autoError);
    }

    final creds = await auth.getSavedCredentials();
    if (!mounted) return;

    final savedUrl      = creds['url']      as String?;
    final savedUsername = creds['username'] as String?;
    final savedPassword = creds['password'] as String?;
    final savedRemember = creds['remember_me'] as bool;

    setState(() {
      if (savedUrl      != null) _urlController.text  = savedUrl;
      if (savedUsername != null) _userController.text = savedUsername;
      // 자동 로그인 실패한 경우엔 비밀번호 비워 재입력 유도
      if (savedPassword != null && autoError == null) {
        _passController.text = savedPassword;
      }
      _rememberMe = savedRemember;
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    _userController.dispose();
    _passController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await context.read<AuthService>().login(
          url: _urlController.text.trim(),
          username: _userController.text.trim(),
          password: _passController.text,
          rememberMe: _rememberMe,
        );

    if (mounted) {
      setState(() => _isLoading = false);
      if (!result['success']) {
        setState(() => _errorMessage = result['error']);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 64),

                // 로고
                Center(child: _buildLogo()),
                const SizedBox(height: 52),

                // 로그인 폼
                _buildLoginForm(),

                const SizedBox(height: 32),
                _buildHints(),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Column(
      children: [
        // Apple Music 스타일 아이콘
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFF2D55), Color(0xFFBF5AF2)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF2D55).withOpacity(0.45),
                blurRadius: 28,
                spreadRadius: 2,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(Icons.library_music_rounded, color: Colors.white, size: 48),
        ),
        const SizedBox(height: 20),
        const Text(
          'SynoApp',
          style: TextStyle(
            color: Colors.white,
            fontSize: 34,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          '시놀로지 NAS 전용 통합 앱',
          style: TextStyle(color: Color(0x99EBEBF5), fontSize: 15),
        ),
      ],
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // NAS 주소
          _buildTextField(
            controller: _urlController,
            hint: 'NAS 주소 (http://192.168.1.x:5000)',
            icon: Icons.dns_rounded,
            keyboardType: TextInputType.url,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'NAS 주소를 입력해주세요';
              if (!v.startsWith('http')) return 'http:// 로 시작해야 합니다';
              return null;
            },
          ),
          const SizedBox(height: 10),

          // 아이디
          _buildTextField(
            controller: _userController,
            hint: '아이디',
            icon: Icons.person_rounded,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? '아이디를 입력해주세요' : null,
          ),
          const SizedBox(height: 10),

          // 비밀번호
          _buildTextField(
            controller: _passController,
            hint: '비밀번호',
            icon: Icons.lock_rounded,
            obscure: _obscurePassword,
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                color: const Color(0x4DEBEBF5),
                size: 20,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
            validator: (v) =>
                (v == null || v.isEmpty) ? '비밀번호를 입력해주세요' : null,
          ),
          const SizedBox(height: 16),

          // 로그인 유지 (iOS Switch 스타일)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_open_rounded, color: Color(0x99EBEBF5), size: 20),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    '로그인 유지',
                    style: TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ),
                Switch(
                  value: _rememberMe,
                  onChanged: (v) => setState(() => _rememberMe = v),
                  activeColor: const Color(0xFFFF2D55),
                  trackColor: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.selected)
                          ? const Color(0xFFFF2D55).withOpacity(0.4)
                          : const Color(0xFF3A3A3C)),
                  thumbColor: WidgetStateProperty.all(Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 에러 메시지
          if (_errorMessage != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12, left: 4),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: Color(0xFFFF2D55), size: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Color(0xFFFF2D55), fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 연결하기 버튼
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _login,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF2D55),
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFF3A3A3C),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      '연결하기',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(color: Color(0x99EBEBF5), fontSize: 13, fontWeight: FontWeight.w500),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0x4DEBEBF5), fontSize: 16),
        prefixIcon: Icon(icon, color: const Color(0x4DEBEBF5), size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: const Color(0xFF1C1C1E),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFF2D55), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFF2D55), width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFF2D55), width: 1.5),
        ),
        errorStyle: const TextStyle(color: Color(0xFFFF2D55)),
        contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      ),
    );
  }

  Widget _buildHints() {
    return const Text(
      'DSM 제어판 › 네트워크 › QuickConnect 에서 접속 주소를 확인하세요',
      textAlign: TextAlign.center,
      style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 12, height: 1.6),
    );
  }
}
