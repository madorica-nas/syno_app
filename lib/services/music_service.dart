import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'file_service.dart';

class MusicService extends BaseAudioHandler with SeekHandler, ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  List<SynoFile> _playlist = [];
  int _currentIndex = -1;
  bool _shuffled = false;
  int _loopMode = 0;
  String? _baseUrl;
  String? _sid;
  
  bool _isInitialized = false;
  bool _isChangingTrack = false;
  
  StreamSubscription? _playerStateSubscription;
  StreamSubscription? _positionSubscription;
  StreamSubscription? _durationSubscription;
  StreamSubscription? _indexSubscription;

  List<SynoFile> get playlist => _playlist;
  int get currentIndex => _currentIndex;
  bool get shuffled => _shuffled;
  int get loopMode => _loopMode;
  SynoFile? get currentSong =>
      _currentIndex >= 0 && _currentIndex < _playlist.length
          ? _playlist[_currentIndex]
          : null;

  bool get isPlaying => _player.playing;
  Duration get position => _player.position;
  Duration get duration => _player.duration ?? Duration.zero;

  MusicService() {
    _init();
  }

  Future<void> _init() async {
    if (_isInitialized) return;
    _isInitialized = true;
    
    try {
      final session = await AudioSession.instance;
      await session.configure(AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playback,
        avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.allowBluetooth | AVAudioSessionCategoryOptions.allowAirPlay,
        avAudioSessionMode: AVAudioSessionMode.defaultMode,
        androidAudioAttributes: const AndroidAudioAttributes(
          contentType: AndroidAudioContentType.music,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
        androidWillPauseWhenDucked: false,
      ));
    } catch (e) {
      debugPrint('오디오 세션 초기화 실패: $e');
    }
    
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      _broadcastState(state);
      if (state.processingState == ProcessingState.completed) {
        _onSongCompleted();
      }
      notifyListeners();
    });
    
    _positionSubscription = _player.positionStream.listen((position) {
      _broadcastState(_player.playerState);
      notifyListeners();
    });
    
    _durationSubscription = _player.durationStream.listen((duration) {
      notifyListeners();
    });
    
    // 곡이 바뀔 때 MediaItem 업데이트
    _indexSubscription = _player.currentIndexStream.listen((index) {
      if (index != null && index != _currentIndex && index >= 0 && index < _playlist.length) {
        _currentIndex = index;
        _updateMediaItem();
        notifyListeners();
      }
    });
  }

  void _updateMediaItem() {
    if (_currentIndex >= 0 && _currentIndex < _playlist.length) {
      final song = _playlist[_currentIndex];
      mediaItem.add(MediaItem(
        id: song.path,
        album: 'SynoApp',
        title: _cleanTitle(song.name),
        artist: 'Unknown Artist',
        artUri: null,
      ));
    }
  }

  void _broadcastState(PlayerState state) {
    final processingState = _mapProcessingState(state.processingState);
    
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (state.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: processingState,
      playing: state.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: _currentIndex,
    ));
  }

  AudioProcessingState _mapProcessingState(ProcessingState state) {
    switch (state) {
      case ProcessingState.idle:
        return AudioProcessingState.idle;
      case ProcessingState.loading:
        return AudioProcessingState.loading;
      case ProcessingState.buffering:
        return AudioProcessingState.buffering;
      case ProcessingState.ready:
        return AudioProcessingState.ready;
      case ProcessingState.completed:
        return AudioProcessingState.completed;
    }
  }

  void _onSongCompleted() {
    if (_isChangingTrack) return;
    if (_playlist.isEmpty) return;
    
    if (_currentIndex >= _playlist.length - 1 && _loopMode == 0) {
      notifyListeners();
      return;
    }
    
    if (_currentIndex >= _playlist.length - 1 && _loopMode == 1) {
      skipToQueueItem(0);
      return;
    }
    
    if (_loopMode == 2) {
      _player.seek(Duration.zero);
      _player.play();
    }
  }

  String _cleanTitle(String filename) {
    final lastDot = filename.lastIndexOf('.');
    if (lastDot > 0) return filename.substring(0, lastDot);
    return filename;
  }

  Future<void> playPlaylist(
    List<SynoFile> songs,
    int startIndex,
    String baseUrl,
    String sid,
  ) async {
    if (songs.isEmpty) return;
    
    _playlist = songs;
    _baseUrl = baseUrl;
    _sid = sid;
    _currentIndex = startIndex;

    try {
      final sources = songs.map((song) {
        String url = '$baseUrl/webapi/entry.cgi'
            '?api=SYNO.FileStation.Download'
            '&version=2'
            '&method=download'
            '&path=${Uri.encodeComponent(song.path)}'
            '&mode=open'
            '&_sid=$sid';
        
        return AudioSource.uri(
          Uri.parse(url),
          tag: MediaItem(
            id: song.path,
            album: 'SynoApp',
            title: _cleanTitle(song.name),
            artist: 'Unknown Artist',
            artUri: null,
          ),
        );
      }).toList();

      final playlist = ConcatenatingAudioSource(
        useLazyPreparation: false,
        children: sources,
      );
      
      await _player.setAudioSource(playlist, initialIndex: startIndex);
      
      final currentSong = songs[startIndex];
      mediaItem.add(MediaItem(
        id: currentSong.path,
        album: 'SynoApp',
        title: _cleanTitle(currentSong.name),
        artist: 'Unknown Artist',
        artUri: null,
      ));
      
      await _player.play();
      
      notifyListeners();
    } catch (e) {
      debugPrint('플레이리스트 재생 오류: $e');
      rethrow;
    }
  }

  Future<void> playSingle(SynoFile song, String baseUrl, String sid) async {
    await playPlaylist([song], 0, baseUrl, sid);
  }

  @override
  Future<void> play() async {
    try {
      await WakelockPlus.enable();
      await _player.play();
    } catch (e) {
      debugPrint('재생 오류: $e');
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _player.pause();
      await WakelockPlus.disable();
    } catch (e) {
      debugPrint('일시정지 오류: $e');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _player.stop();
      await WakelockPlus.disable();
      await super.stop();
    } catch (e) {
      debugPrint('정지 오류: $e');
    }
  }

  @override
  Future<void> skipToNext() async {
    if (_playlist.isEmpty) return;
    if (_isChangingTrack) return;
    
    _isChangingTrack = true;
    
    try {
      int nextIndex;
      if (_loopMode == 1 && _currentIndex >= _playlist.length - 1) {
        nextIndex = 0;
      } else if (_currentIndex < _playlist.length - 1) {
        nextIndex = _currentIndex + 1;
      } else {
        return;
      }
      
      await _player.seek(Duration.zero, index: nextIndex);
      // _currentIndex는 currentIndexStream listener에서 업데이트됨
      
      notifyListeners();
    } catch (e) {
      debugPrint('다음 곡 오류: $e');
    } finally {
      _isChangingTrack = false;
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_playlist.isEmpty) return;
    if (_isChangingTrack) return;
    
    _isChangingTrack = true;
    
    try {
      if (_player.position.inSeconds > 3) {
        await _player.seek(Duration.zero);
        return;
      }
      
      int prevIndex;
      if (_currentIndex > 0) {
        prevIndex = _currentIndex - 1;
      } else if (_loopMode == 1) {
        prevIndex = _playlist.length - 1;
      } else {
        await _player.seek(Duration.zero);
        return;
      }
      
      await _player.seek(Duration.zero, index: prevIndex);
      // _currentIndex는 currentIndexStream listener에서 업데이트됨
      
      notifyListeners();
    } catch (e) {
      debugPrint('이전 곡 오류: $e');
    } finally {
      _isChangingTrack = false;
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (_playlist.isEmpty) return;
    if (index < 0 || index >= _playlist.length) return;
    if (_isChangingTrack) return;
    
    _isChangingTrack = true;
    
    try {
      await _player.seek(Duration.zero, index: index);
      // _currentIndex는 currentIndexStream listener에서 업데이트됨
      
      notifyListeners();
    } catch (e) {
      debugPrint('트랙 이동 오류: $e');
    } finally {
      _isChangingTrack = false;
    }
  }

  @override
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
    } catch (e) {
      debugPrint('탐색 오류: $e');
    }
  }

  Future<void> cycleLoopMode() async {
    _loopMode = (_loopMode + 1) % 3;
    
    try {
      switch (_loopMode) {
        case 0:
          await _player.setLoopMode(LoopMode.off);
          break;
        case 1:
          await _player.setLoopMode(LoopMode.all);
          break;
        case 2:
          await _player.setLoopMode(LoopMode.one);
          break;
      }
    } catch (e) {
      debugPrint('반복 모드 변경 오류: $e');
    }
    
    notifyListeners();
  }

  Future<void> toggleShuffle() async {
    _shuffled = !_shuffled;
    try {
      await _player.setShuffleModeEnabled(_shuffled);
    } catch (e) {
      debugPrint('셔플 변경 오류: $e');
    }
    notifyListeners();
  }

  static String formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Future<void> dispose() async {
    _playerStateSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _indexSubscription?.cancel();
    await _player.dispose();
    await WakelockPlus.disable();
    super.dispose();
  }
}
