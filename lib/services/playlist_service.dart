import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'file_service.dart';

/// 플레이리스트 모델
class Playlist {
  final String id;
  String name;
  final DateTime createdAt;
  DateTime updatedAt;
  List<PlaylistSong> songs;

  Playlist({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.songs,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'songs': songs.map((s) => s.toJson()).toList(),
  };

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
    id: json['id'] as String,
    name: json['name'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    songs: (json['songs'] as List<dynamic>)
        .map((s) => PlaylistSong.fromJson(s as Map<String, dynamic>))
        .toList(),
  );

  int get songCount => songs.length;
}

/// 플레이리스트 내 곡 정보
class PlaylistSong {
  final String path;
  final String name;
  final String extension;
  final DateTime addedAt;

  PlaylistSong({
    required this.path,
    required this.name,
    required this.extension,
    required this.addedAt,
  });

  Map<String, dynamic> toJson() => {
    'path': path,
    'name': name,
    'extension': extension,
    'addedAt': addedAt.toIso8601String(),
  };

  factory PlaylistSong.fromJson(Map<String, dynamic> json) => PlaylistSong(
    path: json['path'] as String,
    name: json['name'] as String,
    extension: json['extension'] as String,
    addedAt: DateTime.parse(json['addedAt'] as String),
  );

  SynoFile toSynoFile() => SynoFile(
    name: name,
    path: path,
    isDir: false,
    size: 0,
    extension: extension,
  );
}

/// 플레이리스트 서비스
class PlaylistService extends ChangeNotifier {
  List<Playlist> _playlists = [];

  List<Playlist> get playlists => _playlists;

  PlaylistService() {
    _loadPlaylists();
  }

  /// 플레이리스트 로드
  Future<void> _loadPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final playlistsJson = prefs.getStringList('playlists') ?? [];
      _playlists = playlistsJson
          .map((e) => Playlist.fromJson(json.decode(e)))
          .toList();
      notifyListeners();
    } catch (e) {
      print('플레이리스트 로드 실패: $e');
    }
  }

  /// 플레이리스트 저장
  Future<void> _savePlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final playlistsJson = _playlists
          .map((e) => json.encode(e.toJson()))
          .toList();
      await prefs.setStringList('playlists', playlistsJson);
    } catch (e) {
      print('플레이리스트 저장 실패: $e');
    }
  }

  /// 플레이리스트 생성
  Future<void> createPlaylist(String name) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final now = DateTime.now();
    
    _playlists.add(Playlist(
      id: id,
      name: name,
      createdAt: now,
      updatedAt: now,
      songs: [],
    ));
    
    await _savePlaylists();
    notifyListeners();
  }

  /// 플레이리스트 삭제
  Future<void> deletePlaylist(String id) async {
    _playlists.removeWhere((p) => p.id == id);
    await _savePlaylists();
    notifyListeners();
  }

  /// 플레이리스트 이름 변경
  Future<void> renamePlaylist(String id, String newName) async {
    final playlist = _playlists.firstWhere((p) => p.id == id);
    playlist.name = newName;
    playlist.updatedAt = DateTime.now();
    await _savePlaylists();
    notifyListeners();
  }

  /// 곡을 플레이리스트에 추가
  Future<void> addSongToPlaylist(String playlistId, SynoFile song) async {
    final playlist = _playlists.firstWhere((p) => p.id == playlistId);
    
    // 중복 체크
    if (playlist.songs.any((s) => s.path == song.path)) {
      return;
    }
    
    playlist.songs.add(PlaylistSong(
      path: song.path,
      name: song.name,
      extension: song.extension,
      addedAt: DateTime.now(),
    ));
    playlist.updatedAt = DateTime.now();
    
    await _savePlaylists();
    notifyListeners();
  }

  /// 곡을 플레이리스트에서 제거
  Future<void> removeSongFromPlaylist(String playlistId, String songPath) async {
    final playlist = _playlists.firstWhere((p) => p.id == playlistId);
    playlist.songs.removeWhere((s) => s.path == songPath);
    playlist.updatedAt = DateTime.now();
    
    await _savePlaylists();
    notifyListeners();
  }

  /// 특정 플레이리스트 가져오기
  Playlist? getPlaylist(String id) {
    try {
      return _playlists.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  /// 곡이 특정 플레이리스트에 있는지 확인
  bool isSongInPlaylist(String playlistId, String songPath) {
    final playlist = _playlists.firstWhere(
      (p) => p.id == playlistId,
      orElse: () => Playlist(
        id: '',
        name: '',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        songs: [],
      ),
    );
    return playlist.songs.any((s) => s.path == songPath);
  }
}
