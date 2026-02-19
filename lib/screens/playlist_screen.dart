import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/playlist_service.dart';
import '../services/music_service.dart';
import '../services/auth_service.dart';
import '../services/file_service.dart';
import 'music_screen.dart';

class PlaylistScreen extends StatelessWidget {
  const PlaylistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          '플레이리스트',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFFFF2D55)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded, color: Color(0xFFFF2D55)),
            onPressed: () => _showCreatePlaylistDialog(context),
          ),
        ],
      ),
      body: Consumer<PlaylistService>(
        builder: (context, playlistService, _) {
          final playlists = playlistService.playlists;
          
          if (playlists.isEmpty) {
            return _buildEmptyState(context);
          }
          
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: playlists.length,
            itemBuilder: (context, index) {
              final playlist = playlists[index];
              return _PlaylistCard(
                playlist: playlist,
                onTap: () => _openPlaylistDetail(context, playlist),
                onMore: () => _showPlaylistOptions(context, playlist),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.playlist_play_rounded, size: 80, color: Color(0x26FFFFFF)),
          const SizedBox(height: 20),
          const Text('플레이리스트가 없습니다', style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 16)),
          const SizedBox(height: 8),
          const Text('새 플레이리스트를 만들어 음악을 추가하세요',
              style: TextStyle(color: Color(0x33EBEBF5), fontSize: 13)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _showCreatePlaylistDialog(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('플레이리스트 만들기'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF2D55),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreatePlaylistDialog(BuildContext context) {
    final controller = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('새 플레이리스트', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: '플레이리스트 이름',
            hintStyle: TextStyle(color: Color(0x4DEBEBF5)),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0x14FFFFFF))),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFFF2D55))),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Color(0x99EBEBF5))),
          ),
          TextButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                await context.read<PlaylistService>().createPlaylist(name);
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('"$name" 플레이리스트가 생성되었습니다')),
                  );
                }
              }
            },
            child: const Text('만들기', style: TextStyle(color: Color(0xFFFF2D55))),
          ),
        ],
      ),
    );
  }

  void _showPlaylistOptions(BuildContext context, Playlist playlist) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 8),
              width: 40, height: 4,
              decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)),
            ),
            ListTile(
              leading: const Icon(Icons.edit, color: Color(0x99EBEBF5)),
              title: const Text('이름 변경', style: TextStyle(color: Colors.white)),
              onTap: () { Navigator.pop(context); _showRenamePlaylistDialog(context, playlist); },
            ),
            ListTile(
              leading: const Icon(Icons.play_arrow, color: Color(0xFFFF2D55)),
              title: const Text('전체 재생', style: TextStyle(color: Colors.white)),
              onTap: () { Navigator.pop(context); _playPlaylist(context, playlist); },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Color(0xFFFF2D55)),
              title: const Text('삭제', style: TextStyle(color: Color(0xFFFF2D55))),
              onTap: () { Navigator.pop(context); _showDeleteConfirmDialog(context, playlist); },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showRenamePlaylistDialog(BuildContext context, Playlist playlist) {
    final controller = TextEditingController(text: playlist.name);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('이름 변경', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: '새 이름',
            hintStyle: TextStyle(color: Color(0x4DEBEBF5)),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0x14FFFFFF))),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFFF2D55))),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소', style: TextStyle(color: Color(0x99EBEBF5)))),
          TextButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty && name != playlist.name) {
                await context.read<PlaylistService>().renamePlaylist(playlist.id, name);
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('변경', style: TextStyle(color: Color(0xFFFF2D55))),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, Playlist playlist) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('플레이리스트 삭제', style: TextStyle(color: Colors.white)),
        content: Text('"${playlist.name}" 플레이리스트를 삭제하시겠습니까?', style: const TextStyle(color: Color(0x99EBEBF5))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소', style: TextStyle(color: Color(0x99EBEBF5)))),
          TextButton(
            onPressed: () async {
              await context.read<PlaylistService>().deletePlaylist(playlist.id);
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('"${playlist.name}" 플레이리스트가 삭제되었습니다')));
              }
            },
            child: const Text('삭제', style: TextStyle(color: Color(0xFFFF2D55))),
          ),
        ],
      ),
    );
  }

  void _openPlaylistDetail(BuildContext context, Playlist playlist) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PlaylistDetailScreen(playlist: playlist),
      ),
    );
  }

  void _playPlaylist(BuildContext context, Playlist playlist) async {
    if (playlist.songs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('플레이리스트에 곡이 없습니다')),
      );
      return;
    }

    final auth = context.read<AuthService>();
    final musicService = context.read<MusicService>();
    
    // Convert PlaylistSongs to SynoFiles
    final songs = playlist.songs.map((s) => s.toSynoFile()).toList();
    
    await musicService.playPlaylist(songs, 0, auth.baseUrl!, auth.sid!);
    
    if (context.mounted) {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const FullMusicPlayer(),
          transitionsBuilder: (_, anim, __, child) => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      );
    }
  }
}

