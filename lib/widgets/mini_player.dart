import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/music_service.dart';

class MiniPlayer extends StatelessWidget {
  final VoidCallback onTap;

  const MiniPlayer({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Consumer<MusicService>(
      builder: (context, music, _) {
        final song = music.currentSong;
        if (song == null) return const SizedBox();

        final title = song.name.contains('.')
            ? song.name.substring(0, song.name.lastIndexOf('.'))
            : song.name;

        final progress = music.duration.inMilliseconds > 0
            ? music.position.inMilliseconds / music.duration.inMilliseconds
            : 0.0;

        return GestureDetector(
          onTap: onTap,
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C1E).withOpacity(0.92),
                  border: const Border(
                    top: BorderSide(color: Color(0x14FFFFFF), width: 0.5),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ── 컨텐츠 영역 ──
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          // 앨범 아트
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFFFF2D55), Color(0xFFBF5AF2)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFF2D55).withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.music_note_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),

                          // 제목 + 진행 시간
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  MusicService.formatDuration(music.position),
                                  style: const TextStyle(
                                    color: Color(0x99EBEBF5),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // 재생/일시정지
                          GestureDetector(
                            onTap: () {
                              if (music.isPlaying) {
                                music.pause();
                              } else {
                                music.play();
                              }
                            },
                            child: Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              child: Icon(
                                music.isPlaying
                                    ? Icons.pause_circle_filled
                                    : Icons.play_circle_fill,
                                color: const Color(0xFFFF2D55),
                                size: 34,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),

                          // 다음 곡
                          GestureDetector(
                            onTap: music.skipToNext,
                            child: Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.forward_10_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── 진행 바 ──
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: progress.clamp(0.0, 1.0),
                          backgroundColor: const Color(0xFF3A3A3C),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFFF2D55)),
                          minHeight: 2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
