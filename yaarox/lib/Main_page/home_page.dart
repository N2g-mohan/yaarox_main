import 'dart:async';
import 'dart:ui';
import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'massage_page.dart';
import 'friends_page.dart';
import 'reels_page.dart';
import 'profile_page.dart';
import 'post_screen/post_reel_upload.dart';
import 'challenges_page/challenge_page.dart';
import '../Models/post_model.dart';
import '../Screens/search_page.dart';
import '../Screens/notification_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import '../Api_services/message_service.dart';
import '../Api_services/auth_service.dart';
import '../Api_services/post_service.dart';
import '../Providers/posts_provider.dart';
import '../Providers/reels_provider.dart';
import '../Providers/upload_status_controller.dart';
import '../Api_services/interest_service.dart';
import '../Api_services/feed_config.dart';
import '../Api_services/api_config.dart';
import '../Api_services/user_service.dart';
import '../Api_services/notification_service.dart';
import '../Widgets/expandable_caption.dart';
import '../Widgets/main_tab_route.dart';
import '../Widgets/upload_error_dialog.dart';
import '../Screens/interest_preferences_page.dart';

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

class HomeLuxuryColors {
  static const Color background = Color(0xFF090A10);
  static const Color backgroundSecondary = Color(0xFF0D0F17);

  static const Color card = Color(0xFF12141E);
  static const Color cardLight = Color(0xFF1A1D2A);
  static const Color cardBorder = Color(0xFF252836);

  static const Color purple = Color(0xFF7557F6);
  static const Color purpleLight = Color(0xFFA58DFF);
  static const Color pink = Color(0xFFF05AB9);
  static const Color cyan = Color(0xFF43D5ED);
  static const Color green = Color(0xFF57D9A3);
  static const Color gold = Color(0xFFFFC95C);
  static const Color orange = Color(0xFFFF8D4D);

  static const Color textPrimary = Color(0xFFF5F6FA);
  static const Color textSecondary = Color(0xFFA3A6B4);
  static const Color textMuted = Color(0xFF636675);
}

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 15});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.verified_rounded,
      color: HomeLuxuryColors.cyan,
      size: size,
    );
  }
}

class _LoadingShimmer extends StatefulWidget {
  final Widget child;

  const _LoadingShimmer({required this.child});

  @override
  State<_LoadingShimmer> createState() => _LoadingShimmerState();
}

class _LoadingShimmerState extends State<_LoadingShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final shift = bounds.width * 2.4 * _controller.value;
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.white.withValues(alpha: 0.04),
                Colors.white.withValues(alpha: 0.16),
                Colors.white.withValues(alpha: 0.04),
              ],
              stops: const [0.0, 0.5, 1.0],
              transform: _ShimmerGradientTransform(shift),
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

class _ShimmerGradientTransform extends GradientTransform {
  final double shift;

  const _ShimmerGradientTransform(this.shift);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(shift - bounds.width * 1.2, 0, 0);
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final int _currentIndex = 0; // HomePage
  bool isLiked = false;
  bool isDisliked = false;
  bool isSaved = false;
  int likeCount = 0;
  int dislikeCount = 0;
  // 🚀 Real posts from backend
  List<Map<String, dynamic>> posts = [];
  bool isLoadingPosts = false;
  bool _isLoadingMorePosts = false;
  bool _hasCompletedInitialPostLoad = false;
  bool _isInitialFeedErrorDialogVisible = false;
  final PostService postService = PostService();
  final UserService userService = UserService();
  final NotificationService notificationService = NotificationService();
  String? currentUserId; // Current logged-in user's ID
  String? _currentUserProfilePicture;
  String? _currentUserFirstName;
  Set<String> followedUsers = {}; // Track followed users
  Set<String> _followersOfCurrentUser = {};
  String? _loadErrorMessage;
  bool _isOffline = false;
  bool _isTopBarVisible = true;
  int _unreadNotificationCount = 0;
  DateTime? _lastBackPressed;
  bool _interestGateChecked = false;
  final ScrollController _postsScrollController = ScrollController();

  // Part 2: Post media UI state
  final Map<String, int> _postImageIndexes = {};
  final Map<String, int> _postImageCounts = {};
  final Map<String, PageController> _postImageControllers = {};
  final Map<String, Timer> _postImageTimers = {};
  final Set<String> _locallySavedPostIds = {};
  final Set<String> _showLikeAnimations = {};
  final Set<String> _hiddenPostIds = {};

  @override
  void initState() {
    super.initState();
    loadUsername();
    _getCurrentUserId();
    _loadHiddenPostIds();
    _postsScrollController.addListener(_handlePostsScroll);
    _loadPosts();
    _loadUnreadNotificationCount();
    _checkInterestSetup();
  }

