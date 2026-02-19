import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'file_service.dart';

/// 재생 기록 항목
class PlaybackHistoryItem {
  final String id;
  final String name;
  final String path;
  final String type; // 'music', 'video'
  final DateTime playedAt;
  final Duration? position;
  final Duration? duration;
  final int playCount;

  PlaybackHistoryItem({
    required this.id,
    required this.name,
    required this.path,
    required this.type,
    required this.playedAt,
    this.position,
    this.duration,
    this.playCount = 1,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'path': path,
    'type': type,
    'playedAt': playedAt.toIso8601String(),
    'position': position?.inSeconds,
    'duration': duration?.inSeconds,
    'playCount': playCount,
  };

  factory PlaybackHistoryItem.fromJson(Map<String, dynamic> json) => PlaybackHistoryItem(
    id: json['id'] as String,
    name: json['name'] as String,
    path: json['path'] as String,
    type: json['type'] as String,
    playedAt: DateTime.parse(json['playedAt'] as String),
    position: json['position'] != null 
        ? Duration(seconds: json['position'] as int) 
        : null,
    duration: json['duration'] != null 
        ? Duration(seconds: json['duration'] as int) 
        : null,
    playCount: json['playCount'] as int? ?? 1,
  );

  /// SynoFile로 변환
  SynoFile toSynoFile() => SynoFile(
    name: name,
    path: path,
    isDir: false,
    size: 0,
    extension: type == 'music' ? 'mp3' : 'mp4',
  );
}

/// 재생 기록 서비스
class PlaybackHistoryService extends ChangeNotifier {
  List<PlaybackHistoryItem> _history = [];
  int _maxHistoryItems = 100; // 최대 저장 개수

  List<PlaybackHistoryItem> get history => _history;
  
  /// 최근 재생 목록 (최신순)
  List<PlaybackHistoryItem> get recentHistory => 
      List.unmodifiable(_history);
  
  /// 음악 재생 기록
  List<PlaybackHistoryItem> get musicHistory => 
      _history.where((h) => h.type == 'music').toList();
  
  /// 비디오 재생 기록
  List<PlaybackHistoryItem> get videoHistory => 
      _history.where((h) => h.type == 'video').toList();
  
  /// 가장 많이 재생한 항목 (Top 20)
  List<PlaybackHistoryItem> get mostPlayed => 
      List.unmodifiable(
        [..._history]..sort((a, b) => b.playCount.compareTo(a.playCount))
      );

  PlaybackHistoryService() {
    _loadHistory();
  }

  /// 재생 기록 로드
  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyJson = prefs.getStringList('playback_history') ?? [];
      _history = historyJson
          .map((e) => PlaybackHistoryItem.fromJson(json.decode(e)))
          .toList();
      // 최신순 정렬
      _history.sort((a, b) => b.playedAt.compareTo(a.playedAt));
      notifyListeners();
    } catch (e) {
      print('재생 기록 로드 실패: $e');
    }
  }

  /// 재생 기록 저장
  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyJson = _history
          .map((e) => json.encode(e.toJson()))
          .toList();
      await prefs.setStringList('playback_history', historyJson);
    } catch (e) {
      print('재생 기록 저장 실패: $e');
    }
  }

  /// 재생 기록 추가
  Future<void> addToHistory({
    required String name,
    required String path,
    required String type,
    Duration? position,
    Duration? duration,
  }) async {
    final id = '${type}_$path';
    final existingIndex = _history.indexWhere((h) => h.id == id);

    if (existingIndex != -1) {
      // 기존 항목 업데이트
      final existing = _history[existingIndex];
      _history[existingIndex] = PlaybackHistoryItem(
        id: id,
        name: name,
        path: path,
        type: type,
        playedAt: DateTime.now(),
        position: position ?? existing.position,
        duration: duration ?? existing.duration,
        playCount: existing.playCount + 1,
      );
      // 맨 앞으로 이동
      final updated = _history.removeAt(existingIndex);
      _history.insert(0, updated);
    } else {
      // 새 항목 추가
      _history.insert(0, PlaybackHistoryItem(
        id: id,
        name: name,
        path: path,
        type: type,
        playedAt: DateTime.now(),
        position: position,
        duration: duration,
        playCount: 1,
      ));
    }

    // 최대 개수 제한
    if (_history.length > _maxHistoryItems) {
      _history = _history.sublist(0, _maxHistoryItems);
    }

    await _saveHistory();
    notifyListeners();
  }

  /// 재생 기록 삭제
  Future<void> removeFromHistory(String id) async {
    _history.removeWhere((h) => h.id == id);
    await _saveHistory();
    notifyListeners();
  }

  /// 모든 재생 기록 삭제
  Future<void> clearHistory() async {
    _history.clear();
    await _saveHistory();
    notifyListeners();
  }

  /// 타입별 재생 기록 삭제
  Future<void> clearByType(String type) async {
    _history.removeWhere((h) => h.type == type);
    await _saveHistory();
    notifyListeners();
  }

  /// 특정 항목의 재생 횟수 조회
  int getPlayCount(String path) {
    final item = _history.firstWhere(
      (h) => h.path == path,
      orElse: () => PlaybackHistoryItem(
        id: '',
        name: '',
        path: '',
        type: '',
        playedAt: DateTime.now(),
        playCount: 0,
      ),
    );
    return item.playCount;
  }

  /// 마지막 재생 위치 조회
  Duration? getLastPosition(String path) {
    final item = _history.firstWhere(
      (h) => h.path == path,
      orElse: () => PlaybackHistoryItem(
        id: '',
        name: '',
        path: '',
        type: '',
        playedAt: DateTime.now(),
      ),
    );
    return item.position;
  }

  /// 특정 기간 내 재생 기록 조회
  List<PlaybackHistoryItem> getHistoryByDateRange(
    DateTime start,
    DateTime end,
  ) {
    return _history.where((h) =>
      h.playedAt.isAfter(start) && h.playedAt.isBefore(end)
    ).toList();
  }

  /// 오늘 재생 기록
  List<PlaybackHistoryItem> get todayHistory {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _history.where((h) => 
      h.playedAt.isAfter(today) || h.playedAt.isAtSameMomentAs(today)
    ).toList();
  }

  /// 이번 주 재생 기록
  List<PlaybackHistoryItem> get thisWeekHistory {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final startOfWeek = DateTime(weekStart.year, weekStart.month, weekStart.day);
    return _history.where((h) => h.playedAt.isAfter(startOfWeek)).toList();
  }
}
