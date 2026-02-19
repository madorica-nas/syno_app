import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'file_service.dart';

/// 검색 기록 항목
class SearchHistoryItem {
  final String query;
  final DateTime timestamp;
  final String type; // 'music', 'file', 'video'

  SearchHistoryItem({
    required this.query,
    required this.timestamp,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
    'query': query,
    'timestamp': timestamp.toIso8601String(),
    'type': type,
  };

  factory SearchHistoryItem.fromJson(Map<String, dynamic> json) => SearchHistoryItem(
    query: json['query'] as String,
    timestamp: DateTime.parse(json['timestamp'] as String),
    type: json['type'] as String,
  );
}

/// 검색 서비스
class SearchService extends ChangeNotifier {
  List<SearchHistoryItem> _history = [];
  List<SynoFile> _searchResults = [];
  bool _isSearching = false;
  String _lastQuery = '';

  List<SearchHistoryItem> get history => _history;
  List<SynoFile> get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  String get lastQuery => _lastQuery;

  SearchService() {
    _loadHistory();
  }

  /// 검색 기록 로드
  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyJson = prefs.getStringList('search_history') ?? [];
      _history = historyJson
          .map((e) => SearchHistoryItem.fromJson(json.decode(e)))
          .toList();
      notifyListeners();
    } catch (e) {
      print('검색 기록 로드 실패: $e');
    }
  }

  /// 검색 기록 저장
  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyJson = _history
          .map((e) => json.encode(e.toJson()))
          .toList();
      await prefs.setStringList('search_history', historyJson);
    } catch (e) {
      print('검색 기록 저장 실패: $e');
    }
  }

  /// 파일 검색
  Future<List<SynoFile>> searchFiles(
    String query, {
    required String baseUrl,
    required String sid,
    String? folderPath,
    List<String>? extensions,
  }) async {
    _isSearching = true;
    _lastQuery = query;
    notifyListeners();

    try {
      // 검색 기록 추가
      if (query.isNotEmpty) {
        _addToHistory(query, 'file');
      }

      // 실제 검색 로직 (파일 목록에서 필터링)
      // TODO: 시놀로지 FileStation 검색 API 연동
      await Future.delayed(const Duration(milliseconds: 500)); // 검색 시뮬레이션
      
      _isSearching = false;
      notifyListeners();
      return _searchResults;
    } catch (e) {
      _isSearching = false;
      notifyListeners();
      throw Exception('검색 실패: $e');
    }
  }

  /// 음악 검색 (로컬 파일에서)
  List<SynoFile> searchMusic(List<SynoFile> files, String query) {
    if (query.isEmpty) return files;
    
    final lowerQuery = query.toLowerCase();
    return files.where((file) {
      final name = file.name.toLowerCase();
      return name.contains(lowerQuery);
    }).toList();
  }

  /// 검색 기록 추가
  void _addToHistory(String query, String type) {
    // 중복 제거
    _history.removeWhere((item) => 
      item.query.toLowerCase() == query.toLowerCase() && item.type == type
    );
    
    // 최신 항목을 앞에 추가
    _history.insert(0, SearchHistoryItem(
      query: query,
      timestamp: DateTime.now(),
      type: type,
    ));
    
    // 최대 50개 유지
    if (_history.length > 50) {
      _history = _history.sublist(0, 50);
    }
    
    _saveHistory();
    notifyListeners();
  }

  /// 검색 기록 삭제
  Future<void> removeFromHistory(String query) async {
    _history.removeWhere((item) => item.query == query);
    await _saveHistory();
    notifyListeners();
  }

  /// 모든 검색 기록 삭제
  Future<void> clearHistory() async {
    _history.clear();
    await _saveHistory();
    notifyListeners();
  }

  /// 검색 결과 초기화
  void clearResults() {
    _searchResults = [];
    _lastQuery = '';
    notifyListeners();
  }
}
