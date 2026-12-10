import 'dart:async';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'dart:math';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:video_player/video_player.dart';
import '../Widgets/expandable_caption.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'massage_page.dart';
import 'friends_page.dart';
import 'home_page.dart';
import 'post_screen/post_reel_upload.dart';
import 'profile_page.dart';
import '../Api_services/message_service.dart';
import '../Api_services/reel_service.dart';
import '../Providers/reels_provider.dart';
import '../Api_services/feed_config.dart';
import 'reels_feature/reel_controller_registry.dart';
import '../Api_services/user_service.dart';
import '../Api_services/api_config.dart';
import '../Widgets/animated_skeleton.dart';
import '../Widgets/main_tab_route.dart';
import '../Widgets/main_bottom_navigation.dart';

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
  final Map<String, dynamic>? initialReel;

  const ReelsPage({super.key, this.initialReel});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage>
    with SingleTickerProviderStateMixin {
  final int _currentIndex = 1;
  bool isForYouSelected = true;
  List<Map<String, dynamic>> reels = [];
  List<Map<String, dynamic>> _allReels = [];
  bool isLoadingReels = false;
  late ReelService reelService;
  final UserService userService = UserService();
  String? currentUserId;
  Set<String> followedUsers = {};
  Set<String> _followersOfCurrentUser = {};
  Set<String> _savedReelIds = {};
  final Set<String> _viewRecordedReelIds = {};
  late PageController _pageController;
  late ReelControllerRegistry _controllerRegistry;
  int _currentReelIndex = 0;
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _hasVideoError = false;
  String? _videoErrorMessage;
  bool _autoScrollEnabled = false; // default off
  bool _isMuted = false;
  bool _isTopTabsVisible = true;
  DateTime? _lastBackPressed;
  late final AnimationController _musicRotationController;

  @override
  void initState() {
    super.initState();
    reelService = ReelService();
    _pageController = PageController();
    _controllerRegistry = ReelControllerRegistry();
    _musicRotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    _loadCurrentUser();
    _loadReels();
  }

  @override
  void dispose() {
    _videoController?.removeListener(_onVideoStatusChanged);
    unawaited(_controllerRegistry.disposeAll());
    _pageController.dispose();
    _musicRotationController.dispose();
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
          if (!isForYouSelected) {
            reels = _reelsForSelectedTab();
          }
        });
        final followersResponse = await userService.getFollowers(
          currentUserId!,
        );
        if (mounted &&
            followersResponse.success &&
            followersResponse.data != null) {
          setState(() {
            _followersOfCurrentUser = followersResponse.data!
                .map(
                  (user) =>
                      user['_id']?.toString() ?? user['id']?.toString() ?? '',
                )
                .where((id) => id.isNotEmpty)
                .toSet();
          });
        }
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

  String _combinedReelCaption(Map<String, dynamic> reel) {
    final parts = <String>[];
    final caption =
        reel['caption']?.toString().trim() ??
        reel['title']?.toString().trim() ??
        '';
    final description = reel['description']?.toString().trim() ?? '';

    if (caption.isNotEmpty) parts.add(caption);
    if (description.isNotEmpty && description != caption) {
      parts.add(description);
    }

    final rawHashtags = reel['hashtags'] ?? reel['hashTags'] ?? reel['tags'];
    final hashtags = rawHashtags is List
        ? rawHashtags
              .map((tag) => tag.toString().trim())
              .where((tag) => tag.isNotEmpty)
              .map((tag) => tag.startsWith('#') ? tag : '#$tag')
              .join(' ')
        : rawHashtags?.toString().trim() ?? '';

    if (hashtags.isNotEmpty) parts.add(hashtags);
    return parts.join(' ');
  }

  /// ✅ Load all reels
  Future<void> _loadReels({bool forceRefresh = false}) async {
    setState(() => isLoadingReels = true);
    try {
      final reelsProvider = context.read<ReelsProvider>();
      await reelsProvider.loadInitial(useCache: !forceRefresh);
      if (reelsProvider.error == null) {
        final reelsData = reelsProvider.reels;

        // Filter out invalid reels and log data
        final validReels = reelsData.where((r) {
          final videoUrl = r['videoUrl'];
          return videoUrl != null && videoUrl.toString().isNotEmpty;
        }).toList();
        final prioritizedReels = _prioritizeInitialReel(validReels);

        setState(() {
          _allReels = prioritizedReels;
          reels = _reelsForSelectedTab();
          isLoadingReels = false;
        });

        debugPrint('✅ Loaded ${reels.length} reels');
        if (reels.isNotEmpty) {
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) {
              _syncControllerWindow(0);
            }
          });
        }
      } else {
        setState(() => isLoadingReels = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(reelsProvider.error ?? 'Failed to load reels'),
            ),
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

  List<Map<String, dynamic>> _prioritizeInitialReel(
    List<Map<String, dynamic>> source,
  ) {
    final reels = List<Map<String, dynamic>>.from(source);
    final initialReel = widget.initialReel;
    final initialReelId = initialReel?['_id']?.toString() ?? '';
    if (initialReel == null ||
        initialReelId.isEmpty ||
        initialReel['videoUrl']?.toString().isNotEmpty != true) {
      return reels;
    }

    reels.removeWhere((reel) => reel['_id']?.toString() == initialReelId);
    reels.insert(0, Map<String, dynamic>.from(initialReel));
    return reels;
  }

  List<Map<String, dynamic>> _reelsForSelectedTab() {
    if (isForYouSelected) return List<Map<String, dynamic>>.from(_allReels);

    return _allReels.where((reel) {
      final user = _userFromField(reel['userId']);
      final userId =
          user['_id']?.toString() ??
          user['id']?.toString() ??
          (reel['userId'] is String ? reel['userId'].toString() : '');
      return followedUsers.contains(userId);
    }).toList();
  }

  void _selectReelTab(bool showForYou) {
    if (isForYouSelected == showForYou) return;

    setState(() {
      isForYouSelected = showForYou;
      reels = _reelsForSelectedTab();
      _currentReelIndex = 0;
      _isVideoInitialized = false;
      _hasVideoError = false;
      _isTopTabsVisible = true;
    });
    _videoController?.removeListener(_onVideoStatusChanged);
    _videoController = null;
    unawaited(_controllerRegistry.disposeAll());

    if (reels.isNotEmpty) {
      _syncControllerWindow(0);
    }
  }

  Future<void> _loadMoreReels() async {
    final reelsProvider = context.read<ReelsProvider>();
    if (reelsProvider.isLoadingMore ||
        !reelsProvider.hasMore ||
        reelsProvider.nextCursor == null) {
      return;
    }

    await reelsProvider.loadMore();
    if (!mounted || reelsProvider.error != null) return;
    final validReels = reelsProvider.reels.where((reel) {
      final videoUrl = reel['videoUrl'];
      return videoUrl != null && videoUrl.toString().isNotEmpty;
    }).toList();
    setState(() {
      _allReels = _prioritizeInitialReel(validReels);
      reels = _reelsForSelectedTab();
    });
    _syncControllerWindow(_currentReelIndex);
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

      final responseData = response.data;
      final nestedData = responseData?['data'];
      final data = nestedData is Map
          ? Map<String, dynamic>.from(nestedData)
          : responseData;

      if (response.success && data != null) {
        final savedStatus = data['isSaved'];
        if (savedStatus is! bool) {
          if (!mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not confirm reel save status')),
          );
          return;
        }
        final bool isSaved = savedStatus;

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

      final controller = await _controllerRegistry.ensureController(
        reelId: reelId,
        uri: Uri.parse(absoluteUrl),
        prioritize: true,
      );

      if (!mounted ||
          controller == null ||
          _currentReelIndex >= reels.length ||
          reels[_currentReelIndex]['_id']?.toString() != reelId) {
        return;
      }

      _videoController?.removeListener(_onVideoStatusChanged);
      _videoController = controller;
      _videoController!.addListener(_onVideoStatusChanged);
      await controller.setVolume(_isMuted ? 0 : 1);
      await controller.play();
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

  Future<void> _toggleMute() async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;

    final muted = !_isMuted;
    await controller.setVolume(muted ? 0 : 1);
    if (!mounted) return;
    setState(() {
      _isMuted = muted;
    });
  }

  void _syncControllerWindow(int index) {
    if (index < 0 || index >= reels.length) return;
    final currentId = reels[index]['_id']?.toString();
    if (currentId == null || currentId.isEmpty) return;

    _controllerRegistry.retain({currentId});
    unawaited(_initializeVideoPlayer(reels[index]));
    unawaited(_preloadNextReel(index, currentId));
  }

  Future<void> _preloadNextReel(int index, String currentId) async {
    if (REEL_PRELOAD_COUNT <= 0 || index + REEL_PRELOAD_COUNT >= reels.length) {
      return;
    }

    final connectivity = await Connectivity().checkConnectivity();
    if (!mounted ||
        connectivity.contains(ConnectivityResult.none) ||
        _currentReelIndex != index) {
      return;
    }

    final nextReel = reels[index + REEL_PRELOAD_COUNT];
    final nextId = nextReel['_id']?.toString();
    final videoUrl = nextReel['videoUrl']?.toString().trim();
    if (nextId == null ||
        nextId.isEmpty ||
        videoUrl == null ||
        videoUrl.isEmpty) {
      return;
    }

    _controllerRegistry.retain({currentId, nextId});
    await _controllerRegistry.ensureController(
      reelId: nextId,
      uri: Uri.parse(_getAbsoluteVideoUrl(videoUrl)),
    );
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
    if (controller.value.isPlaying &&
        pos >= const Duration(seconds: 1) &&
        _currentReelIndex >= 0 &&
        _currentReelIndex < reels.length) {
      final reelId = reels[_currentReelIndex]['_id']?.toString() ?? '';
      if (reelId.isNotEmpty && _viewRecordedReelIds.add(reelId)) {
        unawaited(_recordReelView(reelId));
      }
    }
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

  Future<void> _recordReelView(String reelId) async {
    final response = await reelService.recordReelView(reelId, duration: 1);
    if (!mounted || !response.success || response.data == null) return;

    final updatedReel = Map<String, dynamic>.from(response.data!);
    final updatedId = updatedReel['_id']?.toString() ?? reelId;
    setState(() {
      _allReels = _allReels
          .map(
            (reel) => reel['_id']?.toString() == updatedId
                ? {...reel, ...updatedReel}
                : reel,
          )
          .toList();
      reels = reels
          .map(
            (reel) => reel['_id']?.toString() == updatedId
                ? {...reel, ...updatedReel}
                : reel,
          )
          .toList();
    });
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
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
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
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.78,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.homeLuxuryBackgroundSecondary,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 11),
                    Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 17, 12, 14),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.homeLuxuryPurple.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.forum_rounded,
                              color: AppColors.homeLuxuryPurpleLight,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Comments',
                                  style: TextStyle(
                                    color: AppColors.homeLuxuryTextPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  '${commentsList.length} conversations',
                                  style: const TextStyle(
                                    color: AppColors.homeLuxuryTextSecondaryAlt,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.homeLuxuryTextSecondaryAlt,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                    Flexible(
                      child: commentsList.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'No comments yet. Be the first!',
                                style: TextStyle(
                                  color: AppColors.homeLuxuryTextSecondaryAlt,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                18,
                                18,
                                20,
                              ),
                              itemCount: commentsList.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 14),
                              itemBuilder: (context, index) {
                                final comment = commentsList[index];
                                final userMap = comment is Map
                                    ? _userFromField(comment['userId'])
                                    : <String, dynamic>{};
                                final username = _displayNameForUser(
                                  currentReel,
                                  comment is Map ? comment['userId'] : null,
                                );
                                final profilePicture =
                                    userMap['profilePicture']?.toString() ?? '';
                                final commentText = comment is Map
                                    ? comment['comment']?.toString() ?? ''
                                    : comment.toString();
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: Colors.white.withValues(
                                        alpha: 0.10,
                                      ),
                                      backgroundImage: profilePicture.isNotEmpty
                                          ? NetworkImage(
                                              _getAbsoluteVideoUrl(
                                                profilePicture,
                                              ),
                                            )
                                          : null,
                                      child: profilePicture.isEmpty
                                          ? Text(
                                              username.isNotEmpty
                                                  ? username[0].toUpperCase()
                                                  : 'U',
                                              style: const TextStyle(
                                                color: Colors.white,
                                              ),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            username,
                                            style: const TextStyle(
                                              color: AppColors
                                                  .homeLuxuryTextPrimary,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            commentText,
                                            style: const TextStyle(
                                              color: AppColors
                                                  .homeLuxuryTextSecondaryAlt,
                                              height: 1.35,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
                      decoration: BoxDecoration(
                        color: AppColors.homeLuxuryCard,
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.06),
                          ),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: commentController,
                                maxLines: 4,
                                minLines: 1,
                                style: const TextStyle(
                                  color: AppColors.homeLuxuryTextPrimary,
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Write a comment...',
                                  hintStyle: const TextStyle(
                                    color: AppColors.homeLuxuryTextMutedAlt,
                                    fontSize: 12,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white.withValues(
                                    alpha: 0.045,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 15,
                                    vertical: 13,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.07,
                                      ),
                                    ),
                                  ),
                                  focusedBorder: const OutlineInputBorder(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(18),
                                    ),
                                    borderSide: BorderSide(
                                      color: AppColors.homeLuxuryPurpleLight,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(17),
                                onTap: () async {
                                  final trimmed = commentController.text.trim();
                                  if (trimmed.isEmpty) return;
                                  final response = await reelService.addComment(
                                    reelId,
                                    trimmed,
                                  );
                                  if (!sheetContext.mounted) return;
                                  if (response.success) {
                                    setState(() {
                                      reels[currentIndex] =
                                          response.data ?? reels[currentIndex];
                                    });
                                    commentController.clear();
                                    Navigator.pop(sheetContext);
                                  } else {
                                    ScaffoldMessenger.of(
                                      sheetContext,
                                    ).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          response.error ??
                                              'Failed to add comment',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: Ink(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(17),
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppColors.homeLuxuryPurple,
                                        AppColors.homeLuxuryPink,
                                      ],
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 21,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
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
        goToMainHome(context);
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

    replaceWithMainTab(context, destination);
  }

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
                color: AppColors.midnightTextPrimary,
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
                color: AppColors.midnightSurface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.midnightBorder),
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
                        _selectReelTab(true);
                      },
                    ),
                  ),
                  Expanded(
                    child: _buildTab(
                      title: 'Following',
                      selected: !isForYouSelected,
                      onTap: () {
                        _selectReelTab(false);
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
              ? const LinearGradient(
                  colors: [
                    AppColors.luxuryPurple,
                    AppColors.midnightPurpleSoft,
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.midnightTextSecondary,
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
    Color labelColor = AppColors.midnightTextPrimary,
    Color? backgroundColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: SizedBox(
          width: 54,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 40, height: 32, child: Center(child: icon)),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: labelColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reelThumbnail(Map<String, dynamic> reel) {
    final thumbnail = reel['thumbnail']?.toString().trim() ?? '';
    final imageProvider = safeNetworkImageProvider(thumbnail);

    if (imageProvider == null) {
      return const Center(
        child: Icon(Icons.music_note_rounded, color: Colors.white, size: 25),
      );
    }

    return Image(
      image: imageProvider,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const Center(
          child: Icon(Icons.music_note_rounded, color: Colors.white, size: 25),
        );
      },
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
                  color: AppColors.reelsTextDeepCharcoal,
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
                          labelStyle: const TextStyle(
                            color: AppColors.reelsTextBlueShade2,
                          ),
                          filled: true,
                          fillColor: AppColors.reelsFillDarkCharcoal,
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
                          labelStyle: const TextStyle(
                            color: AppColors.reelsTextBlueShade2,
                          ),
                          filled: true,
                          fillColor: AppColors.reelsFillDarkCharcoal,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: visibility,
                        dropdownColor: AppColors.reelsFillDarkCharcoal,
                        decoration: InputDecoration(
                          labelText: 'Visibility',
                          labelStyle: const TextStyle(
                            color: AppColors.reelsTextBlueShade2,
                          ),
                          filled: true,
                          fillColor: AppColors.reelsFillDarkCharcoal,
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
                          style: TextStyle(
                            color: AppColors.reelsTextBlueShade2,
                          ),
                        ),
                        value: allowComments,
                        activeThumbColor: AppColors.homeLuxuryPurple,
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
                          style: TextStyle(
                            color: AppColors.reelsTextBlueShade2,
                          ),
                        ),
                        value: showLikeCount,
                        activeThumbColor: AppColors.homeLuxuryPurple,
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
                          style: TextStyle(
                            color: AppColors.reelsTextBlueShade2,
                          ),
                        ),
                        value: allowShare,
                        activeThumbColor: AppColors.homeLuxuryPurple,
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
                            backgroundColor: AppColors.homeLuxuryPurple,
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
          color: AppColors.midnightSurfaceSoft,
          textStyle: const TextStyle(color: AppColors.midnightTextPrimary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppColors.midnightBorder),
          ),
        ),
      ),
      child: PopupMenuButton<int>(
        color: AppColors.midnightSurfaceSoft,
        elevation: 18,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.midnightBorder),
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
                  backgroundColor: AppColors.midnightSurfaceSoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  title: const Text(
                    'Reel details',
                    style: TextStyle(color: AppColors.midnightTextPrimary),
                  ),
                  content: Text(
                    'Posted: $formatted',
                    style: const TextStyle(
                      color: AppColors.midnightTextPrimary,
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'OK',
                        style: TextStyle(color: AppColors.midnightPurpleSoft),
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
                            color: AppColors.reelsTextDeepCharcoal,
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
                                  color: AppColors.homeLuxuryOrange,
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
                                    color: AppColors.reelsTextBlueShade2,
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
                                              : AppColors.reelsFillDarkCharcoal,
                                          borderRadius: BorderRadius.circular(
                                            15,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.homeLuxuryOrange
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
                                                  ? AppColors.homeLuxuryOrange
                                                  : AppColors.reelsAccentBlue,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                reason,
                                                style: TextStyle(
                                                  color: isSelected
                                                      ? Colors.white
                                                      : AppColors
                                                            .reelsAccentLightBlue,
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
                                      color: AppColors.reelsTextBlueShade1,
                                    ),
                                    filled: true,
                                    fillColor: AppColors.reelsFillDarkCharcoal,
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
                                      backgroundColor:
                                          AppColors.homeLuxuryOrange,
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
                const Icon(
                  Icons.autorenew_rounded,
                  size: 18,
                  color: AppColors.midnightTextPrimary,
                ),
                const SizedBox(width: 10),
                const Text(
                  'Auto-scroll',
                  style: TextStyle(color: AppColors.midnightTextPrimary),
                ),
                const Spacer(),
                _autoScrollEnabled
                    ? const Icon(
                        Icons.check_rounded,
                        color: AppColors.midnightPurpleSoft,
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
          Icon(icon, size: 18, color: AppColors.midnightTextPrimary),
          const SizedBox(width: 10),
          Text(
            label,
            style: const TextStyle(color: AppColors.midnightTextPrimary),
          ),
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
                color: AppColors.darkGoldSurface,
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
                      fillColor: AppColors.homeFillDarkCharcoal,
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
                        color: AppColors.homeAccentDarkBlue,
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
                                backgroundColor:
                                    AppColors.homeBackgroundDarkBlue,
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
                          color: AppColors.homeFillDarkCharcoal,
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
                                        ? AppColors.homeAccentMutedBlue
                                        : AppColors.homeAccentDeepCharcoal,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.homeAccentBlue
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
                                            ? AppColors.homeAccentLightBlue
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
                        backgroundColor: AppColors.darkGoldGold,
                        foregroundColor: AppColors.homeForegroundDeepCharcoal,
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
            color: AppColors.darkGoldSurface,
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
    final isFollowingUser = followedUsers.contains(userId);
    final isFriend =
        isFollowingUser && _followersOfCurrentUser.contains(userId);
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
    final combinedCaption = _combinedReelCaption(reel);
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
                          alignment: const Alignment(0, 0.22),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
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
                              const SizedBox(height: 10),
                              Material(
                                color: Colors.black.withValues(alpha: 0.5),
                                shape: const CircleBorder(),
                                child: IconButton(
                                  tooltip: _isMuted ? 'Unmute' : 'Mute',
                                  onPressed: _toggleMute,
                                  icon: Icon(
                                    _isMuted
                                        ? Icons.volume_off_rounded
                                        : Icons.volume_up_rounded,
                                    color: Colors.white,
                                    size: 23,
                                  ),
                                ),
                              ),
                            ],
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
                      color: AppColors.midnightSurface.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.midnightBorder),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _hasVideoError
                              ? Icons.videocam_off_rounded
                              : Icons.video_library_rounded,
                          color: AppColors.midnightPurpleSoft,
                          size: 54,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _hasVideoError
                              ? (_videoErrorMessage ?? 'Video unavailable')
                              : 'Loading video...',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.midnightTextSecondary,
                            fontSize: 14,
                          ),
                        ),
                        if (isCurrentVideo && !_hasVideoError) ...[
                          const SizedBox(height: 16),
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: AppColors.midnightPurpleSoft,
                              strokeWidth: 2.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        ),

        Positioned(
          right: 12,
          bottom: 18,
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
              const SizedBox(height: 16),
              _buildActionButton(
                onTap: () => _toggleReelSave(reel['_id'], index),
                labelColor: isSaved
                    ? AppColors.midnightTextSecondary
                    : AppColors.midnightTextPrimary,
                backgroundColor: isSaved
                    ? AppColors.midnightTextSecondary.withValues(alpha: 0.22)
                    : null,
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Icon(
                    isSaved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    key: ValueKey(isSaved),
                    color: isSaved
                        ? AppColors.midnightTextSecondary
                        : Colors.white,
                    size: 26,
                  ),
                ),
                label: saves > 0 ? '$saves' : (isSaved ? 'Saved' : 'Save'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: 40,
                height: 40,
                child: Center(child: _buildMoreMenu(reel, index)),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () {},
                child: Container(
                  width: 48,
                  height: 48,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.midnightSurface.withValues(alpha: 0.82),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: AnimatedBuilder(
                    animation: _musicRotationController,
                    child: _reelThumbnail(reel),
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _musicRotationController.value * 2 * pi,
                        child: child,
                      );
                    },
                  ),
                ),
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
                          gradient: LinearGradient(
                            colors: [
                              AppColors.midnightGold,
                              AppColors.luxuryPurple,
                            ],
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.midnightSurfaceSoft,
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
                                  color: AppColors.midnightTextPrimary,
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
                            gradient: isFollowingUser
                                ? null
                                : const LinearGradient(
                                    colors: [
                                      AppColors.luxuryPurple,
                                      AppColors.midnightPurpleSoft,
                                    ],
                                  ),
                            color: isFollowingUser
                                ? AppColors.midnightSurfaceSoft
                                : null,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isFollowingUser
                                  ? AppColors.midnightBorder
                                  : Colors.transparent,
                            ),
                          ),
                          child: ElevatedButton(
                            onPressed: () {
                              if (isFollowingUser) {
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
                              isFollowingUser
                                  ? (isFriend ? 'Friend' : 'Following')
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
                if (combinedCaption.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ExpandableCaption(
                    text: combinedCaption,
                    maxLines: 1,
                    style: const TextStyle(
                      color: AppColors.midnightTextPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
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
                playedColor: AppColors.midnightPurpleSoft,
                bufferedColor: AppColors.reelsBufferedOverlayWhite,
                backgroundColor: AppColors.messageBorderOverlayBlackShade1,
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
        _loadReels(forceRefresh: true);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Refreshing reels...')));
      },
      child: ScrollConfiguration(
        behavior: const _NoStretchScrollBehavior(),
        child: Scaffold(
          backgroundColor: AppColors.midnightBackground,
          body: Stack(
            children: [
              isLoadingReels || reels.isEmpty
                  ? _buildReelsLoadingState()
                  : PageView.builder(
                      controller: _pageController,
                      physics: const ClampingScrollPhysics(),
                      scrollDirection: Axis.vertical,
                      onPageChanged: (index) {
                        final movingDown = index > _currentReelIndex;
                        _videoController?.removeListener(_onVideoStatusChanged);
                        _videoController = null;
                        _isVideoInitialized = false;
                        setState(() {
                          _currentReelIndex = index;
                          _isTopTabsVisible = !movingDown;
                        });

                        _syncControllerWindow(index);

                        if (feedIndexThresholdReached(index, reels.length)) {
                          unawaited(_loadMoreReels());
                        }
                      },
                      itemCount: reels.length,
                      itemBuilder: (context, index) {
                        return _buildReel(reels[index], index);
                      },
                    ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  offset: _isTopTabsVisible
                      ? Offset.zero
                      : const Offset(0, -0.35),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    opacity: _isTopTabsVisible ? 1 : 0,
                    child: _buildTopTabs(),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: MainBottomNavigation(
            currentIndex: _currentIndex,
            onTap: _onTabTapped,
          ),
        ),
      ),
    );
  }

  Widget _buildReelsLoadingState() {
    return SafeArea(
      bottom: false,
      child: AnimatedSkeleton(
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
          itemCount: 2,
          itemBuilder: (context, index) {
            return Container(
              height: MediaQuery.sizeOf(context).height * 0.80,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppColors.midnightSurface,
                border: Border(
                  left: BorderSide(color: AppColors.midnightBorder),
                  right: BorderSide(color: AppColors.midnightBorder),
                ),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Spacer(),
                  Row(
                    children: [
                      const SkeletonBox(
                        width: 46,
                        height: 46,
                        radius: 23,
                        color: AppColors.reelsAccentMutedBlue,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            SkeletonBox(width: 145, height: 13),
                            SizedBox(height: 8),
                            SkeletonBox(width: 90, height: 9),
                          ],
                        ),
                      ),
                      const SkeletonBox(width: 70, height: 32, radius: 12),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const SkeletonBox(width: double.infinity, height: 15),
                  const SizedBox(height: 9),
                  const SkeletonBox(width: 230, height: 11),
                ],
              ),
            );
          },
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
          color: AppColors.midnightSurface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: AppColors.midnightBorder),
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
                            ? AppColors.luxuryPurple.withValues(alpha: 0.16)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        item.$1,
                        size: selected ? 21 : 20,
                        color: selected
                            ? AppColors.midnightPurpleSoft
                            : AppColors.midnightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$2,
                      style: TextStyle(
                        color: selected
                            ? AppColors.midnightTextPrimary
                            : AppColors.midnightTextSecondary,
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
