import 'dart:convert';
import 'package:http/http.dart' as http;

/// 플레이리스트 정보
class SynologyPlaylist {
  final String id;
  final String name;
  final int songCount;
  final String? coverUrl;
  final DateTime? modified;

  SynologyPlaylist({
    required this.id,
    required this.name,
    required this.songCount,
    this.coverUrl,
    this.modified,
  });

  factory SynologyPlaylist.fromJson(Map<String, dynamic> json) {
    return SynologyPlaylist(
      id: json['id'] as String,
      name: json['name'] as String,
      songCount: (json['song_count'] ?? 0) as int,
      coverUrl: json['cover'] as String?,
      modified: json['additional']?['mtime'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              (json['additional']['mtime'] as int) * 1000)
          : null,
    );
  }
}

/// 플레이리스트 내 곡 정보
class SynologyPlaylistSong {
  final String id;
  final String title;
  final String artist;
  final String album;
  final int duration;
  final String path;
  final String? coverUrl;

  SynologyPlaylistSong({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.path,
    this.coverUrl,
  });

  factory SynologyPlaylistSong.fromJson(Map<String, dynamic> json) {
    return SynologyPlaylistSong(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Unknown',
      artist: (json['additional']?['artist']?['name'] ?? 'Unknown Artist') as String,
      album: (json['additional']?['album']?['name'] ?? 'Unknown Album') as String,
      duration: (json['additional']?['song']?['duration'] ?? 0) as int,
      path: json['path'] as String? ?? '',
      coverUrl: json['additional']?['cover']?['path'] as String?,
    );
  }
}

/// 시놀로지 AudioStation API 서비스
class AudioStationService {
  String? _baseUrl;
  String? _sid;

  void configure({required String baseUrl, required String sid}) {
    _baseUrl = baseUrl;
    _sid = sid;
  }

  /// 플레이리스트 목록 가져오기
  Future<List<SynologyPlaylist>> getPlaylists() async {
    if (_baseUrl == null || _sid == null) {
      throw Exception('AudioStation not configured. Call configure() first.');
    }

    final url = Uri.parse(
      '$_baseUrl/webapi/AudioStation/1.0/'
      '?api=SYNO.AudioStation.Playlist'
      '&version=3'
      '&method=list'
      '&library=all'
      '&limit=1000'
      '&_sid=$_sid'
    );

    try {
      final response = await http.get(url);
      
      if (response.statusCode != 200) {
        throw Exception('Failed to fetch playlists: ${response.statusCode}');
      }

      final data = json.decode(response.body) as Map<String, dynamic>;
      
      if (data['success'] != true) {
        throw Exception('API error: ${data['error']}');
      }

      final playlists = (data['data']['playlists'] as List<dynamic>?)
          ?.map((e) => SynologyPlaylist.fromJson(e as Map<String, dynamic>))
          .toList() ?? [];

      return playlists;
    } catch (e) {
      throw Exception('Failed to get playlists: $e');
    }
  }

  /// 특정 플레이리스트의 곡 목록 가져오기
  Future<List<SynologyPlaylistSong>> getPlaylistSongs(String playlistId) async {
    if (_baseUrl == null || _sid == null) {
      throw Exception('AudioStation not configured. Call configure() first.');
    }

    final url = Uri.parse(
      '$_baseUrl/webapi/AudioStation/1.0/'
      '?api=SYNO.AudioStation.Playlist'
      '&version=3'
      '&method=getinfo'
      '&id=$playlistId'
      '&additional=["song","cover"]'
      '&limit=1000'
      '&_sid=$_sid'
    );

    try {
      final response = await http.get(url);
      
      if (response.statusCode != 200) {
        throw Exception('Failed to fetch playlist songs: ${response.statusCode}');
      }

      final data = json.decode(response.body) as Map<String, dynamic>;
      
      if (data['success'] != true) {
        throw Exception('API error: ${data['error']}');
      }

      final songs = (data['data']['songs'] as List<dynamic>?)
          ?.map((e) => SynologyPlaylistSong.fromJson(e as Map<String, dynamic>))
          .toList() ?? [];

      return songs;
    } catch (e) {
      throw Exception('Failed to get playlist songs: $e');
    }
  }

  /// 커버 이미지 URL 생성
  String getCoverUrl(String? coverPath) {
    if (coverPath == null || coverPath.isEmpty) return '';
    
    // coverPath가 이미 전체 URL이면 그대로 반환
    if (coverPath.startsWith('http')) return coverPath;
    
    // 상대 경로면 전체 URL로 변환
    return '$_baseUrl/webapi/AudioStation/1.0/$coverPath&_sid=$_sid';
  }
}
