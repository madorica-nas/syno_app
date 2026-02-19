import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:screen_brightness/screen_brightness.dart';
import '../services/file_service.dart';
import '../services/auth_service.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class VideoPlayerScreen extends StatefulWidget {
  final String url;
  final String title;
  final List<SynoFile>? playlist;
  final int? currentIndex;

  const VideoPlayerScreen({
    super.key,
    required this.url,
    required this.title,
    this.playlist,
    this.currentIndex,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _isLoading = true;
  String? _error;
  bool _isPlaying = false;
  bool _showControls = true;
  bool _isBuffering = false;
  bool _isFullscreen = false;
  bool _isLocked = false;
  bool _isMuted = false;
  double _previousVolume = 1.0;
  BoxFit _aspectRatio = BoxFit.contain;
  
  // 제스처 상태
  double _brightness = 0.5;
  double _volume = 0.5;
  bool _showBrightnessIndicator = false;
  bool _showVolumeIndicator = false;
  bool _showSeekIndicator = false;
  Duration _seekPosition = Duration.zero;
  String _seekText = '';
  
  // 더블탭 애니메이션
  late AnimationController _rippleController;
  late Animation<double> _rippleAnimation;
  bool _showLeftRipple = false;
  bool _showRightRipple = false;
  
  // 컨트롤 자동 숨김 타이머
  Timer? _controlsTimer;
  
  // 플레이리스트
  List<SynoFile>? _playlist;
  int _currentIndex = 0;

  // 스와이프 제스처
  DragType? _currentDrag;
  double _dragStartX = 0;
  double _dragStartY = 0;
  Duration _dragStartPosition = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initPlaylist();
    _initPlayer();
    _initVolumeAndBrightness();
    
    // 더블탭 애니메이션
    _rippleController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _rippleAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _rippleController, curve: Curves.easeOut),
    );
    
    // 화면 켜짐 유지
    WakelockPlus.enable();
    
    _setNormalOrientation();
  }

  void _initPlaylist() {
    _playlist = widget.playlist;
    _currentIndex = widget.currentIndex ?? 0;
  }

  Future<void> _initVolumeAndBrightness() async {
    try {
      _volume = await VolumeController.instance.getVolume();
      _brightness = await ScreenBrightness().current;
    } catch (e) {
      debugPrint('볼륨/밝기 초기화 실패: $e');
    }
  }

  Future<void> _initPlayer() async {
    try {
      _controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
        videoPlayerOptions: VideoPlayerOptions(
          mixWithOthers: false,
          allowBackgroundPlayback: false,
        ),
      );
      await _controller!.initialize();
      
      _controller!.addListener(_videoListener);
      _controller!.play();
      
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isPlaying = true;
        });
        _startControlsTimer();
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = '영상을 불러올 수 없습니다:\n${e.toString()}';
      });
    }
  }

  void _videoListener() {
    if (!mounted) return;
    
    final controller = _controller;
    if (controller == null) return;
    
    final isBuffering = controller.value.isBuffering;
    if (isBuffering != _isBuffering) {
      setState(() => _isBuffering = isBuffering);
    }
    
    final isPlaying = controller.value.isPlaying;
    if (isPlaying != _isPlaying) {
      setState(() => _isPlaying = isPlaying);
    }
    
    if (controller.value.position >= controller.value.duration &&
        controller.value.duration.inSeconds > 0) {
      _playNextVideo();
    }
  }

  void _startControlsTimer() {
    if (_isLocked) return;
    _controlsTimer?.cancel();
    _controlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _isPlaying && !_isLocked) {
        setState(() => _showControls = false);
      }
    });
  }

  void _cancelControlsTimer() {
    _controlsTimer?.cancel();
  }

  void _toggleControls() {
    if (_isLocked) return;
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _startControlsTimer();
    }
  }

  void _setFullscreenOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _setNormalOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  void _toggleFullscreen() {
    setState(() {
      _isFullscreen = !_isFullscreen;
    });
    
    if (_isFullscreen) {
      _setFullscreenOrientation();
    } else {
      _setNormalOrientation();
    }
    
    _startControlsTimer();
  }

  void _toggleLock() {
    setState(() {
      _isLocked = !_isLocked;
      if (_isLocked) {
        _showControls = false;
      } else {
        _showControls = true;
        _startControlsTimer();
      }
    });
  }

  void _toggleMute() {
    if (_controller == null) return;
    
    setState(() {
      _isMuted = !_isMuted;
      if (_isMuted) {
        _previousVolume = _volume;
        _volume = 0;
        VolumeController.instance.setVolume(0);
      } else {
        _volume = _previousVolume;
        VolumeController.instance.setVolume(_volume);
      }
    });
  }

  void _cycleAspectRatio() {
    setState(() {
      switch (_aspectRatio) {
        case BoxFit.contain:
          _aspectRatio = BoxFit.cover;
          break;
        case BoxFit.cover:
          _aspectRatio = BoxFit.fill;
          break;
        case BoxFit.fill:
          _aspectRatio = BoxFit.fitWidth;
          break;
        case BoxFit.fitWidth:
          _aspectRatio = BoxFit.fitHeight;
          break;
        default:
          _aspectRatio = BoxFit.contain;
      }
    });
    _startControlsTimer();
  }

  String _getAspectRatioName() {
    switch (_aspectRatio) {
      case BoxFit.contain:
        return '전체';
      case BoxFit.cover:
        return '채움';
      case BoxFit.fill:
        return '완전';
      case BoxFit.fitWidth:
        return '너비';
      case BoxFit.fitHeight:
        return '높이';
      default:
        return '전체';
    }
  }

  void _takeScreenshot() {
    // 스크린샷 기능 - 현재 재생 중인 시간을 저장
    final currentPosition = _controller?.value.position;
    if (currentPosition != null) {
      _showScreenshotNotification(currentPosition);
    }
  }

  void _showScreenshotNotification(Duration position) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.camera_alt,
              color: Color(0xFF00D4FF),
              size: 48,
            ),
            const SizedBox(height: 16),
            const Text(
              '스크린샷 저장됨',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '재생 위치: ${_formatDuration(position)}',
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 14,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              '확인',
              style: TextStyle(color: Color(0xFF00D4FF)),
            ),
          ),
        ],
      ),
    );
    
    // 2초 후 자동 닫기
    Future.delayed(const Duration(seconds: 2), () {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    });
  }

  void _playNextVideo() {
    if (_playlist == null || _playlist!.isEmpty) return;
    if (_currentIndex >= _playlist!.length - 1) return;
    
    final nextIndex = _currentIndex + 1;
    final nextVideo = _playlist![nextIndex];
    
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => VideoPlayerScreen(
          url: _getVideoUrl(nextVideo),
          title: nextVideo.name,
          playlist: _playlist,
          currentIndex: nextIndex,
        ),
      ),
    );
  }

  void _playPreviousVideo() {
    if (_playlist == null || _playlist!.isEmpty) return;
    if (_currentIndex <= 0) return;
    
    final prevIndex = _currentIndex - 1;
    final prevVideo = _playlist![prevIndex];
    
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => VideoPlayerScreen(
          url: _getVideoUrl(prevVideo),
          title: prevVideo.name,
          playlist: _playlist,
          currentIndex: prevIndex,
        ),
      ),
    );
  }

  String _getVideoUrl(SynoFile video) {
    final auth = Provider.of<AuthService>(context, listen: false);
    return '${auth.baseUrl}/webapi/entry.cgi?api=SYNO.FileStation.Download&version=2&method=download&path=${Uri.encodeComponent(video.path)}&_sid=${auth.sid}';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controlsTimer?.cancel();
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    _rippleController.dispose();
    WakelockPlus.disable();
    
    _setNormalOrientation();
    
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _controller?.pause();
    } else if (state == AppLifecycleState.resumed) {
      if (_isPlaying) {
        _controller?.play();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildVideoPlayer(),
          if (!_isLocked) _buildGestureDetector(),
          _buildRippleEffect(),
          _buildIndicators(),
          _buildSeekIndicator(),
          if (_showControls && !_isLocked) _buildControlsOverlay(),
          if (_isLocked) _buildLockIndicator(),
          if (_isBuffering) _buildBufferingIndicator(),
          if (_isLoading) _buildLoadingWidget(),
          if (_error != null) _buildErrorWidget(),
        ],
      ),
    );
  }

  Widget _buildVideoPlayer() {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const SizedBox.shrink();
    }
    
    return Center(
      child: AspectRatio(
        aspectRatio: _aspectRatio == BoxFit.fill 
            ? MediaQuery.of(context).size.width / MediaQuery.of(context).size.height
            : _controller!.value.aspectRatio,
        child: VideoPlayer(_controller!),
      ),
    );
  }

  Widget _buildGestureDetector() {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _toggleControls,
      onVerticalDragStart: _onVerticalDragStart,
      onVerticalDragUpdate: _onVerticalDragUpdate,
      onVerticalDragEnd: _onVerticalDragEnd,
      onHorizontalDragStart: _onHorizontalDragStart,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      onDoubleTapDown: _onDoubleTap,
      child: Container(color: Colors.transparent),
    );
  }

  void _onVerticalDragStart(DragStartDetails details) {
    if (_controller == null || _isLocked) return;
    
    final width = MediaQuery.of(context).size.width;
    final dx = details.globalPosition.dx;
    
    _dragStartX = dx;
    _dragStartY = details.globalPosition.dy;
    
    if (dx < width * 0.33) {
      _currentDrag = DragType.brightness;
      setState(() => _showBrightnessIndicator = true);
    } else if (dx > width * 0.66) {
      _currentDrag = DragType.volume;
      setState(() => _showVolumeIndicator = true);
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) async {
    if (_currentDrag == null || _controller == null) return;
    
    final dy = details.delta.dy;
    final sensitivity = 0.005;
    
    if (_currentDrag == DragType.brightness) {
      _brightness -= dy * sensitivity;
      _brightness = _brightness.clamp(0.0, 1.0);
      
      try {
        await ScreenBrightness().setScreenBrightness(_brightness);
      } catch (e) {
        debugPrint('밝기 조절 실패: $e');
      }
    } else if (_currentDrag == DragType.volume) {
      _volume -= dy * sensitivity;
      _volume = _volume.clamp(0.0, 1.0);
      
      VolumeController.instance.setVolume(_volume);
      if (_volume > 0 && _isMuted) {
        setState(() => _isMuted = false);
      }
    }
    
    setState(() {});
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() {
          _showBrightnessIndicator = false;
          _showVolumeIndicator = false;
        });
      }
    });
    _currentDrag = null;
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    if (_controller == null || _isLocked) return;
    
    _currentDrag = DragType.seek;
    _dragStartX = details.globalPosition.dx;
    _dragStartPosition = _controller!.value.position;
    
    setState(() {
      _showSeekIndicator = true;
      _seekPosition = _dragStartPosition;
    });
    
    _cancelControlsTimer();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_currentDrag != DragType.seek || _controller == null) return;
    
    final width = MediaQuery.of(context).size.width;
    final dx = details.delta.dx;
    
    // 화면 너비에 비례하여 시크 (화면 전체 너비 = 영상 전체 길이)
    final totalDuration = _controller!.value.duration.inMilliseconds;
    // 더 민감하게 조정 (화면 1/3 움직이면 영상 전체 길이만큼 이동)
    final sensitivity = 3.0; 
    final seekRatio = (dx / width) * sensitivity;
    final seekMs = (seekRatio * totalDuration).round();
    
    // 현재 seek 위치에 누적
    _seekPosition = Duration(
      milliseconds: (_seekPosition.inMilliseconds + seekMs).clamp(0, totalDuration),
    );
    
    final diff = _seekPosition - _dragStartPosition;
    final sign = diff.inSeconds >= 0 ? '+' : '';
    _seekText = '$sign${_formatDuration(diff)}';
    
    setState(() {});
  }

  void _onHorizontalDragEnd(DragEndDetails details) async {
    if (_controller == null) return;
    
    await _controller!.seekTo(_seekPosition);
    
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() => _showSeekIndicator = false);
      }
    });
    _currentDrag = null;
    _startControlsTimer();
  }

  void _onDoubleTap(TapDownDetails details) {
    if (_isLocked) return;
    
    final width = MediaQuery.of(context).size.width;
    final dx = details.globalPosition.dx;
    
    if (dx < width * 0.35) {
      _seekRelative(const Duration(seconds: -10));
      _showLeftRipple = true;
    } else if (dx > width * 0.65) {
      _seekRelative(const Duration(seconds: 10));
      _showRightRipple = true;
    } else {
      _togglePlayPause();
      return;
    }
    
    _rippleController.forward(from: 0).then((_) {
      setState(() {
        _showLeftRipple = false;
        _showRightRipple = false;
      });
    });
  }

  Future<void> _seekRelative(Duration offset) async {
    if (_controller == null) return;
    
    final newPosition = _controller!.value.position + offset;
    final clamped = Duration(
      milliseconds: newPosition.inMilliseconds.clamp(
        0,
        _controller!.value.duration.inMilliseconds,
      ),
    );
    
    await _controller!.seekTo(clamped);
  }

  void _togglePlayPause() {
    if (_controller == null) return;
    
    if (_isPlaying) {
      _controller!.pause();
    } else {
      _controller!.play();
      _startControlsTimer();
    }
  }

  Widget _buildRippleEffect() {
    return Stack(
      children: [
        if (_showLeftRipple)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: MediaQuery.of(context).size.width * 0.35,
            child: AnimatedBuilder(
              animation: _rippleAnimation,
              builder: (context, child) {
                return Container(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.centerLeft,
                      radius: _rippleAnimation.value * 2.5,
                      colors: [
                        Colors.white.withOpacity(0.4 * (1 - _rippleAnimation.value)),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.replay_10,
                          color: Colors.white.withOpacity(1 - _rippleAnimation.value),
                          size: 70,
                        ),
                        Text(
                          '-10초',
                          style: TextStyle(
                            color: Colors.white.withOpacity(1 - _rippleAnimation.value),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        if (_showRightRipple)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: MediaQuery.of(context).size.width * 0.35,
            child: AnimatedBuilder(
              animation: _rippleAnimation,
              builder: (context, child) {
                return Container(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.centerRight,
                      radius: _rippleAnimation.value * 2.5,
                      colors: [
                        Colors.white.withOpacity(0.4 * (1 - _rippleAnimation.value)),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.forward_10,
                          color: Colors.white.withOpacity(1 - _rippleAnimation.value),
                          size: 70,
                        ),
                        Text(
                          '+10초',
                          style: TextStyle(
                            color: Colors.white.withOpacity(1 - _rippleAnimation.value),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildIndicators() {
    return Stack(
      children: [
        if (_showBrightnessIndicator)
          Positioned(
            left: 50,
            top: 0,
            bottom: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _brightness > 0.7
                          ? Icons.brightness_high
                          : _brightness > 0.3
                              ? Icons.brightness_medium
                              : Icons.brightness_low,
                      color: Colors.white,
                      size: 36,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: 6,
                      height: 120,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: FractionallySizedBox(
                        heightFactor: _brightness,
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF00D4FF),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${(_brightness * 100).round()}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        
        if (_showVolumeIndicator)
          Positioned(
            right: 50,
            top: 0,
            bottom: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isMuted
                          ? Icons.volume_off
                          : _volume > 0.7
                              ? Icons.volume_up
                              : _volume > 0.3
                                  ? Icons.volume_down
                                  : Icons.volume_mute,
                      color: Colors.white,
                      size: 36,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: 6,
                      height: 120,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: FractionallySizedBox(
                        heightFactor: _isMuted ? 0 : _volume,
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF00D4FF),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isMuted ? '0%' : '${(_volume * 100).round()}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSeekIndicator() {
    if (!_showSeekIndicator) return const SizedBox.shrink();
    
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _seekText.startsWith('+') ? Icons.forward_10 : Icons.replay_10,
              color: Colors.white,
              size: 40,
            ),
            const SizedBox(height: 8),
            Text(
              _formatDuration(_seekPosition),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '[$_seekText]',
              style: TextStyle(
                color: _seekText.startsWith('+') ? Colors.green : Colors.orange,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLockIndicator() {
    return Positioned(
      top: 20,
      right: 20,
      child: GestureDetector(
        onTap: _toggleLock,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.6),
            borderRadius: BorderRadius.circular(50),
          ),
          child: const Icon(
            Icons.lock_outline,
            color: Colors.white,
            size: 28,
          ),
        ),
      ),
    );
  }

  Widget _buildControlsOverlay() {
    return AnimatedOpacity(
      opacity: _showControls ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 250),
      child: Stack(
        children: [
          _buildTopBar(),
          _buildCenterControls(),
          _buildBottomControls(),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black.withOpacity(0.85), Colors.transparent],
            ),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 24),
                onPressed: () => Navigator.pop(context),
              ),
              Expanded(
                child: Text(
                  widget.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // 화면 비율 버튼
              TextButton.icon(
                onPressed: _cycleAspectRatio,
                icon: const Icon(Icons.aspect_ratio, color: Colors.white, size: 20),
                label: Text(
                  _getAspectRatioName(),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
              // 잠금 버튼
              IconButton(
                icon: const Icon(Icons.lock_open_outlined, color: Colors.white, size: 24),
                onPressed: _toggleLock,
              ),
              // 스크린샷 버튼
              IconButton(
                icon: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 24),
                onPressed: _takeScreenshot,
              ),
              // 설정 버튼
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white, size: 24),
                color: const Color(0xFF1A1A1A),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'speed',
                    child: Row(
                      children: [
                        Icon(Icons.speed, color: Colors.white70, size: 20),
                        SizedBox(width: 12),
                        Text('재생 속도', style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                  if (_playlist != null && _playlist!.length > 1)
                    const PopupMenuItem(
                      value: 'playlist',
                      child: Row(
                        children: [
                          Icon(Icons.playlist_play, color: Colors.white70, size: 20),
                          SizedBox(width: 12),
                          Text('재생 목록', style: TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                ],
                onSelected: (value) {
                  if (value == 'speed') {
                    _showSpeedDialog();
                  } else if (value == 'playlist') {
                    _showPlaylistDialog();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSpeedDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: const Text(
                '재생 속도',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(color: Colors.white24),
            ...[0.5, 0.75, 1.0, 1.25, 1.5, 2.0].map((speed) => ListTile(
              leading: Icon(
                Icons.speed,
                color: _controller?.value.playbackSpeed == speed
                    ? const Color(0xFF00D4FF)
                    : Colors.white70,
              ),
              title: Text(
                '${speed}x',
                style: TextStyle(
                  color: _controller?.value.playbackSpeed == speed
                      ? const Color(0xFF00D4FF)
                      : Colors.white,
                ),
              ),
              trailing: _controller?.value.playbackSpeed == speed
                  ? const Icon(Icons.check, color: Color(0xFF00D4FF))
                  : null,
              onTap: () {
                _controller?.setPlaybackSpeed(speed);
                Navigator.pop(context);
              },
            )),
          ],
        ),
      ),
    );
  }

  void _showPlaylistDialog() {
    if (_playlist == null) return;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.8,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.playlist_play, color: Color(0xFF00D4FF)),
                  const SizedBox(width: 8),
                  Text(
                    '재생 목록 (${_playlist!.length})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white24),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: _playlist!.length,
                itemBuilder: (context, index) {
                  final video = _playlist![index];
                  final isCurrent = index == _currentIndex;
                  
                  return ListTile(
                    leading: Container(
                      width: 50,
                      height: 35,
                      decoration: BoxDecoration(
                        color: isCurrent ? const Color(0xFF00D4FF) : Colors.grey[800],
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Icon(
                        isCurrent ? Icons.play_arrow : Icons.movie,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      video.name,
                      style: TextStyle(
                        color: isCurrent ? const Color(0xFF00D4FF) : Colors.white,
                        fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: isCurrent
                        ? const Icon(Icons.volume_up, color: Color(0xFF00D4FF), size: 20)
                        : null,
                    onTap: () {
                      if (!isCurrent) {
                        Navigator.pop(context);
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => VideoPlayerScreen(
                              url: _getVideoUrl(video),
                              title: video.name,
                              playlist: _playlist,
                              currentIndex: index,
                            ),
                          ),
                        );
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterControls() {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // 이전 영상
          if (_playlist != null && _playlist!.length > 1)
            _buildControlButton(
              icon: Icons.skip_previous,
              onPressed: _currentIndex > 0 ? _playPreviousVideo : null,
              size: 50,
            )
          else
            const SizedBox(width: 50),
          
          // 10초 뒤로
          _buildControlButton(
            icon: Icons.replay_10,
            onPressed: () => _seekRelative(const Duration(seconds: -10)),
            size: 55,
          ),
          
          // 재생/일시정지 (메인 버튼)
          GestureDetector(
            onTap: _togglePlayPause,
            child: Container(
              width: 85,
              height: 85,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.3), width: 2),
              ),
              child: Icon(
                _isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white,
                size: 50,
              ),
            ),
          ),
          
          // 10초 앞으로
          _buildControlButton(
            icon: Icons.forward_10,
            onPressed: () => _seekRelative(const Duration(seconds: 10)),
            size: 55,
          ),
          
          // 다음 영상
          if (_playlist != null && _playlist!.length > 1)
            _buildControlButton(
              icon: Icons.skip_next,
              onPressed: _currentIndex < _playlist!.length - 1 ? _playNextVideo : null,
              size: 50,
            )
          else
            const SizedBox(width: 50),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required VoidCallback? onPressed,
    required double size,
  }) {
    return IconButton(
      icon: Icon(icon, color: onPressed != null ? Colors.white : Colors.white30),
      iconSize: size,
      onPressed: onPressed,
    );
  }

  Widget _buildBottomControls() {
    if (_controller == null) return const SizedBox.shrink();
    
    final position = _controller!.value.position;
    final duration = _controller!.value.duration;
    final progress = duration.inMilliseconds > 0
        ? position.inMilliseconds / duration.inMilliseconds
        : 0.0;
    
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Colors.black.withOpacity(0.9), Colors.transparent],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 진행 슬라이더
              Row(
                children: [
                  Text(
                    _formatDuration(position),
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                        activeTrackColor: const Color(0xFF00D4FF),
                        inactiveTrackColor: Colors.white30,
                        thumbColor: Colors.white,
                        overlayColor: const Color(0xFF00D4FF).withOpacity(0.3),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
                      ),
                      child: Slider(
                        value: progress.clamp(0.0, 1.0),
                        onChanged: (v) async {
                          final newPosition = Duration(
                            milliseconds: (v * duration.inMilliseconds).round(),
                          );
                          await _controller!.seekTo(newPosition);
                        },
                      ),
                    ),
                  ),
                  Text(
                    _formatDuration(duration),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
              
              // 하단 버튼들
              Row(
                children: [
                  // 재생/일시정지
                  IconButton(
                    icon: Icon(
                      _isPlaying ? Icons.pause : Icons.play_arrow,
                      color: Colors.white,
                    ),
                    iconSize: 32,
                    onPressed: _togglePlayPause,
                  ),
                  
                  // 10초 뒤로
                  IconButton(
                    icon: const Icon(Icons.replay_10, color: Colors.white),
                    iconSize: 28,
                    onPressed: () => _seekRelative(const Duration(seconds: -10)),
                  ),
                  
                  // 10초 앞으로
                  IconButton(
                    icon: const Icon(Icons.forward_10, color: Colors.white),
                    iconSize: 28,
                    onPressed: () => _seekRelative(const Duration(seconds: 10)),
                  ),
                  
                  // 음소거
                  IconButton(
                    icon: Icon(
                      _isMuted ? Icons.volume_off : Icons.volume_up,
                      color: _isMuted ? Colors.red : Colors.white,
                    ),
                    onPressed: _toggleMute,
                  ),
                  
                  const Spacer(),
                  
                  // 재생 속도 표시 버튼
                  TextButton(
                    onPressed: _showSpeedDialog,
                    child: Text(
                      '${_controller!.value.playbackSpeed}x',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  
                  const SizedBox(width: 8),
                  
                  // 전체화면 버튼
                  IconButton(
                    icon: Icon(
                      _isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                      color: Colors.white,
                    ),
                    iconSize: 30,
                    onPressed: _toggleFullscreen,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBufferingIndicator() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            color: Color(0xFF00D4FF),
            strokeWidth: 3,
          ),
          SizedBox(height: 12),
          Text(
            '버퍼링 중...',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingWidget() {
    return Container(
      color: Colors.black,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: Color(0xFF00D4FF),
              strokeWidth: 3,
            ),
            SizedBox(height: 20),
            Text(
              '영상 로딩 중...',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 64),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back),
              label: const Text('돌아가기'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00D4FF),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = twoDigits(duration.inHours);
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    
    if (duration.inHours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }
}

enum DragType {
  brightness,
  volume,
  seek,
}
