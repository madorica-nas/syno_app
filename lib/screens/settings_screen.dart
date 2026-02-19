import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/theme_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = context.watch<ThemeService>();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          '설정',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        iconTheme: const IconThemeData(color: Color(0xFFFF2D55)),
      ),
      body: ListView(
        children: [
          _buildSectionHeader('테마'),
          _buildThemeSelector(themeService),
          const Divider(color: Color(0x14FFFFFF), height: 1, indent: 16),
          _buildSectionHeader('재생'),
          ListTile(
            tileColor: Colors.transparent,
            leading: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFFF2D55).withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.equalizer, color: Color(0xFFFF2D55), size: 20),
            ),
            title: const Text('이퀄라이저', style: TextStyle(color: Colors.white)),
            subtitle: const Text('음질 조절', style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 12)),
            trailing: const Icon(Icons.chevron_right_rounded, color: Color(0x4DEBEBF5)),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EqualizerScreen())),
          ),
          const Divider(color: Color(0x14FFFFFF), height: 1, indent: 16),
          _buildSectionHeader('앱 정보'),
          ListTile(
            tileColor: Colors.transparent,
            leading: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF0A84FF).withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.info_outline, color: Color(0xFF0A84FF), size: 20),
            ),
            title: const Text('버전', style: TextStyle(color: Colors.white)),
            subtitle: const Text('1.0.0', style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 12)),
          ),
          ListTile(
            tileColor: Colors.transparent,
            leading: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF30D158).withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.code, color: Color(0xFF30D158), size: 20),
            ),
            title: const Text('오픈소스 라이선스', style: TextStyle(color: Colors.white)),
            trailing: const Icon(Icons.chevron_right_rounded, color: Color(0x4DEBEBF5)),
            onTap: () => showLicensePage(context: context, applicationName: 'SynoApp', applicationVersion: '1.0.0'),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13, fontWeight: FontWeight.w600,
          color: Color(0x99EBEBF5), letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildThemeSelector(ThemeService themeService) {
    return Column(
      children: [
        _themeTile(themeService, AppThemeMode.system, '시스템 설정', '기기 설정에 따름', Icons.brightness_auto, const Color(0xFF0A84FF)),
        const Divider(color: Color(0x14FFFFFF), height: 1, indent: 72),
        _themeTile(themeService, AppThemeMode.light, '라이트 모드', '밝은 테마', Icons.brightness_7, const Color(0xFFFFD60A)),
        const Divider(color: Color(0x14FFFFFF), height: 1, indent: 72),
        _themeTile(themeService, AppThemeMode.dark, '다크 모드', '어두운 테마', Icons.brightness_2, const Color(0xFFBF5AF2)),
      ],
    );
  }

  Widget _themeTile(ThemeService themeService, AppThemeMode mode, String title, String subtitle, IconData icon, Color iconColor) {
    final isSelected = themeService.themeMode == mode;
    return ListTile(
      tileColor: Colors.transparent,
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(color: iconColor.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      subtitle: Text(subtitle, style: const TextStyle(color: Color(0x4DEBEBF5), fontSize: 12)),
      trailing: isSelected ? const Icon(Icons.check_rounded, color: Color(0xFFFF2D55), size: 22) : null,
      onTap: () => themeService.setThemeMode(mode),
    );
  }
}

/// 이퀄라이저 화면
class EqualizerScreen extends StatefulWidget {
  const EqualizerScreen({super.key});

  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  final List<double> _bands = [0, 0, 0, 0, 0];
  final List<String> _bandLabels = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];
  bool _enabled = false;
  String _preset = 'Custom';

  final List<Map<String, dynamic>> _presets = [
    {'name': 'Custom', 'values': [0.0, 0.0, 0.0, 0.0, 0.0]},
    {'name': 'Flat', 'values': [0.0, 0.0, 0.0, 0.0, 0.0]},
    {'name': 'Bass Boost', 'values': [6.0, 4.0, 2.0, 0.0, 0.0]},
    {'name': 'Vocal', 'values': [-2.0, 0.0, 4.0, 2.0, 0.0]},
    {'name': 'Treble', 'values': [0.0, 0.0, 0.0, 3.0, 6.0]},
    {'name': 'Pop', 'values': [2.0, 3.0, 1.0, 2.0, 3.0]},
    {'name': 'Rock', 'values': [4.0, 2.0, -2.0, 2.0, 4.0]},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('이퀄라이저', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        iconTheme: const IconThemeData(color: Color(0xFFFF2D55)),
        actions: [
          Switch(
            value: _enabled,
            activeColor: const Color(0xFFFF2D55),
            onChanged: (value) => setState(() => _enabled = value),
          ),
        ],
      ),
      body: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            color: _enabled ? const Color(0xFFFF2D55).withOpacity(0.12) : const Color(0xFF1C1C1E),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _enabled ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: _enabled ? const Color(0xFFFF2D55) : const Color(0x4DEBEBF5),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  _enabled ? '이퀄라이저 활성화' : '이퀄라이저 비활성화',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _enabled ? const Color(0xFFFF2D55) : const Color(0x4DEBEBF5),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<String>(
              value: _preset,
              dropdownColor: const Color(0xFF2C2C2E),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: '프리셋',
                labelStyle: const TextStyle(color: Color(0x99EBEBF5)),
                filled: true,
                fillColor: const Color(0xFF1C1C1E),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0x14FFFFFF))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0x14FFFFFF))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFFF2D55))),
              ),
              items: _presets.map((preset) {
                return DropdownMenuItem<String>(
                  value: preset['name'] as String,
                  child: Text(preset['name'] as String, style: const TextStyle(color: Colors.white)),
                );
              }).toList(),
              onChanged: _enabled ? (value) {
                setState(() {
                  _preset = value!;
                  final preset = _presets.firstWhere((p) => p['name'] == value);
                  final values = preset['values'] as List<double>;
                  for (int i = 0; i < _bands.length; i++) _bands[i] = values[i];
                });
              } : null,
            ),
          ),
          Expanded(
            child: _enabled
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(_bands.length, (index) => _buildBandSlider(index)),
                  )
                : const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.equalizer, size: 64, color: Color(0x26FFFFFF)),
                        SizedBox(height: 16),
                        Text('이퀄라이저를 활성화하세요', style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 16)),
                      ],
                    ),
                  ),
          ),
          if (_enabled)
            Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    for (int i = 0; i < _bands.length; i++) _bands[i] = 0;
                    _preset = 'Custom';
                  });
                },
                icon: const Icon(Icons.refresh_rounded, color: Color(0xFFFF2D55)),
                label: const Text('초기화', style: TextStyle(color: Color(0xFFFF2D55))),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFFF2D55)),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBandSlider(int index) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFFF2D55).withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${_bands[index].toStringAsFixed(1)}dB',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFFF2D55)),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 250,
          child: RotatedBox(
            quarterTurns: -1,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: const Color(0xFFFF2D55),
                inactiveTrackColor: const Color(0x14FFFFFF),
                thumbColor: const Color(0xFFFF2D55),
                overlayColor: const Color(0xFFFF2D55).withOpacity(0.2),
              ),
              child: Slider(
                value: _bands[index],
                min: -12,
                max: 12,
                divisions: 24,
                onChanged: (value) => setState(() {
                  _bands[index] = value;
                  _preset = 'Custom';
                }),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(_bandLabels[index], style: const TextStyle(fontSize: 12, color: Color(0x4DEBEBF5))),
      ],
    );
  }
}