class _PlaylistCard extends StatelessWidget {
  final Playlist playlist;
  final VoidCallback onTap;
  final VoidCallback onMore;

  const _PlaylistCard({
    required this.playlist,
    required this.onTap,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 1),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x14FFFFFF), width: 1)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        onTap: onTap,
        leading: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFBF5AF2), Color(0xFFFF2D55)],
            ),
          ),
          child: const Icon(Icons.queue_music_rounded, color: Colors.white, size: 26),
        ),
        title: Text(
          playlist.name,
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${playlist.songCount}곡 · ${_formatDate(playlist.updatedAt)}',
          style: const TextStyle(color: Color(0x4DEBEBF5), fontSize: 12),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert, color: Color(0x4DEBEBF5)),
          onPressed: onMore,
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';
  }
}

// 플레이리스트 상세 화면
class PlaylistDetailScreen extends StatelessWidget {
  final Playlist playlist;

  const PlaylistDetailScreen({
    super.key,
    required this.playlist,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          playlist.name,
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
        ),
        iconTheme: const IconThemeData(color: Color(0xFFFF2D55)),
        actions: [
          IconButton(
            icon: const Icon(Icons.play_arrow_rounded, color: Color(0xFFFF2D55)),
            onPressed: () => _playPlaylist(context),
          ),
        ],
      ),
      body: Consumer<PlaylistService>(
        builder: (context, playlistService, _) {
          // Get updated playlist data
          final updatedPlaylist = playlistService.getPlaylist(playlist.id);
          final songs = updatedPlaylist?.songs ?? playlist.songs;
          
          if (songs.isEmpty) {
            return _buildEmptyState(context);
          }
          
          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 120),
            itemCount: songs.length,
            itemBuilder: (context, index) {
              final song = songs[index];
              return _PlaylistSongTile(
                song: song,
                index: index,
                onRemove: () => _removeSong(context, song),
                onTap: () => _playFromIndex(context, songs, index),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.music_off_rounded, size: 64, color: Color(0x26FFFFFF)),
          SizedBox(height: 16),
          Text('플레이리스트가 비어있습니다', style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 15)),
          SizedBox(height: 8),
          Text('음악 목록에서 곡을 추가해보세요', style: TextStyle(color: Color(0x33EBEBF5), fontSize: 13)),
        ],
      ),
    );
  }

  void _playPlaylist(BuildContext context) async {
    final updatedPlaylist = context.read<PlaylistService>().getPlaylist(playlist.id);
    final songs = updatedPlaylist?.songs ?? playlist.songs;
    
    if (songs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('플레이리스트에 곡이 없습니다')),
      );
      return;
    }

    final auth = context.read<AuthService>();
    final musicService = context.read<MusicService>();
    
    final synoFiles = songs.map((s) => s.toSynoFile()).toList();
    await musicService.playPlaylist(synoFiles, 0, auth.baseUrl!, auth.sid!);
    
    if (context.mounted) {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const FullMusicPlayer(),
          transitionsBuilder: (_, anim, __, child) => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      );
    }
  }

  void _playFromIndex(BuildContext context, List<PlaylistSong> songs, int index) async {
    final auth = context.read<AuthService>();
    final musicService = context.read<MusicService>();
    
    final synoFiles = songs.map((s) => s.toSynoFile()).toList();
    await musicService.playPlaylist(synoFiles, index, auth.baseUrl!, auth.sid!);
    
    if (context.mounted) {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const FullMusicPlayer(),
          transitionsBuilder: (_, anim, __, child) => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      );
    }
  }

  void _removeSong(BuildContext context, PlaylistSong song) async {
    await context.read<PlaylistService>().removeSongFromPlaylist(playlist.id, song.path);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${song.name}"이(가) 제거되었습니다')),
      );
    }
  }
}

class _PlaylistSongTile extends StatelessWidget {
  final PlaylistSong song;
  final int index;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  const _PlaylistSongTile({
    required this.song,
    required this.index,
    required this.onRemove,
    required this.onTap,
  });

  String _cleanName(String name) {
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicService>();
    final isPlaying = music.currentSong?.path == song.path;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: onTap,
      leading: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
            colors: isPlaying
                ? [const Color(0xFFFF2D55), const Color(0xFFBF5AF2)]
                : [const Color(0xFF2C2C2E), const Color(0xFF1C1C1E)],
          ),
        ),
        child: Center(
          child: Text(
            '${index + 1}',
            style: TextStyle(
              color: isPlaying ? Colors.white : const Color(0x4DEBEBF5),
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      title: Text(
        _cleanName(song.name),
        style: TextStyle(
          color: isPlaying ? const Color(0xFFFF2D55) : Colors.white,
          fontSize: 14,
          fontWeight: isPlaying ? FontWeight.w600 : FontWeight.normal,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        song.extension.toUpperCase(),
        style: const TextStyle(color: Color(0x4DEBEBF5), fontSize: 11),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isPlaying && music.isPlaying)
            const Icon(Icons.volume_up_rounded, color: Color(0xFFFF2D55), size: 18),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, color: Color(0x4DEBEBF5), size: 20),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
