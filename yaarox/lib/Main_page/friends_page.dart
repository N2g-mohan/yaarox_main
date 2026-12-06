import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../Api_services/api_config.dart';
import '../Api_services/auth_service.dart';
import '../Api_services/post_service.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/story_service.dart';
import '../Api_services/user_service.dart';
import 'massage_page.dart';
import 'reels_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'post_screen/post_reel_upload.dart';
import 'service_page/post_detail_page.dart';
import 'reels_feature/reel_detail_page.dart';
import 'service_page/story_viewer_page.dart';
import 'service_page/story_upload_page.dart';
import '../Widgets/animated_skeleton.dart';
import '../Widgets/main_tab_route.dart';
import '../Widgets/main_bottom_navigation.dart';
import '../Providers/upload_status_controller.dart';
import '../Repositories/story_local_store.dart';

class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final int _currentIndex = 3;
  bool _isSearching = false;
  bool _isLoadingData = true;
  bool _isLocationLoading = false;
  bool _locationAvailable = false;
  final TextEditingController _searchController = TextEditingController();

  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final PostService _postService = PostService();
  final ReelService _reelService = ReelService();

  String? currentUserId;
  String? _currentUserProfilePicture;
  // Local story composer/cache. The existing code has no story-upload service,
  // so this keeps up to 5 selected stories on-device without inventing a backend API.
  static const int _maxOwnStories = StoryLocalStore.maxStories;
  List<String> _ownStoryImages = [];
  List<String> _ownStoryIds = [];
  Set<String> followedUserIds = {};
  Set<String> followerUserIds = {};
  Set<String> friendUserIds = {};
  List<Map<String, dynamic>> followingUsers = [];
  List<Map<String, dynamic>> friendPosts = [];
  List<Map<String, dynamic>> friendReels = [];
  List<Map<String, dynamic>> friendFeedItems = [];
  List<Map<String, dynamic>> nearbySuggestions = [];
  List<Map<String, dynamic>> nearbyUserSuggestions = [];
  List<Map<String, dynamic>> nearbyPosts = [];
  List<Map<String, dynamic>> nearbyReels = [];
  List<Map<String, dynamic>> storyItems = [];
  final Set<String> _dismissedSuggestionIds = {};
  final Random _random = Random();
  int _suggestionStartIndex = 0;
  String selectedFeedType = 'Posts';
  int _suggestionTabIndex = 0;
  List<Map<String, dynamic>> _allPostsCache = [];
  List<Map<String, dynamic>> _allReelsCache = [];

  bool _isUserVerified(Map<String, dynamic> user) {
    final status =
        (user['verificationStatus'] ?? user['verification_status'] ?? '')
            .toString()
            .toLowerCase();
    return status == 'verified' || user['isVerified'] == true;
  }

  @override
  void initState() {
    super.initState();
    _initializeFriendsPage();
  }

  Future<void> _initializeFriendsPage() async {
    await _loadCurrentUser();
    await _loadFollowing();
    await _loadFriendFeeds();
    _buildStoryItems();
    await _loadStories();
    if (mounted) {
      setState(() {
        _isLoadingData = false;
      });
      await _loadNearbyUsers(silent: true);
    }
  }

  Future<void> _requestLocationAccess() async {
    if (_isLocationLoading || !mounted) return;

    setState(() => _isLocationLoading = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showLocationMessage('Turn on location services to find nearby users.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showLocationMessage(
          'Location permission is needed for nearby suggestions.',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final saved = await _userService.updateLocation(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (!saved.success) {
        _showLocationMessage(saved.error ?? 'Unable to save your location.');
        return;
      }

      if (mounted) {
        setState(() => _locationAvailable = true);
        await _loadNearbyUsers();
      }
    } catch (error) {
      _showLocationMessage('Unable to access your current location.');
      debugPrint('Location access error: $error');
    } finally {
      if (mounted) setState(() => _isLocationLoading = false);
    }
  }

  Future<void> _loadNearbyUsers({bool silent = false}) async {
    final response = await _userService.getNearbyUsers();
    if (!mounted) return;
    if (response.success) {
      setState(() {
        _locationAvailable = true;
        nearbyUserSuggestions = response.data ?? [];
      });
      _rebuildNearbyContent();
    } else if (!silent && response.statusCode != 409) {
      _showLocationMessage(response.error ?? 'Unable to load nearby users.');
    }
  }

  void _showLocationMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadCurrentUser() async {
    try {
      currentUserId = await _authService.getUserId();
      if (currentUserId == null || currentUserId!.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        currentUserId = prefs.getString('userId');
      }

      _ownStoryImages = await StoryLocalStore.read();

      final profileResponse = await _authService.getProfile();
      if (mounted && profileResponse.success && profileResponse.data != null) {
        setState(() {
          _currentUserProfilePicture = profileResponse.data?['profilePicture']
              ?.toString();
        });
      }
    } catch (e) {
      debugPrint('❌ Failed to load current user: $e');
    }
  }

  Future<void> _loadFollowing() async {
    if (currentUserId == null || currentUserId!.isEmpty) return;

    try {
      final response = await _userService.getFollowing(currentUserId!);
      if (response.success && response.data != null) {
        if (mounted) {
          setState(() {
            followingUsers = response.data!;
            followedUserIds = followingUsers
                .map(
                  (user) => _extractUserId(user['id'] ?? user['_id'] ?? user),
                )
                .where((id) => id.isNotEmpty)
                .toSet();
            friendUserIds = {...followedUserIds};
          });
        } else {
          followingUsers = response.data!;
          followedUserIds = followingUsers
              .map((user) => _extractUserId(user['id'] ?? user['_id'] ?? user))
              .where((id) => id.isNotEmpty)
              .toSet();
        }

        final followersResponse = await _userService.getFollowers(
          currentUserId!,
        );
        if (followersResponse.success && followersResponse.data != null) {
          final followerIds = followersResponse.data!
              .map((user) => _extractUserId(user['id'] ?? user['_id'] ?? user))
              .where((id) => id.isNotEmpty)
              .toSet();
          if (mounted) {
            setState(() {
              followerUserIds = followerIds;
              friendUserIds = followedUserIds.intersection(followerIds);
            });
          } else {
            followerUserIds = followerIds;
            friendUserIds = followedUserIds.intersection(followerIds);
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Error loading following list: $e');
    }
  }

  Future<void> _loadFriendFeeds() async {
    try {
      final postsResponse = await _postService.getAllPosts();
      final reelsResponse = await _reelService.getAllReels();

      // Keep the existing APIs, but cache the results so the UI can derive
      // friend and nearby content without making duplicate network calls.
      if (postsResponse.success) {
        _allPostsCache = postsResponse.data ?? [];
      }
      if (reelsResponse.success) {
        _allReelsCache = reelsResponse.data ?? [];
      }

      final allPosts = _allPostsCache;
      final allReels = _allReelsCache;

      final friendPostsResult = allPosts.where((post) {
        final authorId = _extractUserId(post['userId']);
        return friendUserIds.contains(authorId);
      }).toList();

      final friendReelsResult = allReels.where((reel) {
        final authorId = _extractUserId(reel['userId']);
        return friendUserIds.contains(authorId);
      }).toList();

      final Map<String, Map<String, dynamic>> suggestionMap = {};

      for (final post in allPosts) {
        final authorId = _extractUserId(post['userId']);
        if (authorId.isEmpty || authorId == currentUserId) continue;
        if (followedUserIds.contains(authorId)) continue;

        suggestionMap[authorId] = {
          'id': authorId,
          'username': _extractUsername(post['userId']),
          'fullName': _extractFullName(post['userId']),
          'profilePicture': _extractProfilePicture(post['userId']),
          'bio': _extractBio(post['userId']),
          'gender': _extractGender(post['userId']),
        };
      }

      for (final reel in allReels) {
        final authorId = _extractUserId(reel['userId']);
        if (authorId.isEmpty || authorId == currentUserId) continue;
        if (followedUserIds.contains(authorId)) continue;

        suggestionMap[authorId] = {
          'id': authorId,
          'username': _extractUsername(reel['userId']),
          'fullName': _extractFullName(reel['userId']),
          'profilePicture': _extractProfilePicture(reel['userId']),
          'bio': _extractBio(reel['userId']),
          'gender': _extractGender(reel['userId']),
        };
      }

      final suggestions = suggestionMap.values.toList()..shuffle(_random);

      if (!mounted) return;
      setState(() {
        friendPosts = friendPostsResult;
        friendReels = friendReelsResult;
        friendFeedItems =
            [
              ...friendPostsResult.map(
                (post) => {
                  'type': 'post',
                  'data': post,
                  'createdAt': post['createdAt'] ?? '',
                },
              ),
              ...friendReelsResult.map(
                (reel) => {
                  'type': 'reel',
                  'data': reel,
                  'createdAt': reel['createdAt'] ?? '',
                },
              ),
            ]..sort((a, b) {
              final aDate = DateTime.tryParse(a['createdAt']?.toString() ?? '');
              final bDate = DateTime.tryParse(b['createdAt']?.toString() ?? '');
              if (aDate == null && bDate == null) return 0;
              if (aDate == null) return 1;
              if (bDate == null) return -1;
              return bDate.compareTo(aDate);
            });
        nearbySuggestions = suggestions;
        if (_suggestionStartIndex >= suggestions.length) {
          _suggestionStartIndex = 0;
        }
      });

      _rebuildNearbyContent();
    } catch (e) {
      debugPrint('❌ Error loading feeds: $e');
    }
  }

  void _rebuildNearbyContent() {
    if (!mounted) return;

    final nearbyIds = nearbyUserSuggestions
        .map((user) => _extractUserId(user['id'] ?? user['_id'] ?? user))
        .where((id) => id.isNotEmpty && id != currentUserId)
        .toSet();

    final nextPosts = _allPostsCache.where((post) {
      final authorId = _extractUserId(post['userId']);
      return authorId.isNotEmpty && nearbyIds.contains(authorId);
    }).toList();

    final nextReels = _allReelsCache.where((reel) {
      final authorId = _extractUserId(reel['userId']);
      return authorId.isNotEmpty && nearbyIds.contains(authorId);
    }).toList();

    setState(() {
      nearbyPosts = nextPosts;
      nearbyReels = nextReels;
    });
  }

  String _getPostImageUrl(Map<String, dynamic> post) {
    final media = post['media'];
    if (media is List && media.isNotEmpty) {
      final first = media.first;
      if (first is Map && first['url']?.toString().isNotEmpty == true) {
        return first['url'].toString();
      }
      if (first != null) {
        return first.toString();
      }
    }

    final image = post['image']?.toString();
    if (image != null && image.isNotEmpty) {
      return image;
    }

    final images = post['images'];
    if (images is List && images.isNotEmpty) {
      final first = images.first;
      if (first is Map && first['url']?.toString().isNotEmpty == true) {
        return first['url'].toString();
      }
      if (first != null) {
        return first.toString();
      }
    }

    return '';
  }

  String _getReelThumbnailUrl(Map<String, dynamic> reel) {
    final thumbnail = reel['thumbnail']?.toString();
    if (thumbnail != null && thumbnail.isNotEmpty) {
      return thumbnail;
    }

    return '';
  }

  void _buildStoryItems() {
    final items = <Map<String, dynamic>>[];

    // One compact "Your story" entry represents all of the user's local story
    // slots. Tapping it opens the complete local story stack.
    items.add({
      'id': currentUserId ?? 'me',
      'username': 'Your story',
      'profilePicture': _currentUserProfilePicture ?? '',
      'storyImage': _ownStoryImages.isNotEmpty ? _ownStoryImages.last : '',
      'storyCount': _ownStoryImages.length,
      'isOwn': true,
    });

    final seen = <String>{};
    for (final user in followingUsers) {
      final userId = _extractUserId(user['id'] ?? user['_id'] ?? user);
      if (userId.isEmpty || seen.contains(userId)) continue;
      seen.add(userId);

      final storyImage =
          user['storyImage'] ??
          user['storyUrl'] ??
          user['storyMedia'] ??
          user['latestStory']?['mediaUrl'] ??
          user['latestStory']?['url'];

      items.add({
        'id': userId,
        'username': _extractUsername(user),
        'profilePicture': _extractProfilePicture(user),
        'storyImage': storyImage?.toString() ?? '',
        'isOwn': false,
      });
    }

    storyItems = items;
  }

  Future<void> _loadStories() async {
    final response = await StoryService().getStories();
    if (!mounted || !response.success || response.data == null) return;

    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final story in response.data!) {
      final user = story['userId'];
      final userId = _extractUserId(user);
      if (userId.isEmpty) continue;
      grouped.putIfAbsent(userId, () => []).add(story);
    }

    final ownStories = grouped[currentUserId] ?? const <Map<String, dynamic>>[];
    final nextOwnMedia = ownStories
        .map((story) => story['mediaUrl']?.toString() ?? '')
        .where((url) => url.isNotEmpty)
        .take(_maxOwnStories)
        .toList();
    final nextOwnIds = ownStories
        .map((story) => story['_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .take(_maxOwnStories)
        .toList();
    final nextItems = <Map<String, dynamic>>[
      {
        'id': currentUserId ?? 'me',
        'username': 'Your story',
        'profilePicture': _currentUserProfilePicture ?? '',
        'storyImage': nextOwnMedia.isNotEmpty ? nextOwnMedia.last : '',
        'storyId': ownStories.isNotEmpty
            ? ownStories.last['_id']?.toString()
            : '',
        'storyCount': nextOwnMedia.length,
        'likes': ownStories.isNotEmpty ? ownStories.last['likes'] ?? 0 : 0,
        'dislikes': ownStories.isNotEmpty
            ? ownStories.last['dislikes'] ?? 0
            : 0,
        'shares': ownStories.isNotEmpty ? ownStories.last['shares'] ?? 0 : 0,
        'isLiked': ownStories.isNotEmpty && ownStories.last['isLiked'] == true,
        'isDisliked':
            ownStories.isNotEmpty && ownStories.last['isDisliked'] == true,
        'isOwn': true,
      },
    ];

    for (final user in followingUsers) {
      final userId = _extractUserId(user['id'] ?? user['_id'] ?? user);
      final stories = grouped[userId];
      if (userId.isEmpty || stories == null || stories.isEmpty) continue;
      nextItems.add({
        'id': userId,
        'username': _extractUsername(user),
        'profilePicture': _extractProfilePicture(user),
        'storyImage': stories.last['mediaUrl']?.toString() ?? '',
        'storyId': stories.last['_id']?.toString() ?? '',
        'likes': stories.last['likes'] ?? 0,
        'dislikes': stories.last['dislikes'] ?? 0,
        'shares': stories.last['shares'] ?? 0,
        'isLiked': stories.last['isLiked'] == true,
        'isDisliked': stories.last['isDisliked'] == true,
        'isOwn': false,
      });
    }

    await StoryLocalStore.save(nextOwnMedia);
    if (!mounted) return;
    setState(() {
      _ownStoryImages = nextOwnMedia;
      _ownStoryIds = nextOwnIds;
      storyItems = nextItems;
    });
  }

  String _extractUserId(dynamic userObject) {
    if (userObject is String) {
      return userObject;
    }
    if (userObject is Map) {
      return (userObject['_id']?.toString() ??
              userObject['id']?.toString() ??
              '')
          .toString();
    }
    return '';
  }

  String _extractUsername(dynamic userObject) {
    if (userObject is Map) {
      return userObject['username']?.toString() ?? 'Unknown';
    }
    return 'Unknown';
  }

  String _extractProfilePicture(dynamic userObject) {
    if (userObject is Map) {
      return userObject['profilePicture']?.toString() ?? '';
    }
    return '';
  }

  String _extractBio(dynamic userObject) {
    if (userObject is Map) {
      return userObject['bio']?.toString() ?? '';
    }
    return '';
  }

  String _extractFullName(dynamic userObject) {
    if (userObject is Map) {
      return userObject['fullName']?.toString() ??
          userObject['name']?.toString() ??
          '';
    }
    return '';
  }

  String _extractGender(dynamic userObject) {
    if (userObject is Map) {
      return userObject['gender']?.toString() ?? '';
    }
    return '';
  }

  List<Map<String, dynamic>> get _activeSuggestions {
    return nearbySuggestions.where((suggestion) {
      final userId = _extractUserId(suggestion['id']);
      return userId.isNotEmpty &&
          !followedUserIds.contains(userId) &&
          !_dismissedSuggestionIds.contains(userId);
    }).toList();
  }

  List<Map<String, dynamic>> get _visibleSuggestionBatch {
    final candidates = _activeSuggestions;

    if (candidates.isEmpty) {
      return candidates;
    }

    final int count = candidates.length;
    if (count <= 10) {
      return candidates;
    }

    final int start = _suggestionStartIndex % count;
    final int end = start + 10;

    if (end <= count) {
      return candidates.sublist(start, end);
    }

    return [
      ...candidates.sublist(start),
      ...candidates.sublist(0, end - count),
    ];
  }

  void _rotateSuggestionBatch() {
    final candidates = _activeSuggestions;
    final candidateCount = candidates.length;

    if (candidateCount <= 10) {
      _suggestionStartIndex = 0;
      return;
    }

    _suggestionStartIndex = (_suggestionStartIndex + 10) % candidateCount;
  }

  ImageProvider _resolveAvatarImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return const AssetImage('assets/images/google_icon.png');
    }

    final file = File(imageUrl);
    if (file.existsSync()) {
      return FileImage(file);
    }

    if (imageUrl.startsWith('http') || imageUrl.startsWith('https')) {
      return NetworkImage(imageUrl);
    }

    final absolute = getAbsoluteImageUrl(imageUrl);
    if (absolute.startsWith('http')) {
      return NetworkImage(absolute);
    }

    return const AssetImage('assets/images/google_icon.png');
  }

  Future<void> _addStory() async {
    if (_ownStoryImages.length >= _maxOwnStories) {
      _showLocationMessage('You can add up to $_maxOwnStories stories.');
      return;
    }

    final storyPath = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => StoryMediaPickerPage()),
    );
    if (storyPath == null || !mounted) return;

    final next = await StoryLocalStore.add(storyPath);

    setState(() {
      _ownStoryImages = next;
      _buildStoryItems();
    });
    await _loadStories();
  }

  Future<void> _openOwnStories() async {
    if (_ownStoryImages.isEmpty) {
      await _addStory();
      return;
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _OwnStoryViewer(
          stories: List<String>.from(_ownStoryImages),
          onDelete: (index) async {
            if (index < 0 || index >= _ownStoryImages.length) return;
            final next = [..._ownStoryImages]..removeAt(index);
            if (index < _ownStoryIds.length) {
              await StoryService().deleteStory(_ownStoryIds[index]);
              _ownStoryIds.removeAt(index);
            }
            await StoryLocalStore.save(next);
            if (!mounted) return;
            setState(() {
              _ownStoryImages = next;
              _buildStoryItems();
            });
          },
        ),
      ),
    );
  }

  void _openStory(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            StoryViewerPage(stories: storyItems, initialIndex: index),
      ),
    );
  }

  Future<void> _followSuggestedUser(Map<String, dynamic> suggestion) async {
    final userId = suggestion['id']?.toString();
    if (userId == null || userId.isEmpty) return;

    final response = await _userService.followUser(userId);
    if (response.success) {
      if (mounted) {
        setState(() {
          followedUserIds.add(userId);
          nearbySuggestions.removeWhere(
            (item) => _extractUserId(item['id']) == userId,
          );
          nearbyUserSuggestions.removeWhere(
            (item) => _extractUserId(item['id']) == userId,
          );
          followingUsers.add({
            'id': userId,
            'username': suggestion['username'] ?? 'Unknown',
            'profilePicture': suggestion['profilePicture'] ?? '',
            'bio': suggestion['bio'] ?? '',
          });
          if (_activeSuggestions.length > 10) {
            _rotateSuggestionBatch();
          } else {
            _suggestionStartIndex = 0;
          }
        });
      }
      await _loadFriendFeeds();
      if (mounted) {
        setState(() {
          _buildStoryItems();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Followed ${suggestion['username'] ?? 'user'}'),
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to follow: ${response.error ?? 'Try again'}'),
          ),
        );
      }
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
        destination = const ReelsPage();
        break;
      case 2:
        destination = const PostPage();
        break;
      case 3:
        return;
      case 4:
        destination = const MessagePage();
        break;
      default:
        return;
    }

    replaceWithMainTab(context, destination);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openUserProfile(dynamic user) {
    final userId = _extractUserId(user);
    if (userId.isEmpty) return;

    Navigator.push(context, buildMainTabRoute(ProfilePage(viewUserId: userId)));
  }

  Widget _buildStoryAvatar(Map<String, dynamic> story, int index) {
    final isOwn = story['isOwn'] == true;
    final hasStory = story['storyImage']?.toString().isNotEmpty == true;
    final username = story['username']?.toString() ?? 'Story';
    final photo = story['profilePicture']?.toString() ?? '';

    return SizedBox(
      width: 78,
      child: GestureDetector(
        onTap: () {
          if (isOwn) {
            _openOwnStories();
          } else if (hasStory) {
            _openStory(index);
          } else {
            _openUserProfile(story);
          }
        },
        child: Column(
          children: [
            SizedBox(
              width: 68,
              height: 68,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isOwn
                            ? const [
                                AppColors.luxuryPurple,
                                AppColors.midnightPurpleSoft,
                              ]
                            : const [
                                AppColors.socialGold,
                                AppColors.midnightPurpleSoft,
                                AppColors.luxuryPurple,
                              ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.luxuryPurple.withValues(alpha: 0.18),
                          blurRadius: 14,
                          spreadRadius: -2,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2.2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.socialBackground,
                      ),
                      child: CircleAvatar(
                        radius: 29,
                        backgroundColor: AppColors.socialSurfaceSoft,
                        backgroundImage: hasStory
                            ? _resolveAvatarImage(
                                story['storyImage'].toString(),
                              )
                            : (photo.isNotEmpty
                                  ? _resolveAvatarImage(photo)
                                  : null),
                        child: !hasStory && photo.isEmpty
                            ? const Icon(
                                Icons.person_rounded,
                                color: AppColors.socialTextSecondary,
                                size: 27,
                              )
                            : null,
                      ),
                    ),
                  ),
                  if (isOwn)
                    Positioned(
                      right: -1,
                      bottom: 0,
                      child: GestureDetector(
                        onTap: _addStory,
                        child: Container(
                          width: 23,
                          height: 23,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.luxuryPurple,
                                AppColors.midnightPurpleSoft,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.socialBackground,
                              width: 2.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    )
                  else if (hasStory)
                    Positioned(
                      right: 0,
                      bottom: 1,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: AppColors.friendsAccentGreen,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.socialBackground,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Text(
              username,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isOwn
                    ? AppColors.socialTextPrimary
                    : AppColors.socialTextSecondary,
                fontSize: 11,
                fontWeight: isOwn ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _dismissSuggestion(Map<String, dynamic> suggestion) {
    final userId = _extractUserId(suggestion['id']);
    if (userId.isEmpty) return;

    setState(() {
      _dismissedSuggestionIds.add(userId);
      if (_activeSuggestions.length > 10) {
        _rotateSuggestionBatch();
      } else {
        _suggestionStartIndex = 0;
      }
    });
  }

  Widget _buildFriendSuggestion(Map<String, dynamic> suggestion) {
    final displayName =
        suggestion['fullName']?.toString().trim().isNotEmpty == true
        ? suggestion['fullName'].toString().trim()
        : suggestion['username']?.toString() ?? 'User';
    final username = suggestion['username']?.toString() ?? '';
    final photo = suggestion['profilePicture']?.toString() ?? '';
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = screenWidth >= 600 ? (screenWidth - 58) / 3 : 164.0;

    return Container(
      width: cardWidth,
      height: screenWidth >= 600 ? 220 : 202,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.socialSurfaceSoft.withValues(alpha: 0.92),
            AppColors.socialSurface.withValues(alpha: 0.98),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.socialBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.luxuryPurple.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -22,
            left: -20,
            child: IgnorePointer(
              child: Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.luxuryPurple.withValues(alpha: 0.07),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 15, 11, 12),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: GestureDetector(
                    onTap: () => _dismissSuggestion(suggestion),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: AppColors.socialSurfaceSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.socialBorder),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: AppColors.socialTextSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 0),
                GestureDetector(
                  onTap: () => _openUserProfile(suggestion),
                  child: Container(
                    padding: const EdgeInsets.all(2.2),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          AppColors.midnightPurpleSoft,
                          AppColors.luxuryPurple,
                        ],
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 31,
                      backgroundColor: AppColors.socialSurfaceSoft,
                      backgroundImage: _resolveAvatarImage(photo),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.socialTextPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (_isUserVerified(suggestion)) ...[
                      const SizedBox(width: 4),
                      const VerifiedBadge(size: 12),
                    ],
                  ],
                ),
                if (username.isNotEmpty)
                  Text(
                    '@$username',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.socialTextSecondary,
                      fontSize: 9,
                    ),
                  ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 34,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.luxuryPurple,
                          AppColors.midnightPurpleSoft,
                        ],
                      ),
                      borderRadius: BorderRadius.all(Radius.circular(11)),
                    ),
                    child: ElevatedButton(
                      onPressed: () => _followSuggestedUser(suggestion),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shadowColor: Colors.transparent,
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      child: const Text(
                        'Follow',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostThumbnail(Map<String, dynamic> post) {
    final imageUrl = getAbsoluteImageUrl(_getPostImageUrl(post));
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => PostDetailPage(post: post)),
        );
      },
      child: Container(
        width: 150,
        height: 150,
        decoration: BoxDecoration(
          color: AppColors.socialSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.socialBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              imageUrl.isNotEmpty
                  ? Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _buildMediaPlaceholder(Icons.image_rounded),
                    )
                  : _buildMediaPlaceholder(Icons.image_rounded),
              Positioned(
                top: 8,
                right: 8,
                child: _mediaTypeBadge(Icons.image_rounded),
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
                        if (mounted) _showLocationMessage(uploadError);
                      });
                    }
                    if (uploadSuccess != null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                'Congratulations! Your $uploadSuccess uploaded successfully.',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                      });
                    }
                    if (uploadStatus.kind != 'Story' ||
                        uploadStatus.title == null) {
                      return const SizedBox.shrink();
                    }
                    return _buildStoryUploadStatusCard(uploadStatus);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReelThumbnail(Map<String, dynamic> reel) {
    final thumbnailUrl = getAbsoluteImageUrl(_getReelThumbnailUrl(reel));
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => ReelDetailPage(reel: reel)),
        );
      },
      child: Container(
        width: 150,
        height: 150,
        decoration: BoxDecoration(
          color: AppColors.socialSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.socialBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              thumbnailUrl.isNotEmpty
                  ? Image.network(
                      thumbnailUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _buildMediaPlaceholder(
                        Icons.video_collection_rounded,
                      ),
                    )
                  : _buildMediaPlaceholder(Icons.video_collection_rounded),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, AppColors.friendsGradientOverlayBlack],
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    size: 30,
                    color: AppColors.socialBackground,
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: _mediaTypeBadge(Icons.movie_creation_outlined),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mediaTypeBadge(IconData icon) {
    return Container(
      width: 27,
      height: 27,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Icon(icon, size: 14, color: Colors.white),
    );
  }

  Widget _buildMediaPlaceholder(IconData icon) {
    return Container(
      width: 148,
      height: 148,
      color: AppColors.socialSurfaceSoft,
      alignment: Alignment.center,
      child: Icon(icon, size: 42, color: AppColors.socialTextSecondary),
    );
  }

  Widget _buildTopBar() {
    if (_isSearching) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: AppColors.socialSurface,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: AppColors.socialBorder),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                color: AppColors.midnightPurpleSoft,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  style: const TextStyle(color: AppColors.socialTextPrimary),
                  cursorColor: AppColors.midnightPurpleSoft,
                  decoration: const InputDecoration(
                    hintText: 'Search friends...',
                    hintStyle: TextStyle(color: AppColors.socialTextSecondary),
                    border: InputBorder.none,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _isSearching = false;
                    _searchController.clear();
                  });
                },
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppColors.socialTextSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 5),
      child: Row(
        children: [
          _LuxuryIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () {
              if (Navigator.canPop(context)) Navigator.pop(context);
            },
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Friends',
                  style: TextStyle(
                    color: AppColors.socialTextPrimary,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Connect, discover and share',
                  style: TextStyle(
                    color: AppColors.socialTextSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          _LuxuryIconButton(
            icon: Icons.search_rounded,
            onTap: () => setState(() => _isSearching = true),
          ),
          const SizedBox(width: 8),
          _CurrentUserProfileButton(
            imageProvider: _resolveAvatarImage(_currentUserProfilePicture),
            onTap: () {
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

  Widget _buildSectionTitle(String title, {String? subtitle, IconData? icon}) {
    return Row(
      children: [
        if (icon != null) ...[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.luxuryPurple.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.luxuryPurple.withValues(alpha: 0.08),
              ),
            ),
            child: Icon(icon, color: AppColors.midnightPurpleSoft, size: 18),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.socialTextPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.25,
            ),
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.socialTextSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState(String text, IconData icon) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: AppColors.socialSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.socialBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.luxuryPurple.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.midnightPurpleSoft, size: 21),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.socialTextSecondary,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionTabs() {
    final tabs = const [
      (Icons.group_add_rounded, 'Suggestions'),
      (Icons.inbox_rounded, 'Requests'),
      (Icons.contacts_rounded, 'Contacts'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final selected = _suggestionTabIndex == index;
          final item = tabs[index];

          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                right: index == tabs.length - 1 ? 0 : 10,
              ),
              child: GestureDetector(
                onTap: () => setState(() => _suggestionTabIndex = index),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: selected
                        ? const LinearGradient(
                            colors: [
                              AppColors.luxuryPurple,
                              AppColors.midnightPurpleSoft,
                            ],
                          )
                        : null,
                    color: selected
                        ? null
                        : AppColors.socialSurface.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? Colors.transparent
                          : AppColors.socialBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        item.$1,
                        size: 19,
                        color: selected
                            ? Colors.white
                            : AppColors.socialTextSecondary,
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          item.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : AppColors.socialTextSecondary,
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildLocationDiscovery() {
    final hasNearbyPeople = nearbyUserSuggestions.isNotEmpty;
    final actionLabel = _locationAvailable
        ? (hasNearbyPeople ? 'Refresh nearby' : 'Explore nearby')
        : 'Enable Location';

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.socialSurface, AppColors.friendsSurfaceDarkBlue],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.luxuryPurple.withValues(alpha: 0.30),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.luxuryPurple.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: -14,
            child: IgnorePointer(
              child: SizedBox(
                width: 150,
                height: 150,
                child: CustomPaint(painter: _LocationRingsPainter()),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppColors.luxuryPurple.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color: AppColors.luxuryPurple.withValues(alpha: 0.18),
                      ),
                    ),
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.midnightPurpleSoft,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 38),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Discover people near you',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.socialTextPrimary,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _locationAvailable
                                ? (hasNearbyPeople
                                      ? '${nearbyUserSuggestions.length} people discovered around you.'
                                      : 'Explore creators and friends in your area.')
                                : 'Find creators and friends in your area.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.socialTextSecondary,
                              fontSize: 11.2,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Your exact location is never shown.',
                            style: TextStyle(
                              color: AppColors.socialTextSecondary,
                              fontSize: 9.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 180,
                  height: 43,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.luxuryPurple,
                          AppColors.midnightPurpleSoft,
                        ],
                      ),
                      borderRadius: BorderRadius.all(Radius.circular(14)),
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _isLocationLoading
                          ? null
                          : (_locationAvailable
                                ? _loadNearbyUsers
                                : _requestLocationAccess),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white70,
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _isLocationLoading
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              _locationAvailable
                                  ? Icons.refresh_rounded
                                  : Icons.near_me_rounded,
                              size: 17,
                            ),
                      label: Text(
                        actionLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExploreMore() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Explore more', icon: Icons.auto_awesome_rounded),
        const SizedBox(height: 10),
        SizedBox(
          height: 76,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              _buildExploreTile(
                icon: Icons.star_rounded,
                title: 'New on Yaarox',
                subtitle: 'Recently joined',
                onTap: () => _showComingSoon('New users discovery'),
              ),
              const SizedBox(width: 10),
              _buildExploreTile(
                icon: Icons.workspace_premium_rounded,
                title: 'Top Creators',
                subtitle: 'Popular accounts',
                onTap: () => _showComingSoon('Top creators'),
              ),
              const SizedBox(width: 10),
              _buildExploreTile(
                icon: Icons.contacts_rounded,
                title: 'Contacts',
                subtitle: 'Find from contacts',
                onTap: () => setState(() => _suggestionTabIndex = 2),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExploreTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 190,
      child: Material(
        color: AppColors.socialSurface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.socialBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.luxuryPurple.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: AppColors.socialGold, size: 24),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.socialTextPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.socialTextSecondary,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.socialTextSecondary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature is not connected to an API yet.')),
    );
  }

  Widget _buildFeedFilter() {
    const filters = ['Posts', 'Reels'];

    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.socialSurfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.socialBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: filters.map((filter) {
          final selected = selectedFeedType == filter;
          return GestureDetector(
            onTap: () => setState(() => selectedFeedType = filter),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 15),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [
                          AppColors.luxuryPurple,
                          AppColors.midnightPurpleSoft,
                        ],
                      )
                    : null,
                borderRadius: BorderRadius.circular(999),
              ),
              alignment: Alignment.center,
              child: Text(
                filter,
                style: TextStyle(
                  color: selected
                      ? Colors.white
                      : AppColors.socialTextSecondary,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  List<Map<String, dynamic>> get _filteredFriendFeedItems {
    if (selectedFeedType == 'Posts') {
      return friendFeedItems.where((item) => item['type'] == 'post').toList();
    }
    if (selectedFeedType == 'Reels') {
      return friendFeedItems.where((item) => item['type'] == 'reel').toList();
    }
    return friendFeedItems;
  }

  Widget _buildFriendsFeedSection() {
    final items = _filteredFriendFeedItems;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 11),
              child: Row(
                children: [
                  Expanded(
                    child: _buildSectionTitle(
                      'Friends Feed',
                      subtitle: friendFeedItems.isEmpty
                          ? null
                          : '${friendFeedItems.length} moments',
                      icon: Icons.dynamic_feed_rounded,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildFeedFilter(),
                ],
              ),
            ),
            if (items.isEmpty)
              _buildEmptyState(
                selectedFeedType == 'Reels'
                    ? 'No reels from your friends yet.'
                    : selectedFeedType == 'Posts'
                    ? 'No posts from your friends yet.'
                    : 'Follow people and build your circle to see their latest moments here.',
                Icons.groups_rounded,
              )
            else
              ListView.separated(
                physics: const NeverScrollableScrollPhysics(),
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: min(items.length, 4),
                separatorBuilder: (_, __) => const SizedBox(height: 13),
                itemBuilder: (context, index) => _buildFeedCard(items[index]),
              ),
          ],
        );
      },
    );
  }

  Widget _buildNearbyContentSection() {
    if (!_locationAvailable) return const SizedBox.shrink();

    final hasContent = nearbyPosts.isNotEmpty || nearbyReels.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(top: 25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: _buildSectionTitle(
                    'Nearby Posts & Reels',
                    subtitle: hasContent
                        ? '${nearbyPosts.length + nearbyReels.length} around you'
                        : 'Around you',
                    icon: Icons.location_on_outlined,
                  ),
                ),
                if (hasContent)
                  TextButton(
                    onPressed: () => _showComingSoon('Nearby full view'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.midnightPurpleSoft,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Row(
                      children: [
                        Text(
                          'See all',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 2),
                        Icon(Icons.arrow_forward_rounded, size: 16),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (!hasContent)
            _buildEmptyState(
              'No nearby posts or reels are available yet. Check again after more people around you start sharing.',
              Icons.explore_outlined,
            )
          else ...[
            if (nearbyPosts.isNotEmpty) ...[
              _buildSectionHeader('Nearby Posts'),
              _buildThumbnailList(nearbyPosts, _buildPostThumbnail),
            ],
            if (nearbyReels.isNotEmpty) ...[
              _buildSectionHeader('Nearby Reels'),
              _buildThumbnailList(nearbyReels, _buildReelThumbnail),
            ],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<UploadStatusController>(
      builder: (context, uploadStatus, child) {
        final uploadError = uploadStatus.consumeError();
        final uploadSuccess = uploadStatus.consumeSuccess();

        if (uploadError != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _showLocationMessage(uploadError);
          });
        }

        if (uploadSuccess != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    'Congratulations! Your $uploadSuccess uploaded successfully.',
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
          });
        }

        final showStoryProgress =
            uploadStatus.kind == 'Story' && uploadStatus.title != null;

        return ScrollConfiguration(
          behavior: const _NoStretchScrollBehavior(),
          child: Scaffold(
            backgroundColor: AppColors.socialBackground,
            body: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  const Positioned(
                    top: -118,
                    right: -82,
                    child: _GlowOrb(size: 255, color: AppColors.friendsAccentOverlayIndigoShade2),
                  ),
                  const Positioned(
                    top: 425,
                    left: -145,
                    child: _GlowOrb(size: 230, color: AppColors.friendsGlowOverlayOrange),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 115,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.socialBackground.withValues(
                                alpha: 0.82,
                              ),
                              AppColors.socialBackground.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Column(
                    children: [
                      _buildTopBar(),
                      Expanded(
                        child: _isLoadingData
                            ? _buildFriendsLoadingState()
                            : RefreshIndicator(
                                color: AppColors.midnightPurpleSoft,
                                backgroundColor: AppColors.socialSurface,
                                onRefresh: () async {
                                  await _initializeFriendsPage();
                                },
                                child: ListView(
                                  physics: const AlwaysScrollableScrollPhysics(
                                    parent: ClampingScrollPhysics(),
                                  ),
                                  padding: const EdgeInsets.only(
                                    top: 2,
                                    bottom: 26,
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        6,
                                        14,
                                        0,
                                      ),
                                      child: Row(
                                        children: [
                                          const Expanded(
                                            child: Text(
                                              'Stories',
                                              style: TextStyle(
                                                color:
                                                    AppColors.socialTextPrimary,
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: storyItems.isEmpty
                                                ? null
                                                : () => _openStory(0),
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  AppColors.midnightPurpleSoft,
                                              padding: EdgeInsets.zero,
                                              minimumSize: const Size(0, 30),
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: const Row(
                                              children: [
                                                Text(
                                                  'See all',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                SizedBox(width: 3),
                                                Icon(
                                                  Icons.arrow_forward_rounded,
                                                  size: 16,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    SizedBox(
                                      height: 101,
                                      child: ListView.separated(
                                        physics: const ClampingScrollPhysics(),
                                        scrollDirection: Axis.horizontal,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        itemCount: storyItems.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(width: 5),
                                        itemBuilder: (context, index) {
                                          return _buildStoryAvatar(
                                            storyItems[index],
                                            index,
                                          );
                                        },
                                      ),
                                    ),
                                    _buildLocationDiscovery(),
                                    const SizedBox(height: 18),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        0,
                                        14,
                                        0,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: AppColors.luxuryPurple
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: AppColors.luxuryPurple
                                                    .withValues(alpha: 0.08),
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.people_alt_rounded,
                                              color:
                                                  AppColors.midnightPurpleSoft,
                                              size: 18,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          const Expanded(
                                            child: Text(
                                              'Friend Suggestions',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color:
                                                    AppColors.socialTextPrimary,
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.25,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '${_activeSuggestions.length} suggestions',
                                            style: const TextStyle(
                                              color:
                                                  AppColors.socialTextSecondary,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          TextButton(
                                            onPressed:
                                                _visibleSuggestionBatch.isEmpty
                                                ? null
                                                : () => setState(() {
                                                    _suggestionTabIndex = 0;
                                                  }),
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  AppColors.midnightPurpleSoft,
                                              padding: EdgeInsets.zero,
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  'See all',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                SizedBox(width: 4),
                                                Icon(
                                                  Icons.arrow_forward_rounded,
                                                  size: 17,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    _buildSuggestionTabs(),
                                    if (_suggestionTabIndex == 0)
                                      _visibleSuggestionBatch.isEmpty
                                          ? _buildEmptyState(
                                              'No friend suggestions right now. Pull to refresh for fresh connections.',
                                              Icons.person_search_rounded,
                                            )
                                          : SizedBox(
                                              height: 220,
                                              child: ListView.builder(
                                                physics:
                                                    const ClampingScrollPhysics(),
                                                scrollDirection:
                                                    Axis.horizontal,
                                                padding: const EdgeInsets.only(
                                                  left: 14,
                                                  right: 4,
                                                ),
                                                itemCount:
                                                    _visibleSuggestionBatch
                                                        .length,
                                                itemBuilder: (context, index) =>
                                                    _buildFriendSuggestion(
                                                      _visibleSuggestionBatch[index],
                                                    ),
                                              ),
                                            )
                                    else if (_suggestionTabIndex == 1)
                                      _buildEmptyState(
                                        'Friend requests will appear here when request-based connections are enabled by the backend.',
                                        Icons.inbox_rounded,
                                      )
                                    else
                                      _buildEmptyState(
                                        'Your contact discovery will appear here when the contacts API is connected.',
                                        Icons.contacts_rounded,
                                      ),
                                    const SizedBox(height: 24),
                                    _buildExploreMore(),
                                    const SizedBox(height: 27),
                                    _buildFriendsFeedSection(),
                                    _buildNearbyContentSection(),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                  if (showStoryProgress)
                    Positioned(
                      top: 80,
                      left: 14,
                      right: 14,
                      child: _buildStoryUploadStatusCard(uploadStatus),
                    ),
                ],
              ),
            ),
            bottomNavigationBar: MainBottomNavigation(
              currentIndex: _currentIndex,
              onTap: _onTabTapped,
            ),
          ),
        );
      },
    );
  }

  Widget _buildStoryUploadStatusCard(UploadStatusController status) {
    final isFailed = status.error != null;
    final percent = (status.progress * 100).round().clamp(0, 100);

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.socialSurface.withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isFailed ? Colors.redAccent : AppColors.midnightPurpleSoft,
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              isFailed
                  ? Icons.error_outline_rounded
                  : Icons.auto_stories_rounded,
              color: isFailed ? Colors.redAccent : AppColors.midnightPurpleSoft,
              size: 20,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${status.kind} • ${status.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.socialTextPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      minHeight: 5,
                      value: isFailed ? null : status.progress,
                      backgroundColor: Colors.white12,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isFailed
                            ? Colors.redAccent
                            : AppColors.midnightPurpleSoft,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              isFailed ? 'Failed' : '$percent%',
              style: TextStyle(
                color: isFailed
                    ? Colors.redAccent
                    : AppColors.socialTextSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendsLoadingState() {
    return AnimatedSkeleton(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 28),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: SkeletonBox(width: 170, height: 18),
          ),
          SizedBox(
            height: 92,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              scrollDirection: Axis.horizontal,
              itemCount: 5,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (_, __) => const Column(
                children: [
                  SkeletonBox(width: 58, height: 58, radius: 29),
                  SizedBox(height: 8),
                  SkeletonBox(width: 48, height: 8),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: SkeletonBox(width: 190, height: 18),
          ),
          SizedBox(
            height: 250,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              scrollDirection: Axis.horizontal,
              itemCount: 2,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, __) => Container(
                width: 190,
                decoration: BoxDecoration(
                  color: AppColors.socialSurface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.socialBorder),
                ),
                padding: const EdgeInsets.all(13),
                child: const Column(
                  children: [
                    SkeletonBox(width: 78, height: 78, radius: 39),
                    SizedBox(height: 14),
                    SkeletonBox(width: 120, height: 13),
                    SizedBox(height: 9),
                    SkeletonBox(width: 150, height: 10),
                    Spacer(),
                    SkeletonBox(width: double.infinity, height: 38, radius: 14),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 26),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: SkeletonBox(width: 150, height: 18),
          ),
          const SizedBox(height: 14),
          ...List.generate(
            2,
            (_) => Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Container(
                height: 250,
                decoration: BoxDecoration(
                  color: AppColors.socialSurface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.socialBorder),
                ),
                padding: const EdgeInsets.all(13),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 46, height: 46, radius: 23),
                    Spacer(),
                    SkeletonBox(
                      width: double.infinity,
                      height: 145,
                      radius: 17,
                    ),
                    SizedBox(height: 12),
                    SkeletonBox(width: 210, height: 11),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationPoster() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.socialSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.luxuryPurple.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.luxuryPurple.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.location_on_rounded,
              color: AppColors.midnightPurpleSoft,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Connect with people nearby',
                  style: TextStyle(
                    color: AppColors.socialTextPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Your location is used only to find Yaarox users around you. It is not shown publicly.',
                  style: TextStyle(
                    color: AppColors.socialTextSecondary,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _isLocationLoading ? null : _requestLocationAccess,
                  icon: _isLocationLoading
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded, size: 16),
                  label: Text(
                    _isLocationLoading ? 'Locating...' : 'Enable nearby',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.socialTextSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.25,
        ),
      ),
    );
  }

  Widget _buildFeedCard(Map<String, dynamic> item) {
    final type = item['type']?.toString() ?? 'post';
    final data = item['data'] as Map<String, dynamic>? ?? {};
    final mediaUrl = type == 'post'
        ? getAbsoluteImageUrl(_getPostImageUrl(data))
        : getAbsoluteImageUrl(
            data['thumbnail']?.toString() ?? data['videoUrl']?.toString() ?? '',
          );
    final author = data['userId'];
    final username = _extractUsername(author);
    final title =
        data['title']?.toString() ?? data['description']?.toString() ?? '';
    final createdAt = data['createdAt']?.toString() ?? '';

    return GestureDetector(
      onTap: () {
        if (type == 'post') {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => PostDetailPage(post: data)),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => ReelDetailPage(reel: data)),
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.socialSurface,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: AppColors.socialBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.20),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 12, 9),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => _openUserProfile(author),
                      child: Container(
                        padding: const EdgeInsets.all(1.7),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              AppColors.midnightPurpleSoft,
                              AppColors.luxuryPurple,
                            ],
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 18.5,
                          backgroundColor: AppColors.socialSurfaceSoft,
                          backgroundImage: _resolveAvatarImage(
                            _extractProfilePicture(author),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _openUserProfile(author),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    username,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.socialTextPrimary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (_isUserVerified(
                                  author is Map<String, dynamic> ? author : {},
                                )) ...[
                                  const SizedBox(width: 4),
                                  const VerifiedBadge(size: 12),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _relativeTime(createdAt),
                              style: const TextStyle(
                                color: AppColors.socialTextSecondary,
                                fontSize: 9.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: type == 'post'
                            ? AppColors.luxuryPurple.withValues(alpha: 0.12)
                            : AppColors.socialGold.withValues(alpha: 0.11),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        type == 'post' ? 'POST' : 'REEL',
                        style: TextStyle(
                          color: type == 'post'
                              ? AppColors.midnightPurpleSoft
                              : AppColors.socialGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 8.5,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.more_horiz_rounded,
                      size: 19,
                      color: AppColors.socialTextSecondary,
                    ),
                  ],
                ),
              ),
              if (title.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 0, 13, 9),
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.socialTextPrimary,
                      fontSize: 12,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ClipRRect(
                borderRadius: BorderRadius.circular(0),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    mediaUrl.isNotEmpty
                        ? AspectRatio(
                            aspectRatio: type == 'post' ? 1.72 : 0.82,
                            child: Image.network(
                              mediaUrl,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: AppColors.socialSurfaceSoft,
                                alignment: Alignment.center,
                                child: Icon(
                                  type == 'post'
                                      ? Icons.image_rounded
                                      : Icons.video_collection_rounded,
                                  size: 44,
                                  color: AppColors.socialTextSecondary,
                                ),
                              ),
                            ),
                          )
                        : AspectRatio(
                            aspectRatio: type == 'post' ? 1.72 : 0.82,
                            child: Container(
                              color: AppColors.socialSurfaceSoft,
                              alignment: Alignment.center,
                              child: Icon(
                                type == 'post'
                                    ? Icons.image_rounded
                                    : Icons.video_collection_rounded,
                                size: 44,
                                color: AppColors.socialTextSecondary,
                              ),
                            ),
                          ),
                    if (type != 'post')
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          size: 32,
                          color: AppColors.socialBackground,
                        ),
                      ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Icon(
                          Icons.bookmark_border_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
                child: Row(
                  children: [
                    _feedStat(
                      Icons.favorite_border_rounded,
                      _countLabel(data['likes'] ?? data['likeCount']),
                    ),
                    const SizedBox(width: 18),
                    _feedStat(
                      Icons.chat_bubble_outline_rounded,
                      _countLabel(data['comments'] ?? data['commentCount']),
                    ),
                    const SizedBox(width: 18),
                    _feedStat(
                      Icons.reply_rounded,
                      _countLabel(data['shares'] ?? data['shareCount']),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.ios_share_rounded,
                      size: 18,
                      color: AppColors.socialTextSecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _feedStat(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppColors.socialTextSecondary),
        if (value.isNotEmpty) ...[
          const SizedBox(width: 5),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.socialTextSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  String _countLabel(dynamic value) {
    if (value == null) return '';
    if (value is num) {
      if (value <= 0) return '';
      if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
      if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}K';
      return value.toInt().toString();
    }
    final text = value.toString().trim();
    return text == '0' ? '' : text;
  }

  String _relativeTime(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return 'Friends';
    final local = date.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inMinutes < 1) return 'Just now · Friends';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago · Friends';
    if (diff.inHours < 24) return '${diff.inHours}h ago · Friends';
    if (diff.inDays < 7) return '${diff.inDays}d ago · Friends';
    return 'Friends';
  }

  Widget _buildThumbnailList(
    List<Map<String, dynamic>> items,
    Widget Function(Map<String, dynamic>) builder,
  ) {
    return SizedBox(
      height: 152,
      child: ListView.separated(
        physics: const ClampingScrollPhysics(),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: min(items.length, 8),
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) => builder(items[index]),
      ),
    );
  }
}

class _OwnStoryViewer extends StatefulWidget {
  final List<String> stories;
  final Future<void> Function(int index) onDelete;

  const _OwnStoryViewer({required this.stories, required this.onDelete});

  @override
  State<_OwnStoryViewer> createState() => _OwnStoryViewerState();
}

class _OwnStoryViewerState extends State<_OwnStoryViewer> {
  late final PageController _controller;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _deleteCurrent() async {
    final oldIndex = _index;
    final remaining = widget.stories.length - 1;
    await widget.onDelete(oldIndex);
    if (!mounted) return;
    if (remaining <= 0) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _index = min(_index, remaining - 1);
    });
    if (_controller.hasClients) {
      _controller.jumpToPage(_index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: widget.stories.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (_, index) => InteractiveViewer(
                minScale: 1,
                maxScale: 3,
                child: _OwnStoryMedia(path: widget.stories[index]),
              ),
            ),
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: List.generate(widget.stories.length, (i) {
                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: i <= _index
                                  ? Colors.white
                                  : Colors.white24,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_index + 1}/${widget.stories.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 28,
              left: 14,
              child: _StoryViewerButton(
                icon: Icons.close_rounded,
                onTap: () => Navigator.pop(context),
              ),
            ),
            Positioned(
              top: 28,
              right: 14,
              child: _StoryViewerButton(
                icon: Icons.delete_outline_rounded,
                onTap: _deleteCurrent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OwnStoryMedia extends StatefulWidget {
  final String path;

  const _OwnStoryMedia({required this.path});

  @override
  State<_OwnStoryMedia> createState() => _OwnStoryMediaState();
}

class _OwnStoryMediaState extends State<_OwnStoryMedia> {
  VideoPlayerController? _controller;
  bool _isVideo = false;
  late final String _mediaUrl;

  @override
  void initState() {
    super.initState();
    _mediaUrl = widget.path.startsWith('/')
        ? getAbsoluteImageUrl(widget.path)
        : widget.path;
    _isVideo = RegExp(
      r'\.(mp4|mov|m4v|avi|mkv|webm)(\?.*)?$',
      caseSensitive: false,
    ).hasMatch(_mediaUrl);
    if (_isVideo) {
      _controller =
          _mediaUrl.startsWith('http')
                ? VideoPlayerController.networkUrl(Uri.parse(_mediaUrl))
                : VideoPlayerController.file(File(_mediaUrl))
            ..initialize().then((_) {
              if (!mounted) return;
              setState(() {});
              _controller!
                ..setLooping(true)
                ..play();
            });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isVideo && _controller != null && _controller!.value.isInitialized) {
      return FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: _controller!.value.size.width,
          height: _controller!.value.size.height,
          child: VideoPlayer(_controller!),
        ),
      );
    }

    if (_isVideo) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_mediaUrl.startsWith('http')) {
      return Image.network(_mediaUrl, fit: BoxFit.contain);
    }

    final file = File(_mediaUrl);
    return Image(
      image: file.existsSync()
          ? FileImage(file)
          : const AssetImage('assets/images/google_icon.png'),
      fit: BoxFit.contain,
    );
  }
}

class _StoryViewerButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _StoryViewerButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _LuxuryIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _LuxuryIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.socialSurface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          width: 43,
          height: 43,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.socialBorder),
          ),
          child: const SizedBox(),
        ),
      ),
    )._withCenteredIcon(icon);
  }
}

class _CurrentUserProfileButton extends StatelessWidget {
  final ImageProvider imageProvider;
  final VoidCallback onTap;

  const _CurrentUserProfileButton({
    required this.imageProvider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.socialSurface,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: CircleAvatar(
            radius: 19.5,
            backgroundColor: AppColors.socialSurfaceSoft,
            backgroundImage: imageProvider,
            child: imageProvider is AssetImage
                ? const Icon(
                    Icons.person_outline_rounded,
                    color: AppColors.socialTextPrimary,
                    size: 20,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

extension _LuxuryIconButtonExtension on Widget {
  Widget _withCenteredIcon(IconData icon) {
    return Stack(
      alignment: Alignment.center,
      children: [
        this,
        IgnorePointer(
          child: Icon(icon, color: AppColors.socialTextPrimary, size: 20),
        ),
      ],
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
          color: AppColors.socialSurface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: AppColors.socialBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.38),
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
                            : AppColors.socialTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$2,
                      style: TextStyle(
                        color: selected
                            ? AppColors.socialTextPrimary
                            : AppColors.socialTextSecondary,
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

class _LocationRingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.58, size.height * 0.55);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppColors.friendsAccentOverlayIndigoShade1;

    for (final radius in [27.0, 43.0, 58.0]) {
      canvas.drawCircle(center, radius, paint);
    }

    final pinPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = AppColors.friendsAccentOverlayIndigoShade3;
    canvas.drawCircle(center, 10, pinPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _GlowOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(color: color, blurRadius: 100, spreadRadius: 34),
          ],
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
