import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/search_service.dart';
import '../services/file_service.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedType = 'all'; // all, music, video, file

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchService = context.watch<SearchService>();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('검색', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
        iconTheme: const IconThemeData(color: Color(0xFFFF2D55)),
      ),
      body: Column(
        children: [
          // 검색 입력창
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              decoration: InputDecoration(
                hintText: '파일, 음악, 영상 검색...',
                hintStyle: const TextStyle(color: Color(0x4DEBEBF5)),
                prefixIcon: const Icon(Icons.search, color: Color(0xFFFF2D55)),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Color(0x99EBEBF5)),
                        onPressed: () {
                          _searchController.clear();
                          searchService.clearResults();
                          setState(() {});
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFF1C1C1E),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onChanged: (value) => setState(() {}),
            ),
          ),

          // 타입 필터
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _buildFilterChip('전체', 'all'),
                _buildFilterChip('음악', 'music'),
                _buildFilterChip('영상', 'video'),
                _buildFilterChip('파일', 'file'),
              ],
            ),
          ),

          const Divider(color: Color(0x14FFFFFF), height: 1),

          Expanded(
            child: _searchController.text.isEmpty
                ? _buildSearchHistory(searchService)
                : _buildSearchResults(searchService),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String type) {
    final isSelected = _selectedType == type;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _selectedType = type),
        backgroundColor: const Color(0xFF1C1C1E),
        selectedColor: const Color(0xFFFF2D55).withOpacity(0.2),
        checkmarkColor: const Color(0xFFFF2D55),
        side: BorderSide(
          color: isSelected ? const Color(0xFFFF2D55) : const Color(0x14FFFFFF),
        ),
        labelStyle: TextStyle(
          color: isSelected ? const Color(0xFFFF2D55) : const Color(0x99EBEBF5),
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _buildSearchHistory(SearchService searchService) {
    if (searchService.history.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 64, color: Color(0x26FFFFFF)),
            SizedBox(height: 16),
            Text('검색 기록이 없습니다', style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 16)),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('최근 검색', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
              TextButton(
                onPressed: () => searchService.clearHistory(),
                child: const Text('모두 삭제', style: TextStyle(color: Color(0xFFFF2D55))),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: searchService.history.length,
            separatorBuilder: (_, __) => const Divider(color: Color(0x14FFFFFF), height: 1, indent: 56),
            itemBuilder: (context, index) {
              final item = searchService.history[index];
              return ListTile(
                leading: const Icon(Icons.history, color: Color(0x4DEBEBF5), size: 20),
                title: Text(item.query, style: const TextStyle(color: Colors.white)),
                subtitle: Text(_formatDate(item.timestamp), style: const TextStyle(fontSize: 12, color: Color(0x4DEBEBF5))),
                trailing: IconButton(
                  icon: const Icon(Icons.close, color: Color(0x4DEBEBF5), size: 18),
                  onPressed: () => searchService.removeFromHistory(item.query),
                ),
                onTap: () {
                  _searchController.text = item.query;
                  setState(() {});
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchResults(SearchService searchService) {
    if (searchService.isSearching) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFFF2D55)));
    }

    if (searchService.searchResults.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: Color(0x26FFFFFF)),
            SizedBox(height: 16),
            Text('검색 결과가 없습니다', style: TextStyle(color: Color(0x4DEBEBF5), fontSize: 16)),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: searchService.searchResults.length,
      separatorBuilder: (_, __) => const Divider(color: Color(0x14FFFFFF), height: 1, indent: 72),
      itemBuilder: (context, index) {
        final file = searchService.searchResults[index];
        final color = file.type == FileType.music
            ? const Color(0xFFFF2D55)
            : file.type == FileType.video
                ? const Color(0xFF30D158)
                : const Color(0x99EBEBF5);
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: Icon(
              file.type == FileType.music ? Icons.music_note_rounded
                  : file.type == FileType.video ? Icons.videocam_rounded
                  : Icons.insert_drive_file_rounded,
              color: color, size: 22,
            ),
          ),
          title: Text(file.name, style: const TextStyle(color: Colors.white, fontSize: 14)),
          subtitle: Text(file.path, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0x4DEBEBF5))),
          onTap: () {},
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return '방금';
    if (diff.inHours < 1) return '${diff.inMinutes}분 전';
    if (diff.inDays < 1) return '${diff.inHours}시간 전';
    if (diff.inDays < 7) return '${diff.inDays}일 전';
    return '${date.month}/${date.day}';
  }
}
