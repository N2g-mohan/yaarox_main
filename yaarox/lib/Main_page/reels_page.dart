import 'package:flutter/material.dart';
import 'dart:math';
import 'package:video_player/video_player.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'massage_page.dart';
import 'friends_page.dart';
import 'home_page.dart';
import 'post_screen/post_reel_upload.dart';
import 'profile_page.dart';
import '../Api_services/message_service.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/user_service.dart';
import '../Api_services/api_config.dart';

String? normalizeImageUrl(dynamic imageValue) {
  final raw = imageValue?.toString().trim();
  final absoluteUrl = getAbsoluteImageUrl(raw);
  if (absoluteUrl.isEmpty) return null;
  return absoluteUrl;
}

ImageProvider<Object>? safeNetworkImageProvider(dynamic imageValue) {
  final url = normalizeImageUrl(imageValue);
  if (url == null) return null;
  return NetworkImage(url);
}

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  final int _currentIndex = 1;
  bool isForYouSelected = true;
  List<Map<String, dynamic>> reels = [];
  bool isLoadingReels = false;
  late ReelService reelService;
  final UserService userService = UserService();
  String? currentUserId;
  Set<String> followedUsers = {};
  Set<String> _savedReelIds = {};
  late PageController _pageController;
  int _currentReelIndex = 0;
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _hasVideoError = false;
  String? _videoErrorMessage;
  bool _autoScrollEnabled = false; // default off
  DateTime? _lastBackPressed;

  @override
  void initState() {
    super.initState();
    reelService = ReelService();
    _pageController = PageController();
    _loadCurrentUser();
    _loadReels();
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _pageController.dispose();
    super.dispose();
  }

  /// ✅ Get current user ID
  Future<void> _loadCurrentUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUserId = prefs.getString('userId');
      if (!mounted) return;
      setState(() {
        currentUserId = savedUserId;
      });
      // populate following list
      await _loadFollowing();
      await _loadSavedReelIds();
    } catch (e) {
      debugPrint('❌ Error loading current user: $e');
    }
  }

  // ✅ Load the list of users the current user is following
  Future<void> _loadFollowing() async {
    if (currentUserId == null || currentUserId!.isEmpty) return;

    try {
      final response = await userService.getFollowing(currentUserId!);
      if (response.success && response.data != null) {
        final followingList = response.data!;
        setState(() {
          followedUsers = followingList
              .map((u) => (u['_id']?.toString() ?? u['id']?.toString() ?? ''))
              .where((id) => id.isNotEmpty)
              .toSet();
        });
        debugPrint('✅ Loaded following (reels): ${followedUsers.length} users');
      }
    } catch (e) {
      debugPrint('❌ Error loading following list (reels): $e');
    }
  }

  // Normalize a user field which may be a String id or a Map
  Map<String, dynamic> _userFromField(dynamic userField) {
    try {
      if (userField == null) return {};
      if (userField is Map<String, dynamic>) return userField;
      if (userField is Map) return Map<String, dynamic>.from(userField);
      if (userField is String) return {'_id': userField};
      return {};
    } catch (e) {
      return {};
    }
  }

  bool _isUserVerified(Map<dynamic, dynamic>? user) {
    if (user == null) return false;
    final status =
        (user['verificationStatus'] ?? user['verification_status'] ?? '')
            .toString()
            .toLowerCase();
    return status == 'verified' || user['isVerified'] == true;
  }

  String _displayNameForUser(Map<String, dynamic> reel, dynamic userField) {
    try {
      final user = _userFromField(userField);

      // Common fields to try
      final candidates = [
        user['username'],
        user['name'],
        user['fullName'],
        user['displayName'],
        reel['username'],
        reel['userName'],
        reel['author'],
      ];

      for (final c in candidates) {
        if (c != null) {
          final s = c.toString().trim();
          if (s.isNotEmpty) return s;
        }
      }

      // Fallback to id-derived label
      final id = user['_id']?.toString() ?? reel['_id']?.toString() ?? '';
      if (id.isNotEmpty) return 'User-${id.substring(0, min(6, id.length))}';

      return 'Unknown User';
    } catch (e) {
      return 'Unknown User';
    }
  }

  /// ✅ Load all reels
  Future<void> _loadReels() async {
    setState(() => isLoadingReels = true);
    try {
      final response = await reelService.getAllReels();
      if (response.success) {
        final reelsData = response.data ?? [];

        // Filter out invalid reels and log data
        final validReels = reelsData.where((r) {
          final videoUrl = r['videoUrl'];
          return videoUrl != null && videoUrl.toString().isNotEmpty;
        }).toList();

        setState(() {
          reels = List<Map<String, dynamic>>.from(validReels);
          isLoadingReels = false;
        });

        debugPrint('✅ Loaded ${reels.length} reels');
        if (reels.isNotEmpty) {
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) {
              _initializeVideoPlayer(reels[0]);
            }
          });
        }
      } else {
        setState(() => isLoadingReels = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(response.error ?? 'Failed to load reels')),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Error loading reels: $e');
      setState(() => isLoadingReels = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  /// ✅ Load saved reels for current user to mark saved state
  Future<void> _loadSavedReelIds() async {
    if (currentUserId == null || currentUserId!.isEmpty) return;

    try {
      final response = await reelService.getSavedReels();
      if (response.success && response.data != null) {
        final savedIds = (response.data as List)
            .map((item) => item['_id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toSet();

        if (!mounted) return;
        setState(() {
          _savedReelIds = savedIds;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading saved reels: $e');
    }
  }

  /// ✅ Toggle reel save / unsave
  Future<void> _toggleReelSave(String reelId, int currentIndex) async {
    if (reelId.isEmpty) return;

    try {
      final response = await reelService.saveReel(reelId);

      final data = response.data;

      if (response.success && data != null) {
        final bool isSaved = _safeBool(data['isSaved'], fallback: false);

        final int saves = _safeInt(
          data['saveCount'] ?? data['saves'] ?? data['save_count'],
          fallback: 0,
        );

        if (!mounted) return;

        setState(() {
          if (isSaved) {
            _savedReelIds.add(reelId);
          } else {
            _savedReelIds.remove(reelId);
          }

          if (currentIndex >= 0 && currentIndex < reels.length) {
            reels[currentIndex] = {
              ...reels[currentIndex],
              'saveCount': saves,
              'saves': saves,
              'isSaved': isSaved,
            };
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isSaved ? 'Reel saved successfully' : 'Reel removed from saved',
            ),
          ),
        );
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.error ?? 'Failed to save reel')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error saving reel: $e')));
    }
  }

  /// ✅ Initialize video player
  Future<void> _initializeVideoPlayer(Map<String, dynamic> reel) async {
    final reelId = reel['_id']?.toString() ?? 'unknown';

    try {
      final videoUrl = reel['videoUrl'];

      if (videoUrl == null || videoUrl.toString().trim().isEmpty) {
        debugPrint('❌ No video URL available for reel $reelId');
        if (mounted) {
          setState(() {
            _isVideoInitialized = false;
            _hasVideoError = true;
            _videoErrorMessage = 'No video URL available';
          });
        }
        return;
      }

      final urlStr = videoUrl.toString().trim();
      final absoluteUrl = _getAbsoluteVideoUrl(urlStr);
      debugPrint('🎥 Initializing video for reel $reelId: $absoluteUrl');

      if (mounted) {
        setState(() {
          _isVideoInitialized = false;
          _hasVideoError = false;
          _videoErrorMessage = null;
        });
      }

      _videoController?.dispose();
      _videoController = VideoPlayerController.networkUrl(
        Uri.parse(absoluteUrl),
      );
      _videoController!.addListener(_onVideoStatusChanged);

      await _videoController!.initialize().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          debugPrint('❌ Video initialization timeout for reel $reelId');
          throw Exception('Video initialization timeout');
        },
      );

      if (!mounted) {
        _videoController?.dispose();
        return;
      }

      await _videoController!.play();
      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
          _hasVideoError = false;
          _videoErrorMessage = null;
        });
      }
      debugPrint('✅ Video initialized and playing: $reelId');
    } catch (e) {
      debugPrint('❌ Error initializing video for reel $reelId: $e');
      if (mounted) {
        setState(() {
          _isVideoInitialized = false;
          _hasVideoError = true;
          _videoErrorMessage = e.toString();
        });
      }
    }
  }

  /// ✅ Get absolute video URL
  String _getAbsoluteVideoUrl(String url) {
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

    if (trimmed.startsWith('http')) {
      return trimmed;
    }

    if (trimmed.startsWith('/')) {
      return 'http://10.0.2.2:5000$trimmed';
    }

    return 'http://10.0.2.2:5000/$trimmed';
  }

  // Format createdAt into a human friendly string
  String _formatCreatedAt(dynamic createdAt) {
    if (createdAt == null) return 'Just now';
    try {
      final s = createdAt.toString();
      final dt = DateTime.tryParse(s);
      if (dt == null) return s;

      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      final day = dt.day;
      final month = months[dt.month - 1];
      final year = dt.year;
      final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final minute = dt.minute.toString().padLeft(2, '0');
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      return '$day $month $year at $hour:$minute $ampm';
    } catch (e) {
      return createdAt.toString();
    }
  }

  /// ✅ Video status listener
  void _onVideoStatusChanged() {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;

    final pos = controller.value.position;
    final dur = controller.value.duration;
    if (dur.inMilliseconds > 0 && pos >= dur) {
      if (_autoScrollEnabled) {
        if (_currentReelIndex < reels.length - 1) {
          _pageController.nextPage(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        }
      } else {
        // Replay the current reel until user manually scrolls
        try {
          controller.seekTo(Duration.zero);
          controller.play();
        } catch (e) {
          // ignore
        }
      }
    }
  }

  bool _isReelLiked(Map<String, dynamic> reel) {
    final currentId = currentUserId;
    if (currentId == null || currentId.isEmpty) return false;

    final likedBy = (reel['likedBy'] as List?) ?? [];
    return likedBy.any((item) {
      if (item is String) return item == currentId;
      if (item is Map) {
        final id = item['_id']?.toString() ?? item['id']?.toString();
        return id == currentId;
      }
      return item.toString() == currentId;
    });
  }

  Future<void> _followUser(String userId) async {
    if (userId.isEmpty) return;

    final response = await userService.followUser(userId);
    if (response.success) {
      setState(() {
        followedUsers.add(userId);
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('User followed! ✅')));
      }
    } else if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: ${response.error}')));
    }
  }

  Future<void> _unfollowUser(String userId) async {
    if (userId.isEmpty) return;

    final response = await userService.unfollowUser(userId);
    if (response.success) {
      setState(() {
        followedUsers.remove(userId);
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('User unfollowed')));
      }
    } else if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: ${response.error}')));
    }
  }

  /// ✅ Like reel
  Future<void> _likeReel(String reelId, int currentIndex) async {
    try {
      final response = await reelService.likeReel(reelId);
      if (response.success && response.data != null) {
        setState(() {
          reels[currentIndex] = response.data ?? reels[currentIndex];
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(response.error ?? 'Failed to like reel')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  /// ✅ Show comments and allow adding a new one
  Future<void> _addComment(String reelId, int currentIndex) async {
    final TextEditingController commentController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.grey[900],
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final currentReel = reels[currentIndex];
          final commentsList = (currentReel['comments'] as List?) ?? [];

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Comments',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: Icon(Icons.close, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  Divider(color: Colors.white24),
                  Flexible(
                    child: commentsList.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Text(
                              'No comments yet. Be the first!',
                              style: TextStyle(color: Colors.white70),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            itemCount: commentsList.length,
                            itemBuilder: (context, index) {
                              final comment = commentsList[index];
                              final userMap = comment is Map
                                  ? _userFromField(comment['userId'])
                                  : {};
                              final username = _displayNameForUser(
                                currentReel,
                                comment is Map ? comment['userId'] : null,
                              );
                              final profilePicture = userMap['profilePicture']
                                  ?.toString();
                              final commentText = comment is Map
                                  ? comment['comment']?.toString() ?? ''
                                  : comment.toString();

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: Colors.white12,
                                      backgroundImage:
                                          profilePicture != null &&
                                              profilePicture.isNotEmpty
                                          ? NetworkImage(
                                              _getAbsoluteVideoUrl(
                                                profilePicture,
                                              ),
                                            )
                                          : null,
                                      child:
                                          profilePicture == null ||
                                              profilePicture.isEmpty
                                          ? Text(
                                              username.isNotEmpty
                                                  ? username[0].toUpperCase()
                                                  : 'U',
                                              style: TextStyle(
                                                color: Colors.white,
                                              ),
                                            )
                                          : null,
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  username,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (_isUserVerified(userMap)) ...[
                                                const SizedBox(width: 4),
                                                const VerifiedBadge(size: 13),
                                              ],
                                            ],
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            commentText,
                                            style: TextStyle(
                                              color: Colors.white70,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  Divider(color: Colors.white24),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: commentController,
                            style: TextStyle(color: Colors.white),
                            maxLines: 2,
                            decoration: InputDecoration(
                              hintText: 'Write a comment...',
                              hintStyle: TextStyle(color: Colors.grey[500]),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.grey[700]!,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.grey[700]!,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.blue),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () async {
                            final trimmed = commentController.text.trim();
                            if (trimmed.isEmpty) return;

                            final response = await reelService.addComment(
                              reelId,
                              trimmed,
                            );

                            if (response.success) {
                              if (sheetContext.mounted) {
                                setState(() {
                                  reels[currentIndex] =
                                      response.data ?? reels[currentIndex];
                                });
                                setSheetState(() {});
                                commentController.clear();
                                ScaffoldMessenger.of(sheetContext).showSnackBar(
                                  SnackBar(content: Text('Comment added!')),
                                );
                              }
                            } else if (sheetContext.mounted) {
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    response.error ?? 'Failed to add comment',
                                  ),
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Icon(Icons.send, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// ✅ Navigate to user profile
  void _navigateToProfile(String userId, String username) {
    final targetId = userId.trim().isNotEmpty
        ? userId.trim()
        : (currentUserId ?? '');
    if (targetId.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfilePage(viewUserId: targetId),
        ),
      );
    }
  }

  void _onTabTapped(int index) {
    if (index == _currentIndex) return;

    Widget destination;
    switch (index) {
      case 0:
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
          (route) => false,
        );
        return;
      case 1:
        return;
      case 2:
        destination = PostPage();
        break;
      case 3:
        destination = FriendsPage();
        break;
      case 4:
        destination = MessagePage();
        break;
      default:
        return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => destination),
    );
  }

  static const Color _bg = Color(0xFF070A13);
  static const Color _surface = Color(0xFF111625);
  static const Color _surfaceSoft = Color(0xFF171D30);
  static const Color _purple = Color(0xFF8B5CF6);
  static const Color _purpleSoft = Color(0xFFA78BFA);
  static const Color _gold = Color(0xFFF4C86A);
  static const Color _text = Color(0xFFF8F8FC);
  static const Color _muted = Color(0xFFA7AEC0);
  static const Color _border = Color(0xFF283046);

  Widget _buildTopTabs() {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        child: Row(
          children: [
            const Text(
              'Reels',
              style: TextStyle(
                color: _text,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const Spacer(),
            Container(
              width: 176,
              height: 40,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.30),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildTab(
                      title: 'For You',
                      selected: isForYouSelected,
                      onTap: () {
                        setState(() {
                          isForYouSelected = true;
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: _buildTab(
                      title: 'Following',
                      selected: !isForYouSelected,
                      onTap: () {
                        setState(() {
                          isForYouSelected = false;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTab({
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(colors: [_purple, _purpleSoft])
              : null,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            color: selected ? Colors.white : _muted,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required Widget icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _surface.withValues(alpha: 0.82),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.30),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: icon,
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: _text,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditReelSheet(
    BuildContext context,
    Map<String, dynamic> reel,
    int index,
  ) async {
    final reelId = reel['_id']?.toString() ?? reel['id']?.toString() ?? '';
    if (reelId.isEmpty) return;

    final titleController = TextEditingController(
      text: reel['caption']?.toString() ?? reel['title']?.toString() ?? '',
    );
    final descriptionController = TextEditingController(
      text: reel['description']?.toString() ?? '',
    );

    String visibility =
        (reel['visibility']?.toString() ??
                reel['privacy']?.toString() ??
                'public')
            .trim()
            .toLowerCase();
    if (visibility.isEmpty) visibility = 'public';

    bool allowComments = _safeBool(reel['allowComments'], fallback: true);
    bool showLikeCount = _safeBool(reel['allowLikes'], fallback: true);
    bool allowShare = _safeBool(reel['allowShare'], fallback: true);
    bool isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                decoration: const BoxDecoration(
                  color: Color(0xFF0F111A),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Edit reel',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: titleController,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Title',
                          labelStyle: const TextStyle(color: Color(0xFF9AA3B2)),
                          filled: true,
                          fillColor: const Color(0xFF171A25),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Description',
                          labelStyle: const TextStyle(color: Color(0xFF9AA3B2)),
                          filled: true,
                          fillColor: const Color(0xFF171A25),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: visibility,
                        dropdownColor: const Color(0xFF171A25),
                        decoration: InputDecoration(
                          labelText: 'Visibility',
                          labelStyle: const TextStyle(color: Color(0xFF9AA3B2)),
                          filled: true,
                          fillColor: const Color(0xFF171A25),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'public',
                            child: Text('Public'),
                          ),
                          DropdownMenuItem(
                            value: 'followers',
                            child: Text('Followers'),
                          ),
                          DropdownMenuItem(
                            value: 'private',
                            child: Text('Private'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setSheetState(() {
                              visibility = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Allow comments',
                          style: TextStyle(color: Colors.white),
                        ),
                        subtitle: const Text(
                          'Turn comments on or off for this reel',
                          style: TextStyle(color: Color(0xFF9AA3B2)),
                        ),
                        value: allowComments,
                        activeThumbColor: const Color(0xFF7557F6),
                        onChanged: (value) {
                          setSheetState(() {
                            allowComments = value;
                          });
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Show like count',
                          style: TextStyle(color: Colors.white),
                        ),
                        subtitle: const Text(
                          'Show or hide the like count on this reel',
                          style: TextStyle(color: Color(0xFF9AA3B2)),
                        ),
                        value: showLikeCount,
                        activeThumbColor: const Color(0xFF7557F6),
                        onChanged: (value) {
                          setSheetState(() {
                            showLikeCount = value;
                          });
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Allow sharing',
                          style: TextStyle(color: Colors.white),
                        ),
                        subtitle: const Text(
                          'Let people share this reel',
                          style: TextStyle(color: Color(0xFF9AA3B2)),
                        ),
                        value: allowShare,
                        activeThumbColor: const Color(0xFF7557F6),
                        onChanged: (value) {
                          setSheetState(() {
                            allowShare = value;
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  setSheetState(() {
                                    isSaving = true;
                                  });

                                  final updatedTitle =
                                      titleController.text.trim().isNotEmpty
                                      ? titleController.text.trim()
                                      : reel['caption']?.toString() ??
                                            reel['title']?.toString() ??
                                            '';
                                  final updatedDescription =
                                      descriptionController.text.trim();

                                  try {
                                    final response = await reelService
                                        .updateReel(
                                          reelId,
                                          title: updatedTitle,
                                          description: updatedDescription,
                                          visibility: visibility,
                                          allowComments: allowComments,
                                          allowLikes: showLikeCount,
                                          allowShare: allowShare,
                                        );

                                    if (!sheetContext.mounted) return;
                                    Navigator.pop(sheetContext);

                                    if (response.success) {
                                      if (index >= 0 && index < reels.length) {
                                        setState(() {
                                          reels[index] = {
                                            ...reels[index],
                                            ...?response.data,
                                            'caption':
                                                response.data?['caption']
                                                    ?.toString() ??
                                                updatedTitle,
                                            'title':
                                                response.data?['title']
                                                    ?.toString() ??
                                                updatedTitle,
                                            'description':
                                                response.data?['description']
                                                    ?.toString() ??
                                                updatedDescription,
                                            'visibility': visibility,
                                            'allowComments': allowComments,
                                            'allowLikes': showLikeCount,
                                            'allowShare': allowShare,
                                          };
                                        });
                                      }

                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Reel updated successfully',
                                          ),
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            response.error ??
                                                'Failed to update reel',
                                          ),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (!mounted) return;
                                    Navigator.pop(sheetContext);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Error updating reel: $e',
                                        ),
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF7557F6),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Save changes',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMoreMenu(Map<String, dynamic> reel, int index) {
    final bool isNotInterested = reel['isNotInterested'] == true;

    return Theme(
      data: Theme.of(context).copyWith(
        popupMenuTheme: PopupMenuThemeData(
          color: _surfaceSoft,
          textStyle: const TextStyle(color: _text),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _border),
          ),
        ),
      ),
      child: PopupMenuButton<int>(
        color: _surfaceSoft,
        elevation: 18,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _border),
        ),
        icon: const Icon(
          Icons.more_horiz_rounded,
          color: Colors.white,
          size: 26,
        ),
        onSelected: (value) async {
          switch (value) {
            case 0:
              final createdAt = reel['createdAt']?.toString();
              final formatted = _formatCreatedAt(createdAt);
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: _surfaceSoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  title: const Text(
                    'Reel details',
                    style: TextStyle(color: _text),
                  ),
                  content: Text(
                    'Posted: $formatted',
                    style: const TextStyle(color: _text),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'OK',
                        style: TextStyle(color: _purpleSoft),
                      ),
                    ),
                  ],
                ),
              );
              break;
            case 1:
              if (mounted) {
                final reelUserId = reel['userId'] is Map
                    ? (reel['userId'] as Map)['_id']?.toString() ??
                          (reel['userId'] as Map)['id']?.toString() ??
                          ''
                    : reel['userId']?.toString() ?? '';
                final isOwner =
                    currentUserId != null && currentUserId == reelUserId;
                if (isOwner) {
                  _showEditReelSheet(context, reel, index);
                } else {
                  final isNotInterested = reel['isNotInterested'] == true;
                  final action = isNotInterested
                      ? 'interested'
                      : 'not-interested';
                  final successMessage = isNotInterested
                      ? 'Saved as interested'
                      : 'Saved as not interested and hidden';

                  Future.delayed(Duration.zero, () async {
                    final response = await reelService.toggleReelPreference(
                      reelId: reel['_id']?.toString() ?? '',
                      action: action,
                    );
                    if (!mounted) return;
                    if (response.success) {
                      if (!isNotInterested) {
                        setState(() {
                          reels.removeAt(index);
                          if (_currentReelIndex >= reels.length) {
                            _currentReelIndex = reels.length - 1;
                          }
                          if (_currentReelIndex < reels.length - 1) {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeInOut,
                            );
                          }
                        });
                      }
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(successMessage)));
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            response.error ?? 'Failed to save preference',
                          ),
                        ),
                      );
                    }
                  });
                }
              }
              break;
            case 3:
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                backgroundColor: Colors.transparent,
                barrierColor: Colors.black.withValues(alpha: 0.72),
                builder: (sheetContext) {
                  final reportController = TextEditingController();
                  final reasons = [
                    'Inappropriate content',
                    'Spam',
                    'Harassment',
                    'Misinformation',
                    'Hate speech',
                    'Other',
                  ];
                  String? selectedReason;
                  bool isSubmitting = false;

                  return StatefulBuilder(
                    builder: (sheetContext, setSheetState) {
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
                        ),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                          decoration: const BoxDecoration(
                            color: Color(0xFF0F111A),
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(30),
                            ),
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 44,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Icon(
                                  Icons.flag_outlined,
                                  color: Color(0xFFFF8D4D),
                                  size: 30,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Report this reel',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Choose the main reason and add any extra details.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF9AA3B2),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                ...reasons.map((reason) {
                                  final isSelected = selectedReason == reason;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: GestureDetector(
                                      onTap: () {
                                        setSheetState(() {
                                          selectedReason = reason;
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(
                                                  0xFFFF8D4D,
                                                ).withValues(alpha: 0.14)
                                              : const Color(0xFF171A25),
                                          borderRadius: BorderRadius.circular(
                                            15,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? const Color(0xFFFF8D4D)
                                                : Colors.white.withValues(
                                                    alpha: 0.07,
                                                  ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              isSelected
                                                  ? Icons
                                                        .radio_button_checked_rounded
                                                  : Icons
                                                        .radio_button_off_rounded,
                                              color: isSelected
                                                  ? const Color(0xFFFF8D4D)
                                                  : const Color(0xFF8E95A8),
                                              size: 18,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                reason,
                                                style: TextStyle(
                                                  color: isSelected
                                                      ? Colors.white
                                                      : const Color(0xFFB8C0CC),
                                                  fontWeight: isSelected
                                                      ? FontWeight.w700
                                                      : FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: reportController,
                                  maxLines: 3,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    hintText: 'Additional details (optional)',
                                    hintStyle: const TextStyle(
                                      color: Color(0xFF7E8595),
                                    ),
                                    filled: true,
                                    fillColor: const Color(0xFF171A25),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton.icon(
                                    onPressed:
                                        selectedReason == null || isSubmitting
                                        ? null
                                        : () async {
                                            setSheetState(() {
                                              isSubmitting = true;
                                            });

                                            final response = await reelService
                                                .reportReel(
                                                  reelId:
                                                      reel['_id']?.toString() ??
                                                      '',
                                                  reason: selectedReason!,
                                                  details:
                                                      reportController.text,
                                                );

                                            if (!mounted) return;
                                            if (sheetContext.mounted) {
                                              Navigator.pop(sheetContext);
                                            }
                                            if (response.success) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Report submitted. Thank you!',
                                                  ),
                                                ),
                                              );
                                            } else {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    response.error ??
                                                        'Failed to submit report',
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                    icon: isSubmitting
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.flag_rounded,
                                            size: 18,
                                          ),
                                    label: Text(
                                      isSubmitting
                                          ? 'Submitting...'
                                          : 'Submit Report',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF8D4D),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              );
              break;
            case 4:
              if (mounted) {
                setState(() {
                  reels.removeAt(index);
                  if (_currentReelIndex >= reels.length) {
                    _currentReelIndex = reels.length - 1;
                  }
                });
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Reel hidden')));
              }
              break;
            case 5:
              setState(() {
                _autoScrollEnabled = !_autoScrollEnabled;
              });
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      _autoScrollEnabled
                          ? 'Auto-scroll enabled'
                          : 'Auto-scroll disabled',
                    ),
                  ),
                );
              }

              if (_autoScrollEnabled &&
                  _videoController != null &&
                  _videoController!.value.isInitialized) {
                final pos = _videoController!.value.position;
                final dur = _videoController!.value.duration;
                if (dur.inMilliseconds > 0 && pos >= dur) {
                  if (_currentReelIndex < reels.length - 1) {
                    _pageController.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  }
                }
              }
              break;
          }
        },
        itemBuilder: (context) => [
          _menuItem(0, Icons.info_outline_rounded, 'Details'),
          _menuItem(
            1,
            isNotInterested ? Icons.thumb_up_alt_outlined : Icons.block_rounded,
            isNotInterested ? 'Interested' : 'Not interested',
          ),
          _menuItem(3, Icons.flag_outlined, 'Report'),
          _menuItem(4, Icons.visibility_off_outlined, 'Hide'),
          PopupMenuItem(
            value: 5,
            child: Row(
              children: [
                const Icon(Icons.autorenew_rounded, size: 18, color: _text),
                const SizedBox(width: 10),
                const Text('Auto-scroll', style: TextStyle(color: _text)),
                const Spacer(),
                _autoScrollEnabled
                    ? const Icon(
                        Icons.check_rounded,
                        color: _purpleSoft,
                        size: 18,
                      )
                    : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<int> _menuItem(int value, IconData icon, String label) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: _text),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: _text)),
        ],
      ),
    );
  }

  int _safeInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }

  bool _safeBool(dynamic value, {bool fallback = true}) {
    if (value == null) return fallback;

    if (value is bool) return value;

    final v = value.toString().trim().toLowerCase();

    if (v == 'true' || v == '1') return true;
    if (v == 'false' || v == '0') return false;

    return fallback;
  }

  Future<void> _shareReel(String reelId, int currentIndex) async {
    if (reelId.isEmpty) return;

    final currentShares = currentIndex >= 0 && currentIndex < reels.length
        ? _safeInt(
            reels[currentIndex]['shareCount'] ??
                reels[currentIndex]['shares'] ??
                reels[currentIndex]['share_count'],
            fallback: 0,
          )
        : 0;

    try {
      final response = await reelService.shareReel(reelId);

      if (!mounted) return;

      if (response.success && response.data != null) {
        final shareCount = _safeInt(
          response.data!['shareCount'],
          fallback: currentShares + 1,
        );

        setState(() {
          if (currentIndex >= 0 && currentIndex < reels.length) {
            reels[currentIndex] = {
              ...reels[currentIndex],
              'shareCount': shareCount,
              'shares': shareCount,
            };
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reel shared successfully')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.error ?? 'Failed to share reel')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error sharing reel: $e')));
    }
  }

  Future<void> _shareReelExternally(
    Map<String, dynamic> reel,
    int index,
  ) async {
    final reelId = reel['_id']?.toString() ?? reel['id']?.toString() ?? '';
    if (reelId.isEmpty) return;

    final text =
        '${reel['caption'] ?? reel['title'] ?? ''}\n\n'
        'See this reel on YaaroX: https://yaarox.app/reel/$reelId';

    await SharePlus.instance.share(ShareParams(text: text));
    await _shareReel(reelId, index);
  }

  Future<void> _shareReelInChat(Map<String, dynamic> reel, int index) async {
    final reelId = reel['_id']?.toString() ?? reel['id']?.toString() ?? '';
    if (reelId.isEmpty) return;

    final messageService = MessageService();
    final userService = UserService();
    final searchController = TextEditingController();
    final List<Map<String, dynamic>> searchResults = [];
    final List<Map<String, dynamic>> followingUsers = [];
    final List<Map<String, dynamic>> selectedUsers = [];
    bool isSearching = false;
    bool hasLoadedFollowing = false;
    bool isSendingShare = false;
    StateSetter? sheetStateSetter;

    Map<String, dynamic> normalizeUserMap(Map<String, dynamic> user) {
      final rawId =
          user['_id']?.toString() ??
          user['id']?.toString() ??
          user['userId']?.toString() ??
          '';
      final id = rawId.isNotEmpty ? rawId : user['userId']?.toString() ?? '';
      return {
        ...user,
        '_id': id,
        'id': id,
        'userId': id,
        'username':
            user['username']?.toString() ??
            user['fullName']?.toString() ??
            'Unknown',
        'profilePicture': user['profilePicture']?.toString() ?? '',
      };
    }

    Future<void> loadFollowingUsers() async {
      if (currentUserId == null || currentUserId!.isEmpty) return;

      try {
        final response = await userService.getFollowing(currentUserId!);
        if (!mounted) return;

        if (response.success && response.data != null) {
          final users = (response.data ?? [])
              .map(
                (item) =>
                    normalizeUserMap(Map<String, dynamic>.from(item as Map)),
              )
              .where((user) => user['_id']?.toString().isNotEmpty == true)
              .toList();

          if (!mounted) return;
          sheetStateSetter?.call(() {
            followingUsers
              ..clear()
              ..addAll(users);

            if (searchController.text.trim().isEmpty) {
              searchResults
                ..clear()
                ..addAll(users);
            }
          });
        }
      } catch (e) {
        debugPrint('❌ Error loading following users (reels): $e');
      }
    }

    Future<void> searchUsers(String query) async {
      final trimmed = query.trim();
      if (trimmed.isEmpty) {
        sheetStateSetter?.call(() {
          searchResults
            ..clear()
            ..addAll(followingUsers);
          isSearching = false;
        });
        return;
      }

      sheetStateSetter?.call(() {
        isSearching = true;
      });

      final response = await userService.searchUsers(trimmed);
      if (!mounted) return;

      if (response.success) {
        final results = (response.data ?? [])
            .map(
              (item) =>
                  normalizeUserMap(Map<String, dynamic>.from(item as Map)),
            )
            .toList();

        sheetStateSetter?.call(() {
          searchResults
            ..clear()
            ..addAll(results);
          isSearching = false;
        });

        if (results.isEmpty && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(trimmed)) {
          final idResponse = await userService.getUserById(trimmed);
          if (!mounted) return;
          if (idResponse.success && idResponse.data != null) {
            sheetStateSetter?.call(() {
              searchResults
                ..clear()
                ..add(
                  normalizeUserMap(Map<String, dynamic>.from(idResponse.data!)),
                );
            });
          }
        }
      } else {
        sheetStateSetter?.call(() {
          searchResults.clear();
          isSearching = false;
        });
      }
    }

    bool isUserSelected(String userId) {
      return selectedUsers.any((u) => u['_id']?.toString() == userId);
    }

    void toggleUserSelection(Map<String, dynamic> user) {
      final userId = user['_id']?.toString() ?? '';
      if (userId.isEmpty) return;

      sheetStateSetter?.call(() {
        final existingIndex = selectedUsers.indexWhere(
          (u) => u['_id']?.toString() == userId,
        );
        if (existingIndex >= 0) {
          selectedUsers.removeAt(existingIndex);
        } else {
          selectedUsers.add(user);
        }
      });
    }

    Future<void> sendToSelectedUsers() async {
      if (selectedUsers.isEmpty) return;

      final navigator = Navigator.of(context);

      sheetStateSetter?.call(() {
        isSendingShare = true;
      });

      final message =
          'Check out this reel on YaaroX:\n'
          'yaarox://reel/$reelId';

      final sendResults = <String, bool>{};

      for (final user in selectedUsers) {
        final userId = user['_id']?.toString() ?? '';
        if (userId.isEmpty) {
          continue;
        }

        final sendResponse = await messageService.sendMessage(
          receiverId: userId,
          content: message,
          messageType: 'reel',
          reelId: reelId,
        );
        sendResults[userId] = sendResponse.success;
      }

      if (!mounted) return;

      if (sendResults.values.every((success) => success)) {
        navigator.pop();
        await _shareReel(reelId, index);
      } else {
        sheetStateSetter?.call(() {
          isSendingShare = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Some shares failed. Please try again.')),
        );
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, sheetSetState) {
            sheetStateSetter = sheetSetState;
            if (!hasLoadedFollowing) {
              hasLoadedFollowing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                await loadFollowingUsers();
              });
            }

            return Container(
              height: MediaQuery.of(sheetContext).size.height * 0.82,
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF11141D),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Share reel in chat',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: searchController,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Search by username or user ID',
                      hintStyle: TextStyle(color: Colors.white54),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Colors.white54,
                      ),
                      filled: true,
                      fillColor: const Color(0xFF161A25),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: searchUsers,
                  ),
                  const SizedBox(height: 14),
                  if (selectedUsers.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B2330),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Recipients',
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: selectedUsers.map((user) {
                              final username =
                                  user['username']?.toString() ?? 'Unknown';
                              return Chip(
                                labelPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 0,
                                ),
                                deleteIcon: const Icon(Icons.close, size: 18),
                                onDeleted: () {
                                  sheetStateSetter?.call(() {
                                    selectedUsers.removeWhere(
                                      (u) =>
                                          u['_id']?.toString() ==
                                          user['_id']?.toString(),
                                    );
                                  });
                                },
                                label: Text('@$username'),
                                backgroundColor: const Color(0xFF232B3B),
                                labelStyle: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  if (isSearching)
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (searchResults.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          searchController.text.trim().isEmpty
                              ? 'Start by selecting someone you follow'
                              : 'No users found',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF161A25),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          itemCount: searchResults.length,
                          separatorBuilder: (_, __) =>
                              const Divider(color: Colors.white12, height: 1),
                          itemBuilder: (context, idx) {
                            final user = searchResults[idx];
                            final userId = user['_id']?.toString() ?? '';
                            final username =
                                user['username']?.toString() ?? 'Unknown';
                            final profilePicture = user['profilePicture']
                                ?.toString();
                            final isSelected = isUserSelected(userId);

                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  if (userId.isEmpty) return;
                                  toggleUserSelection(user);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF2F3A57)
                                        : const Color(0xFF111922),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFF6488CF)
                                          : Colors.transparent,
                                      width: 1.4,
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 6,
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 20,
                                        backgroundColor: const Color(
                                          0xFF1E2230,
                                        ),
                                        backgroundImage:
                                            profilePicture != null &&
                                                profilePicture.isNotEmpty
                                            ? NetworkImage(
                                                getAbsoluteImageUrl(
                                                  profilePicture,
                                                ),
                                              )
                                            : null,
                                        child:
                                            profilePicture == null ||
                                                profilePicture.isEmpty
                                            ? Text(
                                                username.isNotEmpty
                                                    ? username[0].toUpperCase()
                                                    : '?',
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '@$username',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              userId,
                                              style: const TextStyle(
                                                color: Colors.white54,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        isSelected
                                            ? Icons.check_box
                                            : Icons.check_box_outline_blank,
                                        color: isSelected
                                            ? const Color(0xFF90CAF9)
                                            : Colors.white54,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: selectedUsers.isEmpty || isSendingShare
                          ? null
                          : sendToSelectedUsers,
                      icon: isSendingShare
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(
                        isSendingShare
                            ? 'Sending...'
                            : 'Send share to ${selectedUsers.length}',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD9B66F),
                        foregroundColor: const Color(0xFF16151A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showReelShareSheet(Map<String, dynamic> reel, int index) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: const BoxDecoration(
            color: Color(0xFF11141D),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              const SizedBox(height: 18),
              ListTile(
                leading: const Icon(Icons.share_rounded, color: Colors.white),
                title: const Text(
                  'Share to other apps',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Share this reel via WhatsApp, Instagram, YouTube, etc.',
                  style: TextStyle(color: Colors.white70),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _shareReelExternally(reel, index);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.chat_bubble_outline,
                  color: Colors.white,
                ),
                title: const Text(
                  'Share in chat',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Send this reel directly to another user in the app.',
                  style: TextStyle(color: Colors.white70),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _shareReelInChat(reel, index);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReel(Map<String, dynamic> reel, int index) {
    final user = _userFromField(reel['userId']);
    final userId =
        user['_id']?.toString() ??
        user['id']?.toString() ??
        (reel['userId'] is String ? reel['userId'].toString() : '');
    final userName = _displayNameForUser(reel, reel['userId']);
    final userProfilePic = user['profilePicture']?.toString();
    final likes = _safeInt(
      reel['likes'] ?? reel['likeCount'] ?? (reel['likedBy'] as List?)?.length,
    );
    final comments = _safeInt(
      reel['commentsCount'] ??
          reel['commentCount'] ??
          (reel['comments'] as List?)?.length ??
          0,
    );
    final saves = _safeInt(
      reel['saveCount'] ?? reel['saves'] ?? reel['save_count'],
    );
    final shares = _safeInt(
      reel['shareCount'] ?? reel['shares'] ?? reel['share_count'],
    );
    final allowComments = _safeBool(reel['allowComments'], fallback: true);
    final allowLikes = _safeBool(reel['allowLikes'], fallback: true);
    final allowShare = _safeBool(reel['allowShare'], fallback: true);
    final title =
        reel['caption']?.toString() ?? reel['title']?.toString() ?? '';
    final description = reel['description']?.toString() ?? '';
    final isLiked = _isReelLiked(reel);
    final isSaved = _savedReelIds.contains(reel['_id']?.toString() ?? '');
    final isCurrentVideo = _currentReelIndex == index;
    final videoController = _videoController;

    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          color: Colors.black,
          child:
              isCurrentVideo && _isVideoInitialized && videoController != null
              ? GestureDetector(
                  onTap: () {
                    setState(() {
                      if (videoController.value.isPlaying) {
                        videoController.pause();
                      } else {
                        videoController.play();
                      }
                    });
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [
                      Center(
                        child: AspectRatio(
                          aspectRatio: videoController.value.aspectRatio,
                          child: VideoPlayer(videoController),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.20),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.72),
                            ],
                            stops: const [0.0, 0.46, 1.0],
                          ),
                        ),
                      ),
                      if (!videoController.value.isPlaying)
                        Align(
                          alignment: Alignment.center,
                          child: Container(
                            width: 70,
                            height: 70,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.4),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              size: 70,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: _surface.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _border),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _hasVideoError
                              ? Icons.videocam_off_rounded
                              : Icons.video_library_rounded,
                          color: _purpleSoft,
                          size: 54,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _hasVideoError
                              ? (_videoErrorMessage ?? 'Video unavailable')
                              : 'Loading video...',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _muted, fontSize: 14),
                        ),
                        if (isCurrentVideo && !_hasVideoError) ...[
                          const SizedBox(height: 16),
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: _purpleSoft,
                              strokeWidth: 2.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        ),

        Positioned(top: 0, left: 0, right: 0, child: _buildTopTabs()),

        Positioned(
          right: 12,
          bottom: 112,
          child: Column(
            children: [
              Opacity(
                opacity: allowLikes ? 1.0 : 0.4,
                child: _buildActionButton(
                  onTap: () {
                    _likeReel(reel['_id'], index);
                  },
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Icon(
                      isLiked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      key: ValueKey(isLiked),
                      color: isLiked ? Colors.redAccent : Colors.white,
                      size: 27,
                    ),
                  ),
                  label: allowLikes && likes > 0 ? '$likes' : 'Like',
                ),
              ),
              const SizedBox(height: 16),
              Opacity(
                opacity: allowComments ? 1.0 : 0.4,
                child: _buildActionButton(
                  onTap: () {
                    if (!allowComments) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Comments are disabled for this reel'),
                        ),
                      );
                      return;
                    }

                    _addComment(reel['_id'], index);
                  },
                  icon: const Icon(
                    Icons.mode_comment_outlined,
                    color: Colors.white,
                    size: 26,
                  ),
                  label: allowComments && comments > 0
                      ? '$comments'
                      : 'Comment',
                ),
              ),
              const SizedBox(height: 16),
              _buildActionButton(
                onTap: () => _toggleReelSave(reel['_id'], index),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Icon(
                    isSaved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    key: ValueKey(isSaved),
                    color: isSaved ? _gold : Colors.white,
                    size: 26,
                  ),
                ),
                label: saves > 0 ? '$saves' : (isSaved ? 'Saved' : 'Save'),
              ),
              const SizedBox(height: 16),
              Opacity(
                opacity: allowShare ? 1.0 : 0.4,
                child: _buildActionButton(
                  onTap: () {
                    if (!allowShare) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Sharing is disabled for this reel'),
                        ),
                      );
                      return;
                    }

                    _showReelShareSheet(reel, index);
                  },
                  icon: const Icon(
                    Icons.near_me_outlined,
                    color: Colors.white,
                    size: 26,
                  ),
                  label: allowShare && shares > 0 ? '$shares' : 'Share',
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _surface.withValues(alpha: 0.82),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                alignment: Alignment.center,
                child: _buildMoreMenu(reel, index),
              ),
            ],
          ),
        ),

        Positioned(
          left: 12,
          right: 74,
          bottom: 22,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.34),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _navigateToProfile(userId, userName),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: [_gold, _purple]),
                        ),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: _surfaceSoft,
                          backgroundImage: safeNetworkImageProvider(
                            userProfilePic,
                          ),
                          child:
                              userProfilePic == null || userProfilePic.isEmpty
                              ? Text(
                                  userName.isNotEmpty
                                      ? userName[0].toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _navigateToProfile(userId, userName),
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                '@$userName',
                                style: const TextStyle(
                                  color: _text,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_isUserVerified(user)) ...[
                              const SizedBox(width: 5),
                              const VerifiedBadge(size: 15),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (currentUserId != null && currentUserId != userId)
                      SizedBox(
                        height: 35,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: followedUsers.contains(userId)
                                ? null
                                : const LinearGradient(
                                    colors: [_purple, _purpleSoft],
                                  ),
                            color: followedUsers.contains(userId)
                                ? _surfaceSoft
                                : null,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: followedUsers.contains(userId)
                                  ? _border
                                  : Colors.transparent,
                            ),
                          ),
                          child: ElevatedButton(
                            onPressed: () {
                              if (followedUsers.contains(userId)) {
                                _unfollowUser(userId);
                              } else {
                                _followUser(userId);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              elevation: 0,
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              followedUsers.contains(userId)
                                  ? 'Friend'
                                  : 'Follow',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (title.toString().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    title.toString(),
                    style: const TextStyle(
                      color: _text,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (description.toString().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    description.toString(),
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),

        if (isCurrentVideo && _isVideoInitialized && videoController != null)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: VideoProgressIndicator(
              videoController,
              allowScrubbing: true,
              colors: const VideoProgressColors(
                playedColor: _purpleSoft,
                bufferedColor: Color(0x66FFFFFF),
                backgroundColor: Color(0x33000000),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        final now = DateTime.now();
        if (_lastBackPressed != null &&
            now.difference(_lastBackPressed!) < const Duration(seconds: 2)) {
          Navigator.of(context).pop();
          return;
        }

        _lastBackPressed = now;
        _loadReels();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Refreshing reels...')));
      },
      child: ScrollConfiguration(
        behavior: const _NoStretchScrollBehavior(),
        child: Scaffold(
          backgroundColor: _bg,
          body: isLoadingReels
              ? const Center(
                  child: CircularProgressIndicator(
                    color: _purpleSoft,
                    strokeWidth: 2.6,
                  ),
                )
              : reels.isEmpty
              ? Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 30),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _border),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.movie_filter_outlined,
                          size: 52,
                          color: _purpleSoft,
                        ),
                        SizedBox(height: 14),
                        Text(
                          'No reels available',
                          style: TextStyle(
                            color: _text,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'New reels will appear here.',
                          style: TextStyle(color: _muted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                )
              : PageView.builder(
                  controller: _pageController,
                  physics: const ClampingScrollPhysics(),
                  scrollDirection: Axis.vertical,
                  onPageChanged: (index) {
                    setState(() {
                      _currentReelIndex = index;
                    });

                    Future.delayed(const Duration(milliseconds: 300), () {
                      if (index < reels.length) {
                        _initializeVideoPlayer(reels[index]);
                      }
                    });
                  },
                  itemCount: reels.length,
                  itemBuilder: (context, index) {
                    return _buildReel(reels[index], index);
                  },
                ),
          bottomNavigationBar: _LuxuryBottomNav(
            currentIndex: _currentIndex,
            onTap: _onTabTapped,
          ),
        ),
      ),
    );
  }
}

class _LuxuryBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _LuxuryBottomNav({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_rounded, 'Home'),
      (Icons.movie_creation_outlined, 'Reel'),
      (Icons.add_circle_rounded, 'Upload'),
      (Icons.group_rounded, 'Friends'),
      (Icons.chat_bubble_outline_rounded, 'Message'),
    ];

    return SafeArea(
      top: false,
      child: Container(
        height: 72,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
        decoration: BoxDecoration(
          color: _ReelsPageState._surface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: _ReelsPageState._border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.40),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: List.generate(items.length, (index) {
            final selected = index == currentIndex;
            final item = items[index];

            return Expanded(
              child: GestureDetector(
                onTap: () => onTap(index),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: selected ? 38 : 31,
                      height: 31,
                      decoration: BoxDecoration(
                        color: selected
                            ? _ReelsPageState._purple.withValues(alpha: 0.16)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        item.$1,
                        size: selected ? 21 : 20,
                        color: selected
                            ? _ReelsPageState._purpleSoft
                            : _ReelsPageState._muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$2,
                      style: TextStyle(
                        color: selected
                            ? _ReelsPageState._text
                            : _ReelsPageState._muted,
                        fontSize: 9.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _NoStretchScrollBehavior extends MaterialScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}
