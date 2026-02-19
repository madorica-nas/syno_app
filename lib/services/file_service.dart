import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path/path.dart' as path;

class SynoFile {
  final String name;
  final String path;
  final bool isDir;
  final int size;
  final DateTime? modified;
  final String extension;
  final String? owner;
  final String? group;
  final int? perm;

  SynoFile({
    required this.name,
    required this.path,
    required this.isDir,
    required this.size,
    this.modified,
    required this.extension,
    this.owner,
    this.group,
    this.perm,
  });

  factory SynoFile.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    final additional = json['additional'] as Map<String, dynamic>?;
    return SynoFile(
      name: name,
      path: json['path'] as String,
      isDir: json['isdir'] as bool,
      size: (additional?['size'] ?? json['size'] ?? 0) as int,
      modified: additional?['time']?['mtime'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              (additional!['time']['mtime'] as int) * 1000)
          : null,
      extension: ext,
      owner: additional?['owner']?['user'] as String?,
      group: additional?['owner']?['group'] as String?,
      perm: additional?['posix']?['perm'] as int?,
    );
  }

  // 파일 타입 분류
  FileType get type {
    if (isDir) return FileType.folder;
    const musicExts = ['mp3', 'flac', 'aac', 'm4a', 'wav', 'ogg', 'opus'];
    const videoExts = ['mp4', 'mkv', 'avi', 'mov', 'wmv', 'flv', 'm4v', 'ts'];
    const imageExts = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'heic'];
    const docExts = ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt'];

    if (musicExts.contains(extension)) return FileType.music;
    if (videoExts.contains(extension)) return FileType.video;
    if (imageExts.contains(extension)) return FileType.image;
    if (docExts.contains(extension)) return FileType.document;
    return FileType.other;
  }

  // 파일 크기 표시
  String get sizeString {
    if (isDir) return '';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

enum FileType { folder, music, video, image, document, other }

enum SortBy { name, size, mtime }
enum SortOrder { asc, desc }

class SharedFolder {
  final String name;
  final String path;
  final String description;

  SharedFolder({required this.name, required this.path, required this.description});

  factory SharedFolder.fromJson(Map<String, dynamic> json) {
    return SharedFolder(
      name: json['name'] as String,
      path: '/${json['name']}',
      description: json['additional']?['volume_status']?['freespace'] != null
          ? '여유공간: ${_formatSize(json['additional']['volume_status']['freespace'])}'
          : '',
    );
  }

  static String _formatSize(int bytes) {
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

class FileService extends ChangeNotifier {
  List<SynoFile> _files = [];
  List<SharedFolder> _sharedFolders = [];
  bool _isLoading = false;
  String _currentPath = '';
  List<String> _pathHistory = [];
  
  // 정렬 및 선택 상태
  SortBy _sortBy = SortBy.name;
  SortOrder _sortOrder = SortOrder.asc;
  final Set<String> _selectedFiles = {};
  bool _isSelectionMode = false;
  String? _searchQuery;
  
  // 클립보드 상태 (복사/이동)
  List<String> _clipboardPaths = [];
  String? _clipboardOperation; // 'copy' 또는 'cut' (이동)
  String? _clipboardSourcePath; // 복사/이동한 원본 폴더

  List<SynoFile> get files => _files;
  List<SharedFolder> get sharedFolders => _sharedFolders;
  bool get isLoading => _isLoading;
  String get currentPath => _currentPath;
  List<String> get pathHistory => _pathHistory;
  bool get canGoBack => _pathHistory.isNotEmpty;
  
  // 새로운 getter들
  SortBy get sortBy => _sortBy;
  SortOrder get sortOrder => _sortOrder;
  Set<String> get selectedFiles => _selectedFiles;
  bool get isSelectionMode => _isSelectionMode;
  int get selectedCount => _selectedFiles.length;
  String? get searchQuery => _searchQuery;
  
  // 클립보드 getter
  List<String> get clipboardPaths => _clipboardPaths;
  String? get clipboardOperation => _clipboardOperation;
  bool get hasClipboard => _clipboardPaths.isNotEmpty;
  bool get isCopyMode => _clipboardOperation == 'copy';
  bool get isCutMode => _clipboardOperation == 'cut';

  // 클립보드에 복사 (실행하지 않음)
  void copyToClipboard(List<String> paths, String sourcePath) {
    _clipboardPaths = List.from(paths);
    _clipboardOperation = 'copy';
    _clipboardSourcePath = sourcePath;
    notifyListeners();
  }

  // 클립보드에 잘라서 이동 (실행하지 않음)
  void cutToClipboard(List<String> paths, String sourcePath) {
    _clipboardPaths = List.from(paths);
    _clipboardOperation = 'cut';
    _clipboardSourcePath = sourcePath;
    notifyListeners();
  }

  // 클립보드 비우기
  void clearClipboard() {
    _clipboardPaths.clear();
    _clipboardOperation = null;
    _clipboardSourcePath = null;
    notifyListeners();
  }

  // 검색 (로컬 필터링 - 현재 폴더 내에서 검색)
  void searchLocal(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  // 검색 결과 필터링된 리스트
  List<SynoFile> get filteredFiles {
    if (_searchQuery == null || _searchQuery!.isEmpty) {
      return _files;
    }
    final q = _searchQuery!.toLowerCase();
    return _files.where((f) => f.name.toLowerCase().contains(q)).toList();
  }

  // 공유 폴더 목록 가져오기
  Future<void> fetchSharedFolders(String baseUrl, String sid) async {
    _isLoading = true;
    notifyListeners();

    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi').replace(
        queryParameters: {
          'api': 'SYNO.FileStation.List',
          'version': '2',
          'method': 'list_share',
          '_sid': sid,
        },
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      final data = json.decode(response.body);
      debugPrint('공유폴더 응답: ${response.body.substring(0, response.body.length.clamp(0, 200))}');
      if (data['success'] == true) {
        _sharedFolders = (data['data']['shares'] as List)
            .map((e) => SharedFolder.fromJson(e))
            .toList();
      }
    } catch (e) {
      debugPrint('공유폴더 로드 실패: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  // 폴더 내 파일 목록 가져오기
  Future<void> fetchFiles(String baseUrl, String sid, String folderPath) async {
    _isLoading = true;
    _isSelectionMode = false;
    _selectedFiles.clear();
    _searchQuery = null;
    notifyListeners();

    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi').replace(
        queryParameters: {
          'api': 'SYNO.FileStation.List',
          'version': '2',
          'method': 'list',
          'folder_path': folderPath,
          'additional': '["size","time","type","owner"]',
          'sort_by': _sortBy == SortBy.name ? 'name' : (_sortBy == SortBy.size ? 'size' : 'mtime'),
          'sort_direction': _sortOrder == SortOrder.asc ? 'asc' : 'desc',
          '_sid': sid,
        },
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 20));
      final data = json.decode(response.body);
      debugPrint('파일목록 응답[$folderPath]: ${response.body.substring(0, response.body.length.clamp(0, 300))}');

      if (data['success'] == true) {
        final rawFiles = data['data']['files'] as List;
        _files = rawFiles.map((e) => SynoFile.fromJson(e)).toList();
        // 폴더 먼저 정렬
        _files.sort((a, b) {
          if (a.isDir && !b.isDir) return -1;
          if (!a.isDir && b.isDir) return 1;
          int cmp;
          switch (_sortBy) {
            case SortBy.name:
              cmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
              break;
            case SortBy.size:
              cmp = a.size.compareTo(b.size);
              break;
            case SortBy.mtime:
              final ma = a.modified?.millisecondsSinceEpoch ?? 0;
              final mb = b.modified?.millisecondsSinceEpoch ?? 0;
              cmp = ma.compareTo(mb);
              break;
          }
          return _sortOrder == SortOrder.asc ? cmp : -cmp;
        });
        _currentPath = folderPath;
      } else {
        debugPrint('파일목록 API 오류: ${data['error']}');
        _files = [];
        _currentPath = folderPath;
      }
    } catch (e) {
      debugPrint('파일 로드 실패: $e');
      _files = [];
    }

    _isLoading = false;
    notifyListeners();
  }

  // 정렬 변경
  void setSort(SortBy sortBy, SortOrder order) {
    _sortBy = sortBy;
    _sortOrder = order;
    // 현재 경로 다시 로드
    if (_currentPath.isNotEmpty) {
      // 정렬만 다시 적용
      _files.sort((a, b) {
        if (a.isDir && !b.isDir) return -1;
        if (!a.isDir && b.isDir) return 1;
        int cmp;
        switch (_sortBy) {
          case SortBy.name:
            cmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
            break;
          case SortBy.size:
            cmp = a.size.compareTo(b.size);
            break;
          case SortBy.mtime:
            final ma = a.modified?.millisecondsSinceEpoch ?? 0;
            final mb = b.modified?.millisecondsSinceEpoch ?? 0;
            cmp = ma.compareTo(mb);
            break;
        }
        return _sortOrder == SortOrder.asc ? cmp : -cmp;
      });
    }
    notifyListeners();
  }

  // 선택 모드 토글
  void toggleSelectionMode() {
    _isSelectionMode = !_isSelectionMode;
    if (!_isSelectionMode) {
      _selectedFiles.clear();
    }
    notifyListeners();
  }

  // 파일 선택/해제
  void toggleFileSelection(String path) {
    if (_selectedFiles.contains(path)) {
      _selectedFiles.remove(path);
    } else {
      _selectedFiles.add(path);
    }
    notifyListeners();
  }

  // 전체 선택/해제
  void selectAll() {
    _selectedFiles.clear();
    for (final f in _files) {
      _selectedFiles.add(f.path);
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedFiles.clear();
    _isSelectionMode = false;
    notifyListeners();
  }

  // 검색
  Future<void> searchFiles(String baseUrl, String sid, String folderPath, String query) async {
    _isLoading = true;
    _searchQuery = query;
    notifyListeners();

    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi').replace(
        queryParameters: {
          'api': 'SYNO.FileStation.Search',
          'version': '1',
          'method': 'start',
          'folder_path': folderPath,
          'pattern': '*${Uri.encodeComponent(query)}*',
          'additional': '["size","time","type","owner"]',
          '_sid': sid,
        },
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 30));
      final data = json.decode(response.body);

      if (data['success'] == true) {
        // 검색 완료 대기 후 결과 가져오기
        final taskId = data['data']['taskid'];
        await Future.delayed(const Duration(milliseconds: 500));
        
        final resultUri = Uri.parse('$baseUrl/webapi/entry.cgi').replace(
          queryParameters: {
            'api': 'SYNO.FileStation.Search',
            'version': '1',
            'method': 'list',
            'taskid': taskId,
            'additional': '["size","time","type","owner"]',
            '_sid': sid,
          },
        );
        final resultResponse = await http.get(resultUri).timeout(const Duration(seconds: 20));
        final resultData = json.decode(resultResponse.body);
        
        if (resultData['success'] == true) {
          final rawFiles = resultData['data']['files'] as List;
          _files = rawFiles.map((e) => SynoFile.fromJson(e)).toList();
        }
      }
    } catch (e) {
      debugPrint('검색 실패: $e');
      _files = [];
    }

    _isLoading = false;
    notifyListeners();
  }

  // 폴더 이동
  void navigateTo(String baseUrl, String sid, String path) {
    if (_currentPath.isNotEmpty) {
      _pathHistory.add(_currentPath);
    }
    fetchFiles(baseUrl, sid, path);
  }

  // 뒤로 가기
  void goBack(String baseUrl, String sid) {
    if (_pathHistory.isNotEmpty) {
      final prevPath = _pathHistory.removeLast();
      fetchFiles(baseUrl, sid, prevPath);
    }
  }

  // 파일 다운로드 URL 생성
  String getDownloadUrl(String baseUrl, String sid, String filePath) {
    return '$baseUrl/webapi/entry.cgi'
        '?api=SYNO.FileStation.Download'
        '&version=2'
        '&method=download'
        '&path=${Uri.encodeComponent(filePath)}'
        '&mode=download'
        '&_sid=$sid';
  }

  // 스트리밍 URL 생성 (음악/영상)
  String getStreamUrl(String baseUrl, String sid, String filePath) {
    return '$baseUrl/webapi/entry.cgi'
        '?api=SYNO.FileStation.Download'
        '&version=2'
        '&method=download'
        '&path=${Uri.encodeComponent(filePath)}'
        '&mode=open'
        '&_sid=$sid';
  }

  // 썸네일 URL
  String getThumbnailUrl(String baseUrl, String sid, String filePath, {String size = 'small'}) {
    return '$baseUrl/webapi/entry.cgi'
        '?api=SYNO.FileStation.Thumb'
        '&version=2'
        '&method=get'
        '&path=${Uri.encodeComponent(filePath)}'
        '&size=$size'
        '&_sid=$sid';
  }

  // 폴더 생성
  Future<bool> createFolder(String baseUrl, String sid, String parentPath, String name) async {
    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'api': 'SYNO.FileStation.CreateFolder',
          'version': '2',
          'method': 'create',
          'folder_path': parentPath,
          'name': name,
          '_sid': sid,
        },
      ).timeout(const Duration(seconds: 10));
      debugPrint('폴더 생성 응답: ${response.body}');
      final data = json.decode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('폴더 생성 실패: $e');
      return false;
    }
  }

  // 파일/폴더 삭제
  Future<bool> deleteFile(String baseUrl, String sid, String path) async {
    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'api': 'SYNO.FileStation.Delete',
          'version': '1',
          'method': 'start',
          'path': path,
          '_sid': sid,
        },
      ).timeout(const Duration(seconds: 15));
      debugPrint('삭제 응답: ${response.body}');
      final data = json.decode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('삭제 실패: $e');
      return false;
    }
  }

  // 이름 변경
  Future<bool> renameFile(String baseUrl, String sid, String path, String newName) async {
    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'api': 'SYNO.FileStation.Rename',
          'version': '1',
          'method': 'rename',
          'path': path,
          'name': newName,
          '_sid': sid,
        },
      ).timeout(const Duration(seconds: 10));
      debugPrint('이름 변경 응답: ${response.body}');
      final data = json.decode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('이름 변경 실패: $e');
      return false;
    }
  }

  void clearHistory() {
    _pathHistory.clear();
    _currentPath = '';
    _files.clear();
    _selectedFiles.clear();
    _isSelectionMode = false;
    notifyListeners();
  }

  // 파일 업로드
  Future<Map<String, dynamic>> uploadFile(
    String baseUrl,
    String sid,
    String destPath,
    File file,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi');
      final request = http.MultipartRequest('POST', uri);
      
      request.fields['api'] = 'SYNO.FileStation.Upload';
      request.fields['version'] = '2';
      request.fields['method'] = 'upload';
      request.fields['path'] = destPath;
      request.fields['create_parents'] = 'true';
      request.fields['_sid'] = sid;

      final bytes = await file.readAsBytes();
      final fileName = path.basename(file.path);
      final ext = path.extension(file.path).toLowerCase();
      
      MediaType? contentType;
      if (ext == '.jpg' || ext == '.jpeg') {
        contentType = MediaType('image', 'jpeg');
      } else if (ext == '.png') {
        contentType = MediaType('image', 'png');
      } else if (ext == '.gif') {
        contentType = MediaType('image', 'gif');
      } else if (ext == '.mp4') {
        contentType = MediaType('video', 'mp4');
      } else if (ext == '.mp3') {
        contentType = MediaType('audio', 'mpeg');
      } else if (ext == '.pdf') {
        contentType = MediaType('application', 'pdf');
      } else {
        contentType = MediaType('application', 'octet-stream');
      }

      request.files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: contentType,
      ));

      final streamedResponse = await request.send().timeout(const Duration(minutes: 10));
      final response = await http.Response.fromStream(streamedResponse);
      final data = json.decode(response.body);
      
      if (data['success'] == true) {
        return {'success': true};
      } else {
        return {'success': false, 'error': data['error']};
      }
    } catch (e) {
      debugPrint('업로드 실패: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  // 공유 링크 생성
  Future<String?> createShareLink(String baseUrl, String sid, String filePath) async {
    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'api': 'SYNO.FileStation.Sharing',
          'version': '1',
          'method': 'create',
          'path': filePath,
          '_sid': sid,
        },
      ).timeout(const Duration(seconds: 15));
      debugPrint('공유 링크 응답: ${response.body}');
      final data = json.decode(response.body);
      
      if (data['success'] == true && data['data'] != null && data['data']['links'] != null) {
        return data['data']['links'][0]['url'];
      }
      return null;
    } catch (e) {
      debugPrint('공유 링크 생성 실패: $e');
      return null;
    }
  }

  // 파일 복사
  Future<bool> copyFiles(String baseUrl, String sid, List<String> paths, String destPath) async {
    try {
      // Synology API: path는 배열 형식
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'api': 'SYNO.FileStation.CopyMove',
          'version': '2',
          'method': 'start',
          'path': json.encode(paths),
          'dest_folder_path': destPath,
          'operation': 'copy',
          '_sid': sid,
        },
      ).timeout(const Duration(seconds: 60));
      debugPrint('복사 응답: ${response.body}');
      final data = json.decode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('복사 실패: $e');
      return false;
    }
  }

  // 파일 이동
  Future<bool> moveFiles(String baseUrl, String sid, List<String> paths, String destPath) async {
    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'api': 'SYNO.FileStation.CopyMove',
          'version': '2',
          'method': 'start',
          'path': json.encode(paths),
          'dest_folder_path': destPath,
          'operation': 'move',
          '_sid': sid,
        },
      ).timeout(const Duration(seconds: 60));
      debugPrint('이동 응답: ${response.body}');
      final data = json.decode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('이동 실패: $e');
      return false;
    }
  }

  // 클립보드에서 붙여넣기 (복사 또는 이동)
  Future<bool> pasteFromClipboard(String baseUrl, String sid, String destPath) async {
    if (!hasClipboard || _clipboardPaths.isEmpty) return false;
    
    bool success;
    if (_clipboardOperation == 'copy') {
      success = await copyFiles(baseUrl, sid, _clipboardPaths, destPath);
    } else if (_clipboardOperation == 'cut') {
      success = await moveFiles(baseUrl, sid, _clipboardPaths, destPath);
    } else {
      return false;
    }
    
    // 붙여넣기成功后 클립보드 clear
    if (success) {
      clearClipboard();
    }
    
    return success;
  }

  // 파일 상세 정보
  Future<SynoFile?> getFileInfo(String baseUrl, String sid, String filePath) async {
    try {
      final uri = Uri.parse('$baseUrl/webapi/entry.cgi').replace(
        queryParameters: {
          'api': 'SYNO.FileStation.List',
          'version': '2',
          'method': 'getinfo',
          'path': filePath,
          'additional': '["size","time","owner","posix"]',
          '_sid': sid,
        },
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      final data = json.decode(response.body);
      
      if (data['success'] == true) {
        return SynoFile.fromJson(data['data']['files'][0]);
      }
      return null;
    } catch (e) {
      debugPrint('파일 정보 가져오기 실패: $e');
      return null;
    }
  }
}
