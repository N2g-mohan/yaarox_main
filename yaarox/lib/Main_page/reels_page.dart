import 'package:flutter/material.dart';
import 'dart:math';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'massage_page.dart';
import 'friends_page.dart';
import 'home_page.dart';
import 'post_screen/post_reel_upload.dart';
import 'profile_page.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/user_service.dart';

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
      setState(() {
        currentUserId = prefs.getString('userId');
      });
      // populate following list
      await _loadFollowing();
    } catch (e) {
      print('❌ Error loading current user: $e');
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
        print('✅ Loaded following (reels): ${followedUsers.length} users');
      }
    } catch (e) {
      print('❌ Error loading following list (reels): $e');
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

  // Compute a friendly display name from user/map/reel fields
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

        print('✅ Loaded ${reels.length} reels');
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
      print('❌ Error loading reels: $e');
      setState(() => isLoadingReels = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  /// ✅ Initialize video player
  Future<void> _initializeVideoPlayer(Map<String, dynamic> reel) async {
    final reelId = reel['_id']?.toString() ?? 'unknown';

    try {
      final videoUrl = reel['videoUrl'];

      if (videoUrl == null || videoUrl.toString().trim().isEmpty) {
        print('❌ No video URL available for reel $reelId');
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
      print('🎥 Initializing video for reel $reelId: $absoluteUrl');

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
          print('❌ Video initialization timeout for reel $reelId');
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
      print('✅ Video initialized and playing: $reelId');
    } catch (e) {
      print('❌ Error initializing video for reel $reelId: $e');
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
    if (url.startsWith('http')) {
      return url;
    }
    // Replace localhost with emulator IP for android
    if (url.startsWith('/')) {
      return 'http://10.0.2.2:5000$url';
    }
    return 'http://10.0.2.2:5000/$url';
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
    if (dur != null && dur.inMilliseconds > 0 && pos >= dur) {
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
                                          Text(
                                            username,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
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
                              if (mounted) {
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
                            } else if (mounted) {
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
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ProfilePage(viewUserId: userId)),
    );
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
                color: _surface.withOpacity(0.92),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.30),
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
              color: _surface.withOpacity(0.82),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.12)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.30),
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

  PopupMenuButton<int> _buildMoreMenu(Map<String, dynamic> reel, int index) {
    return PopupMenuButton<int>(
      color: _surfaceSoft,
      elevation: 18,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _border),
      ),
      icon: const Icon(Icons.more_horiz_rounded, color: Colors.white, size: 26),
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
                  style: const TextStyle(color: _muted),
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
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Added to interested')),
              );
            }
            break;
          case 2:
            if (mounted) {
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
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('You will see fewer similar reels'),
                ),
              );
            }
            break;
          case 3:
            showDialog(
              context: context,
              builder: (context) {
                final reportController = TextEditingController();
                return AlertDialog(
                  backgroundColor: _surfaceSoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  title: const Text(
                    'Report Reel',
                    style: TextStyle(color: _text),
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Why are you reporting this reel?',
                        style: TextStyle(color: _muted),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: reportController,
                        maxLines: 3,
                        style: const TextStyle(color: _text),
                        decoration: InputDecoration(
                          hintText: 'Details (optional)',
                          hintStyle: const TextStyle(color: _muted),
                          filled: true,
                          fillColor: _surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: _muted),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Report submitted.')),
                          );
                        }
                      },
                      child: const Text(
                        'Submit',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ],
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
        _menuItem(1, Icons.thumb_up_alt_outlined, 'Interested'),
        _menuItem(2, Icons.block_rounded, 'Not interested'),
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
              if (_autoScrollEnabled)
                const Icon(Icons.check_rounded, color: _purpleSoft, size: 18),
            ],
          ),
        ),
      ],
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

  Widget _buildReel(Map<String, dynamic> reel, int index) {
    final user = _userFromField(reel['userId']);
    final userId = user['_id']?.toString() ?? '';
    final userName = _displayNameForUser(reel, reel['userId']);
    final userProfilePic = user['profilePicture']?.toString();
    final likes = reel['likes'] ?? 0;
    final comments = (reel['comments'] as List?)?.length ?? 0;
    final title = reel['title'] ?? '';
    final description = reel['description'] ?? '';
    final isLiked = _isReelLiked(reel);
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
                              Colors.black.withOpacity(0.20),
                              Colors.transparent,
                              Colors.black.withOpacity(0.72),
                            ],
                            stops: const [0.0, 0.46, 1.0],
                          ),
                        ),
                      ),
                      if (!videoController.value.isPlaying)
                        Container(
                          width: 82,
                          height: 82,
                          decoration: BoxDecoration(
                            color: _surface.withOpacity(0.74),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.18),
                            ),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            size: 49,
                            color: Colors.white,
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
                      color: _surface.withOpacity(0.90),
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
              _buildActionButton(
                onTap: () => _likeReel(reel['_id'], index),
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
                label: '$likes',
              ),
              const SizedBox(height: 16),
              _buildActionButton(
                onTap: () => _addComment(reel['_id'], index),
                icon: const Icon(
                  Icons.mode_comment_outlined,
                  color: Colors.white,
                  size: 26,
                ),
                label: '$comments',
              ),
              const SizedBox(height: 16),
              _buildActionButton(
                onTap: () {},
                icon: const Icon(
                  Icons.near_me_outlined,
                  color: Colors.white,
                  size: 26,
                ),
                label: 'Share',
              ),
              const SizedBox(height: 12),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _surface.withOpacity(0.82),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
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
              color: Colors.black.withOpacity(0.34),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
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
                          backgroundImage:
                              userProfilePic != null &&
                                  userProfilePic.isNotEmpty
                              ? NetworkImage(
                                  _getAbsoluteVideoUrl(userProfilePic),
                                )
                              : null,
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
              color: Colors.black.withOpacity(0.40),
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
                            ? _ReelsPageState._purple.withOpacity(0.16)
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
