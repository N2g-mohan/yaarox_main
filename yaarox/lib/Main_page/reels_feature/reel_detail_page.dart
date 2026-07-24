import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
// import '../Api_services/api_config.dart';

class ReelDetailPage extends StatefulWidget {
  final Map<String, dynamic> reel;

  const ReelDetailPage({super.key, required this.reel});

  @override
  State<ReelDetailPage> createState() => _ReelDetailPageState();
}

class _ReelDetailPageState extends State<ReelDetailPage> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    final videoUrl = widget.reel['videoUrl']?.toString() ?? '';
    if (videoUrl.isEmpty) return;

    final absoluteUrl = _toAbsoluteUrl(videoUrl);
    _controller = VideoPlayerController.networkUrl(Uri.parse(absoluteUrl));
    await _controller!.initialize();
    setState(() {
      _isInitialized = true;
    });
    _controller!.play();
    _controller!.setLooping(true);
  }

  String _toAbsoluteUrl(String url) {
    if (url.startsWith('http')) return url;
    if (url.startsWith('/')) return 'http://10.0.2.2:5000$url';
    return 'http://10.0.2.2:5000/$url';
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final username = widget.reel['userId']?['username'] ?? 'Unknown';
    final profilePic = widget.reel['userId']?['profilePicture'];
    final createdAt = widget.reel['createdAt']?.toString() ?? '';
    final title = widget.reel['title'] ?? '';
    final description = widget.reel['description'] ?? '';
    final likes = widget.reel['likes'] ?? 0;
    final comments = (widget.reel['comments'] as List?)?.length ?? 0;
    final views = widget.reel['views'] ?? 0;
    final duration = widget.reel['duration'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reel Details'),
        backgroundColor: Colors.black,
      ),
      backgroundColor: Colors.black,
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.grey.shade800,
                  backgroundImage:
                      profilePic != null && profilePic.toString().isNotEmpty
                      ? NetworkImage(_toAbsoluteUrl(profilePic.toString()))
                      : null,
                  child: profilePic == null || profilePic.toString().isEmpty
                      ? const Icon(Icons.person, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        username,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        createdAt,
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AspectRatio(
            aspectRatio: 9 / 16,
            child: _isInitialized && _controller != null
                ? VideoPlayer(_controller!)
                : Container(
                    color: Colors.grey.shade900,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                if (description.toString().isNotEmpty)
                  Text(
                    description,
                    style: TextStyle(color: Colors.grey.shade200, fontSize: 14),
                  ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildStatItem(Icons.favorite, likes.toString()),
                    _buildStatItem(Icons.comment, comments.toString()),
                    _buildStatItem(Icons.remove_red_eye, views.toString()),
                  ],
                ),
                const SizedBox(height: 12),
                _buildStatItem(Icons.timer, '${duration}s'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, color: Colors.white70, size: 18),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
