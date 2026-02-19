import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/favorites_service.dart';
import '../services/file_service.dart';
import '../services/music_service.dart';
import '../services/auth_service.dart';
import '../widgets/mini_player.dart';
import 'music_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final favoritesService = context.watch<FavoritesService>();
    final musicService = context.watch<MusicService>();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          '즐겨찾기',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        iconTheme: const IconThemeData(color: Color(0xFFFF2D55)),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFFF2D55),
          indicatorWeight: 2,
          labelColor: const Color(0xFFFF2D55),
          unselectedLabelColor: const Color(0x99EBEBF5),
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          tabs: const [
            Tab(icon: Icon(Icons.folder, size: 18), text: '폴더'),
            Tab(icon: Icon(Icons.music_note, size: 18), text: '음악'),
            Tab(icon: Icon(Icons.video_file, size: 18), text: '영상'),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildFavoritesList(favoritesService.folderFavorites, '폴더', Icons.folder, const Color(0xFFFF9F0A)),
                _buildFavoritesList(favoritesService.musicFavorites, '음악', Icons.music_note, const Color(0xFFFF2D55)),
                _buildFavoritesList(favoritesService.videoFavorites, '영상', Icons.video_file, const Color(0xFF30D158)),
              ],
            ),
          ),
          if (musicService.currentSong != null)
            MiniPlayer(onTap: () => _openFullPlayer(context)),
        ],
      ),
    );
  }

  void _openFullPlayer(BuildContext context) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const FullMusicPlayer(),
        transitionsBuilder: (_, anim, __, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          );
        },
      ),
    );
  }

  Widget _buildFavoritesList(
    List<FavoriteItem> favorites,
    String type,
    IconData icon,
    Color iconColor,
  ) {
    if (favorites.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: const Color(0x26FFFFFF)),
            const SizedBox(height: 16),
            Text('즐겨찾기한 $type이 없습니다', style: const TextStyle(color: Color(0x4DEBEBF5), fontSize: 16)),
            const SizedBox(height: 8),
            const Text('하트 아이콘을 눌러 추가하세요', style: TextStyle(color: Color(0x33EBEBF5), fontSize: 14)),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 8, bottom: 100),
      itemCount: favorites.length,
      separatorBuilder: (_, __) => const Divider(color: Color(0x14FFFFFF), height: 1, indent: 72),
      itemBuilder: (context, index) {
        final item = favorites[index];
        return ListTile(
          leading: Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 14)),
          subtitle: Text(_formatDate(item.addedAt),
              style: const TextStyle(fontSize: 12, color: Color(0x4DEBEBF5))),
          trailing: IconButton(
            icon: const Icon(Icons.favorite, color: Color(0xFFFF2D55), size: 20),
            onPressed: () {
              context.read<FavoritesService>().removeFavorite(item.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${item.name} 즐겨찾기에서 제거됨'),
                  action: SnackBarAction(
                    label: '실행취소',
                    onPressed: () => context.read<FavoritesService>().addFavorite(
                      name: item.name, path: item.path, type: item.type, thumbnailUrl: item.thumbnailUrl,
                    ),
                  ),
                ),
              );
            },
          ),
          onTap: () async {
            if (type == '음악') {
              final musicService = context.read<MusicService>();
              final authService = context.read<AuthService>();
              if (authService.baseUrl != null && authService.sid != null) {
                final playlist = favorites.map((f) => f.toSynoFile()).toList();
                final startIndex = favorites.indexOf(item);
                await musicService.playPlaylist(playlist, startIndex, authService.baseUrl!, authService.sid!);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${item.name} 재생 시작 (${playlist.length}곡)'), duration: const Duration(seconds: 1)),
                  );
                }
              }
            }
          },
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return '방금 전 추가됨';
    if (diff.inHours < 1) return '${diff.inMinutes}분 전 추가됨';
    if (diff.inDays < 1) return '${diff.inHours}시간 전 추가됨';
    return '${date.month}월 ${date.day}일 추가됨';
  }
}
