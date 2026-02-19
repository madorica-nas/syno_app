import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:file_picker/file_picker.dart' hide FileType;
import 'package:share_plus/share_plus.dart';
import '../services/auth_service.dart';
import '../services/file_service.dart';
import '../services/music_service.dart';
import '../services/playlist_service.dart';
import 'video_player_screen.dart';

class FileScreen extends StatefulWidget {
  final FileType? filterType; // null = 전체, music/video = 필터링

  const FileScreen({super.key, this.filterType});

  @override
  State<FileScreen> createState() => _FileScreenState();
}

class _FileScreenState extends State<FileScreen> {
  bool _gridView = false;
  bool _initialized = false;
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadRoot());
  }

  void _loadRoot() {
    if (!mounted) return;
    final auth = context.read<AuthService>();
    final files = context.read<FileService>();
    // filterType이 있으면 (음악/영상 탭) /music 또는 /video 바로 시작
    if (widget.filterType == FileType.music) {
      files.fetchFiles(auth.baseUrl!, auth.sid!, '/music');
    } else if (widget.filterType == FileType.video) {
      files.fetchFiles(auth.baseUrl!, auth.sid!, '/video');
    } else {
      files.fetchSharedFolders(auth.baseUrl!, auth.sid!);
    }
    _initialized = true;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final files = context.watch<FileService>();

    final bool atRoot = files.currentPath.isEmpty && files.sharedFolders.isEmpty;
    final items = (widget.filterType != null)
        ? files.files.where((f) => f.isDir || f.type == widget.filterType).toList()
        : (files.currentPath.isEmpty ? null : files.files);

    // filterType 있는 경우 (탭 내부) - Scaffold 없이 반환
    if (widget.filterType != null) {
      return _buildContent(auth, files, items ?? [], false);
    }

    // 선택 모드인 경우
    if (files.isSelectionMode) {
      return _buildSelectionModeScaffold(auth, files, items ?? []);
    }

    // 독립 화면 (파일 탭)
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          Expanded(
            child: NestedScrollView(
              headerSliverBuilder: (_, __) => [
                _buildSliverAppBar(auth, files),
              ],
              body: _buildBody(auth, files, items),
            ),
          ),
          // 클립보드 상태 표시바 (테스트용: currentPath가 비어있지 않으면 표시)
          if (files.hasClipboard && files.currentPath.isNotEmpty)
            _buildClipboardBanner(auth, files),
        ],
      ),
    );
  }

  // 클립보드 상태 표시바
  Widget _buildClipboardBanner(AuthService auth, FileService files) {
    return Container(
      color: const Color(0xFF1C1C1E),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Icon(
              files.isCopyMode ? Icons.content_copy : Icons.content_cut,
              color: const Color(0xFFFF2D55),
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    files.isCopyMode 
                        ? '${files.clipboardPaths.length}개 파일 복사됨' 
                        : '${files.clipboardPaths.length}개 파일 이동 대기',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  Text(
                    files.isCopyMode ? '붙여넣기로 복사 완료' : '붙여넣기로 이동 완료',
                    style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => files.clearClipboard(),
              child: const Text('취소', style: TextStyle(color: Colors.white54)),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: () async {
                final ok = await files.pasteFromClipboard(
                  auth.baseUrl!, 
                  auth.sid!, 
                  files.currentPath,
                );
                if (ok) {
                  files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
                  Fluttertoast.showToast(msg: '붙여넣기 완료');
                } else {
                  Fluttertoast.showToast(msg: '붙여넣기 실패');
                }
              },
              icon: const Icon(Icons.content_paste, size: 18),
              label: const Text('붙여넣기'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00D4FF),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 선택 모드 Scaffold
  Widget _buildSelectionModeScaffold(AuthService auth, FileService files, List<SynoFile> items) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => files.clearSelection(),
        ),
        title: Text(
          '${files.selectedCount} 선택됨',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.select_all, color: Colors.white70),
            onPressed: () => files.selectAll(),
            tooltip: '전체 선택',
          ),
          IconButton(
            icon: const Icon(Icons.content_cut, color: Colors.white70),
            onPressed: () {
              // 클립보드에 잘라서 이동 (실행하지 않음)
              files.cutToClipboard(
                files.selectedFiles.toList(),
                files.currentPath,
              );
              files.clearSelection();
              Fluttertoast.showToast(msg: '이동할 파일 선택됨. 붙여넣기에서 완료.');
            },
            tooltip: '잘라서 이동',
          ),
          IconButton(
            icon: const Icon(Icons.content_copy, color: Colors.white70),
            onPressed: () {
              // 클립보드에 복사 (실행하지 않음)
              files.copyToClipboard(
                files.selectedFiles.toList(),
                files.currentPath,
              );
              files.clearSelection();
              Fluttertoast.showToast(msg: '복사할 파일 선택됨. 붙여넣기에서 완료.');
            },
            tooltip: '복사',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: () => _showMultiDeleteConfirm(context, auth, files),
            tooltip: '삭제',
          ),
        ],
      ),
      body: _buildFileList(items, auth, files),
    );
  }

  // filterType 있는 탭 안에서 쓰는 심플 레이아웃
  Widget _buildContent(AuthService auth, FileService files, List<SynoFile> items, bool atRoot) {
    if (files.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF2D55)),
      );
    }

    return Column(
      children: [
        // 경로 표시 + 뒤로가기
        if (files.currentPath.isNotEmpty)
          Container(
            color: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    if (files.canGoBack) {
                      files.goBack(auth.baseUrl!, auth.sid!);
                    } else {
                      _loadRoot();
                    }
                  },
                  child: Row(
                    children: [
                      const Icon(Icons.arrow_back_ios_rounded,
                          color: Color(0xFFFF2D55), size: 16),
                      const SizedBox(width: 4),
                      Text(
                        _folderName(files.currentPath),
                        style: const TextStyle(
                            color: Color(0xFFFF2D55), fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.folder_open_rounded,
                          size: 56, color: Colors.white.withOpacity(0.15)),
                      const SizedBox(height: 12),
                      Text(
                        '파일이 없습니다',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.35),
                            fontSize: 14),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: items.length,
                  itemBuilder: (_, i) => _FileTile(
                    file: items[i],
                    onTap: () => _handleFileTap(context, items[i], auth, files, items),
                    onLongPress: () => _showFileOptions(context, items[i], auth, files),
                    onAddToPlaylist: (!items[i].isDir && items[i].type == FileType.music)
                        ? () => _showAddToPlaylistDialog(context, items[i])
                        : null,
                  ),
                ),
        ),
      ],
    );
  }

  SliverAppBar _buildSliverAppBar(AuthService auth, FileService files) {
    final atRoot = files.currentPath.isEmpty;
    
    if (_isSearching) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.white),
        onPressed: () {
          setState(() => _isSearching = false);
          _searchController.clear();
          _loadRoot();
        },
      ),
        title: TextField(
          controller: _searchController,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: '파일 검색...',
            hintStyle: TextStyle(color: Colors.white38),
            border: InputBorder.none,
          ),
          onSubmitted: (query) {
            files.searchLocal(query);
          },
        ),
        actions: [
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear, color: Colors.white54),
              onPressed: () {
                _searchController.clear();
                files.searchLocal('');
                setState(() => _isSearching = false);
              },
            ),
        ],
      );
    }
    
    return SliverAppBar(
      pinned: true,
      expandedHeight: 110,
      backgroundColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      leading: atRoot
          ? null
          : IconButton(
              icon: const Icon(Icons.arrow_back_ios_rounded,
                  color: Colors.white, size: 20),
              onPressed: () {
                if (files.canGoBack) {
                  files.goBack(auth.baseUrl!, auth.sid!);
                } else {
                  files.clearHistory();
                }
              },
            ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            atRoot ? '파일' : _folderName(files.currentPath),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (!atRoot)
            Text(
              files.currentPath,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.35), fontSize: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
      actions: [
        if (!atRoot) ...[
          IconButton(
            icon: const Icon(Icons.search, color: Color(0xFFFF2D55)),
            onPressed: () => setState(() => _isSearching = true),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort, color: Color(0x99EBEBF5)),
            color: const Color(0xFF2C2C2E),
            onSelected: (value) => _handleSort(auth, files, value),
            itemBuilder: (_) => [
              _buildSortMenuItem('name_asc', '이름 (가→하)', files),
              _buildSortMenuItem('name_desc', '이름 (하→가)', files),
              _buildSortMenuItem('size_asc', '크기 (작→대)', files),
              _buildSortMenuItem('size_desc', '크기 (대→작)', files),
              _buildSortMenuItem('mtime_asc', '날짜 (오래→최근)', files),
              _buildSortMenuItem('mtime_desc', '날짜 (최근→오래)', files),
            ],
          ),
          IconButton(
            icon: Icon(
              _gridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
              color: const Color(0x99EBEBF5),
            ),
            onPressed: () => setState(() => _gridView = !_gridView),
          ),
          IconButton(
            icon: const Icon(Icons.create_new_folder_outlined,
                color: Color(0x99EBEBF5)),
            onPressed: () =>
                _showCreateFolderDialog(context, auth, files),
          ),
        ],
      ],
    );
  }

  PopupMenuItem<String> _buildSortMenuItem(String value, String label, FileService files) {
    final isSelected = (files.sortBy == SortBy.name && files.sortOrder == SortOrder.asc && value == 'name_asc') ||
        (files.sortBy == SortBy.name && files.sortOrder == SortOrder.desc && value == 'name_desc') ||
        (files.sortBy == SortBy.size && files.sortOrder == SortOrder.asc && value == 'size_asc') ||
        (files.sortBy == SortBy.size && files.sortOrder == SortOrder.desc && value == 'size_desc') ||
        (files.sortBy == SortBy.mtime && files.sortOrder == SortOrder.asc && value == 'mtime_asc') ||
        (files.sortBy == SortBy.mtime && files.sortOrder == SortOrder.desc && value == 'mtime_desc');
    
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          if (isSelected)
            const Icon(Icons.check, color: Color(0xFFFF2D55), size: 18)
          else
            const SizedBox(width: 18),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }

  void _handleSort(AuthService auth, FileService files, String value) {
    switch (value) {
      case 'name_asc':
        files.setSort(SortBy.name, SortOrder.asc);
        break;
      case 'name_desc':
        files.setSort(SortBy.name, SortOrder.desc);
        break;
      case 'size_asc':
        files.setSort(SortBy.size, SortOrder.asc);
        break;
      case 'size_desc':
        files.setSort(SortBy.size, SortOrder.desc);
        break;
      case 'mtime_asc':
        files.setSort(SortBy.mtime, SortOrder.asc);
        break;
      case 'mtime_desc':
        files.setSort(SortBy.mtime, SortOrder.desc);
        break;
    }
  }

  Widget _buildBody(AuthService auth, FileService files, List<SynoFile>? items) {
    if (files.isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFF00D4FF)));
    }
    final atRoot = files.currentPath.isEmpty;
    if (atRoot) return _buildSharedFolderList(files, auth);
    
    // 검색 중이면 필터링된 결과 사용
    final displayItems = files.searchQuery != null && files.searchQuery!.isNotEmpty
        ? files.filteredFiles
        : items;
    
    Widget content;
    if (_gridView) {
      content = _buildGridView(displayItems!, auth, files);
    } else {
      content = _buildListView(displayItems!, auth, files);
    }
    
    // Pull-to-Refresh 추가
    return RefreshIndicator(
      color: const Color(0xFFFF2D55),
      backgroundColor: const Color(0xFF1C1C1E),
      onRefresh: () async {
        files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
        // 로딩이 완료될 때까지 대기
        await Future.delayed(const Duration(milliseconds: 500));
      },
      child: content,
    );
  }

  // 파일 리스트 (공용)
  Widget _buildFileList(List<SynoFile> items, AuthService auth, FileService files) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open_rounded,
                size: 56, color: const Color(0x26FFFFFF)),
            const SizedBox(height: 12),
            Text(
              files.searchQuery != null ? '검색 결과 없음' : '파일이 없습니다',
              style: const TextStyle(
                  color: Color(0x4DEBEBF5),
                  fontSize: 14),
            ),
          ],
        ),
      );
    }
    if (_gridView) return _buildGridView(items, auth, files);
    return _buildListView(items, auth, files);
  }

  // 공유 폴더 목록 (루트)
  Widget _buildSharedFolderList(FileService files, AuthService auth) {
    if (files.sharedFolders.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_off_rounded, size: 56, color: Color(0x40FFFFFF)),
            SizedBox(height: 12),
            Text('공유 폴더가 없습니다', style: TextStyle(color: Color(0x4DEBEBF5))),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(top: 8, bottom: 100),
      itemCount: files.sharedFolders.length,
      separatorBuilder: (_, __) => const Divider(color: Color(0x14FFFFFF), height: 1, indent: 72),
      itemBuilder: (_, i) {
        final folder = files.sharedFolders[i];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: const Color(0xFFFF9F0A).withOpacity(0.15),
            ),
            child: const Icon(Icons.folder_rounded,
                color: Color(0xFFFF9F0A), size: 24),
          ),
          title: Text(folder.name,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          subtitle: folder.description.isNotEmpty
              ? Text(folder.description,
                  style: const TextStyle(color: Color(0x4DEBEBF5), fontSize: 12))
              : null,
          trailing: const Icon(Icons.chevron_right_rounded, color: Color(0x4DEBEBF5)),
          onTap: () => files.navigateTo(auth.baseUrl!, auth.sid!, folder.path),
        );
      },
    );
  }

  // 파일 목록 (리스트)
  Widget _buildListView(List<SynoFile> items, AuthService auth, FileService files) {
    if (items.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open_rounded,
                size: 56, color: Color(0x26FFFFFF)),
            SizedBox(height: 12),
            Text(
              '폴더가 비어 있습니다',
              style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 14),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 100),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(color: Color(0x14FFFFFF), height: 1, indent: 72),
      itemBuilder: (_, i) => _FileTile(
        file: items[i],
        isSelected: files.selectedFiles.contains(items[i].path),
        isSelectionMode: files.isSelectionMode,
        onTap: () => _handleFileTap(context, items[i], auth, files, items),
        onLongPress: () {
          if (files.isSelectionMode) {
            files.toggleFileSelection(items[i].path);
          } else {
            _showFileOptions(context, items[i], auth, files);
          }
        },
      ),
    );
  }

  // 파일 목록 (그리드)
  Widget _buildGridView(List<SynoFile> items, AuthService auth, FileService files) {
    if (items.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open_rounded,
                size: 56, color: Color(0x26FFFFFF)),
            SizedBox(height: 12),
            Text(
              '폴더가 비어 있습니다',
              style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 14),
            ),
          ],
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.85,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) => _GridFileTile(
        file: items[i],
        isSelected: files.selectedFiles.contains(items[i].path),
        isSelectionMode: files.isSelectionMode,
        onTap: () => _handleFileTap(context, items[i], auth, files, items),
        onLongPress: () {
          if (files.isSelectionMode) {
            files.toggleFileSelection(items[i].path);
          } else {
            _showFileOptions(context, items[i], auth, files);
          }
        },
      ),
    );
  }

  // 파일 탭 처리
  void _handleFileTap(
    BuildContext context,
    SynoFile file,
    AuthService auth,
    FileService files,
    List<SynoFile> allFiles,
  ) {
    // 선택 모드인 경우
    if (files.isSelectionMode) {
      files.toggleFileSelection(file.path);
      return;
    }
    
    if (file.isDir) {
      files.navigateTo(auth.baseUrl!, auth.sid!, file.path);
      return;
    }

    switch (file.type) {
      case FileType.music:
        final musicFiles = allFiles.where((f) => f.type == FileType.music).toList();
        final idx = musicFiles.indexOf(file);
        context.read<MusicService>().playPlaylist(
              musicFiles,
              idx >= 0 ? idx : 0,
              auth.baseUrl!,
              auth.sid!,
            );
        Fluttertoast.showToast(msg: '재생 시작: ${file.name}');
        break;

      case FileType.video:
        final streamUrl = files.getStreamUrl(auth.baseUrl!, auth.sid!, file.path);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VideoPlayerScreen(
              url: streamUrl,
              title: file.name,
            ),
          ),
        );
        break;

      case FileType.image:
        _showImageViewer(context, file, auth, files);
        break;

      default:
        Fluttertoast.showToast(msg: '지원하지 않는 파일 형식입니다');
    }
  }

  // 파일 선택 토글 (선택 모드가 아닐 때)
  void _handleFileLongPress(
    BuildContext context,
    SynoFile file,
    AuthService auth,
    FileService files,
    List<SynoFile> allFiles,
  ) {
    if (!files.isSelectionMode) {
      files.toggleSelectionMode();
    }
    files.toggleFileSelection(file.path);
  }

  // 파일 옵션 메뉴
  void _showFileOptions(
      BuildContext context, SynoFile file, AuthService auth, FileService files) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0x40FFFFFF),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(_fileIcon(file), color: _fileColor(file), size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(file.name,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(file.sizeString,
                          style: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Color(0x14FFFFFF), height: 1),
          // 선택 모드 시작
          ListTile(
            leading: const Icon(Icons.checklist, color: Color(0x99EBEBF5)),
            title: const Text('선택', style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              if (!files.isSelectionMode) {
                files.toggleSelectionMode();
              }
              files.toggleFileSelection(file.path);
            },
          ),
          // 공유 링크
          ListTile(
            leading: const Icon(Icons.share, color: Color(0x99EBEBF5)),
            title: const Text('공유 링크 생성', style: TextStyle(color: Colors.white)),
            onTap: () async {
              Navigator.pop(context);
              _showShareLinkDialog(context, file, auth, files);
            },
          ),
          // 상세 정보
          ListTile(
            leading: const Icon(Icons.info_outline, color: Color(0x99EBEBF5)),
            title: const Text('상세 정보', style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _showFileInfoDialog(context, file, auth, files);
            },
          ),
          const Divider(color: Color(0x14FFFFFF), height: 1),
          // 복사 (클립보드)
          ListTile(
            leading: const Icon(Icons.content_copy, color: Color(0x99EBEBF5)),
            title: const Text('복사', style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              files.copyToClipboard([file.path], files.currentPath);
              Fluttertoast.showToast(msg: '복사할 파일 선택됨. 붙여넣기에서 완료.');
            },
          ),
          // 잘라서 이동 (클립보드)
          ListTile(
            leading: const Icon(Icons.content_cut, color: Color(0x99EBEBF5)),
            title: const Text('잘라서 이동', style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              files.cutToClipboard([file.path], files.currentPath);
              Fluttertoast.showToast(msg: '이동할 파일 선택됨. 붙여넣기에서 완료.');
            },
          ),
          const Divider(color: Color(0x14FFFFFF), height: 1),
          ListTile(
            leading: const Icon(Icons.drive_file_rename_outline, color: Color(0x99EBEBF5)),
            title: const Text('이름 변경', style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _showRenameDialog(context, file, auth, files);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF2D55)),
            title: const Text('삭제', style: TextStyle(color: Color(0xFFFF2D55))),
            onTap: () {
              Navigator.pop(context);
              _showDeleteConfirm(context, file, auth, files);
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  void _showCreateFolderDialog(
      BuildContext context, AuthService auth, FileService files) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('새 폴더', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: '폴더 이름',
            hintStyle: TextStyle(color: Colors.white38),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final ok = await files.createFolder(
                  auth.baseUrl!, auth.sid!, files.currentPath, ctrl.text);
              if (ok) {
                files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
                Fluttertoast.showToast(msg: '폴더 생성 완료');
              }
            },
            child: const Text('만들기',
                style: TextStyle(color: Color(0xFFFF2D55), fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _showRenameDialog(
      BuildContext context, SynoFile file, AuthService auth, FileService files) {
    final ctrl = TextEditingController(text: file.name);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('이름 변경', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(hintStyle: TextStyle(color: Colors.white38)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final ok = await files.renameFile(
                  auth.baseUrl!, auth.sid!, file.path, ctrl.text);
              if (ok) {
                files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
                Fluttertoast.showToast(msg: '이름 변경 완료');
              }
            },
            child: const Text('확인',
                style: TextStyle(color: Color(0xFFFF2D55), fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirm(
      BuildContext context, SynoFile file, AuthService auth, FileService files) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('삭제 확인', style: TextStyle(color: Colors.white)),
        content: Text(
          '"${file.name}"을(를) 삭제하시겠습니까?\n이 작업은 되돌릴 수 없습니다.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final ok = await files.deleteFile(auth.baseUrl!, auth.sid!, file.path);
              if (ok) {
                files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
                Fluttertoast.showToast(msg: '삭제 완료');
              }
            },
            child: const Text('삭제',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  // 다중 삭제 확인
  void _showMultiDeleteConfirm(
      BuildContext context, AuthService auth, FileService files) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('삭제 확인', style: TextStyle(color: Colors.white)),
        content: Text(
          '${files.selectedCount}개 파일/폴더를 삭제하시겠습니까?\n이 작업은 되돌릴 수 없습니다.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              int successCount = 0;
              for (final path in files.selectedFiles) {
                final ok = await files.deleteFile(auth.baseUrl!, auth.sid!, path);
                if (ok) successCount++;
              }
              files.clearSelection();
              files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
              Fluttertoast.showToast(msg: '$successCount개 삭제 완료');
            },
            child: const Text('삭제',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  // 이동 다이얼로그
  void _showMoveDialog(
      BuildContext context, AuthService auth, FileService files) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('이동', style: TextStyle(color: Colors.white)),
        content: Text(
          '${files.selectedCount}개 파일/폴더를 이동합니다.\n현재 폴더로 이동됩니다.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final paths = files.selectedFiles.toList();
              final ok = await files.moveFiles(
                  auth.baseUrl!, auth.sid!, paths, files.currentPath);
              files.clearSelection();
              files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
              Fluttertoast.showToast(msg: ok ? '이동 완료' : '이동 실패');
            },
            child: const Text('이동',
                style: TextStyle(color: Color(0xFFFF2D55), fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  // 복사 다이얼로그
  void _showCopyDialog(
      BuildContext context, AuthService auth, FileService files) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('복사', style: TextStyle(color: Colors.white)),
        content: Text(
          '${files.selectedCount}개 파일/폴더를 복사합니다.\n현재 폴더에 복사됩니다.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final paths = files.selectedFiles.toList();
              final ok = await files.copyFiles(
                  auth.baseUrl!, auth.sid!, paths, files.currentPath);
              files.clearSelection();
              files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
              Fluttertoast.showToast(msg: ok ? '복사 완료' : '복사 실패');
            },
            child: const Text('복사',
                style: TextStyle(color: Color(0xFFFF2D55), fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  // ── 플레이리스트 추가 다이얼로그 (폴더로 찾기 탭 음악 파일용) ──
  void _showAddToPlaylistDialog(BuildContext context, SynoFile song) {
    final String displayName = song.name.contains('.')
        ? song.name.substring(0, song.name.lastIndexOf('.'))
        : song.name;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (sheetCtx) => Consumer<PlaylistService>(
        builder: (sheetCtx, playlistService, _) {
          final playlists = playlistService.playlists;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 핸들
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // 헤더
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.playlist_add, color: Color(0xFF00D4FF)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '"$displayName" 추가',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12),

              // 플레이리스트 없을 때
              if (playlists.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      const Icon(Icons.queue_music, color: Colors.white24, size: 48),
                      const SizedBox(height: 12),
                      const Text('플레이리스트가 없습니다',
                          style: TextStyle(color: Colors.white38, fontSize: 14)),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        child: const Text('닫기', style: TextStyle(color: Color(0xFF00D4FF))),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.5,
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: playlists.length,
                    itemBuilder: (_, idx) {
                      final pl = playlists[idx];
                      final alreadyAdded = playlistService.isSongInPlaylist(pl.id, song.path);
                      return ListTile(
                        leading: Container(
                          width: 40, height: 40,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF7B4FFF), Color(0xFF00D4FF)],
                            ),
                          ),
                          child: const Icon(Icons.queue_music, color: Colors.white, size: 20),
                        ),
                        title: Text(pl.name,
                            style: const TextStyle(color: Colors.white)),
                        subtitle: Text('${pl.songCount}곡',
                            style: TextStyle(color: Colors.white.withOpacity(0.4))),
                        trailing: alreadyAdded
                            ? const Icon(Icons.check_circle, color: Color(0xFF00D4FF))
                            : const Icon(Icons.add_circle_outline, color: Colors.white54),
                        onTap: alreadyAdded ? null : () async {
                          await playlistService.addSongToPlaylist(pl.id, song);
                          if (sheetCtx.mounted) {
                            Navigator.pop(sheetCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('"${pl.name}"에 추가되었습니다'),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
                ),
              const SizedBox(height: 8),
            ],
          );
        },
      ),
    );
  }

  // 공유 링크 생성 다이얼로그
  void _showShareLinkDialog(
      BuildContext context, SynoFile file, AuthService auth, FileService files) async {
    // 로딩 다이얼로그 표시
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF2D55)),
      ),
    );

    final url = await files.createShareLink(auth.baseUrl!, auth.sid!, file.path);

    if (!context.mounted) return;
    Navigator.pop(context); // 로딩 닫기

    if (url == null) {
      Fluttertoast.showToast(msg: '공유 링크 생성 실패');
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.link, color: Color(0xFFFF2D55)),
            SizedBox(width: 8),
            Text('공유 링크', style: TextStyle(color: Colors.white, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              file.name,
              style: const TextStyle(color: Color(0x99EBEBF5), fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF2C2C2E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x14FFFFFF)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      url,
                      style: const TextStyle(
                        color: Color(0xFFFF2D55),
                        fontSize: 12,
                        decoration: TextDecoration.underline,
                        decorationColor: Color(0xFFFF2D55),
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, color: Color(0x99EBEBF5), size: 20),
                    tooltip: '링크 복사',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: url));
                      Fluttertoast.showToast(msg: '링크가 클립보드에 복사되었습니다');
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기', style: TextStyle(color: Color(0x99EBEBF5))),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF2D55),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.share, size: 18),
            label: const Text('공유하기'),
            onPressed: () {
              Navigator.pop(ctx);
              Share.share(
                url,
                subject: '${file.name} 공유 링크',
              );
            },
          ),
        ],
      ),
    );
  }

  // 파일 상세 정보
  void _showFileInfoDialog(
      BuildContext context, SynoFile file, AuthService auth, FileService files) {
    String formatDate(DateTime? dt) {
      if (dt == null) return '-';
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: Row(
          children: [
            Icon(_fileIcon(file), color: _fileColor(file)),
            const SizedBox(width: 8),
            const Text('파일 정보', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _infoRow('이름', file.name),
              _infoRow('경로', file.path),
              _infoRow('크기', file.isDir ? '-' : file.sizeString),
              _infoRow('유형', file.isDir ? '폴더' : file.extension.toUpperCase()),
              _infoRow('수정일', formatDate(file.modified)),
              if (file.owner != null) _infoRow('소유자', file.owner!),
              if (file.group != null) _infoRow('그룹', file.group!),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('확인', style: TextStyle(color: Color(0xFFFF2D55))),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(label, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  // 파일 업로드 다이얼로그
  void _showUploadDialog(BuildContext context, AuthService auth, FileService files) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
      );

      if (result == null || result.files.isEmpty) return;

      if (!mounted) return;

      // 업로드 확인 다이얼로그
      showDialog(
        context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text('파일 업로드', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${result.files.length}개 파일을 업로드합니다.',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Text(
                '경로: ${files.currentPath}',
                style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소', style: TextStyle(color: Colors.white54)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                
                int successCount = 0;
                for (final file in result.files) {
                  if (file.path == null) continue;
                  
                  final resultMap = await files.uploadFile(
                    auth.baseUrl!,
                    auth.sid!,
                    files.currentPath,
                    File(file.path!),
                  );
                  
                  if (resultMap['success'] == true) {
                    successCount++;
                  }
                }
                
                files.fetchFiles(auth.baseUrl!, auth.sid!, files.currentPath);
                Fluttertoast.showToast(msg: '$successCount/${result.files.length}개 업로드 완료');
              },
              child: const Text('업로드',
                  style: TextStyle(color: Color(0xFFFF2D55), fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    } catch (e) {
      Fluttertoast.showToast(msg: '파일 선택 실패: $e');
    }
  }

  void _showImageViewer(
      BuildContext context, SynoFile file, AuthService auth, FileService files) {
    final url = files.getStreamUrl(auth.baseUrl!, auth.sid!, file.path);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            title: Text(file.name, style: const TextStyle(fontSize: 14)),
          ),
          body: Center(
            child: InteractiveViewer(
              child: Image.network(
                url,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : const CircularProgressIndicator(color: Color(0xFFFF2D55)),
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_rounded,
                  color: Colors.white38,
                  size: 64,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _folderName(String path) {
    final parts = path.split('/');
    return parts.where((p) => p.isNotEmpty).last;
  }

  IconData _fileIcon(SynoFile file) {
    if (file.isDir) return Icons.folder_rounded;
    switch (file.type) {
      case FileType.music:
        return Icons.music_note_rounded;
      case FileType.video:
        return Icons.videocam_rounded;
      case FileType.image:
        return Icons.image_rounded;
      case FileType.document:
        return Icons.description_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  Color _fileColor(SynoFile file) {
    if (file.isDir) return const Color(0xFFFF9F0A);
    switch (file.type) {
      case FileType.music:
        return const Color(0xFFFF2D55);
      case FileType.video:
        return const Color(0xFF30D158);
      case FileType.image:
        return const Color(0xFF0A84FF);
      case FileType.document:
        return const Color(0xFFFFD60A);
      default:
        return const Color(0x99EBEBF5);
    }
  }
}

// ── 리스트 타일 ──
class _FileTile extends StatelessWidget {
  final SynoFile file;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback? onAddToPlaylist; // 음악 파일 전용 플레이리스트 추가

  const _FileTile({
    required this.file,
    required this.onTap,
    required this.onLongPress,
    this.isSelected = false,
    this.isSelectionMode = false,
    this.onAddToPlaylist,
  });

  @override
  Widget build(BuildContext context) {
    final color = _color();
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelectionMode)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  isSelected ? Icons.check_circle : Icons.circle_outlined,
                   color: isSelected ? const Color(0xFFFF2D55) : Colors.white38,
                  size: 22,
                ),
              ),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: color.withOpacity(0.12),
              ),
              child: Icon(_icon(), color: color, size: 22),
            ),
          ],
        ),
        title: Text(
          file.name,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          file.isDir ? '폴더' : file.sizeString,
          style: const TextStyle(color: Color(0x4DEBEBF5), fontSize: 12),
        ),
        trailing: file.isDir
            ? const Icon(Icons.chevron_right_rounded, color: Color(0x4DEBEBF5))
            : (onAddToPlaylist != null && file.type == FileType.music)
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        file.extension.toUpperCase(),
                        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                      GestureDetector(
                        onTap: onAddToPlaylist,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF2D55).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.playlist_add,
                              color: Color(0xFFFF2D55),
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Text(
                    file.extension.toUpperCase(),
                    style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
      ),
    );
  }

  IconData _icon() {
    if (file.isDir) return Icons.folder_rounded;
    switch (file.type) {
      case FileType.music: return Icons.music_note_rounded;
      case FileType.video: return Icons.videocam_rounded;
      case FileType.image: return Icons.image_rounded;
      case FileType.document: return Icons.description_rounded;
      default: return Icons.insert_drive_file_rounded;
    }
  }

  Color _color() {
    if (file.isDir) return const Color(0xFFFF9F0A);
    switch (file.type) {
      case FileType.music: return const Color(0xFFFF2D55);
      case FileType.video: return const Color(0xFF30D158);
      case FileType.image: return const Color(0xFF0A84FF);
      case FileType.document: return const Color(0xFFFFD60A);
      default: return const Color(0x99EBEBF5);
    }
  }
}

// ── 그리드 타일 ──
class _GridFileTile extends StatelessWidget {
  final SynoFile file;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool isSelected;
  final bool isSelectionMode;

  const _GridFileTile({
    required this.file,
    required this.onTap,
    required this.onLongPress,
    this.isSelected = false,
    this.isSelectionMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = file.isDir
        ? const Color(0xFFFF9F0A)
        : file.type == FileType.music
            ? const Color(0xFFFF2D55)
            : file.type == FileType.video
                ? const Color(0xFF30D158)
                : const Color(0x99EBEBF5);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isSelected 
              ? const Color(0xFFFF2D55).withOpacity(0.12)
              : const Color(0xFF1C1C1E),
          border: Border.all(
            color: isSelected 
                ? const Color(0xFFFF2D55)
                : const Color(0x14FFFFFF),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Stack(
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 16),
                Icon(
                  file.isDir ? Icons.folder_rounded : Icons.insert_drive_file_rounded,
                  color: color,
                  size: 36,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    file.name,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
                if (isSelectionMode)
              Positioned(
                top: 4,
                right: 4,
                child: Icon(
                  isSelected ? Icons.check_circle : Icons.circle_outlined,
                  color: isSelected ? const Color(0xFFFF2D55) : Colors.white38,
                  size: 20,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
