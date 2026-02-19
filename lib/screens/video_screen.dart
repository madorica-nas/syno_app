import 'package:flutter/material.dart';
import 'file_screen.dart';
import '../services/file_service.dart';

class VideoScreen extends StatelessWidget {
  const VideoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FileScreen(filterType: FileType.video);
  }
}
