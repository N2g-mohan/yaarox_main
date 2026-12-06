import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:video_player/video_player.dart';
import '../../Api_services/reel_service.dart';
import 'reel_edit_page.dart';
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

  late Map<String, dynamic> _reelData;

  @override
  void initState() {
    super.initState();
    _reelData = Map<String, dynamic>.from(widget.reel);
    _initializeVideo();
  }

  Future<void> _recordReelView() async {
    final reelId =
        _reelData['_id']?.toString() ?? _reelData['id']?.toString() ?? '';
    if (reelId.isEmpty) return;

    final duration = _controller?.value.duration.inSeconds ?? 0;
    final response = await ReelService().recordReelView(
      reelId,
      duration: duration,
    );
    final data = response.data;

    if (response.success && data != null) {
      setState(() {
        _reelData = {..._reelData, ...data};
      });
    }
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
    _recordReelView();
  }

  Future<void> _openEditorPage() async {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReelEditorPage(reel: _reelData)),
    );
  }

  String _toAbsoluteUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    if (trimmed.startsWith('http://localhost') ||
        trimmed.startsWith('https://localhost') ||
        trimmed.startsWith('http://127.0.0.1') ||
        trimmed.startsWith('https://127.0.0.1')) {
      return trimmed
          .replaceFirst('http://localhost', 'http://10.0.2.2')
          .replaceFirst('https://localhost', 'http://10.0.2.2')
          .replaceFirst('http://127.0.0.1', 'http://10.0.2.2')
          .replaceFirst('https://127.0.0.1', 'http://10.0.2.2');
    }

    if (trimmed.startsWith('http')) return trimmed;
    if (trimmed.startsWith('/')) return 'http://10.0.2.2:5000$trimmed';
    return 'http://10.0.2.2:5000/$trimmed';
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final username = _reelData['userId']?['username'] ?? 'Unknown';
    final profilePic = _reelData['userId']?['profilePicture'];
    final createdAt = _reelData['createdAt']?.toString() ?? '';
    final title =
        _reelData['caption']?.toString() ??
        _reelData['title']?.toString() ??
        '';
    final description = _reelData['caption']?.toString().isNotEmpty == true
        ? _reelData['description']?.toString() ?? ''
        : _reelData['description']?.toString() ?? '';
    final likes = _reelData['likes'] ?? 0;
    final comments = (_reelData['comments'] as List?)?.length ?? 0;
    final views = _reelData['views'] ?? 0;
    final duration = _reelData['duration'] ?? 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        Navigator.pop(context, _reelData);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: Container(
                color: Colors.black,
                child: _isInitialized && _controller != null
                    ? FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: _controller!.value.size.width > 0
                              ? _controller!.value.size.width.toDouble()
                              : MediaQuery.of(context).size.width,
                          height: _controller!.value.size.height > 0
                              ? _controller!.value.size.height.toDouble()
                              : MediaQuery.of(context).size.height,
                          child: VideoPlayer(_controller!),
                        ),
                      )
                    : const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 12),
                            Text(
                              'Loading reel...',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 16,
              child: CircleAvatar(
                radius: 22,
                backgroundColor: Colors.black.withValues(alpha: 0.55),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context, _reelData),
                ),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                child: Column(
                  children: [
                    const Spacer(),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.88),
                          ],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: Colors.grey.shade800,
                                backgroundImage:
                                    profilePic != null &&
                                        profilePic.toString().isNotEmpty
                                    ? NetworkImage(
                                        _toAbsoluteUrl(profilePic.toString()),
                                      )
                                    : null,
                                child:
                                    profilePic == null ||
                                        profilePic.toString().isEmpty
                                    ? const Icon(
                                        Icons.person,
                                        color: Colors.white,
                                      )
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
                          const SizedBox(height: 12),
                          if (title.isNotEmpty)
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
                              style: TextStyle(
                                color: Colors.grey.shade200,
                                fontSize: 14,
                              ),
                            ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: _openEditorPage,
                              icon: const Icon(
                                Icons.content_cut_rounded,
                                size: 18,
                              ),
                              label: const Text('Cut Reel'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.luxuryBlue,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildStatItem(Icons.favorite, likes.toString()),
                              _buildStatItem(
                                Icons.comment,
                                comments.toString(),
                              ),
                              _buildStatItem(
                                Icons.remove_red_eye,
                                views.toString(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildStatItem(Icons.timer, '${duration}s'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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
