import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'file_service.dart';

/// 즐겨찾기 항목
class FavoriteItem {
  final String id;
  final String name;
  final String path;
  final String type; // 'folder', 'music', 'video'
  final DateTime addedAt;
  final String? thumbnailUrl;

  FavoriteItem({
    required this.id,
    required this.name,
    required this.path,
    required this.type,
    required this.addedAt,
    this.thumbnailUrl,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'path': path,
    'type': type,
    'addedAt': addedAt.toIso8601String(),
    'thumbnailUrl': thumbnailUrl,
  };

  factory FavoriteItem.fromJson(Map<String, dynamic> json) => FavoriteItem(
    id: json['id'] as String,
    name: json['name'] as String,
    path: json['path'] as String,
    type: json['type'] as String,
    addedAt: DateTime.parse(json['addedAt'] as String),
    thumbnailUrl: json['thumbnailUrl'] as String?,
  );

  /// SynoFile로 변환
  SynoFile toSynoFile() => SynoFile(
    name: name,
    path: path,
    isDir: type == 'folder',
    size: 0,
    extension: type == 'music' ? 'mp3' : (type == 'video' ? 'mp4' : ''),
  );
}

/// 즐겨찾기 서비스
class FavoritesService extends ChangeNotifier {
  List<FavoriteItem> _favorites = [];

  List<FavoriteItem> get favorites => _favorites;
  
  /// 폴서 즐겨찾기 목록
  List<FavoriteItem> get folderFavorites => 
      _favorites.where((f) => f.type == 'folder').toList();
  
  /// 음악 즐겨찾기 목록
  List<FavoriteItem> get musicFavorites => 
      _favorites.where((f) => f.type == 'music').toList();
  
  /// 비디오 즐겨찾기 목록
  List<FavoriteItem> get videoFavorites => 
      _favorites.where((f) => f.type == 'video').toList();

  FavoritesService() {
    _loadFavorites();
  }

  /// 즐겨찾기 로드
  Future<void> _loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favoritesJson = prefs.getStringList('favorites') ?? [];
      _favorites = favoritesJson
          .map((e) => FavoriteItem.fromJson(json.decode(e)))
          .toList();
      notifyListeners();
    } catch (e) {
      print('즐겨찾기 로드 실패: $e');
    }
  }

  /// 즐겨찾기 저장
  Future<void> _saveFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favoritesJson = _favorites
          .map((e) => json.encode(e.toJson()))
          .toList();
      await prefs.setStringList('favorites', favoritesJson);
    } catch (e) {
      print('즐겨찾기 저장 실패: $e');
    }
  }

  /// 즐겨찾기 추가
  Future<void> addFavorite({
    required String name,
    required String path,
    required String type,
    String? thumbnailUrl,
  }) async {
    final id = '${type}_$path';
    
    // 중복 체크
    if (_favorites.any((f) => f.id == id)) {
      return;
    }

    _favorites.add(FavoriteItem(
      id: id,
      name: name,
      path: path,
      type: type,
      addedAt: DateTime.now(),
      thumbnailUrl: thumbnailUrl,
    ));

    await _saveFavorites();
    notifyListeners();
  }

  /// SynoFile을 즐겨찾기에 추가
  Future<void> addSynoFile(SynoFile file, String type) async {
    await addFavorite(
      name: file.name,
      path: file.path,
      type: type,
    );
  }

  /// 즐겨찾기 삭제
  Future<void> removeFavorite(String id) async {
    _favorites.removeWhere((f) => f.id == id);
    await _saveFavorites();
    notifyListeners();
  }

  /// 경로로 즐겨찾기 삭제
  Future<void> removeByPath(String path) async {
    _favorites.removeWhere((f) => f.path == path);
    await _saveFavorites();
    notifyListeners();
  }

  /// 즐겨찾기 여부 확인
  bool isFavorite(String path) {
    return _favorites.any((f) => f.path == path);
  }

  /// 즐겨찾기 토글
  Future<void> toggleFavorite({
    required String name,
    required String path,
    required String type,
  }) async {
    if (isFavorite(path)) {
      await removeByPath(path);
    } else {
      await addFavorite(name: name, path: path, type: type);
    }
  }

  /// 모든 즐겨찾기 삭제
  Future<void> clearFavorites() async {
    _favorites.clear();
    await _saveFavorites();
    notifyListeners();
  }

  /// 타입별 즐겨찾기 삭제
  Future<void> clearByType(String type) async {
    _favorites.removeWhere((f) => f.type == type);
    await _saveFavorites();
    notifyListeners();
  }
}
