import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/playback_history_service.dart';
import '../services/music_service.dart';
import '../services/auth_service.dart';
import 'music_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final historyService = context.watch<PlaybackHistoryService>();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          '재생 기록',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        iconTheme: const IconThemeData(color: Color(0xFFFF2D55)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz, color: Color(0x99EBEBF5)),
            color: const Color(0xFF2C2C2E),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (value) {
              if (value == 'clear') _showClearDialog(context, historyService);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'clear', child: Text('모든 기록 삭제', style: TextStyle(color: Colors.white))),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFFF2D55),
          indicatorWeight: 2,
          labelColor: const Color(0xFFFF2D55),
          unselectedLabelColor: const Color(0x99EBEBF5),
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          tabs: const [
            Tab(icon: Icon(Icons.history, size: 18), text: '최근 재생'),
            Tab(icon: Icon(Icons.trending_up, size: 18), text: '많이 재생'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildRecentHistory(historyService),
          _buildMostPlayed(historyService),
        ],
      ),
    );
  }

  Widget _buildRecentHistory(PlaybackHistoryService historyService) {
    final history = historyService.recentHistory;
    if (history.isEmpty) return _buildEmptyState('재생 기록이 없습니다', Icons.history);
    return ListView.separated(
      padding: const EdgeInsets.only(top: 8, bottom: 100),
      itemCount: history.length,
      separatorBuilder: (_, __) => const Divider(color: Color(0x14FFFFFF), height: 1, indent: 72),
      itemBuilder: (context, index) => _buildHistoryTile(history[index], showPlayCount: false),
    );
  }

  Widget _buildMostPlayed(PlaybackHistoryService historyService) {
    final mostPlayed = historyService.mostPlayed.take(50).toList();
    if (mostPlayed.isEmpty) return _buildEmptyState('재생 기록이 없습니다', Icons.trending_up);
    return ListView.separated(
      padding: const EdgeInsets.only(top: 8, bottom: 100),
      itemCount: mostPlayed.length,
      separatorBuilder: (_, __) => const Divider(color: Color(0x14FFFFFF), height: 1, indent: 72),
      itemBuilder: (context, index) => _buildHistoryTile(mostPlayed[index], showPlayCount: true, rank: index + 1),
    );
  }

  Widget _buildHistoryTile(PlaybackHistoryItem item, {bool showPlayCount = false, int? rank}) {
    final isMusic = item.type == 'music';
    final iconColor = isMusic ? const Color(0xFFFF2D55) : const Color(0xFF30D158);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 48, height: 48,
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: rank != null && rank <= 3
            ? Center(
                child: Text(
                  '$rank',
                  style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold,
                    color: rank == 1 ? Colors.amber : rank == 2 ? Colors.grey.shade400 : const Color(0xFFCD7F32),
                  ),
                ),
              )
            : Icon(isMusic ? Icons.music_note_rounded : Icons.video_file, color: iconColor, size: 22),
      ),
      title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 14)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_formatDate(item.playedAt), style: const TextStyle(fontSize: 12, color: Color(0x4DEBEBF5))),
          if (showPlayCount)
            Text('${item.playCount}회 재생',
                style: const TextStyle(fontSize: 12, color: Color(0xFFFF2D55), fontWeight: FontWeight.w600)),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (item.position != null && item.duration != null)
            Text(
              '${MusicService.formatDuration(item.position!)} / ${MusicService.formatDuration(item.duration!)}',
              style: const TextStyle(fontSize: 11, color: Color(0x4DEBEBF5)),
            ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.play_arrow_rounded, color: Color(0xFFFF2D55), size: 26),
            onPressed: () => _playItem(item),
          ),
        ],
      ),
      onTap: () => _playItem(item),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: const Color(0x26FFFFFF)),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(color: Color(0x4DEBEBF5), fontSize: 16)),
        ],
      ),
    );
  }

  void _playItem(PlaybackHistoryItem item) {
    final auth = context.read<AuthService>();
    final music = context.read<MusicService>();

    if (auth.baseUrl == null || auth.sid == null) return;

    final synoFile = item.toSynoFile();
    music.playSingle(synoFile, auth.baseUrl!, auth.sid!);
  }

  void _showClearDialog(BuildContext context, PlaybackHistoryService service) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('재생 기록 삭제', style: TextStyle(color: Colors.white)),
        content: const Text('모든 재생 기록을 삭제하시겠습니까?', style: TextStyle(color: Color(0x99EBEBF5))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Color(0x99EBEBF5))),
          ),
          TextButton(
            onPressed: () {
              service.clearHistory();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('모든 재생 기록이 삭제되었습니다')),
              );
            },
            child: const Text('삭제', style: TextStyle(color: Color(0xFFFF2D55))),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return '방금 전';
    if (diff.inHours < 1) return '${diff.inMinutes}분 전';
    if (diff.inDays < 1) return '${diff.inHours}시간 전';
    if (diff.inDays < 7) return '${diff.inDays}일 전';
    if (diff.inDays < 30) return '${diff.inDays ~/ 7}주 전';
    return '${date.month}월 ${date.day}일';
  }
}