  Future<void> _checkInterestSetup() async {
    if (_interestGateChecked) return;
    final preferences = await InterestService().getPreferences();
    if (!mounted || preferences == null) return;
    _interestGateChecked = true;
    if (preferences.setupCompleted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => InterestPreferencesPage(
          initialInterests: preferences.interests,
          isOnboarding: true,
        ),
      ),
    );
    if (mounted) {
      _loadPosts(forceRefresh: true);
      context.read<ReelsProvider>().refresh();
    }
  }

  Future<void> _loadUnreadNotificationCount() async {
    try {
      final response = await notificationService.getUnreadCount();
      if (response.success) {
        setState(() {
          _unreadNotificationCount = response.data ?? 0;
        });
      } else {
        debugPrint(
          '❌ Failed to load unread notification count: ${response.error}',
        );
      }
    } catch (e) {
      debugPrint('❌ Error loading unread notification count: $e');
    }
  }

  // 👤 Get current user's ID
  Future<void> _getCurrentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('userId');
    if (!mounted) return;
    setState(() {
      currentUserId = userId;
    });
    debugPrint('👤 Current user ID: $currentUserId');

    try {
      final response = await AuthService().getProfile();
      if (mounted && response.success && response.data != null) {
        setState(() {
          _currentUserProfilePicture = _profilePictureFromUser(response.data!);
          _currentUserFirstName = _firstNameFromUser(response.data!);
        });
      } else if (userId != null && userId.isNotEmpty) {
        final fallbackResponse = await userService.getUserById(userId);
        if (mounted &&
            fallbackResponse.success &&
            fallbackResponse.data != null) {
          setState(() {
            _currentUserProfilePicture = _profilePictureFromUser(
              fallbackResponse.data!,
            );
            _currentUserFirstName = _firstNameFromUser(fallbackResponse.data!);
          });
        }
      }
    } catch (e) {
      debugPrint('❌ Error loading current user profile picture: $e');
    }

    // Load following list once we have current user id
    await _loadFollowing();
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
        debugPrint('✅ Loaded following: ${followedUsers.length} users');
      }
    } catch (e) {
      debugPrint('❌ Error loading following list: $e');
    }
  }

  bool _currentUserInPreferenceList(dynamic list) {
    if (currentUserId == null || currentUserId!.isEmpty) return false;
    if (list is List) {
      return list.any((item) => item?.toString() == currentUserId);
    }
    return false;
  }

  String? _normalizeImageUrl(dynamic imageValue) =>
      normalizeImageUrl(imageValue);

  ImageProvider<Object>? _safeNetworkImageProvider(dynamic imageValue) =>
      safeNetworkImageProvider(imageValue);

  bool _isUserVerified(Map<String, dynamic> user) {
    final status =
        (user['verificationStatus'] ?? user['verification_status'] ?? '')
            .toString()
            .toLowerCase();
    return status == 'verified' || user['isVerified'] == true;
  }

  // ❤️ Follow user
  Future<void> _followUser(String userId) async {
    final response = await userService.followUser(userId);

    if (!mounted) return;

    if (response.success) {
      setState(() {
        followedUsers.add(userId);
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('User followed! ✅')));

      debugPrint('✅ User followed: $userId');
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: ${response.error}')));
    }
  }

  // ❌ Unfollow user
  Future<void> _unfollowUser(String userId) async {
    final response = await userService.unfollowUser(userId);
    if (!mounted) return;
    if (response.success) {
      setState(() {
        followedUsers.remove(userId);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('User unfollowed')));
      debugPrint('✅ User unfollowed: $userId');
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: ${response.error}')));
    }
  }

  // 📝 Load posts from backend
  Future<void> _loadPosts({bool forceRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      isLoadingPosts = true;
      _loadErrorMessage = null;
      _isOffline = false;
    });

    try {
      if (!mounted) return;
      final postsProvider = context.read<PostsProvider>();
      await postsProvider.loadInitial(useCache: !forceRefresh);

      if (postsProvider.error == null) {
        if (!mounted) return;
        final loadedPosts = postsProvider.posts;
        final savedIds = <String>{};
        for (final post in loadedPosts) {
          if (post['isSaved'] == true) {
            final id = post['_id']?.toString() ?? post['id']?.toString() ?? '';

            if (id.isNotEmpty) {
              savedIds.add(id);
            }
          }
        }
        setState(() {
          posts = loadedPosts;
          _locallySavedPostIds
            ..clear()
            ..addAll(savedIds);
          _hasCompletedInitialPostLoad = true;
          isLoadingPosts = false;
        });
        debugPrint('✅ Loaded ${posts.length} posts');
        for (var post in posts) {
          debugPrint('📸 Post image URL: ${post['image']}');
        }
      } else {
        debugPrint('❌ Error loading posts: ${postsProvider.error}');
        if (!mounted) return;
        final errorMessage = _mapLoadError(postsProvider.error);
        setState(() {
          isLoadingPosts = !_hasCompletedInitialPostLoad && posts.isEmpty;
          _loadErrorMessage = errorMessage;
          _isOffline = errorMessage == 'Internet connection not available.';
        });
        unawaited(_showInitialFeedError(errorMessage));
      }
    } catch (e) {
      if (!mounted) return;
      final errorMessage = _mapLoadError(e.toString());
      setState(() {
        isLoadingPosts = !_hasCompletedInitialPostLoad && posts.isEmpty;
        _loadErrorMessage = errorMessage;
        _isOffline = errorMessage == 'Internet connection not available.';
      });
      unawaited(_showInitialFeedError(errorMessage));
    }
  }

  Future<void> _showInitialFeedError(String message) async {
    if (_hasCompletedInitialPostLoad ||
        !mounted ||
        _isInitialFeedErrorDialogVisible) {
      return;
    }

    _isInitialFeedErrorDialogVisible = true;
    final isOfflineError = message == 'Internet connection not available.';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: HomeLuxuryColors.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
          actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          title: Row(
            children: [
              Icon(
                isOfflineError
                    ? Icons.wifi_off_rounded
                    : Icons.cloud_off_rounded,
                color: HomeLuxuryColors.orange,
                size: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isOfflineError ? 'Internet unavailable' : 'Server issue',
                  style: const TextStyle(
                    color: HomeLuxuryColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: const TextStyle(
              color: HomeLuxuryColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          actions: [
            if (isOfflineError)
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _openSettings();
                },
                icon: const Icon(Icons.settings_rounded, size: 17),
                label: const Text('Open Settings'),
              ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                _loadPosts(forceRefresh: true);
              },
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Retry'),
            ),
          ],
        );
      },
    );

    _isInitialFeedErrorDialogVisible = false;
  }

  void _handlePostsScroll() {
    if (!_postsScrollController.hasClients) return;
    final position = _postsScrollController.position;
    if (position.userScrollDirection == ScrollDirection.reverse &&
        position.pixels > 24 &&
        _isTopBarVisible) {
      setState(() => _isTopBarVisible = false);
    } else if (position.userScrollDirection == ScrollDirection.forward &&
        !_isTopBarVisible) {
      setState(() => _isTopBarVisible = true);
    }

    final maxExtent = _postsScrollController.position.maxScrollExtent;
    final pixels = _postsScrollController.position.pixels;
    if (!feedScrollThresholdReached(pixels, maxExtent)) {
      return;
    }

    final postsProvider = context.read<PostsProvider>();
    if (!postsProvider.isLoadingMore &&
        postsProvider.hasMore &&
        postsProvider.nextCursor != null) {
      unawaited(_loadMorePosts());
    }
  }

  Future<void> _loadMorePosts() async {
    final postsProvider = context.read<PostsProvider>();
    if (postsProvider.isLoadingMore ||
        !postsProvider.hasMore ||
        postsProvider.nextCursor == null) {
      return;
    }

    if (mounted) {
      setState(() => _isLoadingMorePosts = true);
    }

    try {
      await postsProvider.loadMore();
      if (!mounted || postsProvider.error != null) return;
      setState(() {
        posts = postsProvider.posts;
        for (final post in posts) {
          if (post['isSaved'] == true) {
            final id = post['_id']?.toString() ?? post['id']?.toString() ?? '';
            if (id.isNotEmpty) _locallySavedPostIds.add(id);
          }
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isLoadingMorePosts = false);
      }
    }
  }

  @override
  void dispose() {
    for (final timer in _postImageTimers.values) {
      timer.cancel();
    }
    for (final controller in _postImageControllers.values) {
      controller.dispose();
    }
    _postsScrollController.dispose();
    super.dispose();
  }

  PageController _controllerForPost(String postId, int imageCount) {
    final controller = _postImageControllers.putIfAbsent(
      postId,
      () => PageController(initialPage: _postImageIndexes[postId] ?? 0),
    );

    final previousCount = _postImageCounts[postId];
    _postImageCounts[postId] = imageCount;

    if (imageCount < 2) {
      _postImageTimers.remove(postId)?.cancel();
    } else if (!_postImageTimers.containsKey(postId) ||
        previousCount != imageCount) {
      _restartPostImageTimer(postId, imageCount);
    }

    return controller;
  }

  void _advancePostImage(String postId, int imageCount) {
    final controller = _postImageControllers[postId];
    if (!mounted ||
        controller == null ||
        !controller.hasClients ||
        imageCount < 2) {
      return;
    }

    final currentIndex = _postImageIndexes[postId] ?? 0;
    final nextIndex = (currentIndex + 1) % imageCount;
    controller.animateToPage(
      nextIndex,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
    );
  }

  void _restartPostImageTimer(String postId, int imageCount) {
    if (imageCount < 2) return;
    _postImageTimers[postId]?.cancel();
    _postImageTimers[postId] = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _advancePostImage(postId, imageCount),
    );
  }

  String _mapLoadError(String? error) {
    final message = (error ?? '').toLowerCase();
    if (message.contains('network') ||
        message.contains('failed host lookup') ||
        message.contains('internet connection not available')) {
      return 'Internet connection not available.';
    }

    if (message.contains('server') ||
        message.contains('failed to fetch') ||
        message.contains('connection error') ||
        message.contains('timed out')) {
      return 'Server is facing an issue. Please wait 1 minute and try again.';
    }

    return error?.isNotEmpty == true
        ? error!
        : 'Server is facing an issue. Please wait 1 minute and try again.';
  }

  Future<void> _openFriendsPage() async {
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const FriendsPage()),
    );
  }

  Future<void> _openSettings() async {
    if (Theme.of(context).platform == TargetPlatform.android) {
      try {
        const intent = AndroidIntent(action: 'android.settings.WIFI_SETTINGS');
        await intent.launch();
        return;
      } catch (_) {
        // Fall through to the platform URL for devices that reject the intent.
      }
    }

    final opened = await launchUrl(
      Uri.parse('app-settings:'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open network settings.')),
      );
    }
  }

  // ❤️ Like post
  int _safeInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  bool _safeBool(dynamic value, {bool fallback = true}) {
    if (value is bool) return value;
    if (value is String) {
      final lowered = value.trim().toLowerCase();
      if (lowered == 'true') return true;
      if (lowered == 'false') return false;
    }
    if (value is int) return value != 0;
    return fallback;
  }

  List<dynamic> _safeList(dynamic value) {
    if (value is List) return value;
    return [];
  }

  Map<String, dynamic> _safeMap(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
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

  bool _isPostLiked(Map<String, dynamic> post) {
    final currentId = currentUserId;
    if (currentId == null || currentId.isEmpty) return false;

    final likedBy = _safeList(post['likedBy']);
    return likedBy.any((item) {
      if (item is String) return item == currentId;
      if (item is Map) {
        final id = item['_id']?.toString() ?? item['id']?.toString();
        return id == currentId;
      }
      return item.toString() == currentId;
    });
  }

  Future<void> _likePost(String postId, int currentIndex) async {
    try {
      final response = await postService.likePost(postId);

      if (response.success && response.data != null) {
        if (currentIndex >= 0 && currentIndex < posts.length) {
          final incoming = response.data is Map<String, dynamic>
              ? Map<String, dynamic>.from(response.data as Map)
              : <String, dynamic>{};

          final existing = posts[currentIndex];
          final preservedUserPayload = existing['userId'] is Map
              ? Map<String, dynamic>.from(existing['userId'] as Map)
              : null;

          final safeIncoming = Map<String, dynamic>.from(incoming);
          if (preservedUserPayload != null &&
              safeIncoming['userId'] is String) {
            safeIncoming['userId'] = preservedUserPayload;
          }

          setState(() {
            posts = List<Map<String, dynamic>>.from(posts);
            posts[currentIndex] = {...existing, ...safeIncoming};
          });
        }
        debugPrint('❤️ Post liked');
      } else {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: ${response.error}')));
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

  Future<void> _sharePostExternally(
    Map<String, dynamic> post,
    int index,
  ) async {
    final postId = post['_id']?.toString() ?? post['id']?.toString() ?? '';
    if (postId.isEmpty) return;

    final text =
        '${post['caption'] ?? post['title'] ?? ''}\n\n'
        'See this on YaaroX: https://yaarox.app/post/$postId';

    await SharePlus.instance.share(ShareParams(text: text));

    final response = await postService.sharePost(postId);
    if (!mounted) return;

    if (response.success && response.data != null) {
      setState(() {
        if (index >= 0 && index < posts.length) {
          posts[index] = {
            ...posts[index],
            'shareCount':
                response.data!['shareCount'] ??
                posts[index]['shareCount'] ??
                posts[index]['shares'] ??
                posts[index]['share_count'] ??
                0,
          };
        }
      });
    }
  }

  Future<void> _shareApp() async {
    const shareText =
        'Check out YaaroX — discover new reels, posts, and creators!\n\n'
        'Download now: https://yaarox.app';

    await SharePlus.instance.share(ShareParams(text: shareText));
  }

  Future<void> _sharePostInChat(Map<String, dynamic> post, int index) async {
    final postId = post['_id']?.toString() ?? post['id']?.toString() ?? '';
    if (postId.isEmpty) return;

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
        debugPrint('❌ Error loading following users: $e');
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
        final results = (response.data ?? []).map(
          (item) => normalizeUserMap(Map<String, dynamic>.from(item as Map)),
        );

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
          'Check out this post on YaaroX:\n'
          'yaarox://post/$postId';

      final sendResults = <String, bool>{};

      for (final user in selectedUsers) {
        final userId = user['_id']?.toString() ?? '';
        if (userId.isEmpty) {
          continue;
        }

        final sendResponse = await messageService.sendMessage(
          receiverId: userId,
          content: message,
          messageType: 'post',
          postId: postId,
        );
        sendResults[userId] = sendResponse.success;
      }

      if (!mounted) return;

      if (sendResults.isNotEmpty &&
          sendResults.values.every((success) => success)) {
        navigator.pop();

        final shareResponse = await postService.sharePost(postId);
        if (!mounted) return;

        if (shareResponse.success && shareResponse.data != null) {
          setState(() {
            if (index >= 0 && index < posts.length) {
              posts[index] = {
                ...posts[index],
                'shareCount':
                    shareResponse.data!['shareCount'] ??
                    posts[index]['shareCount'] ??
                    posts[index]['shares'] ??
                    posts[index]['share_count'] ??
                    0,
              };
            }
          });
        }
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
                    'Share in chat',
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
                                            _safeNetworkImageProvider(
                                              profilePicture,
                                            ),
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

  void _showPostShareSheet(Map<String, dynamic> post, int index) {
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
                  'Share this post via WhatsApp, Instagram, YouTube, etc.',
                  style: TextStyle(color: Colors.white70),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _sharePostExternally(post, index);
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
                  'Send this post directly to another user in the app.',
                  style: TextStyle(color: Colors.white70),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _sharePostInChat(post, index);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _loadHiddenPostIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hiddenIds = prefs.getStringList('hiddenPostIds') ?? [];
      if (!mounted) return;
      setState(() {
        _hiddenPostIds
          ..clear()
          ..addAll(hiddenIds.where((id) => id.isNotEmpty));
      });
    } catch (e) {
      debugPrint('❌ Error loading hidden posts: $e');
    }
  }

  Future<void> _saveHiddenPostIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('hiddenPostIds', _hiddenPostIds.toList());
    } catch (e) {
      debugPrint('❌ Error saving hidden posts: $e');
    }
  }

  Future<void> _toggleHidePost(
    String postId,
    int currentIndex, {
    required bool hide,
  }) async {
    if (postId.isEmpty) return;

    if (!mounted) return;

    setState(() {
      if (hide) {
        _hiddenPostIds.add(postId);
      } else {
        _hiddenPostIds.remove(postId);
      }

      if (currentIndex >= 0 && currentIndex < posts.length) {
        posts[currentIndex] = {...posts[currentIndex], 'isHidden': hide};
      }
    });

    await _saveHiddenPostIds();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(hide ? 'Post hidden' : 'Post unhidden')),
    );
  }

  // 🗑️ Delete post
  Future<void> _showEditPostSheet(
    BuildContext context,
    Map<String, dynamic> post,
    int currentIndex,
  ) async {
    final postId = post['_id']?.toString() ?? post['id']?.toString() ?? '';
    if (postId.isEmpty) return;

    final titleController = TextEditingController(
      text: post['caption']?.toString() ?? post['title']?.toString() ?? '',
    );
    final descriptionController = TextEditingController(
      text: post['description']?.toString() ?? '',
    );

    String visibility =
        (post['visibility']?.toString() ??
                post['privacy']?.toString() ??
                'public')
            .trim()
            .toLowerCase();
    if (visibility.isEmpty) visibility = 'public';

    bool allowComments = _safeBool(post['allowComments'], fallback: true);
    bool showLikeCount = _safeBool(post['allowLikes'], fallback: true);
    bool allowShare = _safeBool(post['allowShare'], fallback: true);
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
                  color: HomeLuxuryColors.card,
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
                        'Edit post',
                        style: TextStyle(
                          color: HomeLuxuryColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: titleController,
                        style: const TextStyle(
                          color: HomeLuxuryColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Title',
                          labelStyle: const TextStyle(
                            color: HomeLuxuryColors.textSecondary,
                          ),
                          filled: true,
                          fillColor: HomeLuxuryColors.cardLight,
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
                        style: const TextStyle(
                          color: HomeLuxuryColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Description',
                          labelStyle: const TextStyle(
                            color: HomeLuxuryColors.textSecondary,
                          ),
                          filled: true,
                          fillColor: HomeLuxuryColors.cardLight,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: visibility,
                        dropdownColor: HomeLuxuryColors.cardLight,
                        decoration: InputDecoration(
                          labelText: 'Visibility',
                          labelStyle: const TextStyle(
                            color: HomeLuxuryColors.textSecondary,
                          ),
                          filled: true,
                          fillColor: HomeLuxuryColors.cardLight,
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
                          style: TextStyle(color: HomeLuxuryColors.textPrimary),
                        ),
                        subtitle: const Text(
                          'Turn comments on or off for this post',
                          style: TextStyle(
                            color: HomeLuxuryColors.textSecondary,
                          ),
                        ),
                        value: allowComments,
                        activeThumbColor: HomeLuxuryColors.purpleLight,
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
                          style: TextStyle(color: HomeLuxuryColors.textPrimary),
                        ),
                        subtitle: const Text(
                          'Show or hide the like count on this post',
                          style: TextStyle(
                            color: HomeLuxuryColors.textSecondary,
                          ),
                        ),
                        value: showLikeCount,
                        activeThumbColor: HomeLuxuryColors.purpleLight,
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
                          style: TextStyle(color: HomeLuxuryColors.textPrimary),
                        ),
                        subtitle: const Text(
                          'Let people share this post',
                          style: TextStyle(
                            color: HomeLuxuryColors.textSecondary,
                          ),
                        ),
                        value: allowShare,
                        activeThumbColor: HomeLuxuryColors.purpleLight,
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
                                      : post['caption']?.toString() ??
                                            post['title']?.toString() ??
                                            '';
                                  final updatedDescription =
                                      descriptionController.text.trim();

                                  try {
                                    final response = await postService
                                        .updatePost(
                                          postId,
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
                                      if (currentIndex >= 0 &&
                                          currentIndex < posts.length) {
                                        setState(() {
                                          posts[currentIndex] = {
                                            ...posts[currentIndex],
                                            ...(response.data is Map
                                                ? Map<String, dynamic>.from(
                                                    response.data as Map,
                                                  )
                                                : <String, dynamic>{}),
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
                                            'Post updated successfully',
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
                                                'Failed to update post',
                                          ),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (!sheetContext.mounted) return;
                                    Navigator.pop(sheetContext);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Error updating post: $e',
                                        ),
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: HomeLuxuryColors.purpleLight,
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

  Future<void> _deletePost(String postId, int currentIndex) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            decoration: BoxDecoration(
              color: HomeLuxuryColors.card,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.redAccent.withValues(alpha: 0.20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 35,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.redAccent.withValues(alpha: 0.10),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.20),
                    ),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Delete this post?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: HomeLuxuryColors.textPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'This post will be permanently removed from your profile. '
                  'This action cannot be undone.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: HomeLuxuryColors.textSecondary,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 50,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext, false);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: HomeLuxuryColors.textPrimary,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext, true);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Delete',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed != true) return;

    try {
      final response = await postService.deletePost(postId);

      if (response.success) {
        if (currentIndex >= 0 && currentIndex < posts.length) {
          setState(() {
            posts.removeAt(currentIndex);
          });
        }

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post deleted successfully')),
        );
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: ${response.error}')));
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error deleting post: $e')));
    }
  }

  // handle double tap like with animation
  Future<void> _handlePostDoubleTapLike(String postId, int postIndex) async {
    if (postId.isEmpty) return;

    setState(() {
      _showLikeAnimations.add(postId);
    });

    await _likePost(postId, postIndex);

    await Future.delayed(const Duration(milliseconds: 700));

    if (!mounted) return;

    setState(() {
      _showLikeAnimations.remove(postId);
    });
  }

  Future<void> _togglePostSave(String postId, int currentIndex) async {
    if (postId.isEmpty) return;

    try {
      final response = await postService.savePost(postId);

      final data = response.data;

      if (response.success && data != null) {
        final bool isSaved = data['isSaved'] == true;

        final int saveCount = data['saveCount'] is int
            ? data['saveCount']
            : int.tryParse(data['saveCount']?.toString() ?? '') ?? 0;

        if (!mounted) return;

        setState(() {
          if (isSaved) {
            _locallySavedPostIds.add(postId);
          } else {
            _locallySavedPostIds.remove(postId);
          }

          if (currentIndex >= 0 && currentIndex < posts.length) {
            final updatedPosts = List<Map<String, dynamic>>.from(posts);
            updatedPosts[currentIndex] = {
              ...updatedPosts[currentIndex],
              'saveCount': saveCount,
              'isSaved': isSaved,
            };
            posts = updatedPosts;
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isSaved ? 'Post saved successfully' : 'Post removed from saved',
            ),
          ),
        );
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.error ?? 'Failed to save post')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error saving post: $e')));
    }
  }

  void _openPostImagePreview({
    required List<dynamic> images,
    required int initialIndex,
  }) {
    if (images.isEmpty) return;

    Navigator.push(
      context,
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return _LuxuryImagePreviewPage(
            images: images,
            initialIndex: initialIndex,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  // 💬 Show comment dialog
  Future<void> _showCommentDialog(
    BuildContext context,
    String postId,
    int postIndex,
  ) async {
    if (postIndex < 0 || postIndex >= posts.length) return;

    final commentController = TextEditingController();
    final post = posts[postIndex];

    final commentsList = _safeList(post['comments']).map((commentData) {
      if (commentData is Map) {
        final commentMap = Map<String, dynamic>.from(commentData);
        final userMap = _safeMap(commentMap['userId']);

        return {
          'username': userMap['username']?.toString() ?? 'YaaroX User',
          'profilePicture': userMap['profilePicture']?.toString() ?? '',
          'comment': commentMap['comment']?.toString() ?? '',
        };
      }

      return {
        'username': 'YaaroX User',
        'profilePicture': '',
        'comment': commentData.toString(),
      };
    }).toList();

    final submittedComment = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Container(
            height: MediaQuery.of(sheetContext).size.height * 0.78,
            decoration: const BoxDecoration(
              color: HomeLuxuryColors.backgroundSecondary,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: Column(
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
                          color: HomeLuxuryColors.purple.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.forum_rounded,
                          color: HomeLuxuryColors.purpleLight,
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
                                color: HomeLuxuryColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              '${commentsList.length} conversations',
                              style: const TextStyle(
                                color: HomeLuxuryColors.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: HomeLuxuryColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
                Expanded(
                  child: commentsList.isEmpty
                      ? _buildEmptyCommentsState()
                      : ListView.separated(
                          physics: const ClampingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                          itemCount: commentsList.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final commentItem = commentsList[index];

                            return _buildLuxuryCommentItem(
                              username:
                                  commentItem['username']?.toString() ??
                                  'YaaroX User',
                              profilePicture:
                                  commentItem['profilePicture']?.toString() ??
                                  '',
                              comment: commentItem['comment']?.toString() ?? '',
                              isVerified: _isUserVerified(commentItem),
                            );
                          },
                        ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
                  decoration: BoxDecoration(
                    color: HomeLuxuryColors.card,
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
                              color: HomeLuxuryColors.textPrimary,
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Write a comment...',
                              hintStyle: const TextStyle(
                                color: HomeLuxuryColors.textMuted,
                                fontSize: 12,
                              ),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.045),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 13,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.07),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: const BorderSide(
                                  color: HomeLuxuryColors.purpleLight,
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
                              final comment = commentController.text.trim();

                              if (comment.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Comment cannot be empty'),
                                  ),
                                );
                                return;
                              }

                              if (!sheetContext.mounted) return;
                              FocusManager.instance.primaryFocus?.unfocus();
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext, comment);
                                }
                              });
                            },
                            child: Ink(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(17),
                                gradient: const LinearGradient(
                                  colors: [
                                    HomeLuxuryColors.purple,
                                    HomeLuxuryColors.pink,
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: HomeLuxuryColors.purple.withValues(
                                      alpha: 0.25,
                                    ),
                                    blurRadius: 15,
                                    offset: const Offset(0, 7),
                                  ),
                                ],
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
        );
      },
    );

    if (submittedComment != null && mounted) {
      unawaited(_addComment(postId, submittedComment, postIndex));
    }
  }

  // 💬 Add comment
  Future<void> _addComment(String postId, String comment, int postIndex) async {
    try {
      final response = await postService.addComment(postId, comment);
      if (!mounted) return;
      if (response.success) {
        if (postIndex >= 0 && postIndex < posts.length) {
          final incoming = response.data is Map<String, dynamic>
              ? Map<String, dynamic>.from(response.data as Map)
              : <String, dynamic>{};

          final existing = posts[postIndex];
          final preservedUserPayload = existing['userId'] is Map
              ? Map<String, dynamic>.from(existing['userId'] as Map)
              : null;

          final safeIncoming = Map<String, dynamic>.from(incoming);
          if (preservedUserPayload != null &&
              safeIncoming['userId'] is String) {
            safeIncoming['userId'] = preservedUserPayload;
          }

          setState(() {
            posts = List<Map<String, dynamic>>.from(posts);
            posts[postIndex] = {...existing, ...safeIncoming};
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Comment added successfully')),
        );
        debugPrint('✅ Comment added');
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: ${response.error}')));
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error adding comment: $e')));
    }
  }

  // 🚩 Show report dialog
  void _showReportDialog(BuildContext context, String postId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (sheetContext) {
        final reportReasonController = TextEditingController();
        final reportReasons = [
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
                padding: const EdgeInsets.fromLTRB(20, 11, 20, 22),
                decoration: const BoxDecoration(
                  color: HomeLuxuryColors.backgroundSecondary,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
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
                      const SizedBox(height: 22),
                      Container(
                        width: 66,
                        height: 66,
                        decoration: BoxDecoration(
                          color: HomeLuxuryColors.orange.withValues(
                            alpha: 0.10,
                          ),
                          borderRadius: BorderRadius.circular(21),
                        ),
                        child: const Icon(
                          Icons.flag_outlined,
                          color: HomeLuxuryColors.orange,
                          size: 31,
                        ),
                      ),
                      const SizedBox(height: 17),
                      const Text(
                        'Report this post',
                        style: TextStyle(
                          color: HomeLuxuryColors.textPrimary,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Help us understand what is wrong with this content.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: HomeLuxuryColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 22),
                      ...reportReasons.map((reason) {
                        final isSelected = selectedReason == reason;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: GestureDetector(
                            onTap: () {
                              setSheetState(() {
                                selectedReason = reason;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? HomeLuxuryColors.orange.withValues(
                                        alpha: 0.10,
                                      )
                                    : HomeLuxuryColors.card,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? HomeLuxuryColors.orange
                                      : Colors.white.withValues(alpha: 0.06),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isSelected
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    color: isSelected
                                        ? HomeLuxuryColors.orange
                                        : HomeLuxuryColors.textMuted,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Text(
                                      reason,
                                      style: TextStyle(
                                        color: isSelected
                                            ? HomeLuxuryColors.textPrimary
                                            : HomeLuxuryColors.textSecondary,
                                        fontSize: 12,
                                        fontWeight: isSelected
                                            ? FontWeight.w800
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
                      const SizedBox(height: 7),
                      TextField(
                        controller: reportReasonController,
                        maxLines: 3,
                        style: const TextStyle(
                          color: HomeLuxuryColors.textPrimary,
                          fontSize: 12,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Additional details (optional)',
                          hintStyle: const TextStyle(
                            color: HomeLuxuryColors.textMuted,
                            fontSize: 11,
                          ),
                          filled: true,
                          fillColor: HomeLuxuryColors.card,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(17),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.06),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(17),
                            borderSide: const BorderSide(
                              color: HomeLuxuryColors.orange,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: selectedReason == null || isSubmitting
                              ? null
                              : () async {
                                  setSheetState(() {
                                    isSubmitting = true;
                                  });

                                  final response = await postService.reportPost(
                                    postId: postId,
                                    reason: selectedReason!,
                                    details: reportReasonController.text,
                                  );

                                  if (!sheetContext.mounted) return;
                                  if (response.success) {
                                    Navigator.pop(sheetContext);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Report submitted. Thank you!',
                                        ),
                                      ),
                                    );
                                  } else {
                                    Navigator.pop(sheetContext);
                                    ScaffoldMessenger.of(context).showSnackBar(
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
                              : const Icon(Icons.flag_rounded, size: 19),
                          label: Text(
                            isSubmitting ? 'Submitting...' : 'Submit Report',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: HomeLuxuryColors.orange,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: HomeLuxuryColors.cardLight,
                            disabledForegroundColor: HomeLuxuryColors.textMuted,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17),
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
  }

  Future<void> loadUsername() async {
    final _ = await SharedPreferences.getInstance();
    setState(() {});
  }

  void _onTabTapped(int index) {
    if (index == _currentIndex) return;

    Widget destination;
    switch (index) {
      case 0:
        goToMainHome(context);
        return;
      case 1:
        destination = ReelsPage();
        break;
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

  Future<bool> _handleBackPressed() async {
    final now = DateTime.now();

    if (_lastBackPressed != null &&
        now.difference(_lastBackPressed!) < const Duration(seconds: 2)) {
      if (mounted) {
        SystemNavigator.pop();
      }
      return true;
    }

    _lastBackPressed = now;
    if (mounted) {
      _loadPosts(forceRefresh: true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Refreshing home page...')));
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    Widget body;

    if (isLoadingPosts) {
      body = _buildLuxuryLoadingState();
    } else if (posts.isEmpty) {
      if (_loadErrorMessage != null) {
        body = _buildLuxuryErrorState();
      } else {
        body = _buildLuxuryEmptyState();
      }
    } else {
      body = RefreshIndicator(
        onRefresh: () => _loadPosts(forceRefresh: true),
        color: HomeLuxuryColors.purpleLight,
        backgroundColor: HomeLuxuryColors.cardLight,
        displacement: 24,
        child: ListView.builder(
          controller: _postsScrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
          itemCount: posts.length + (_isLoadingMorePosts ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == posts.length) {
              return _buildLoadingMorePostsIndicator();
            }

            final post = posts[index];
            final user = _safeMap(post['userId']);
            final postId = post['_id']?.toString() ?? '';
            final userId =
                user['_id']?.toString() ??
                user['id']?.toString() ??
                (post['userId'] is String ? post['userId'].toString() : '');
            final targetProfileUserId = userId.isNotEmpty
                ? userId
                : (currentUserId ?? '');
            void openPostAuthorProfile() {
              if (targetProfileUserId.isEmpty) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      ProfilePage(viewUserId: targetProfileUserId),
                ),
              );
            }

            final isFollowingUser = followedUsers.contains(userId);
            final isFriend =
                isFollowingUser && _followersOfCurrentUser.contains(userId);
            final likesCount = _safeInt(post['likes'] ?? post['likeCount']);
            final commentsCount = _safeInt(
              post['commentsCount'] ??
                  post['commentCount'] ??
                  _safeList(post['comments']).length,
            );
            final savesCount = _safeInt(
              post['saveCount'] ?? post['saves'] ?? post['save_count'],
            );
            final sharesCount = _safeInt(
              post['shareCount'] ?? post['shares'] ?? post['share_count'],
            );
            final allowComments = _safeBool(
              post['allowComments'],
              fallback: true,
            );
            final allowLikes = _safeBool(post['allowLikes'], fallback: true);
            final allowShare = _safeBool(post['allowShare'], fallback: true);
            final isHidden =
                _hiddenPostIds.contains(postId) ||
                _safeBool(post['isHidden'], fallback: false);

            final mediaList = _safeList(post['media']).isNotEmpty
                ? _safeList(post['media'])
                : (post['images'] is List
                      ? List.from(post['images'])
                      : (post['image'] is List
                            ? List.from(post['image'])
                            : (post['image'] != null &&
                                      post['image'].toString().isNotEmpty
                                  ? [post['image']]
                                  : [])));

            final imagesList = mediaList
                .map((item) {
                  if (item is Map && item['url'] != null) {
                    return item['url']?.toString() ?? '';
                  }
                  return item?.toString() ?? '';
                })
                .where((url) => url.isNotEmpty)
                .toList();

            return Card(
              clipBehavior: Clip.antiAlias,
              margin: EdgeInsets.zero,
              child: Container(
                decoration: const BoxDecoration(
                  border: Border(
                    left: BorderSide(color: HomeLuxuryColors.cardBorder),
                    right: BorderSide(color: HomeLuxuryColors.cardBorder),
                  ),
                ),
                child: InkWell(
                  onTap: null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 0,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.025),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.05),
                            ),
                          ),
                          child: InkWell(
                            onTap: openPostAuthorProfile,
                            borderRadius: BorderRadius.circular(18),
                            child: ListTile(
                              visualDensity: VisualDensity.compact,
                              minVerticalPadding: 0,
                              contentPadding: const EdgeInsets.fromLTRB(
                                14,
                                0,
                                8,
                                0,
                              ),
                              leading: GestureDetector(
                                onTap: () {
                                  if (targetProfileUserId.isNotEmpty) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => ProfilePage(
                                          viewUserId: targetProfileUserId,
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        HomeLuxuryColors.purple,
                                        HomeLuxuryColors.pink,
                                        HomeLuxuryColors.orange,
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: HomeLuxuryColors.purple
                                            .withValues(alpha: 0.18),
                                        blurRadius: 12,
                                        offset: const Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: HomeLuxuryColors.card,
                                    ),
                                    child: CircleAvatar(
                                      backgroundColor:
                                          HomeLuxuryColors.cardLight,
                                      backgroundImage:
                                          _safeNetworkImageProvider(
                                            user['profilePicture'],
                                          ),
                                      child:
                                          user['profilePicture'] == null ||
                                              user['profilePicture']
                                                  .toString()
                                                  .isEmpty
                                          ? const Icon(
                                              Icons.person_rounded,
                                              color: HomeLuxuryColors
                                                  .textSecondary,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                              title: GestureDetector(
                                onTap: () {
                                  if (targetProfileUserId.isNotEmpty) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => ProfilePage(
                                          viewUserId: targetProfileUserId,
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        user['username']?.toString() ??
                                            'Unknown',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: HomeLuxuryColors.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                    if (_isUserVerified(user)) ...[
                                      const SizedBox(width: 5),
                                      const VerifiedBadge(),
                                    ],
                                  ],
                                ),
                              ),
                              subtitle: Text(
                                _formatCreatedAt(post['createdAt']),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: HomeLuxuryColors.textMuted,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (currentUserId != null &&
                                      currentUserId != userId)
                                    GestureDetector(
                                      onTap: () {
                                        if (isFollowingUser) {
                                          _unfollowUser(userId);
                                        } else {
                                          _followUser(userId);
                                        }
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 250,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isFollowingUser
                                              ? Colors.white.withValues(
                                                  alpha: 0.05,
                                                )
                                              : HomeLuxuryColors.purple,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: isFollowingUser
                                                ? Colors.white.withValues(
                                                    alpha: 0.09,
                                                  )
                                                : HomeLuxuryColors.purple,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              isFollowingUser
                                                  ? Icons.check_rounded
                                                  : Icons
                                                        .person_add_alt_1_rounded,
                                              size: 14,
                                              color: isFollowingUser
                                                  ? HomeLuxuryColors
                                                        .textSecondary
                                                  : Colors.white,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              isFollowingUser
                                                  ? (isFriend
                                                        ? 'Friend'
                                                        : 'Following')
                                                  : 'Follow',
                                              style: TextStyle(
                                                color: isFollowingUser
                                                    ? HomeLuxuryColors
                                                          .textSecondary
                                                    : Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),

                                  PopupMenuButton<String>(
                                    padding: EdgeInsets.zero,
                                    color: HomeLuxuryColors.cardLight,
                                    icon: const Icon(
                                      Icons.more_vert_rounded,
                                      color: HomeLuxuryColors.textSecondary,
                                    ),
                                    onSelected: (value) {
                                      if (value == 'report') {
                                        _showReportDialog(this.context, postId);
                                      }
                                    },
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.08,
                                        ),
                                      ),
                                    ),
                                    itemBuilder: (BuildContext context) {
                                      final isOwner = currentUserId == userId;

                                      if (isOwner) {
                                        return [
                                          PopupMenuItem(
                                            child: const Row(
                                              children: [
                                                Icon(
                                                  Icons.edit_rounded,
                                                  size: 18,
                                                  color: HomeLuxuryColors
                                                      .purpleLight,
                                                ),
                                                SizedBox(width: 10),
                                                Text(
                                                  'Edit',
                                                  style: TextStyle(
                                                    color: HomeLuxuryColors
                                                        .textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            onTap: () {
                                              _showEditPostSheet(
                                                context,
                                                post,
                                                index,
                                              );
                                            },
                                          ),
                                          PopupMenuItem(
                                            child: const Row(
                                              children: [
                                                Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 18,
                                                  color: Colors.redAccent,
                                                ),
                                                SizedBox(width: 10),
                                                Text(
                                                  'Delete',
                                                  style: TextStyle(
                                                    color: Colors.redAccent,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            onTap: () {
                                              _deletePost(postId, index);
                                            },
                                          ),
                                        ];
                                      }

                                      return [
                                        PopupMenuItem(
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.info_outline_rounded,
                                                size: 18,
                                                color: HomeLuxuryColors
                                                    .textSecondary,
                                              ),
                                              SizedBox(width: 10),
                                              Text(
                                                'Details',
                                                style: TextStyle(
                                                  color: HomeLuxuryColors
                                                      .textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                          onTap: () {
                                            final createdAt = post['createdAt']
                                                ?.toString();
                                            final formatted = _formatCreatedAt(
                                              createdAt,
                                            );

                                            Future.delayed(Duration.zero, () {
                                              if (!mounted) return;

                                              showDialog(
                                                context: context,
                                                builder: (context) => AlertDialog(
                                                  backgroundColor:
                                                      HomeLuxuryColors
                                                          .cardLight,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          22,
                                                        ),
                                                  ),
                                                  title: const Text(
                                                    'Post details',
                                                    style: TextStyle(
                                                      color: HomeLuxuryColors
                                                          .textPrimary,
                                                    ),
                                                  ),
                                                  content: Text(
                                                    'Posted: $formatted',
                                                    style: const TextStyle(
                                                      color: HomeLuxuryColors
                                                          .textSecondary,
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            context,
                                                          ),
                                                      child: const Text(
                                                        'OK',
                                                        style: TextStyle(
                                                          color:
                                                              HomeLuxuryColors
                                                                  .purpleLight,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            });
                                          },
                                        ),
                                        () {
                                          final bool isNotInterested =
                                              _currentUserInPreferenceList(
                                                post['notInterestedBy'],
                                              );
                                          final bool showInterestedAction =
                                              isNotInterested;
                                          final String action =
                                              showInterestedAction
                                              ? 'interested'
                                              : 'not-interested';
                                          final String label =
                                              showInterestedAction
                                              ? 'Interested'
                                              : 'Not interested';
                                          final IconData icon =
                                              showInterestedAction
                                              ? Icons.thumb_up_alt_outlined
                                              : Icons.thumb_down_alt_outlined;
                                          final Color iconColor =
                                              showInterestedAction
                                              ? HomeLuxuryColors.pink
                                              : HomeLuxuryColors.textSecondary;
                                          final String successMessage =
                                              showInterestedAction
                                              ? 'Saved as interested'
                                              : 'Saved as not interested';

                                          return PopupMenuItem<String>(
                                            child: Row(
                                              children: [
                                                Icon(
                                                  icon,
                                                  size: 18,
                                                  color: iconColor,
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  label,
                                                  style: const TextStyle(
                                                    color: HomeLuxuryColors
                                                        .textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            onTap: () {
                                              Future.delayed(
                                                Duration.zero,
                                                () async {
                                                  if (!mounted) return;
                                                  final messenger =
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      );
                                                  final response =
                                                      await postService
                                                          .togglePostPreference(
                                                            postId: postId,
                                                            action: action,
                                                          );
                                                  if (!mounted) return;
                                                  if (response.success) {
                                                    messenger.showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          successMessage,
                                                        ),
                                                      ),
                                                    );
                                                    setState(() {
                                                      if (action ==
                                                          'interested') {
                                                        post['interestedBy'] = [
                                                          currentUserId,
                                                        ];
                                                        post['notInterestedBy'] =
                                                            [];
                                                      } else {
                                                        post['interestedBy'] =
                                                            [];
                                                        post['notInterestedBy'] =
                                                            [currentUserId];
                                                      }
                                                    });
                                                  } else {
                                                    messenger.showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          response.error ??
                                                              'Failed to save preference',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                              );
                                            },
                                          );
                                        }(),
                                        PopupMenuItem(
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.bookmark_border_rounded,
                                                size: 18,
                                                color: HomeLuxuryColors.gold,
                                              ),
                                              SizedBox(width: 10),
                                              Text(
                                                'Save Post',
                                                style: TextStyle(
                                                  color: HomeLuxuryColors
                                                      .textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                          onTap: () {
                                            _togglePostSave(postId, index);
                                          },
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'report',
                                          child: const Row(
                                            children: [
                                              Icon(
                                                Icons.flag_outlined,
                                                size: 18,
                                                color: HomeLuxuryColors.orange,
                                              ),
                                              SizedBox(width: 10),
                                              Text(
                                                'Report',
                                                style: TextStyle(
                                                  color: HomeLuxuryColors
                                                      .textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          child: Row(
                                            children: [
                                              Icon(
                                                isHidden
                                                    ? Icons.visibility_rounded
                                                    : Icons
                                                          .visibility_off_outlined,
                                                size: 18,
                                                color: HomeLuxuryColors
                                                    .textSecondary,
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                isHidden
                                                    ? 'Unhide Post'
                                                    : 'Hide Post',
                                                style: const TextStyle(
                                                  color: HomeLuxuryColors
                                                      .textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                          onTap: () {
                                            Future.delayed(Duration.zero, () {
                                              _toggleHidePost(
                                                postId,
                                                index,
                                                hide: !isHidden,
                                              );
                                            });
                                          },
                                        ),
                                      ];
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (post['caption'] != null &&
                                post['caption'].toString().isNotEmpty)
                              ExpandableCaption(
                                text: post['caption'].toString(),
                                maxLines: 2,
                                style: const TextStyle(
                                  color: HomeLuxuryColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.25,
                                  height: 1.3,
                                ),
                              ),

                            if (post['description'] != null &&
                                post['description'].toString().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 7),
                                child: Text(
                                  post['description'].toString(),
                                  style: const TextStyle(
                                    color: HomeLuxuryColors.textSecondary,
                                    fontSize: 13,
                                    height: 1.45,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      if (isHidden)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: HomeLuxuryColors.cardLight.withValues(
                                alpha: 0.55,
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.visibility_off_rounded,
                                  color: HomeLuxuryColors.textMuted,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Hidden content',
                                        style: TextStyle(
                                          color: HomeLuxuryColors.textPrimary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'This post is hidden from the image preview. Tap Unhide to restore it.',
                                        style: TextStyle(
                                          color: HomeLuxuryColors.textSecondary,
                                          fontSize: 12,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (imagesList.isNotEmpty)
                        _buildLuxuryPostMedia(
                          imagesList: imagesList,
                          postId: postId,
                          postIndex: index,
                        ),

                      _buildLuxuryPostActions(
                        post: post,
                        postId: postId,
                        postIndex: index,
                        likesCount: likesCount,
                        commentsCount: commentsCount,
                        savesCount: savesCount,
                        sharesCount: sharesCount,
                        allowComments: allowComments,
                        allowLikes: allowLikes,
                        allowShare: allowShare,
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackPressed();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: HomeLuxuryColors.background,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: HomeLuxuryColors.background,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Theme(
          data: _buildHomeLuxuryTheme(context),
          child: Scaffold(
            backgroundColor: HomeLuxuryColors.background,
            body: Stack(
              children: [
                _buildLuxuryBackground(),

                SafeArea(
                  top: false,
                  bottom: false,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onHorizontalDragEnd: (details) {
                            final velocity = details.primaryVelocity ?? 0;

                            final position = details.globalPosition.dx;

                            final screenWidth = MediaQuery.of(
                              context,
                            ).size.width;

                            if (velocity < -120 &&
                                position > screenWidth - 80) {
                              _openFriendsPage();
                            }
                          },
                          child: AnimatedPadding(
                            duration: const Duration(milliseconds: 420),
                            curve: Curves.easeInOutCubic,
                            padding: EdgeInsets.only(
                              top: _isTopBarVisible
                                  ? 72 + MediaQuery.paddingOf(context).top
                                  : 0,
                            ),
                            child: body,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          ignoring: !_isTopBarVisible,
                          child: AnimatedSlide(
                            duration: const Duration(milliseconds: 420),
                            curve: Curves.easeInOutCubic,
                            offset: _isTopBarVisible
                                ? Offset.zero
                                : const Offset(0, -1.15),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                              opacity: _isTopBarVisible ? 1 : 0,
                              child: _buildLuxuryTopBar(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: Consumer<UploadStatusController>(
                    builder: (context, uploadStatus, child) {
                      final uploadError = uploadStatus.consumeError();
                      final uploadSuccess = uploadStatus.consumeSuccess();
                      if (uploadError != null) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _showUploadErrorDialog(uploadError);
                        });
                      }
                      if (uploadSuccess != null) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          _refreshFeedsAfterUpload();
                          _showUploadSuccessMessage(uploadSuccess);
                        });
                      }
                      if (uploadStatus.kind == null ||
                          uploadStatus.title == null) {
                        return const SizedBox.shrink();
                      }
                      return _buildUploadStatusCard(uploadStatus);
                    },
                  ),
                ),
              ],
            ),
            bottomNavigationBar: _buildLuxuryBottomNavigation(),
          ),
        ),
      ),
    );
  }

  Widget _buildLuxuryBottomNavigation() {
    return SafeArea(
      top: false,
      child: Container(
        height: 72,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
        decoration: BoxDecoration(
          color: HomeLuxuryColors.card,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: HomeLuxuryColors.cardBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.40),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildLuxuryNavItem(
                index: 0,
                icon: Icons.home_outlined,
                activeIcon: Icons.home_rounded,
                label: 'Home',
              ),
            ),
            Expanded(
              child: _buildLuxuryNavItem(
                index: 1,
                icon: Icons.movie_outlined,
                activeIcon: Icons.movie_rounded,
                label: 'Reels',
              ),
            ),
            Expanded(child: _buildUploadNavItem()),
            Expanded(
              child: _buildLuxuryNavItem(
                index: 3,
                icon: Icons.group_outlined,
                activeIcon: Icons.group_rounded,
                label: 'Friends',
              ),
            ),
            Expanded(
              child: _buildLuxuryNavItem(
                index: 4,
                icon: Icons.chat_bubble_outline_rounded,
                activeIcon: Icons.chat_bubble_rounded,
                label: 'Message',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showUploadErrorDialog(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dialogContext) => UploadErrorDialog(
        message: message,
        accentColor: HomeLuxuryColors.purple,
        borderColor: HomeLuxuryColors.purpleLight,
        iconColor: HomeLuxuryColors.pink,
        buttonForegroundColor: Colors.white,
      ),
    );
  }

  void _showUploadSuccessMessage(String kind) {
    if (!mounted) return;
    final label = kind.toLowerCase() == 'reel' ? 'Reel' : 'Post';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 92),
          padding: EdgeInsets.zero,
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: HomeLuxuryColors.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: HomeLuxuryColors.green.withValues(alpha: 0.42),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: HomeLuxuryColors.green.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: HomeLuxuryColors.green,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Congratulations! Your $label uploaded successfully.',
                    style: const TextStyle(
                      color: HomeLuxuryColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }

  void _refreshFeedsAfterUpload() {
    unawaited(_loadPosts(forceRefresh: true));
    unawaited(context.read<ReelsProvider>().refresh());
  }

  Widget _buildUploadStatusCard(UploadStatusController status) {
    final isFailed = status.error != null;
    final percent = (status.progress * 100).round().clamp(0, 100);

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
        decoration: BoxDecoration(
          color: HomeLuxuryColors.card.withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isFailed
                ? Colors.redAccent.withValues(alpha: 0.45)
                : HomeLuxuryColors.purpleLight.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  status.kind == 'Reel'
                      ? Icons.movie_creation_outlined
                      : Icons.photo_library_outlined,
                  size: 18,
                  color: isFailed
                      ? Colors.redAccent
                      : HomeLuxuryColors.purpleLight,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '${status.kind} • ${status.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: HomeLuxuryColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  isFailed ? 'Failed' : '$percent%',
                  style: TextStyle(
                    color: isFailed
                        ? Colors.redAccent
                        : HomeLuxuryColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                minHeight: 5,
                value: isFailed ? null : status.progress,
                backgroundColor: Colors.white.withValues(alpha: 0.08),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isFailed ? Colors.redAccent : HomeLuxuryColors.purpleLight,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLuxuryNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onTabTapped(index),
        borderRadius: BorderRadius.circular(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: isSelected ? 38 : 31,
              height: 31,
              decoration: BoxDecoration(
                color: isSelected
                    ? HomeLuxuryColors.purple.withValues(alpha: 0.16)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isSelected ? activeIcon : icon,
                size: isSelected ? 21 : 20,
                color: isSelected
                    ? HomeLuxuryColors.purpleLight
                    : HomeLuxuryColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? HomeLuxuryColors.textPrimary
                    : HomeLuxuryColors.textMuted,
                fontSize: 9.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadNavItem() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onTabTapped(2),
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [HomeLuxuryColors.purple, HomeLuxuryColors.pink],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: HomeLuxuryColors.purple.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: 27,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyCommentsState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: HomeLuxuryColors.purple.withValues(alpha: 0.10),
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: HomeLuxuryColors.purpleLight,
                size: 34,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Start the conversation',
              style: TextStyle(
                color: HomeLuxuryColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Be the first person to share your thoughts.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: HomeLuxuryColors.textSecondary,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLuxuryCommentItem({
    required String username,
    required String profilePicture,
    required String comment,
    bool isVerified = false,
  }) {
    final hasImage = profilePicture.trim().isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [HomeLuxuryColors.purple, HomeLuxuryColors.pink],
            ),
          ),
          child: CircleAvatar(
            backgroundColor: HomeLuxuryColors.cardLight,
            backgroundImage: hasImage
                ? _safeNetworkImageProvider(profilePicture)
                : null,
            child: !hasImage
                ? const Icon(
                    Icons.person_rounded,
                    color: HomeLuxuryColors.textSecondary,
                    size: 20,
                  )
                : null,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
            decoration: BoxDecoration(
              color: HomeLuxuryColors.card,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(5),
                topRight: Radius.circular(17),
                bottomLeft: Radius.circular(17),
                bottomRight: Radius.circular(17),
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.055)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: HomeLuxuryColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 4),
                      const VerifiedBadge(size: 13),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  comment,
                  style: const TextStyle(
                    color: HomeLuxuryColors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 9),
                const Row(
                  children: [
                    Text(
                      'Like',
                      style: TextStyle(
                        color: HomeLuxuryColors.textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 14),
                    Text(
                      'Reply',
                      style: TextStyle(
                        color: HomeLuxuryColors.textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLuxuryBackground() {
    return IgnorePointer(
      child: Stack(
        children: [
          const Positioned.fill(
            child: ColoredBox(color: HomeLuxuryColors.background),
          ),

          Positioned(
            top: -130,
            left: -120,
            child: Container(
              width: 310,
              height: 310,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: HomeLuxuryColors.purple.withValues(alpha: 0.12),
                boxShadow: [
                  BoxShadow(
                    color: HomeLuxuryColors.purple.withValues(alpha: 0.10),
                    blurRadius: 100,
                    spreadRadius: 25,
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            top: 320,
            right: -150,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: HomeLuxuryColors.cyan.withValues(alpha: 0.06),
                boxShadow: [
                  BoxShadow(
                    color: HomeLuxuryColors.cyan.withValues(alpha: 0.06),
                    blurRadius: 100,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            bottom: 80,
            left: -150,
            child: Container(
              width: 290,
              height: 290,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: HomeLuxuryColors.pink.withValues(alpha: 0.05),
                boxShadow: [
                  BoxShadow(
                    color: HomeLuxuryColors.pink.withValues(alpha: 0.05),
                    blurRadius: 90,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLuxuryTopBar() {
    final topInset = MediaQuery.paddingOf(context).top;

    return Container(
      height: 72 + topInset,
      padding: EdgeInsets.fromLTRB(10, topInset, 18, 0),
      decoration: BoxDecoration(
        color: HomeLuxuryColors.background.withValues(alpha: 0.94),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _shareApp,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [HomeLuxuryColors.purple, HomeLuxuryColors.pink],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: HomeLuxuryColors.purple.withValues(alpha: 0.30),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    'assets/images/purpleyaaro.png',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _shareApp,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'YaaroX',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: HomeLuxuryColors.textPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _currentUserFirstName?.isNotEmpty == true
                        ? 'Namaste, $_currentUserFirstName'
                        : 'Namaste',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: HomeLuxuryColors.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),

          _buildTopActionButton(
            icon: Icons.search_rounded,
            tooltip: 'Search',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => SearchPage()),
              );
            },
          ),

          const SizedBox(width: 7),

          _buildTopActionButton(
            icon: Icons.notifications_none_rounded,
            tooltip: 'Notifications',
            showDot: _unreadNotificationCount > 0,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => NotificationPage()),
              ).then((_) => _loadUnreadNotificationCount());
            },
          ),

          const SizedBox(width: 7),

          _buildTopActionButton(
            icon: Icons.explore_rounded,
            tooltip: 'Adventure',
            gradient: const LinearGradient(
              colors: [HomeLuxuryColors.purple, HomeLuxuryColors.pink],
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AdventureChallengePage(),
                ),
              );
            },
          ),

          const SizedBox(width: 7),

          _buildTopActionButton(
            icon: Icons.person_outline_rounded,
            tooltip: 'Profile',
            child: _buildCurrentUserAvatar(),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfilePage()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTopActionButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Gradient? gradient,
    bool showDot = false,
    Widget? child,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Ink(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: gradient == null ? HomeLuxuryColors.card : null,
              gradient: gradient,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: gradient == null
                    ? Colors.white.withValues(alpha: 0.07)
                    : Colors.white.withValues(alpha: 0.12),
              ),
              boxShadow: gradient == null
                  ? null
                  : [
                      BoxShadow(
                        color: HomeLuxuryColors.purple.withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: child ?? Icon(icon, color: Colors.white, size: 20),
                ),

                if (showDot)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: HomeLuxuryColors.pink,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: HomeLuxuryColors.card,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentUserAvatar() {
    final profileImageUrl = normalizeImageUrl(_currentUserProfilePicture);

    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: HomeLuxuryColors.purpleLight.withValues(alpha: 0.75),
          width: 1.5,
        ),
      ),
      child: ClipOval(
        child: profileImageUrl == null
            ? const ColoredBox(
                color: HomeLuxuryColors.cardLight,
                child: Center(
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: HomeLuxuryColors.textSecondary,
                    size: 18,
                  ),
                ),
              )
            : Image.network(
                profileImageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const ColoredBox(
                    color: HomeLuxuryColors.cardLight,
                    child: Center(
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: HomeLuxuryColors.textSecondary,
                        size: 18,
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  String? _profilePictureFromUser(Map<String, dynamic> user) {
    final value =
        user['profilePicture'] ?? user['profileImage'] ?? user['avatar'];
    final image = value?.toString().trim();
    return image == null || image.isEmpty ? null : image;
  }

  String? _firstNameFromUser(Map<String, dynamic> user) {
    final fullName = user['fullName']?.toString().trim() ?? '';
    if (fullName.isNotEmpty) return fullName.split(RegExp(r'\s+')).first;

    final username = user['username']?.toString().trim() ?? '';
    if (username.isNotEmpty) return username.split(RegExp(r'\s+')).first;

    return null;
  }

  Widget _buildLuxuryLoadingState() {
    return _LoadingShimmer(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 96),
        children: List.generate(
          2,
          (index) => Card(
            clipBehavior: Clip.antiAlias,
            margin: EdgeInsets.zero,
            child: Container(
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: HomeLuxuryColors.cardBorder),
                  right: BorderSide(color: HomeLuxuryColors.cardBorder),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 4),
                    child: Row(
                      children: [
                        _buildLoadingBox(
                          width: 46,
                          height: 46,
                          borderRadius: 23,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLoadingBox(width: 130, height: 13),
                              const SizedBox(height: 8),
                              _buildLoadingBox(width: 85, height: 9),
                            ],
                          ),
                        ),
                        _buildLoadingBox(
                          width: 68,
                          height: 32,
                          borderRadius: 12,
                        ),
                        const SizedBox(width: 6),
                        _buildLoadingBox(
                          width: 24,
                          height: 32,
                          borderRadius: 12,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLoadingBox(width: double.infinity, height: 16),
                        const SizedBox(height: 9),
                        _buildLoadingBox(width: 210, height: 11),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(23),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: _buildLoadingBox(
                          width: double.infinity,
                          height: double.infinity,
                          borderRadius: 0,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                    child: Row(
                      children: [
                        _buildLoadingBox(
                          width: 72,
                          height: 22,
                          borderRadius: 999,
                        ),
                        const SizedBox(width: 10),
                        _buildLoadingBox(
                          width: 86,
                          height: 22,
                          borderRadius: 999,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 14),
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.025),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildLoadingBox(
                              width: double.infinity,
                              height: 42,
                              borderRadius: 13,
                            ),
                          ),
                          const SizedBox(width: 1, height: 24),
                          Expanded(
                            child: _buildLoadingBox(
                              width: double.infinity,
                              height: 42,
                              borderRadius: 13,
                            ),
                          ),
                          const SizedBox(width: 1, height: 24),
                          Expanded(
                            child: _buildLoadingBox(
                              width: double.infinity,
                              height: 42,
                              borderRadius: 13,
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
        ),
      ),
    );
  }

  Widget _buildLoadingMorePostsIndicator() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: BoxDecoration(
          color: HomeLuxuryColors.cardLight.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: HomeLuxuryColors.cardBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: HomeLuxuryColors.purpleLight,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Loading next 4 posts...',
              style: TextStyle(
                color: HomeLuxuryColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingBox({
    required double width,
    required double height,
    double borderRadius = 8,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.25, end: 0.65),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeInOut,
      builder: (context, value, child) {
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: value * 0.10),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        );
      },
    );
  }

  Widget _buildLuxuryErrorState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 70),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
          decoration: BoxDecoration(
            color: HomeLuxuryColors.card,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: HomeLuxuryColors.orange.withValues(alpha: 0.18),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 30,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: HomeLuxuryColors.orange.withValues(alpha: 0.10),
                  border: Border.all(
                    color: HomeLuxuryColors.orange.withValues(alpha: 0.18),
                  ),
                ),
                child: Icon(
                  _isOffline ? Icons.wifi_off_rounded : Icons.cloud_off_rounded,
                  size: 37,
                  color: HomeLuxuryColors.orange,
                ),
              ),

              const SizedBox(height: 22),

              Text(
                _isOffline ? 'You are offline' : 'Unable to load your feed',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: HomeLuxuryColors.textPrimary,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                _loadErrorMessage ?? 'Something went wrong.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: HomeLuxuryColors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 25),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _loadPosts,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  label: const Text(
                    'Try Again',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: HomeLuxuryColors.purple,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                ),
              ),

              if (_isOffline) ...[
                const SizedBox(height: 11),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _openSettings,
                    icon: const Icon(Icons.settings_rounded, size: 19),
                    label: const Text(
                      'Open Network Settings',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HomeLuxuryColors.textPrimary,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLuxuryEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 70),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 27),
          decoration: BoxDecoration(
            color: HomeLuxuryColors.card,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: HomeLuxuryColors.purple.withValues(alpha: 0.18),
            ),
            boxShadow: [
              BoxShadow(
                color: HomeLuxuryColors.purple.withValues(alpha: 0.08),
                blurRadius: 35,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      HomeLuxuryColors.purple.withValues(alpha: 0.22),
                      HomeLuxuryColors.pink.withValues(alpha: 0.10),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: const Icon(
                  Icons.dynamic_feed_rounded,
                  size: 42,
                  color: HomeLuxuryColors.purpleLight,
                ),
              ),

              const SizedBox(height: 23),

              const Text(
                'Your next scene starts here',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: HomeLuxuryColors.textPrimary,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),

              const SizedBox(height: 10),

              const Text(
                'New posts from creators and friends will appear here. '
                'Refresh the feed to discover something amazing.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: HomeLuxuryColors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 25),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _loadPosts,
                  icon: const Icon(Icons.explore_rounded, size: 20),
                  label: const Text(
                    'Explore Feed',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: HomeLuxuryColors.purple,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  ThemeData _buildHomeLuxuryTheme(BuildContext context) {
    final currentTheme = Theme.of(context);

    return currentTheme.copyWith(
      scaffoldBackgroundColor: Colors.transparent,

      cardTheme: CardThemeData(
        color: HomeLuxuryColors.card,
        elevation: 0,
        shadowColor: Colors.black.withValues(alpha: 0.30),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.065)),
        ),
      ),

      dividerColor: Colors.white.withValues(alpha: 0.07),

      popupMenuTheme: PopupMenuThemeData(
        color: HomeLuxuryColors.cardLight,
        elevation: 14,
        shadowColor: Colors.black.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
        ),
        textStyle: const TextStyle(
          color: HomeLuxuryColors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),

      textTheme: currentTheme.textTheme.apply(
        bodyColor: HomeLuxuryColors.textPrimary,
        displayColor: HomeLuxuryColors.textPrimary,
      ),

      iconTheme: const IconThemeData(color: HomeLuxuryColors.textSecondary),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: HomeLuxuryColors.purple,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: HomeLuxuryColors.cardLight,
        contentTextStyle: const TextStyle(
          color: HomeLuxuryColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 10,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  Widget _buildLuxuryPostMedia({
    required List<dynamic> imagesList,
    required String postId,
    required int postIndex,
  }) {
    if (imagesList.isEmpty) {
      return const SizedBox.shrink();
    }

    final activeIndex = _postImageIndexes[postId] ?? 0;
    final showHeart = _showLikeAnimations.contains(postId);
    final pageController = _controllerForPost(postId, imagesList.length);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onDoubleTap: () {
                    _handlePostDoubleTapLike(postId, postIndex);
                  },
                  child: PageView.builder(
                    controller: pageController,
                    itemCount: imagesList.length,
                    onPageChanged: (newIndex) {
                      setState(() {
                        _postImageIndexes[postId] = newIndex;
                      });
                      _restartPostImageTimer(postId, imagesList.length);
                    },
                    itemBuilder: (context, imageIndex) {
                      final imageValue = imagesList[imageIndex];

                      final imageUrl = _normalizeImageUrl(imageValue);

                      if (imageUrl == null) {
                        return Container(
                          color: HomeLuxuryColors.cardLight,
                          alignment: Alignment.center,
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.broken_image_outlined,
                                color: HomeLuxuryColors.textMuted,
                                size: 42,
                              ),
                              SizedBox(height: 10),
                              Text(
                                'Scene could not be loaded',
                                style: TextStyle(
                                  color: HomeLuxuryColors.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return GestureDetector(
                        onTap: () {
                          _openPostImagePreview(
                            images: imagesList,
                            initialIndex: imageIndex,
                          );
                        },
                        child: Container(
                          color: HomeLuxuryColors.cardLight,
                          child: Image.network(
                            imageUrl,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            frameBuilder:
                                (
                                  context,
                                  child,
                                  frame,
                                  wasSynchronouslyLoaded,
                                ) {
                                  if (wasSynchronouslyLoaded) {
                                    return child;
                                  }

                                  return AnimatedOpacity(
                                    opacity: frame == null ? 0 : 1,
                                    duration: const Duration(milliseconds: 350),
                                    curve: Curves.easeOut,
                                    child: child,
                                  );
                                },
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) {
                                return child;
                              }

                              double? loadingValue;

                              if (loadingProgress.expectedTotalBytes != null) {
                                loadingValue =
                                    loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!;
                              }

                              return Container(
                                color: HomeLuxuryColors.cardLight,
                                alignment: Alignment.center,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: CircularProgressIndicator(
                                        value: loadingValue,
                                        strokeWidth: 2.5,
                                        color: HomeLuxuryColors.purpleLight,
                                        backgroundColor: Colors.white
                                            .withValues(alpha: 0.08),
                                      ),
                                    ),
                                    const SizedBox(height: 11),
                                    const Text(
                                      'Loading scene...',
                                      style: TextStyle(
                                        color: HomeLuxuryColors.textMuted,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: HomeLuxuryColors.cardLight,
                                alignment: Alignment.center,
                                child: const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.broken_image_outlined,
                                      color: HomeLuxuryColors.textMuted,
                                      size: 42,
                                    ),
                                    SizedBox(height: 10),
                                    Text(
                                      'Scene could not be loaded',
                                      style: TextStyle(
                                        color: HomeLuxuryColors.textMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              // Luxury lower image gradient
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.03),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.28),
                        ],
                        stops: const [0, 0.62, 1],
                      ),
                    ),
                  ),
                ),
              ),

              // Current image counter
              if (imagesList.length > 1)
                Positioned(
                  top: 13,
                  right: 13,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Text(
                          '${activeIndex + 1}/${imagesList.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // Tap-to-preview hint
              Positioned(
                left: 13,
                bottom: 13,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.32),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.fullscreen_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'View',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Real carousel dots
              if (imagesList.length > 1)
                Positioned(
                  bottom: 17,
                  left: 70,
                  right: 70,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(imagesList.length, (dotIndex) {
                      final selected = dotIndex == activeIndex;

                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: selected ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    blurRadius: 7,
                                  ),
                                ]
                              : null,
                        ),
                      );
                    }),
                  ),
                ),

              // Double-tap heart animation
              IgnorePointer(
                child: AnimatedScale(
                  scale: showHeart ? 1 : 0.35,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.elasticOut,
                  child: AnimatedOpacity(
                    opacity: showHeart ? 1 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.26),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: HomeLuxuryColors.pink.withValues(
                              alpha: 0.38,
                            ),
                            blurRadius: 30,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: HomeLuxuryColors.pink,
                        size: 52,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPostStatisticsRow({
    required int likesCount,
    required int commentsCount,
    int savesCount = 0,
    int sharesCount = 0,
    bool showLikes = true,
    bool showComments = true,
    bool showShares = true,
  }) {
    final hasAny =
        (showLikes && likesCount > 0) ||
        (showComments && commentsCount > 0) ||
        savesCount > 0 ||
        (showShares && sharesCount > 0);
    if (!hasAny) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        children: [
          if (showLikes && likesCount > 0)
            _buildCounterChip(
              icon: Icons.favorite_rounded,
              label: '$likesCount ${likesCount == 1 ? 'like' : 'likes'}',
            ),
          if (showComments && commentsCount > 0)
            _buildCounterChip(
              icon: Icons.chat_bubble_outline_rounded,
              label:
                  '$commentsCount ${commentsCount == 1 ? 'comment' : 'comments'}',
            ),
          if (savesCount > 0)
            _buildCounterChip(
              icon: Icons.bookmark_rounded,
              label: '$savesCount ${savesCount == 1 ? 'save' : 'saves'}',
            ),
          if (showShares && sharesCount > 0)
            _buildCounterChip(
              icon: Icons.ios_share_rounded,
              label: '$sharesCount ${sharesCount == 1 ? 'share' : 'shares'}',
            ),
        ],
      ),
    );
  }

  Widget _buildCounterChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: HomeLuxuryColors.textSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: HomeLuxuryColors.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLuxuryPostActions({
    required Map<String, dynamic> post,
    required String postId,
    required int postIndex,
    required int likesCount,
    required int commentsCount,
    int savesCount = 0,
    int sharesCount = 0,
    bool allowComments = true,
    bool allowLikes = true,
    bool allowShare = true,
  }) {
    final isLiked = _isPostLiked(post);
    final isSaved =
        post['isSaved'] == true || _locallySavedPostIds.contains(postId);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 4),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.025),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildLuxuryActionButton(
                icon: isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: allowLikes && likesCount > 0 ? '$likesCount' : 'Like',
                color: isLiked
                    ? HomeLuxuryColors.pink
                    : HomeLuxuryColors.textSecondary,
                isActive: isLiked,
                onTap: () {
                  _likePost(postId, postIndex);
                },
              ),
            ),

            _buildActionDivider(),

            Expanded(
              child: _buildLuxuryActionButton(
                icon: Icons.chat_bubble_outline_rounded,
                label: allowComments && commentsCount > 0
                    ? '$commentsCount'
                    : 'Comment',
                color: HomeLuxuryColors.textSecondary,
                onTap: () {
                  if (!allowComments) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Comments are disabled for this post'),
                      ),
                    );
                    return;
                  }
                  _showCommentDialog(context, postId, postIndex);
                },
              ),
            ),

            _buildActionDivider(),

            Expanded(
              child: _buildLuxuryActionButton(
                icon: Icons.ios_share_rounded,
                label: allowShare && sharesCount > 0 ? '$sharesCount' : 'Share',
                color: HomeLuxuryColors.textSecondary,
                onTap: () {
                  if (!allowShare) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Sharing is disabled for this post'),
                      ),
                    );
                    return;
                  }
                  _showPostShareSheet(post, postIndex);
                },
              ),
            ),

            _buildActionDivider(),

            Expanded(
              child: _buildLuxuryActionButton(
                icon: isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                label: savesCount > 0 ? '$savesCount' : 'Save',
                color: isSaved
                    ? HomeLuxuryColors.purpleLight
                    : HomeLuxuryColors.textSecondary,
                isActive: isSaved,
                onTap: () {
                  _togglePostSave(postId, postIndex);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionDivider() {
    return Container(
      width: 1,
      height: 24,
      color: Colors.white.withValues(alpha: 0.055),
    );
  }

  Widget _buildLuxuryActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        splashColor: color.withValues(alpha: 0.10),
        highlightColor: color.withValues(alpha: 0.05),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            color: isActive
                ? color.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: isActive ? 1.08 : 1,
                duration: const Duration(milliseconds: 220),
                child: Icon(icon, color: color, size: 20),
              ),
              if (label.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class PostTile extends StatefulWidget {
  final PostModel post;

  const PostTile({super.key, required this.post});

  @override
  State<PostTile> createState() => _PostTileState();
}

class _PostTileState extends State<PostTile> {
  late bool isLiked;
  late bool isDisliked;
  late bool isSaved;
  late bool isFollowed;
  late bool isNotInterested;
  late int likeCount;
  late int dislikeCount;
  final TextEditingController _commentController = TextEditingController();
  final PostService postService = PostService();
  List<String> comments = [];

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    isLiked = widget.post.isLiked;
    isDisliked = widget.post.isDisliked;
    isSaved = widget.post.isSaved;
    isFollowed = widget.post.isFollowed;
    isNotInterested = widget.post.isNotInterested ?? false;
    likeCount = widget.post.likeCount;
    dislikeCount = widget.post.dislikeCount;
  }

  // three dot ke liye
  void showPostOptionsSheet(BuildContext context) {
    final postId = widget.post.id ?? '';
    bool isNotInterested = this.isNotInterested;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter sheetSetState) {
            final String label = isNotInterested
                ? 'Interested'
                : 'Not interested';
            final IconData icon = isNotInterested
                ? Icons.thumb_up_alt_outlined
                : Icons.thumb_down_alt_outlined;
            final Color iconColor = isNotInterested
                ? HomeLuxuryColors.pink
                : HomeLuxuryColors.textSecondary;
            final String action = isNotInterested
                ? 'interested'
                : 'not-interested';
            final String successMessage = isNotInterested
                ? 'Saved as interested'
                : 'Saved as not interested';

            return SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_remove),
                        title: const Text('Unfollow'),
                        onTap: () {
                          Navigator.pop(context);
                        },
                      ),
                      ListTile(
                        leading: Icon(icon, color: iconColor),
                        title: Text(
                          label,
                          style: const TextStyle(
                            color: HomeLuxuryColors.textPrimary,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          Future.delayed(Duration.zero, () async {
                            if (!mounted) return;
                            final response = await postService
                                .togglePostPreference(
                                  postId: postId,
                                  action: action,
                                );
                            if (!mounted) return;
                            if (response.success) {
                              if (postId.isNotEmpty) {
                                setState(() {
                                  this.isNotInterested =
                                      action == 'not-interested';
                                });
                              }
                              sheetSetState(() {
                                isNotInterested = action == 'not-interested';
                              });

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(successMessage)),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    response.error ??
                                        'Failed to save preference',
                                  ),
                                ),
                              );
                            }
                          });
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: const Text('Account Info'),
                        onTap: () {
                          // Handle account info
                          Navigator.pop(context);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.report),
                        title: const Text('Report'),
                        onTap: () {
                          // Handle report
                          Navigator.pop(context);
                        },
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

  void showCommentBottomSheet({
    required BuildContext context,
    required TextEditingController commentController,
    required List<String> comments,
    required Function(String) onCommentAdded,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        // ✅ Navigation bar ke upar rakhne ke liye
        child: Padding(
          padding: EdgeInsets.only(
            bottom:
                MediaQuery.of(context).viewInsets.bottom + 10, // ✅ extra gap
          ),
          child: Container(
            padding: const EdgeInsets.all(12),
            height:
                MediaQuery.of(context).size.height * 0.6, // 60% screen height
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Comments",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(),

                // Comments list
                Expanded(
                  child: comments.isEmpty
                      ? const Center(
                          child: Text(
                            "No comments yet. Be the first!",
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          itemCount: comments.length,
                          itemBuilder: (context, index) {
                            return ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Colors.blue,
                                child: Icon(Icons.person, color: Colors.white),
                              ),
                              title: Text(comments[index]),
                            );
                          },
                        ),
                ),

                const Divider(),

                // Comment input
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: commentController,
                        decoration: InputDecoration(
                          hintText: 'Add a comment...',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      backgroundColor: Colors.blue,
                      child: IconButton(
                        icon: const Icon(Icons.send, color: Colors.white),
                        onPressed: () {
                          if (commentController.text.trim().isNotEmpty) {
                            onCommentAdded(commentController.text.trim());
                            commentController.clear();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          leading: CircleAvatar(
            backgroundImage: safeNetworkImageProvider(
              widget.post.profilePicUrl,
            ),
          ),
          title: Text('${widget.post.username} • ${widget.post.date}'),
          subtitle: Text(widget.post.caption),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    isFollowed = !isFollowed;
                  });
                },
                child: Text(isFollowed ? 'Following' : 'Follow'),
              ),
              IconButton(
                icon: Icon(Icons.more_vert),
                onPressed: () {
                  showPostOptionsSheet(context);
                },
              ),
            ],
          ),
        ),

        // Media Section
        widget.post.mediaType == 'image' &&
                normalizeImageUrl(widget.post.mediaUrl) != null
            ? Image.network(normalizeImageUrl(widget.post.mediaUrl)!)
            : Container(
                height: 300,
                color: Colors.black,
                child: Center(
                  child: Icon(Icons.play_circle, size: 50, color: Colors.white),
                ),
              ),

        // Action Section
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: Icon(
                      isLiked ? Icons.favorite : Icons.favorite_border,
                      color: Colors.red,
                    ),
                    onPressed: () {
                      setState(() {
                        isLiked = !isLiked;
                        if (isLiked) {
                          likeCount++;
                          if (isDisliked) {
                            isDisliked = false;
                            dislikeCount--;
                          }
                        } else {
                          likeCount--;
                        }
                      });
                    },
                  ),
                  Text('$likeCount'),

                  const SizedBox(width: 10),

                  IconButton(
                    icon: Icon(
                      isDisliked
                          ? Icons.heart_broken
                          : Icons.heart_broken_outlined,
                    ),
                    onPressed: () {
                      setState(() {
                        isDisliked = !isDisliked;
                        if (isDisliked) {
                          dislikeCount++;
                          if (isLiked) {
                            isLiked = false;
                            likeCount--;
                          }
                        } else {
                          dislikeCount--;
                        }
                      });
                    },
                  ),
                  Text('$dislikeCount'),

                  const SizedBox(width: 10),

                  IconButton(
                    icon: Icon(Icons.comment),
                    onPressed: () {
                      showCommentBottomSheet(
                        context: context,
                        commentController: _commentController,
                        comments: comments,
                        onCommentAdded: (comment) {
                          setState(() {
                            comments.add(comment);
                          });
                        },
                      );
                    },
                  ),
                ],
              ),

              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () {
                      SharePlus.instance.share(
                        ShareParams(text: 'Check out this post!'),
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      isSaved ? Icons.bookmark : Icons.bookmark_border,
                    ),
                    onPressed: () {
                      setState(() {
                        isSaved = !isSaved;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),

        const Divider(),
      ],
    );
  }
}

class _LuxuryImagePreviewPage extends StatefulWidget {
  final List<dynamic> images;
  final int initialIndex;

  const _LuxuryImagePreviewPage({
    required this.images,
    required this.initialIndex,
  });

  @override
  State<_LuxuryImagePreviewPage> createState() =>
      _LuxuryImagePreviewPageState();
}

class _LuxuryImagePreviewPageState extends State<_LuxuryImagePreviewPage> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();

    _currentIndex = widget.initialIndex;

    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.images.length,
                onPageChanged: (newIndex) {
                  setState(() {
                    _currentIndex = newIndex;
                  });
                },
                itemBuilder: (context, index) {
                  final imageUrl = normalizeImageUrl(widget.images[index]);

                  if (imageUrl == null) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white54,
                            size: 50,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Unable to open image',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    clipBehavior: Clip.none,
                    child: Center(
                      child: Image.network(
                        imageUrl,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) {
                            return child;
                          }

                          return const Center(
                            child: CircularProgressIndicator(
                              color: HomeLuxuryColors.purpleLight,
                              strokeWidth: 2.5,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white54,
                                  size: 50,
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Unable to open image',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),

            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  child: Row(
                    children: [
                      _PreviewTopButton(
                        icon: Icons.close_rounded,
                        onTap: () {
                          Navigator.pop(context);
                        },
                      ),
                      const Spacer(),
                      if (widget.images.length > 1)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              child: Text(
                                '${_currentIndex + 1}/'
                                '${widget.images.length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            if (widget.images.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 35,
                child: SafeArea(
                  top: false,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(widget.images.length, (index) {
                      final isActive = index == _currentIndex;

                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: isActive ? 20 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isActive
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      );
                    }),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PreviewTopButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _PreviewTopButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: Colors.black.withValues(alpha: 0.42),
          child: InkWell(
            onTap: onTap,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Icon(icon, color: Colors.white, size: 23),
            ),
          ),
        ),
      ),
    );
  }
}
