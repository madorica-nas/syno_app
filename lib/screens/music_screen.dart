import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/music_service.dart';
import '../services/file_service.dart';
import '../services/favorites_service.dart';
import '../services/playlist_service.dart';
import 'file_screen.dart';
import 'playlist_screen.dart';
import 'favorites_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key});

  @override
  State<MusicScreen> createState() => MusicScreenState();
}

class MusicScreenState extends State<MusicScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  bool _searching = false;
  String _searchQuery = '';
  List<SynoFile> _allSongs = [];
  bool _isLoadingSongs = false;
  String _loadingStatus = 'NAS에서 음악을 불러오는 중...';

  /// 폴더로 찾기 전용 독립 FileService (파일 탭과 상태 분리)
  late final FileService _folderFileService;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _folderFileService = FileService();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMusicFromNas());
  }

  /// MainShell의 뒤로가기 핸들러에서 호출.
  /// 폴더로 찾기 탭에서 상위 폴더로 이동 가능하면 이동 후 true 반환.
  bool handleBackPress(AuthService auth) {
    if (_tabController.index != 1) return false; // 폴더로 찾기 탭이 아님
    if (!_folderFileService.canGoBack) return false; // 최상위 폴더
    _folderFileService.goBack(auth.baseUrl!, auth.sid!);
    return true;
  }

  // /music 폴더와 하위폴더에서 음악 파일 수집
  Future<void> _loadMusicFromNas() async {
    if (!mounted) return;
    setState(() {
      _isLoadingSongs = true;
      _loadingStatus = '/music 폴더 탐색 중...';
      _allSongs = [];
    });

    final auth = context.read<AuthService>();
    final fileService = context.read<FileService>();

    try {
      List<SynoFile> songs = [];

      // 1단계: /music 루트
      await fileService.fetchFiles(auth.baseUrl!, auth.sid!, '/music');
      final rootFiles = List<SynoFile>.from(fileService.files);
      songs.addAll(rootFiles.where((f) => f.type == FileType.music));

      // 2단계: /music 하위 폴더 탐색
      final subFolders = rootFiles.where((f) => f.isDir).toList();
      for (final sub in subFolders) {
        if (!mounted) break;
        setState(() => _loadingStatus = '탐색 중: ${sub.name}');
        await fileService.fetchFiles(auth.baseUrl!, auth.sid!, sub.path);
        final subFiles = List<SynoFile>.from(fileService.files);
        songs.addAll(subFiles.where((f) => f.type == FileType.music));

        // 3단계: 한 단계 더
        final sub2Folders = subFiles.where((f) => f.isDir).toList();
        for (final sub2 in sub2Folders) {
          if (!mounted) break;
          await fileService.fetchFiles(auth.baseUrl!, auth.sid!, sub2.path);
          songs.addAll(
            fileService.files.where((f) => f.type == FileType.music),
          );
        }
      }

      // 중복 제거 및 이름순 정렬
      final seen = <String>{};
      songs = songs.where((s) => seen.add(s.path)).toList();
      songs.sort((a, b) => a.name.compareTo(b.name));

      if (mounted) {
        setState(() {
          _allSongs = songs;
          _isLoadingSongs = false;
        });
      }
    } catch (e) {
      debugPrint('음악 로드 오류: $e');
      if (mounted) {
        setState(() {
          _isLoadingSongs = false;
          _loadingStatus = '오류: $e';
        });
      }
    }

    fileService.clearHistory();
  }

  List<SynoFile> get _filteredSongs {
    if (_searchQuery.isEmpty) return _allSongs;
    return _allSongs
        .where((s) => s.name.toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _folderFileService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [_buildSliverAppBar()],
         body: TabBarView(
          controller: _tabController,
          children: [
            _buildSongList(),
            // 독립 FileService로 파일탭과 상태 분리 + 뒤로가기 핸들링을 위해 value로 주입
            ChangeNotifierProvider.value(
              value: _folderFileService,
              child: const FileScreen(filterType: FileType.music),
            ),
          ],
        ),
      ),
    );
  }

  SliverAppBar _buildSliverAppBar() {
    final auth = context.watch<AuthService>();
    return SliverAppBar(
      expandedHeight: 110,
      pinned: true,
      backgroundColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 16, bottom: 58),
        expandedTitleScale: 2.0,
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: const TextStyle(color: Colors.white, fontSize: 16),
                decoration: const InputDecoration(
                  hintText: '음악 검색...',
                  hintStyle: TextStyle(color: Color(0x4DEBEBF5)),
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              )
            : const Text(
                '뮤직',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
        background: Container(color: Colors.black),
      ),
      actions: [
        IconButton(
          icon: Icon(
            _searching ? Icons.close : Icons.search,
            color: const Color(0xFFFF2D55),
          ),
          onPressed: () => setState(() {
            _searching = !_searching;
            if (!_searching) {
              _searchQuery = '';
              _searchController.clear();
            }
          }),
        ),
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: Color(0xFFFF2D55)),
          onPressed: _loadMusicFromNas,
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_horiz_rounded, color: Color(0xFFFF2D55)),
          color: const Color(0xFF2C2C2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          onSelected: (v) {
            if (v == 'logout') context.read<AuthService>().logout();
            if (v == 'playlists') Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistScreen()));
            if (v == 'favorites') Navigator.push(context, MaterialPageRoute(builder: (_) => FavoritesScreen()));
            if (v == 'history') Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryScreen()));
            if (v == 'settings') Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen()));
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'info',
              enabled: false,
              child: Row(children: [
                const Icon(Icons.dns_rounded, color: Color(0x99EBEBF5), size: 18),
                const SizedBox(width: 10),
                Text(auth.nasName ?? 'NAS',
                    style: const TextStyle(color: Color(0x99EBEBF5))),
              ]),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(value: 'playlists', child: Row(children: [Icon(Icons.queue_music, size: 18), SizedBox(width: 10), Text('플레이리스트')])),
            const PopupMenuItem(value: 'favorites', child: Row(children: [Icon(Icons.favorite, size: 18), SizedBox(width: 10), Text('즐겨찾기')])),
            const PopupMenuItem(value: 'history', child: Row(children: [Icon(Icons.history, size: 18), SizedBox(width: 10), Text('재생 기록')])),
            const PopupMenuItem(value: 'settings', child: Row(children: [Icon(Icons.settings, size: 18), SizedBox(width: 10), Text('설정')])),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'logout',
              child: Row(children: [
                Icon(Icons.logout, color: Color(0xFFFF2D55), size: 18),
                SizedBox(width: 10),
                Text('로그아웃', style: TextStyle(color: Color(0xFFFF2D55))),
              ]),
            ),
          ],
        ),
      ],
      bottom: TabBar(
        controller: _tabController,
        indicatorColor: const Color(0xFF00D4FF),
        indicatorWeight: 2.5,
        labelColor: const Color(0xFF00D4FF),
        unselectedLabelColor: Colors.white38,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        tabs: [
          Tab(text: '모든 음악 (${_allSongs.length})'),
          const Tab(text: '폴더로 찾기'),
        ],
      ),
    );
  }

  Widget _buildSongList() {
    if (_isLoadingSongs) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Color(0xFF00D4FF)),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                _loadingStatus,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
            if (_allSongs.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '현재까지 ${_allSongs.length}곡 발견',
                style:
                    const TextStyle(color: Color(0xFF00D4FF), fontSize: 12),
              ),
            ],
          ],
        ),
      );
    }

    final songs = _filteredSongs;

    if (songs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.music_off_rounded,
                size: 64, color: Colors.white.withOpacity(0.15)),
            const SizedBox(height: 16),
            Text(
              _allSongs.isEmpty
                  ? 'NAS에서 음악 파일을 찾지 못했습니다'
                  : '검색 결과가 없습니다',
              style: const TextStyle(color: Colors.white38, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Text(
              '"폴더로 찾기" 탭에서 직접 음악 파일을 선택해 재생하세요',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.25), fontSize: 12),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _loadMusicFromNas,
              icon: const Icon(Icons.refresh_rounded,
                  color: Color(0xFF00D4FF), size: 18),
              label: const Text('다시 탐색',
                  style: TextStyle(color: Color(0xFF00D4FF))),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF00D4FF)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(top: 4, bottom: 120),
      itemCount: songs.length,
      itemBuilder: (context, i) => _SongTile(
        song: songs[i],
        index: i,
        playlist: songs,
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// 개별 노래 타일
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
class _SongTile extends StatelessWidget {
  final SynoFile song;
  final int index;
  final List<SynoFile> playlist;

  const _SongTile({
    required this.song,
    required this.index,
    required this.playlist,
  });

  String _cleanName(String name) {
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicService>();
    final auth = context.watch<AuthService>();
    final favoritesService = context.watch<FavoritesService>();
    final isPlaying = music.currentSong?.path == song.path;
    final isFavorite = favoritesService.isFavorite(song.path);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: () async {
        debugPrint('🎵 ===== 음악 재생 시작 =====');
        debugPrint('곡 이름: ${song.name}');
        debugPrint('곡 경로: ${song.path}');
        debugPrint('baseUrl: ${auth.baseUrl}');
        debugPrint('sid: ${auth.sid}');
        debugPrint('플레이리스트 크기: ${playlist.length}');
        debugPrint('인덱스: $index');
        debugPrint('================================');
        
        await music.playPlaylist(playlist, index, auth.baseUrl!, auth.sid!);
        
        // 재생 시작 확인 (약간의 딜레이 후)
        await Future.delayed(const Duration(milliseconds: 500));
        if (!music.isPlaying && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('음악 재생을 시작할 수 없습니다.\n파일 경로: ${song.path}'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
          return;
        }
        
        if (context.mounted) {
          Navigator.push(
            context,
            PageRouteBuilder(
              pageBuilder: (_, __, ___) => const FullMusicPlayer(),
              transitionsBuilder: (_, anim, __, child) => SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(
                    CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
                child: child,
              ),
            ),
          );
        }
      },
      leading: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
            colors: isPlaying
                ? [const Color(0xFF00D4FF), const Color(0xFF7B4FFF)]
                : [const Color(0xFF1A2235), const Color(0xFF111827)],
          ),
        ),
        child: Icon(
          isPlaying ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
          color: isPlaying ? Colors.white : Colors.white38,
          size: 22,
        ),
      ),
      title: Text(
        _cleanName(song.name),
        style: TextStyle(
          color: isPlaying ? const Color(0xFF00D4FF) : Colors.white,
          fontSize: 14,
          fontWeight: isPlaying ? FontWeight.w600 : FontWeight.normal,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${song.extension.toUpperCase()}  ·  ${song.sizeString}',
        style: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 11),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 즐겨찾기 버튼
          IconButton(
            icon: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              color: isFavorite ? Colors.red : Colors.white38,
              size: 20,
            ),
            onPressed: () async {
              await favoritesService.toggleFavorite(
                name: song.name,
                path: song.path,
                type: 'music',
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isFavorite
                        ? '즐겨찾기에서 제거됨'
                        : '즐겨찾기에 추가됨',
                    ),
                    duration: const Duration(seconds: 1),
                  ),
                );
              }
            },
          ),
          // 더보기 메뉴 (플레이리스트 추가)
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: Colors.white.withOpacity(0.5), size: 20),
            color: const Color(0xFF1A2235),
            onSelected: (value) async {
              if (value == 'add_to_playlist') {
                _showAddToPlaylistDialog(context, song);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'add_to_playlist',
                child: Row(
                  children: [
                    Icon(Icons.playlist_add, color: Color(0xFF00D4FF), size: 20),
                    SizedBox(width: 8),
                    Text('플레이리스트에 추가', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
          // 재생 중 표시
          if (isPlaying && music.isPlaying)
            const Icon(Icons.volume_up_rounded,
                color: Color(0xFF00D4FF), size: 18),
        ],
      ),
    );
  }

  void _showAddToPlaylistDialog(BuildContext context, SynoFile song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A2235),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) => Consumer<PlaylistService>(
        builder: (context, playlistService, _) {
          final playlists = playlistService.playlists;
          
          if (playlists.isEmpty) {
            return _buildEmptyPlaylistState(context);
          }
          
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.playlist_add, color: Color(0xFF00D4FF)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '"${_cleanName(song.name)}" 추가',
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
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.5,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  itemBuilder: (context, index) {
                    final playlist = playlists[index];
                    final isAlreadyInPlaylist = playlistService.isSongInPlaylist(playlist.id, song.path);
                    
                    return ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF7B4FFF), Color(0xFF00D4FF)],
                          ),
                        ),
                        child: const Icon(Icons.queue_music, color: Colors.white, size: 20),
                      ),
                      title: Text(
                        playlist.name,
                        style: const TextStyle(color: Colors.white),
                      ),
                      subtitle: Text(
                        '${playlist.songCount}곡',
                        style: TextStyle(color: Colors.white.withOpacity(0.4)),
                      ),
                      trailing: isAlreadyInPlaylist
                          ? const Icon(Icons.check_circle, color: Color(0xFF00D4FF))
                          : const Icon(Icons.add_circle_outline, color: Colors.white54),
                      onTap: isAlreadyInPlaylist
                          ? null
                          : () async {
                              await playlistService.addSongToPlaylist(playlist.id, song);
                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('"${playlist.name}"에 추가되었습니다'),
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

  Widget _buildEmptyPlaylistState(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 8),
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white24,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.playlist_add, color: Color(0xFF00D4FF)),
              SizedBox(width: 8),
              Text(
                '플레이리스트에 추가',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12),
        Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Icon(
                Icons.playlist_play_rounded,
                size: 48,
                color: Colors.white.withOpacity(0.2),
              ),
              const SizedBox(height: 16),
              const Text(
                '플레이리스트가 없습니다',
                style: TextStyle(color: Colors.white38),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  // Navigate to playlist screen to create one
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PlaylistScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text('플레이리스트 만들기'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00D4FF),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// 전체화면 뮤직 플레이어
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
class FullMusicPlayer extends StatelessWidget {
  const FullMusicPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<MusicService>(
      builder: (context, music, _) {
        final song = music.currentSong;
        if (song == null) {
          return Scaffold(
            backgroundColor: const Color(0xFF0A0E1A),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.music_off_rounded,
                      color: Colors.white24, size: 56),
                  const SizedBox(height: 12),
                  const Text('재생 중인 곡이 없습니다',
                      style: TextStyle(color: Colors.white38)),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('돌아가기',
                        style: TextStyle(color: Color(0xFF00D4FF))),
                  ),
                ],
              ),
            ),
          );
        }

        final title = song.name.contains('.')
            ? song.name.substring(0, song.name.lastIndexOf('.'))
            : song.name;

        return Scaffold(
          backgroundColor: const Color(0xFF0A0E1A),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0D1829), Color(0xFF070B14)],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // 상단 바
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Colors.white70,
                              size: 32),
                          onPressed: () => Navigator.pop(context),
                        ),
                        const Expanded(
                          child: Text('지금 재생 중',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white60, fontSize: 13)),
                        ),
                        // 플레이리스트에 추가 버튼
                        IconButton(
                          icon: const Icon(
                            Icons.playlist_add,
                            color: Color(0xFF00D4FF),
                            size: 28,
                          ),
                          onPressed: () => _showAddToPlaylistFromPlayer(context, song),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(flex: 2),

                  // 앨범 아트
                  Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF00D4FF), Color(0xFF7B4FFF)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF00D4FF).withOpacity(0.3),
                          blurRadius: 40,
                          spreadRadius: 5,
                          offset: const Offset(0, 15),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.music_note_rounded,
                        color: Colors.white, size: 88),
                  ),

                  const SizedBox(height: 36),

                  // 제목과 즐겨찾기
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // 즐겨찾기 버튼
                            Consumer<FavoritesService>(
                              builder: (context, favoritesService, _) {
                                final isFavorite = favoritesService.isFavorite(song.path);
                                return IconButton(
                                  icon: Icon(
                                    isFavorite ? Icons.favorite : Icons.favorite_border,
                                    color: isFavorite ? Colors.red : Colors.white60,
                                    size: 28,
                                  ),
                                  onPressed: () async {
                                    await favoritesService.toggleFavorite(
                                      name: song.name,
                                      path: song.path,
                                      type: 'music',
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isFavorite 
                                              ? '즐겨찾기에서 제거됨' 
                                              : '즐겨찾기에 추가됨',
                                          ),
                                          duration: const Duration(seconds: 1),
                                        ),
                                      );
                                    }
                                  },
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${music.currentIndex + 1} / ${music.playlist.length}곡',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.4),
                              fontSize: 14),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // 진행 바
                  _buildProgressBar(context, music),

                  const SizedBox(height: 24),

                  // 컨트롤
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        iconSize: 38,
                        icon: Icon(Icons.skip_previous_rounded,
                            color: Colors.white.withOpacity(0.8)),
                        onPressed: music.skipToPrevious,
                      ),
                      GestureDetector(
                        onTap: () {
                          if (music.isPlaying) {
                            music.pause();
                          } else {
                            music.play();
                          }
                        },
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF00D4FF),
                                Color(0xFF0099BB)
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00D4FF)
                                    .withOpacity(0.4),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Icon(
                            music.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 40,
                          ),
                        ),
                      ),
                      IconButton(
                        iconSize: 38,
                        icon: Icon(Icons.skip_next_rounded,
                            color: Colors.white.withOpacity(0.8)),
                        onPressed: music.skipToNext,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 셔플 / 반복 / 플레이리스트
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 32),
                    child: Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: Icon(Icons.shuffle_rounded,
                              color: music.shuffled
                                  ? const Color(0xFF00D4FF)
                                  : Colors.white.withOpacity(0.35),
                              size: 22),
                          onPressed: music.toggleShuffle,
                        ),
                        // 플레이리스트 버튼
                        IconButton(
                          icon: Icon(Icons.queue_music_rounded,
                              color: Colors.white.withOpacity(0.8),
                              size: 26),
                          onPressed: () => _showPlaylist(context, music),
                        ),
                        IconButton(
                          icon: Icon(
                            music.loopMode == 2
                                ? Icons.repeat_one_rounded
                                : Icons.repeat_rounded,
                            color: music.loopMode != 0
                                ? const Color(0xFF00D4FF)
                                : Colors.white.withOpacity(0.35),
                            size: 22,
                          ),
                          onPressed: music.cycleLoopMode,
                        ),
                      ],
                    ),
                  ),

                  const Spacer(flex: 1),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showPlaylist(BuildContext context, MusicService music) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151E2D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.queue_music, color: Color(0xFF00D4FF)),
                  const SizedBox(width: 8),
                  Text(
                    '재생 목록 (${music.playlist.length}곡)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white54),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: music.playlist.length,
                itemBuilder: (context, index) {
                  final song = music.playlist[index];
                  final isCurrent = music.currentIndex == index;
                  
                  return ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isCurrent 
                            ? const Color(0xFF00D4FF).withOpacity(0.2)
                            : const Color(0xFF1A2235),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isCurrent ? Icons.graphic_eq : Icons.music_note,
                        color: isCurrent ? const Color(0xFF00D4FF) : Colors.white38,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      song.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
                      style: TextStyle(
                        color: isCurrent ? const Color(0xFF00D4FF) : Colors.white,
                        fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      song.extension.toUpperCase(),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 12,
                      ),
                    ),
                    trailing: isCurrent
                        ? const Icon(
                            Icons.volume_up,
                            color: Color(0xFF00D4FF),
                            size: 20,
                          )
                        : null,
                    onTap: () {
                      if (!isCurrent) {
                        music.skipToQueueItem(index);
                      }
                      Navigator.pop(context);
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

  void _showAddToPlaylistFromPlayer(BuildContext context, SynoFile song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A2235),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) => Consumer<PlaylistService>(
        builder: (context, playlistService, _) {
          final playlists = playlistService.playlists;
          
          if (playlists.isEmpty) {
            return _buildEmptyPlaylistStateForPlayer(context);
          }
          
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.playlist_add, color: Color(0xFF00D4FF)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '플레이리스트에 추가',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            song.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.5),
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.5,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  itemBuilder: (context, index) {
                    final playlist = playlists[index];
                    final isAlreadyInPlaylist = playlistService.isSongInPlaylist(playlist.id, song.path);
                    
                    return ListTile(
                      leading: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF7B4FFF), Color(0xFF00D4FF)],
                          ),
                        ),
                        child: const Icon(Icons.queue_music, color: Colors.white, size: 24),
                      ),
                      title: Text(
                        playlist.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${playlist.songCount}곡',
                        style: TextStyle(color: Colors.white.withOpacity(0.4)),
                      ),
                      trailing: isAlreadyInPlaylist
                          ? Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00D4FF).withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                '추가됨',
                                style: TextStyle(
                                  color: Color(0xFF00D4FF),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            )
                          : const Icon(Icons.add_circle_outline, color: Color(0xFF00D4FF)),
                      onTap: isAlreadyInPlaylist
                          ? null
                          : () async {
                              await playlistService.addSongToPlaylist(playlist.id, song);
                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('"${playlist.name}"에 추가되었습니다'),
                                    backgroundColor: const Color(0xFF00D4FF),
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

  Widget _buildEmptyPlaylistStateForPlayer(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 8),
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white24,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.playlist_add, color: Color(0xFF00D4FF)),
              SizedBox(width: 8),
              Text(
                '플레이리스트에 추가',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12),
        Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Icon(
                Icons.playlist_play_rounded,
                size: 48,
                color: Colors.white.withOpacity(0.2),
              ),
              const SizedBox(height: 16),
              const Text(
                '플레이리스트가 없습니다',
                style: TextStyle(color: Colors.white38),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PlaylistScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text('플레이리스트 만들기'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00D4FF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildProgressBar(BuildContext context, MusicService music) {
    final progress = music.duration.inMilliseconds > 0
        ? music.position.inMilliseconds / music.duration.inMilliseconds
        : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape:
                  const RoundSliderThumbShape(enabledThumbRadius: 7),
              activeTrackColor: const Color(0xFF00D4FF),
              inactiveTrackColor: Colors.white12,
              thumbColor: Colors.white,
              overlayShape:
                  const RoundSliderOverlayShape(overlayRadius: 16),
              overlayColor:
                  const Color(0xFF00D4FF).withOpacity(0.2),
            ),
            child: Slider(
              value: progress.clamp(0.0, 1.0),
              onChanged: (v) => music.seek(Duration(
                  milliseconds:
                      (v * music.duration.inMilliseconds).round())),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(MusicService.formatDuration(music.position),
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 12)),
                Text(MusicService.formatDuration(music.duration),
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
