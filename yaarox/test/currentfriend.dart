// import 'dart:io';
// import 'dart:math';

// import 'package:flutter/material.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import '../Api_services/api_config.dart';
// import '../Api_services/auth_service.dart';
// import '../Api_services/post_service.dart';
// import '../Api_services/reel_service.dart';
// import '../Api_services/user_service.dart';
// import 'massage_page.dart';
// import 'reels_page.dart';
// import 'home_page.dart';
// import 'profile_page.dart';
// import 'post_screen/post_reel_upload.dart';
// import 'service_page/post_detail_page.dart';
// import 'reels_feature/reel_detail_page.dart';
// import 'service_page/story_viewer_page.dart';
// import '../Widgets/animated_skeleton.dart';
// import '../Widgets/main_tab_route.dart';
// import '../Widgets/main_bottom_navigation.dart';

// class FriendsPage extends StatefulWidget {
//   const FriendsPage({super.key});

//   @override
//   State<FriendsPage> createState() => _FriendsPageState();
// }

// class _FriendsPageState extends State<FriendsPage> {
//   final int _currentIndex = 3;
//   bool _isSearching = false;
//   bool _isLoadingData = true;
//   bool _isLocationLoading = false;
//   bool _locationAvailable = false;
//   final TextEditingController _searchController = TextEditingController();

//   final AuthService _authService = AuthService();
//   final UserService _userService = UserService();
//   final PostService _postService = PostService();
//   final ReelService _reelService = ReelService();

//   String? currentUserId;
//   String? _currentUserProfilePicture;
//   String? _ownStoryImage;
//   Set<String> followedUserIds = {};
//   Set<String> followerUserIds = {};
//   Set<String> friendUserIds = {};
//   List<Map<String, dynamic>> followingUsers = [];
//   List<Map<String, dynamic>> friendPosts = [];
//   List<Map<String, dynamic>> friendReels = [];
//   List<Map<String, dynamic>> friendFeedItems = [];
//   List<Map<String, dynamic>> nearbySuggestions = [];
//   List<Map<String, dynamic>> nearbyUserSuggestions = [];
//   List<Map<String, dynamic>> nearbyPosts = [];
//   List<Map<String, dynamic>> nearbyReels = [];
//   List<Map<String, dynamic>> storyItems = [];
//   final Set<String> _dismissedSuggestionIds = {};
//   final Random _random = Random();
//   int _suggestionStartIndex = 0;
//   String selectedFeedType = 'Posts';

//   bool _isUserVerified(Map<String, dynamic> user) {
//     final status =
//         (user['verificationStatus'] ?? user['verification_status'] ?? '')
//             .toString()
//             .toLowerCase();
//     return status == 'verified' || user['isVerified'] == true;
//   }

//   @override
//   void initState() {
//     super.initState();
//     _initializeFriendsPage();
//   }

//   Future<void> _initializeFriendsPage() async {
//     await _loadCurrentUser();
//     await _loadFollowing();
//     await _loadFriendFeeds();
//     _buildStoryItems();
//     if (mounted) {
//       setState(() {
//         _isLoadingData = false;
//       });
//       await _loadNearbyUsers(silent: true);
//     }
//   }

//   Future<void> _requestLocationAccess() async {
//     if (_isLocationLoading || !mounted) return;

//     setState(() => _isLocationLoading = true);
//     try {
//       if (!await Geolocator.isLocationServiceEnabled()) {
//         _showLocationMessage('Turn on location services to find nearby users.');
//         return;
//       }

//       var permission = await Geolocator.checkPermission();
//       if (permission == LocationPermission.denied) {
//         permission = await Geolocator.requestPermission();
//       }
//       if (permission == LocationPermission.denied ||
//           permission == LocationPermission.deniedForever) {
//         _showLocationMessage(
//           'Location permission is needed for nearby suggestions.',
//         );
//         return;
//       }

//       final position = await Geolocator.getCurrentPosition(
//         locationSettings: const LocationSettings(
//           accuracy: LocationAccuracy.high,
//         ),
//       );
//       final saved = await _userService.updateLocation(
//         latitude: position.latitude,
//         longitude: position.longitude,
//       );
//       if (!saved.success) {
//         _showLocationMessage(saved.error ?? 'Unable to save your location.');
//         return;
//       }

//       if (mounted) {
//         setState(() => _locationAvailable = true);
//         await _loadNearbyUsers();
//       }
//     } catch (error) {
//       _showLocationMessage('Unable to access your current location.');
//       debugPrint('Location access error: $error');
//     } finally {
//       if (mounted) setState(() => _isLocationLoading = false);
//     }
//   }

//   Future<void> _loadNearbyUsers({bool silent = false}) async {
//     final response = await _userService.getNearbyUsers();
//     if (!mounted) return;
//     if (response.success) {
//       setState(() {
//         _locationAvailable = true;
//         nearbyUserSuggestions = response.data ?? [];
//       });
//     } else if (!silent && response.statusCode != 409) {
//       _showLocationMessage(response.error ?? 'Unable to load nearby users.');
//     }
//   }

//   void _showLocationMessage(String message) {
//     if (!mounted) return;
//     ScaffoldMessenger.of(
//       context,
//     ).showSnackBar(SnackBar(content: Text(message)));
//   }

//   Future<void> _loadCurrentUser() async {
//     try {
//       currentUserId = await _authService.getUserId();
//       if (currentUserId == null || currentUserId!.isEmpty) {
//         final prefs = await SharedPreferences.getInstance();
//         currentUserId = prefs.getString('userId');
//       }

//       final profileResponse = await _authService.getProfile();
//       if (mounted && profileResponse.success && profileResponse.data != null) {
//         setState(() {
//           _currentUserProfilePicture = profileResponse.data?['profilePicture']
//               ?.toString();
//         });
//       }
//     } catch (e) {
//       debugPrint('❌ Failed to load current user: $e');
//     }
//   }

//   Future<void> _loadFollowing() async {
//     if (currentUserId == null || currentUserId!.isEmpty) return;

//     try {
//       final response = await _userService.getFollowing(currentUserId!);
//       if (response.success && response.data != null) {
//         if (mounted) {
//           setState(() {
//             followingUsers = response.data!;
//             followedUserIds = followingUsers
//                 .map(
//                   (user) => _extractUserId(user['id'] ?? user['_id'] ?? user),
//                 )
//                 .where((id) => id.isNotEmpty)
//                 .toSet();
//             friendUserIds = {...followedUserIds};
//           });
//         } else {
//           followingUsers = response.data!;
//           followedUserIds = followingUsers
//               .map((user) => _extractUserId(user['id'] ?? user['_id'] ?? user))
//               .where((id) => id.isNotEmpty)
//               .toSet();
//         }

//         final followersResponse = await _userService.getFollowers(
//           currentUserId!,
//         );
//         if (followersResponse.success && followersResponse.data != null) {
//           final followerIds = followersResponse.data!
//               .map((user) => _extractUserId(user['id'] ?? user['_id'] ?? user))
//               .where((id) => id.isNotEmpty)
//               .toSet();
//           if (mounted) {
//             setState(() {
//               followerUserIds = followerIds;
//               friendUserIds = followedUserIds.intersection(followerIds);
//             });
//           } else {
//             followerUserIds = followerIds;
//             friendUserIds = followedUserIds.intersection(followerIds);
//           }
//         }
//       }
//     } catch (e) {
//       debugPrint('❌ Error loading following list: $e');
//     }
//   }

//   Future<void> _loadFriendFeeds() async {
//     try {
//       final postsResponse = await _postService.getAllPosts();
//       final reelsResponse = await _reelService.getAllReels();

//       if (postsResponse.success && reelsResponse.success) {
//         final allPosts = postsResponse.data ?? [];
//         final allReels = reelsResponse.data ?? [];

//         final friendPostsResult = allPosts.where((post) {
//           final authorId = _extractUserId(post['userId']);
//           return friendUserIds.contains(authorId);
//         }).toList();

//         final friendReelsResult = allReels.where((reel) {
//           final authorId = _extractUserId(reel['userId']);
//           return friendUserIds.contains(authorId);
//         }).toList();

//         final Map<String, Map<String, dynamic>> suggestionMap = {};

//         for (final post in allPosts) {
//           final authorId = _extractUserId(post['userId']);
//           if (authorId.isEmpty || authorId == currentUserId) continue;
//           if (followedUserIds.contains(authorId)) continue;
//           suggestionMap[authorId] = {
//             'id': authorId,
//             'username': _extractUsername(post['userId']),
//             'fullName': _extractFullName(post['userId']),
//             'profilePicture': _extractProfilePicture(post['userId']),
//             'bio': _extractBio(post['userId']),
//             'gender': _extractGender(post['userId']),
//           };
//         }

//         for (final reel in allReels) {
//           final authorId = _extractUserId(reel['userId']);
//           if (authorId.isEmpty || authorId == currentUserId) continue;
//           if (followedUserIds.contains(authorId)) continue;
//           suggestionMap[authorId] = {
//             'id': authorId,
//             'username': _extractUsername(reel['userId']),
//             'fullName': _extractFullName(reel['userId']),
//             'profilePicture': _extractProfilePicture(reel['userId']),
//             'bio': _extractBio(reel['userId']),
//             'gender': _extractGender(reel['userId']),
//           };
//         }

//         final nearbySuggestionsResult = suggestionMap.values.toList();
//         nearbySuggestionsResult.shuffle(_random);

//         final nearbyPostsResult = allPosts.where((post) {
//           final authorId = _extractUserId(post['userId']);
//           return authorId.isNotEmpty &&
//               authorId != currentUserId &&
//               !followedUserIds.contains(authorId);
//         }).toList();

//         final nearbyReelsResult = allReels.where((reel) {
//           final authorId = _extractUserId(reel['userId']);
//           return authorId.isNotEmpty &&
//               authorId != currentUserId &&
//               !followedUserIds.contains(authorId);
//         }).toList();

//         final combinedFriendFeed = <Map<String, dynamic>>[];
//         combinedFriendFeed.addAll(
//           friendPostsResult.map(
//             (post) => {
//               'type': 'post',
//               'data': post,
//               'createdAt': post['createdAt'] ?? '',
//             },
//           ),
//         );
//         combinedFriendFeed.addAll(
//           friendReelsResult.map(
//             (reel) => {
//               'type': 'reel',
//               'data': reel,
//               'createdAt': reel['createdAt'] ?? '',
//             },
//           ),
//         );

//         if (mounted) {
//           setState(() {
//             friendPosts = friendPostsResult;
//             friendReels = friendReelsResult;
//             friendFeedItems = combinedFriendFeed;
//             nearbySuggestions = nearbySuggestionsResult;
//             nearbyPosts = nearbyPostsResult;
//             nearbyReels = nearbyReelsResult;
//             if (_suggestionStartIndex >= nearbySuggestionsResult.length) {
//               _suggestionStartIndex = 0;
//             }
//           });
//         }
//       }
//     } catch (e) {
//       debugPrint('❌ Error loading feeds: $e');
//     }
//   }

//   String _getPostImageUrl(Map<String, dynamic> post) {
//     final media = post['media'];
//     if (media is List && media.isNotEmpty) {
//       final first = media.first;
//       if (first is Map && first['url']?.toString().isNotEmpty == true) {
//         return first['url'].toString();
//       }
//       if (first != null) {
//         return first.toString();
//       }
//     }

//     final image = post['image']?.toString();
//     if (image != null && image.isNotEmpty) {
//       return image;
//     }

//     final images = post['images'];
//     if (images is List && images.isNotEmpty) {
//       final first = images.first;
//       if (first is Map && first['url']?.toString().isNotEmpty == true) {
//         return first['url'].toString();
//       }
//       if (first != null) {
//         return first.toString();
//       }
//     }

//     return '';
//   }

//   String _getReelThumbnailUrl(Map<String, dynamic> reel) {
//     final thumbnail = reel['thumbnail']?.toString();
//     if (thumbnail != null && thumbnail.isNotEmpty) {
//       return thumbnail;
//     }

//     return '';
//   }

//   void _buildStoryItems() {
//     final items = <Map<String, dynamic>>[];

//     if (_ownStoryImage != null && _ownStoryImage!.isNotEmpty) {
//       items.add({
//         'id': currentUserId ?? 'me',
//         'username': 'Your Story',
//         'profilePicture': _currentUserProfilePicture ?? '',
//         'storyImage': _ownStoryImage,
//         'isOwn': true,
//       });
//     }

//     for (final user in followingUsers) {
//       final userId = _extractUserId(user['id'] ?? user['_id'] ?? user);
//       if (userId.isEmpty) continue;

//       final storyImage =
//           user['storyImage'] ??
//           user['storyUrl'] ??
//           user['storyMedia'] ??
//           user['latestStory']?['mediaUrl'] ??
//           user['latestStory']?['url'];
//       if (storyImage == null || storyImage.toString().isEmpty) continue;

//       items.add({
//         'id': userId,
//         'username': _extractUsername(user),
//         'profilePicture': _extractProfilePicture(user),
//         'storyImage': storyImage,
//         'isOwn': false,
//       });
//     }

//     storyItems = items;
//   }

//   String _extractUserId(dynamic userObject) {
//     if (userObject is String) {
//       return userObject;
//     }
//     if (userObject is Map) {
//       return (userObject['_id']?.toString() ??
//               userObject['id']?.toString() ??
//               '')
//           .toString();
//     }
//     return '';
//   }

//   String _extractUsername(dynamic userObject) {
//     if (userObject is Map) {
//       return userObject['username']?.toString() ?? 'Unknown';
//     }
//     return 'Unknown';
//   }

//   String _extractProfilePicture(dynamic userObject) {
//     if (userObject is Map) {
//       return userObject['profilePicture']?.toString() ?? '';
//     }
//     return '';
//   }

//   String _extractBio(dynamic userObject) {
//     if (userObject is Map) {
//       return userObject['bio']?.toString() ?? '';
//     }
//     return '';
//   }

//   String _extractFullName(dynamic userObject) {
//     if (userObject is Map) {
//       return userObject['fullName']?.toString() ??
//           userObject['name']?.toString() ??
//           '';
//     }
//     return '';
//   }

//   String _extractGender(dynamic userObject) {
//     if (userObject is Map) {
//       return userObject['gender']?.toString() ?? '';
//     }
//     return '';
//   }

//   List<Map<String, dynamic>> get _activeSuggestions {
//     return nearbySuggestions.where((suggestion) {
//       final userId = _extractUserId(suggestion['id']);
//       return userId.isNotEmpty &&
//           !followedUserIds.contains(userId) &&
//           !_dismissedSuggestionIds.contains(userId);
//     }).toList();
//   }

//   List<Map<String, dynamic>> get _visibleSuggestionBatch {
//     final candidates = _activeSuggestions;

//     if (candidates.isEmpty) {
//       return candidates;
//     }

//     final int count = candidates.length;
//     if (count <= 10) {
//       return candidates;
//     }

//     final int start = _suggestionStartIndex % count;
//     final int end = start + 10;

//     if (end <= count) {
//       return candidates.sublist(start, end);
//     }

//     return [
//       ...candidates.sublist(start),
//       ...candidates.sublist(0, end - count),
//     ];
//   }

//   void _rotateSuggestionBatch() {
//     final candidates = _activeSuggestions;
//     final candidateCount = candidates.length;

//     if (candidateCount <= 10) {
//       _suggestionStartIndex = 0;
//       return;
//     }

//     _suggestionStartIndex = (_suggestionStartIndex + 10) % candidateCount;
//   }

//   ImageProvider _resolveAvatarImage(String? imageUrl) {
//     if (imageUrl == null || imageUrl.isEmpty) {
//       return const AssetImage('assets/images/google_icon.png');
//     }

//     final file = File(imageUrl);
//     if (file.existsSync()) {
//       return FileImage(file);
//     }

//     if (imageUrl.startsWith('http') || imageUrl.startsWith('https')) {
//       return NetworkImage(imageUrl);
//     }

//     final absolute = getAbsoluteImageUrl(imageUrl);
//     if (absolute.startsWith('http')) {
//       return NetworkImage(absolute);
//     }

//     return const AssetImage('assets/images/google_icon.png');
//   }

//   Future<void> _addStory() async {
//     final picker = ImagePicker();
//     final picked = await picker.pickImage(source: ImageSource.gallery);
//     if (picked == null) return;

//     setState(() {
//       _ownStoryImage = picked.path;
//       _buildStoryItems();
//     });

//     if (mounted) {
//       ScaffoldMessenger.of(
//         context,
//       ).showSnackBar(const SnackBar(content: Text('Your story was added.')));
//     }
//   }

//   void _openStory(int index) {
//     Navigator.push(
//       context,
//       MaterialPageRoute(
//         builder: (context) =>
//             StoryViewerPage(stories: storyItems, initialIndex: index),
//       ),
//     );
//   }

//   Future<void> _followSuggestedUser(Map<String, dynamic> suggestion) async {
//     final userId = suggestion['id']?.toString();
//     if (userId == null || userId.isEmpty) return;

//     final response = await _userService.followUser(userId);
//     if (response.success) {
//       if (mounted) {
//         setState(() {
//           followedUserIds.add(userId);
//           nearbySuggestions.removeWhere(
//             (item) => _extractUserId(item['id']) == userId,
//           );
//           nearbyUserSuggestions.removeWhere(
//             (item) => _extractUserId(item['id']) == userId,
//           );
//           followingUsers.add({
//             'id': userId,
//             'username': suggestion['username'] ?? 'Unknown',
//             'profilePicture': suggestion['profilePicture'] ?? '',
//             'bio': suggestion['bio'] ?? '',
//           });
//           if (_activeSuggestions.length > 10) {
//             _rotateSuggestionBatch();
//           } else {
//             _suggestionStartIndex = 0;
//           }
//         });
//       }
//       await _loadFriendFeeds();
//       if (mounted) {
//         setState(() {
//           _buildStoryItems();
//         });
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text('Followed ${suggestion['username'] ?? 'user'}'),
//           ),
//         );
//       }
//     } else {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text('Unable to follow: ${response.error ?? 'Try again'}'),
//           ),
//         );
//       }
//     }
//   }

//   void _onTabTapped(int index) {
//     if (index == _currentIndex) return;

//     Widget destination;
//     switch (index) {
//       case 0:
//         goToMainHome(context);
//         return;
//       case 1:
//         destination = const ReelsPage();
//         break;
//       case 2:
//         destination = const PostPage();
//         break;
//       case 3:
//         return;
//       case 4:
//         destination = const MessagePage();
//         break;
//       default:
//         return;
//     }

//     replaceWithMainTab(context, destination);
//   }

//   static const Color _background = Color(0xFF080B16);
//   static const Color _surface = Color(0xFF111626);
//   static const Color _surfaceSoft = Color(0xFF171D31);
//   static const Color _purple = Color(0xFF8B5CF6);
//   static const Color _purpleSoft = Color(0xFFA78BFA);
//   static const Color _gold = Color(0xFFF6C76B);
//   static const Color _textPrimary = Color(0xFFF7F7FB);
//   static const Color _textSecondary = Color(0xFF9CA5BA);
//   static const Color _border = Color(0xFF252C42);

//   @override
//   void dispose() {
//     _searchController.dispose();
//     super.dispose();
//   }

//   void _openUserProfile(dynamic user) {
//     final userId = _extractUserId(user);
//     if (userId.isEmpty) return;

//     Navigator.push(context, buildMainTabRoute(ProfilePage(viewUserId: userId)));
//   }

//   Widget _buildStoryAvatar(Map<String, dynamic> story, int index) {
//     final isOwn = story['isOwn'] == true;
//     final hasStory =
//         story['storyImage'] != null &&
//         story['storyImage'].toString().isNotEmpty;
//     final username = story['username']?.toString() ?? 'Story';
//     final photo = story['profilePicture']?.toString() ?? '';

//     return GestureDetector(
//       onTap: () {
//         if (isOwn && !hasStory) {
//           _addStory();
//         } else {
//           _openStory(index);
//         }
//       },
//       child: SizedBox(
//         width: 78,
//         child: Column(
//           children: [
//             Stack(
//               clipBehavior: Clip.none,
//               alignment: Alignment.bottomRight,
//               children: [
//                 Container(
//                   padding: const EdgeInsets.all(2.5),
//                   decoration: BoxDecoration(
//                     shape: BoxShape.circle,
//                     gradient: LinearGradient(
//                       colors: isOwn
//                           ? const [_gold, _purple]
//                           : const [_purpleSoft, _purple],
//                     ),
//                     boxShadow: [
//                       BoxShadow(
//                         color: _purple.withValues(alpha: 0.22),
//                         blurRadius: 18,
//                         offset: const Offset(0, 7),
//                       ),
//                     ],
//                   ),
//                   child: Container(
//                     padding: const EdgeInsets.all(2.5),
//                     decoration: const BoxDecoration(
//                       color: _background,
//                       shape: BoxShape.circle,
//                     ),
//                     child: CircleAvatar(
//                       radius: 28,
//                       backgroundImage: photo.isNotEmpty
//                           ? _resolveAvatarImage(photo)
//                           : null,
//                       backgroundColor: _surfaceSoft,
//                       child: photo.isEmpty
//                           ? const Icon(
//                               Icons.person_rounded,
//                               color: _textSecondary,
//                               size: 28,
//                             )
//                           : null,
//                     ),
//                   ),
//                 ),
//                 if (isOwn && !hasStory)
//                   Container(
//                     width: 24,
//                     height: 24,
//                     decoration: BoxDecoration(
//                       color: _purple,
//                       shape: BoxShape.circle,
//                       border: Border.all(color: _background, width: 3),
//                     ),
//                     child: const Icon(
//                       Icons.add_rounded,
//                       size: 15,
//                       color: Colors.white,
//                     ),
//                   ),
//               ],
//             ),
//             const SizedBox(height: 8),
//             Text(
//               username,
//               style: const TextStyle(
//                 color: _textPrimary,
//                 fontSize: 11.5,
//                 fontWeight: FontWeight.w600,
//               ),
//               textAlign: TextAlign.center,
//               maxLines: 1,
//               overflow: TextOverflow.ellipsis,
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   String _buildFriendSuggestionMessage(Map<String, dynamic> suggestion) {
//     final fullName =
//         suggestion['fullName']?.toString().trim().isNotEmpty == true
//         ? suggestion['fullName'].toString().trim()
//         : suggestion['username']?.toString().trim().isNotEmpty == true
//         ? suggestion['username'].toString().trim()
//         : 'this person';

//     final gender = suggestion['gender']?.toString().trim().toLowerCase();
//     final pronoun = gender == 'male'
//         ? 'he'
//         : gender == 'female'
//         ? 'she'
//         : 'they';

//     final templates = [
//       'You missed $fullName — $pronoun wants to be your friend.',
//       '$fullName is waiting for a friendly hello from you.',
//       'A warm connection with $fullName could turn into a great friendship.',
//       'You and $fullName might have a lot in common — say hi.',
//       '$fullName would love to be part of your circle.',
//       'A small follow from you could open the door to a new friend.',
//       'Your friend $fullName is still hoping to connect with you.',
//     ];

//     final index = Random().nextInt(templates.length);
//     return templates[index];
//   }

//   void _dismissSuggestion(Map<String, dynamic> suggestion) {
//     final userId = _extractUserId(suggestion['id']);
//     if (userId.isEmpty) return;

//     setState(() {
//       _dismissedSuggestionIds.add(userId);
//       if (_activeSuggestions.length > 10) {
//         _rotateSuggestionBatch();
//       } else {
//         _suggestionStartIndex = 0;
//       }
//     });
//   }

//   Widget _buildFriendSuggestion(Map<String, dynamic> suggestion) {
//     final username =
//         suggestion['fullName']?.toString().trim().isNotEmpty == true
//         ? suggestion['fullName'].toString().trim()
//         : suggestion['username']?.toString() ?? 'User';
//     final photo = suggestion['profilePicture']?.toString() ?? '';
//     final bio = suggestion['bio']?.toString() ?? '';
//     final message = _buildFriendSuggestionMessage(suggestion);

//     return Container(
//       width: 220,
//       margin: const EdgeInsets.only(right: 12),
//       padding: const EdgeInsets.all(14),
//       decoration: BoxDecoration(
//         color: _surface,
//         borderRadius: BorderRadius.circular(22),
//         border: Border.all(color: _border),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withValues(alpha: 0.24),
//             blurRadius: 18,
//             offset: const Offset(0, 9),
//           ),
//         ],
//       ),
//       child: Stack(
//         children: [
//           Column(
//             children: [
//               Align(
//                 alignment: Alignment.topRight,
//                 child: GestureDetector(
//                   onTap: () => _dismissSuggestion(suggestion),
//                   child: Container(
//                     width: 30,
//                     height: 30,
//                     decoration: BoxDecoration(
//                       color: _surfaceSoft.withValues(alpha: 0.8),
//                       shape: BoxShape.circle,
//                       border: Border.all(color: _border),
//                     ),
//                     child: const Icon(
//                       Icons.close_rounded,
//                       size: 16,
//                       color: _textSecondary,
//                     ),
//                   ),
//                 ),
//               ),
//               GestureDetector(
//                 onTap: () => _openUserProfile(suggestion),
//                 child: Container(
//                   padding: const EdgeInsets.all(2),
//                   decoration: const BoxDecoration(
//                     shape: BoxShape.circle,
//                     gradient: LinearGradient(colors: [_gold, _purple]),
//                   ),
//                   child: CircleAvatar(
//                     radius: 31,
//                     backgroundImage: _resolveAvatarImage(photo),
//                     backgroundColor: _surfaceSoft,
//                   ),
//                 ),
//               ),
//               const SizedBox(height: 10),
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   Flexible(
//                     child: Text(
//                       username,
//                       style: const TextStyle(
//                         color: _textPrimary,
//                         fontWeight: FontWeight.w700,
//                         fontSize: 13,
//                       ),
//                       maxLines: 1,
//                       overflow: TextOverflow.ellipsis,
//                     ),
//                   ),
//                   if (_isUserVerified(suggestion)) ...[
//                     const SizedBox(width: 4),
//                     const VerifiedBadge(size: 14),
//                   ],
//                 ],
//               ),
//               const SizedBox(height: 3),
//               Text(
//                 bio.isEmpty ? 'New connection' : bio,
//                 style: const TextStyle(color: _textSecondary, fontSize: 10.5),
//                 maxLines: 1,
//                 overflow: TextOverflow.ellipsis,
//               ),
//               const SizedBox(height: 10),
//               Container(
//                 padding: const EdgeInsets.all(10),
//                 decoration: BoxDecoration(
//                   color: _purple.withValues(alpha: 0.10),
//                   borderRadius: BorderRadius.circular(14),
//                   border: Border.all(color: _purple.withValues(alpha: 0.18)),
//                 ),
//                 child: Text(
//                   message,
//                   style: const TextStyle(
//                     color: _textPrimary,
//                     fontSize: 11.5,
//                     height: 1.4,
//                   ),
//                   maxLines: 2,
//                   overflow: TextOverflow.ellipsis,
//                 ),
//               ),
//               const SizedBox(height: 10),
//               SizedBox(
//                 width: double.infinity,
//                 height: 34,
//                 child: DecoratedBox(
//                   decoration: BoxDecoration(
//                     gradient: const LinearGradient(
//                       colors: [_purple, _purpleSoft],
//                     ),
//                     borderRadius: BorderRadius.circular(14),
//                   ),
//                   child: ElevatedButton(
//                     onPressed: () => _followSuggestedUser(suggestion),
//                     style: ElevatedButton.styleFrom(
//                       elevation: 0,
//                       shadowColor: Colors.transparent,
//                       backgroundColor: Colors.transparent,
//                       foregroundColor: Colors.white,
//                       padding: EdgeInsets.zero,
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(14),
//                       ),
//                     ),
//                     child: const Text(
//                       'Follow',
//                       style: TextStyle(
//                         fontSize: 12,
//                         fontWeight: FontWeight.w700,
//                       ),
//                     ),
//                   ),
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildPostThumbnail(Map<String, dynamic> post) {
//     final imageUrl = getAbsoluteImageUrl(_getPostImageUrl(post));
//     return GestureDetector(
//       onTap: () {
//         Navigator.push(
//           context,
//           MaterialPageRoute(builder: (context) => PostDetailPage(post: post)),
//         );
//       },
//       child: Container(
//         width: 148,
//         decoration: BoxDecoration(
//           color: _surface,
//           borderRadius: BorderRadius.circular(18),
//           border: Border.all(color: _border),
//         ),
//         child: ClipRRect(
//           borderRadius: BorderRadius.circular(17),
//           child: imageUrl.isNotEmpty
//               ? Image.network(
//                   imageUrl,
//                   fit: BoxFit.cover,
//                   width: 148,
//                   height: 148,
//                   errorBuilder: (_, __, ___) =>
//                       _buildMediaPlaceholder(Icons.image_rounded),
//                 )
//               : _buildMediaPlaceholder(Icons.image_rounded),
//         ),
//       ),
//     );
//   }

//   Widget _buildReelThumbnail(Map<String, dynamic> reel) {
//     final thumbnailUrl = getAbsoluteImageUrl(_getReelThumbnailUrl(reel));
//     return GestureDetector(
//       onTap: () {
//         Navigator.push(
//           context,
//           MaterialPageRoute(builder: (context) => ReelDetailPage(reel: reel)),
//         );
//       },
//       child: Container(
//         width: 148,
//         decoration: BoxDecoration(
//           color: _surface,
//           borderRadius: BorderRadius.circular(18),
//           border: Border.all(color: _border),
//         ),
//         child: ClipRRect(
//           borderRadius: BorderRadius.circular(17),
//           child: Stack(
//             fit: StackFit.expand,
//             children: [
//               thumbnailUrl.isNotEmpty
//                   ? Image.network(
//                       thumbnailUrl,
//                       fit: BoxFit.cover,
//                       errorBuilder: (_, __, ___) => _buildMediaPlaceholder(
//                         Icons.video_collection_rounded,
//                       ),
//                     )
//                   : _buildMediaPlaceholder(Icons.video_collection_rounded),
//               Container(
//                 decoration: BoxDecoration(
//                   gradient: LinearGradient(
//                     begin: Alignment.topCenter,
//                     end: Alignment.bottomCenter,
//                     colors: [
//                       Colors.transparent,
//                       Colors.black.withValues(alpha: 0.48),
//                     ],
//                   ),
//                 ),
//               ),
//               const Center(
//                 child: Icon(
//                   Icons.play_circle_fill_rounded,
//                   size: 42,
//                   color: Colors.white,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildMediaPlaceholder(IconData icon) {
//     return Container(
//       width: 148,
//       height: 148,
//       color: _surfaceSoft,
//       alignment: Alignment.center,
//       child: Icon(icon, size: 42, color: _textSecondary),
//     );
//   }

//   Widget _buildTopBar() {
//     if (_isSearching) {
//       return Padding(
//         padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
//         child: Container(
//           height: 52,
//           padding: const EdgeInsets.symmetric(horizontal: 14),
//           decoration: BoxDecoration(
//             color: _surface,
//             borderRadius: BorderRadius.circular(18),
//             border: Border.all(color: _border),
//           ),
//           child: Row(
//             children: [
//               const Icon(Icons.search_rounded, color: _purpleSoft),
//               const SizedBox(width: 10),
//               Expanded(
//                 child: TextField(
//                   controller: _searchController,
//                   autofocus: true,
//                   style: const TextStyle(color: _textPrimary),
//                   cursorColor: _purpleSoft,
//                   decoration: const InputDecoration(
//                     hintText: 'Search friends...',
//                     hintStyle: TextStyle(color: _textSecondary),
//                     border: InputBorder.none,
//                   ),
//                 ),
//               ),
//               IconButton(
//                 onPressed: () {
//                   setState(() {
//                     _isSearching = false;
//                     _searchController.clear();
//                   });
//                 },
//                 icon: const Icon(Icons.close_rounded, color: _textSecondary),
//               ),
//             ],
//           ),
//         ),
//       );
//     }

//     return Padding(
//       padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
//       child: Row(
//         children: [
//           _LuxuryIconButton(
//             icon: Icons.arrow_back_ios_new_rounded,
//             onTap: () {
//               if (Navigator.canPop(context)) {
//                 Navigator.pop(context);
//               }
//             },
//           ),
//           const SizedBox(width: 12),
//           const Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   'Friends',
//                   style: TextStyle(
//                     color: _textPrimary,
//                     fontSize: 23,
//                     fontWeight: FontWeight.w800,
//                     letterSpacing: -0.4,
//                   ),
//                 ),
//                 SizedBox(height: 2),
//                 Text(
//                   'Connect, discover and share',
//                   style: TextStyle(
//                     color: _textSecondary,
//                     fontSize: 11.5,
//                     fontWeight: FontWeight.w500,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           _LuxuryIconButton(
//             icon: Icons.search_rounded,
//             onTap: () {
//               setState(() {
//                 _isSearching = true;
//               });
//             },
//           ),
//           const SizedBox(width: 8),
//           _CurrentUserProfileButton(
//             imageProvider: _resolveAvatarImage(_currentUserProfilePicture),
//             onTap: () {
//               Navigator.push(
//                 context,
//                 MaterialPageRoute(builder: (context) => const ProfilePage()),
//               );
//             },
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildSectionTitle(String title, {String? subtitle, IconData? icon}) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 14),
//       child: Row(
//         children: [
//           if (icon != null) ...[
//             Container(
//               width: 34,
//               height: 34,
//               decoration: BoxDecoration(
//                 color: _purple.withValues(alpha: 0.12),
//                 borderRadius: BorderRadius.circular(11),
//               ),
//               child: Icon(icon, color: _purpleSoft, size: 18),
//             ),
//             const SizedBox(width: 10),
//           ],
//           Expanded(
//             child: Text(
//               title,
//               style: const TextStyle(
//                 color: _textPrimary,
//                 fontSize: 17,
//                 fontWeight: FontWeight.w800,
//                 letterSpacing: -0.2,
//               ),
//             ),
//           ),
//           if (subtitle != null)
//             Text(
//               subtitle,
//               style: const TextStyle(
//                 color: _textSecondary,
//                 fontSize: 11,
//                 fontWeight: FontWeight.w600,
//               ),
//             ),
//         ],
//       ),
//     );
//   }

//   Widget _buildEmptyState(String text, IconData icon) {
//     return Container(
//       margin: const EdgeInsets.symmetric(horizontal: 14),
//       padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
//       decoration: BoxDecoration(
//         color: _surface,
//         borderRadius: BorderRadius.circular(20),
//         border: Border.all(color: _border),
//       ),
//       child: Row(
//         children: [
//           Container(
//             width: 42,
//             height: 42,
//             decoration: BoxDecoration(
//               color: _purple.withValues(alpha: 0.12),
//               borderRadius: BorderRadius.circular(14),
//             ),
//             child: Icon(icon, color: _purpleSoft, size: 21),
//           ),
//           const SizedBox(width: 13),
//           Expanded(
//             child: Text(
//               text,
//               style: const TextStyle(
//                 color: _textSecondary,
//                 fontSize: 12.5,
//                 height: 1.45,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return ScrollConfiguration(
//       behavior: const _NoStretchScrollBehavior(),
//       child: Scaffold(
//         backgroundColor: _background,
//         body: SafeArea(
//           bottom: false,
//           child: Stack(
//             children: [
//               const Positioned(
//                 top: -95,
//                 right: -75,
//                 child: _GlowOrb(size: 230, color: Color(0x338B5CF6)),
//               ),
//               const Positioned(
//                 top: 310,
//                 left: -105,
//                 child: _GlowOrb(size: 230, color: Color(0x22F6C76B)),
//               ),
//               Column(
//                 children: [
//                   _buildTopBar(),
//                   Expanded(
//                     child: _isLoadingData
//                         ? _buildFriendsLoadingState()
//                         : RefreshIndicator(
//                             color: _purple,
//                             backgroundColor: _surfaceSoft,
//                             onRefresh: () async {
//                               if (mounted) {
//                                 setState(() {
//                                   _rotateSuggestionBatch();
//                                 });
//                               }
//                               await _initializeFriendsPage();
//                             },
//                             child: ListView(
//                               physics: const AlwaysScrollableScrollPhysics(
//                                 parent: ClampingScrollPhysics(),
//                               ),
//                               padding: const EdgeInsets.only(
//                                 top: 8,
//                                 bottom: 28,
//                               ),
//                               children: [
//                                 if (!_locationAvailable) _buildLocationPoster(),
//                                 if (storyItems.isNotEmpty) ...[
//                                   _buildSectionTitle(
//                                     'Stories',
//                                     subtitle: '${storyItems.length} stories',
//                                     icon: Icons.auto_awesome_rounded,
//                                   ),
//                                   const SizedBox(height: 14),
//                                   SizedBox(
//                                     height: 92,
//                                     child: ListView.builder(
//                                       physics: const ClampingScrollPhysics(),
//                                       scrollDirection: Axis.horizontal,
//                                       padding: const EdgeInsets.symmetric(
//                                         horizontal: 14,
//                                       ),
//                                       itemCount: storyItems.length,
//                                       itemBuilder: (context, index) {
//                                         return _buildStoryAvatar(
//                                           storyItems[index],
//                                           index,
//                                         );
//                                       },
//                                     ),
//                                   ),
//                                   const SizedBox(height: 22),
//                                 ],
//                                 _buildSectionTitle(
//                                   'Friend Suggestions',
//                                   subtitle:
//                                       '${_visibleSuggestionBatch.length} suggestions',
//                                   icon: Icons.travel_explore_rounded,
//                                 ),
//                                 Padding(
//                                   padding: const EdgeInsets.fromLTRB(
//                                     14,
//                                     10,
//                                     14,
//                                     0,
//                                   ),
//                                   child: Row(
//                                     children: [
//                                       Expanded(
//                                         child: Text(
//                                           'Discover people and connections',
//                                           style: const TextStyle(
//                                             color: _textSecondary,
//                                             fontSize: 12,
//                                           ),
//                                         ),
//                                       ),
//                                       TextButton.icon(
//                                         onPressed: _locationAvailable
//                                             ? _loadNearbyUsers
//                                             : _requestLocationAccess,
//                                         icon: const Icon(
//                                           Icons.location_searching_rounded,
//                                           size: 16,
//                                         ),
//                                         label: const Text('Nearby'),
//                                       ),
//                                     ],
//                                   ),
//                                 ),
//                                 const SizedBox(height: 14),
//                                 if (_visibleSuggestionBatch.isEmpty)
//                                   _buildEmptyState(
//                                     'No friend suggestions right now. Pull to refresh for fresh ideas to connect.',
//                                     Icons.person_search_rounded,
//                                   )
//                                 else
//                                   SizedBox(
//                                     height: 300,
//                                     child: ListView.builder(
//                                       physics: const ClampingScrollPhysics(),
//                                       scrollDirection: Axis.horizontal,
//                                       padding: const EdgeInsets.only(
//                                         left: 14,
//                                         right: 2,
//                                       ),
//                                       itemCount: _visibleSuggestionBatch.length,
//                                       itemBuilder: (context, index) {
//                                         return _buildFriendSuggestion(
//                                           _visibleSuggestionBatch[index],
//                                         );
//                                       },
//                                     ),
//                                   ),
//                                 if (nearbyUserSuggestions.isNotEmpty) ...[
//                                   const SizedBox(height: 26),
//                                   _buildSectionTitle(
//                                     'People Near You',
//                                     subtitle:
//                                         '${nearbyUserSuggestions.length} nearby',
//                                     icon: Icons.location_on_outlined,
//                                   ),
//                                   const SizedBox(height: 10),
//                                   SizedBox(
//                                     height: 300,
//                                     child: ListView.builder(
//                                       physics: const ClampingScrollPhysics(),
//                                       scrollDirection: Axis.horizontal,
//                                       padding: const EdgeInsets.only(
//                                         left: 14,
//                                         right: 2,
//                                       ),
//                                       itemCount: nearbyUserSuggestions.length,
//                                       itemBuilder: (context, index) {
//                                         return _buildFriendSuggestion(
//                                           nearbyUserSuggestions[index],
//                                         );
//                                       },
//                                     ),
//                                   ),
//                                 ],
//                                 const SizedBox(height: 26),
//                                 _buildSectionTitle(
//                                   'Friends Feed',
//                                   icon: Icons.dynamic_feed_rounded,
//                                 ),
//                                 const SizedBox(height: 14),
//                                 if (friendPosts.isEmpty && friendReels.isEmpty)
//                                   _buildEmptyState(
//                                     'Follow friends to see their latest posts and reels here.',
//                                     Icons.groups_rounded,
//                                   )
//                                 else ...[
//                                   if (friendPosts.isNotEmpty)
//                                     _buildSectionHeader(
//                                       'Latest Posts from Friends',
//                                     ),
//                                   if (friendPosts.isNotEmpty)
//                                     _buildThumbnailList(
//                                       friendPosts,
//                                       _buildPostThumbnail,
//                                     ),
//                                   if (friendReels.isNotEmpty)
//                                     _buildSectionHeader(
//                                       'Latest Reels from Friends',
//                                     ),
//                                   if (friendReels.isNotEmpty)
//                                     _buildThumbnailList(
//                                       friendReels,
//                                       _buildReelThumbnail,
//                                     ),
//                                 ],
//                                 const SizedBox(height: 22),
//                                 if (friendFeedItems.isNotEmpty) ...[
//                                   _buildSectionHeader('Friends Feed'),
//                                   ListView.separated(
//                                     physics:
//                                         const NeverScrollableScrollPhysics(),
//                                     shrinkWrap: true,
//                                     padding: const EdgeInsets.symmetric(
//                                       horizontal: 14,
//                                     ),
//                                     itemCount: friendFeedItems.length,
//                                     separatorBuilder: (_, __) =>
//                                         const SizedBox(height: 14),
//                                     itemBuilder: (context, index) {
//                                       return _buildFeedCard(
//                                         friendFeedItems[index],
//                                       );
//                                     },
//                                   ),
//                                 ],
//                                 const SizedBox(height: 24),
//                                 if (nearbyPosts.isNotEmpty ||
//                                     nearbyReels.isNotEmpty) ...[
//                                   _buildSectionTitle(
//                                     'Nearby Posts & Reels',
//                                     icon: Icons.location_on_outlined,
//                                   ),
//                                   const SizedBox(height: 12),
//                                   if (nearbyPosts.isNotEmpty)
//                                     _buildSectionHeader('Nearby Posts'),
//                                   if (nearbyPosts.isNotEmpty)
//                                     _buildThumbnailList(
//                                       nearbyPosts,
//                                       _buildPostThumbnail,
//                                     ),
//                                   if (nearbyReels.isNotEmpty)
//                                     _buildSectionHeader('Nearby Reels'),
//                                   if (nearbyReels.isNotEmpty)
//                                     _buildThumbnailList(
//                                       nearbyReels,
//                                       _buildReelThumbnail,
//                                     ),
//                                 ],
//                               ],
//                             ),
//                           ),
//                   ),
//                 ],
//               ),
//             ],
//           ),
//         ),
//         bottomNavigationBar: MainBottomNavigation(
//           currentIndex: _currentIndex,
//           onTap: _onTabTapped,
//         ),
//       ),
//     );
//   }

//   Widget _buildFriendsLoadingState() {
//     return AnimatedSkeleton(
//       child: ListView(
//         physics: const NeverScrollableScrollPhysics(),
//         padding: const EdgeInsets.only(top: 8, bottom: 28),
//         children: [
//           const Padding(
//             padding: EdgeInsets.fromLTRB(14, 10, 14, 14),
//             child: SkeletonBox(width: 170, height: 18),
//           ),
//           SizedBox(
//             height: 92,
//             child: ListView.separated(
//               padding: const EdgeInsets.symmetric(horizontal: 14),
//               scrollDirection: Axis.horizontal,
//               itemCount: 5,
//               separatorBuilder: (_, __) => const SizedBox(width: 14),
//               itemBuilder: (_, __) => const Column(
//                 children: [
//                   SkeletonBox(width: 58, height: 58, radius: 29),
//                   SizedBox(height: 8),
//                   SkeletonBox(width: 48, height: 8),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(height: 24),
//           const Padding(
//             padding: EdgeInsets.fromLTRB(14, 0, 14, 14),
//             child: SkeletonBox(width: 190, height: 18),
//           ),
//           SizedBox(
//             height: 250,
//             child: ListView.separated(
//               padding: const EdgeInsets.symmetric(horizontal: 14),
//               scrollDirection: Axis.horizontal,
//               itemCount: 2,
//               separatorBuilder: (_, __) => const SizedBox(width: 12),
//               itemBuilder: (_, __) => Container(
//                 width: 190,
//                 decoration: BoxDecoration(
//                   color: _surface,
//                   borderRadius: BorderRadius.circular(22),
//                   border: Border.all(color: _border),
//                 ),
//                 padding: const EdgeInsets.all(13),
//                 child: const Column(
//                   children: [
//                     SkeletonBox(width: 78, height: 78, radius: 39),
//                     SizedBox(height: 14),
//                     SkeletonBox(width: 120, height: 13),
//                     SizedBox(height: 9),
//                     SkeletonBox(width: 150, height: 10),
//                     Spacer(),
//                     SkeletonBox(width: double.infinity, height: 38, radius: 14),
//                   ],
//                 ),
//               ),
//             ),
//           ),
//           const SizedBox(height: 26),
//           const Padding(
//             padding: EdgeInsets.symmetric(horizontal: 14),
//             child: SkeletonBox(width: 150, height: 18),
//           ),
//           const SizedBox(height: 14),
//           ...List.generate(
//             2,
//             (_) => Padding(
//               padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
//               child: Container(
//                 height: 250,
//                 decoration: BoxDecoration(
//                   color: _surface,
//                   borderRadius: BorderRadius.circular(22),
//                   border: Border.all(color: _border),
//                 ),
//                 padding: const EdgeInsets.all(13),
//                 child: const Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     SkeletonBox(width: 46, height: 46, radius: 23),
//                     Spacer(),
//                     SkeletonBox(
//                       width: double.infinity,
//                       height: 145,
//                       radius: 17,
//                     ),
//                     SizedBox(height: 12),
//                     SkeletonBox(width: 210, height: 11),
//                   ],
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildLocationPoster() {
//     return Container(
//       margin: const EdgeInsets.fromLTRB(14, 8, 14, 20),
//       padding: const EdgeInsets.all(18),
//       decoration: BoxDecoration(
//         color: _surface,
//         borderRadius: BorderRadius.circular(22),
//         border: Border.all(color: _purple.withValues(alpha: 0.35)),
//       ),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Container(
//             width: 44,
//             height: 44,
//             decoration: BoxDecoration(
//               color: _purple.withValues(alpha: 0.16),
//               borderRadius: BorderRadius.circular(14),
//             ),
//             child: const Icon(Icons.location_on_rounded, color: _purpleSoft),
//           ),
//           const SizedBox(width: 13),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 const Text(
//                   'Connect with people nearby',
//                   style: TextStyle(
//                     color: _textPrimary,
//                     fontSize: 15,
//                     fontWeight: FontWeight.w800,
//                   ),
//                 ),
//                 const SizedBox(height: 5),
//                 const Text(
//                   'Your location is used only to find Yaarox users around you. It is not shown publicly.',
//                   style: TextStyle(
//                     color: _textSecondary,
//                     fontSize: 12,
//                     height: 1.35,
//                   ),
//                 ),
//                 const SizedBox(height: 10),
//                 TextButton.icon(
//                   onPressed: _isLocationLoading ? null : _requestLocationAccess,
//                   icon: _isLocationLoading
//                       ? const SizedBox(
//                           width: 15,
//                           height: 15,
//                           child: CircularProgressIndicator(strokeWidth: 2),
//                         )
//                       : const Icon(Icons.my_location_rounded, size: 16),
//                   label: Text(
//                     _isLocationLoading ? 'Locating...' : 'Enable nearby',
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildSectionHeader(String title) {
//     return Padding(
//       padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
//       child: Text(
//         title,
//         style: const TextStyle(
//           color: _textSecondary,
//           fontSize: 12,
//           fontWeight: FontWeight.w700,
//           letterSpacing: 0.25,
//         ),
//       ),
//     );
//   }

//   Widget _buildFeedCard(Map<String, dynamic> item) {
//     final type = item['type']?.toString() ?? 'post';
//     final data = item['data'] as Map<String, dynamic>? ?? {};
//     final mediaUrl = type == 'post'
//         ? getAbsoluteImageUrl(_getPostImageUrl(data))
//         : getAbsoluteImageUrl(
//             data['thumbnail']?.toString() ?? data['videoUrl']?.toString() ?? '',
//           );

//     return GestureDetector(
//       onTap: () {
//         if (type == 'post') {
//           Navigator.push(
//             context,
//             MaterialPageRoute(builder: (context) => PostDetailPage(post: data)),
//           );
//         } else {
//           Navigator.push(
//             context,
//             MaterialPageRoute(builder: (context) => ReelDetailPage(reel: data)),
//           );
//         }
//       },
//       child: Container(
//         padding: const EdgeInsets.all(13),
//         decoration: BoxDecoration(
//           color: _surface,
//           borderRadius: BorderRadius.circular(22),
//           border: Border.all(color: _border),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withValues(alpha: 0.22),
//               blurRadius: 20,
//               offset: const Offset(0, 10),
//             ),
//           ],
//         ),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               children: [
//                 GestureDetector(
//                   onTap: () => _openUserProfile(data['userId']),
//                   child: CircleAvatar(
//                     radius: 20,
//                     backgroundImage: _resolveAvatarImage(
//                       _extractProfilePicture(data['userId']),
//                     ),
//                     backgroundColor: _surfaceSoft,
//                   ),
//                 ),
//                 const SizedBox(width: 11),
//                 Expanded(
//                   child: GestureDetector(
//                     onTap: () => _openUserProfile(data['userId']),
//                     child: Text(
//                       _extractUsername(data['userId']),
//                       style: const TextStyle(
//                         color: _textPrimary,
//                         fontWeight: FontWeight.w700,
//                         fontSize: 13.5,
//                       ),
//                     ),
//                   ),
//                 ),
//                 Container(
//                   padding: const EdgeInsets.symmetric(
//                     horizontal: 10,
//                     vertical: 5,
//                   ),
//                   decoration: BoxDecoration(
//                     color: type == 'post'
//                         ? _purple.withValues(alpha: 0.14)
//                         : _gold.withValues(alpha: 0.13),
//                     borderRadius: BorderRadius.circular(999),
//                     border: Border.all(
//                       color: type == 'post'
//                           ? _purple.withValues(alpha: 0.28)
//                           : _gold.withValues(alpha: 0.28),
//                     ),
//                   ),
//                   child: Text(
//                     type == 'post' ? 'POST' : 'REEL',
//                     style: TextStyle(
//                       color: type == 'post' ? _purpleSoft : _gold,
//                       fontWeight: FontWeight.w800,
//                       fontSize: 9.5,
//                       letterSpacing: 0.7,
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 13),
//             ClipRRect(
//               borderRadius: BorderRadius.circular(17),
//               child: Stack(
//                 alignment: Alignment.center,
//                 children: [
//                   mediaUrl.isNotEmpty
//                       ? Image.network(
//                           mediaUrl,
//                           height: 205,
//                           width: double.infinity,
//                           fit: BoxFit.cover,
//                           errorBuilder: (_, __, ___) => Container(
//                             height: 205,
//                             color: _surfaceSoft,
//                             alignment: Alignment.center,
//                             child: Icon(
//                               type == 'post'
//                                   ? Icons.image_rounded
//                                   : Icons.video_collection_rounded,
//                               size: 46,
//                               color: _textSecondary,
//                             ),
//                           ),
//                         )
//                       : Container(
//                           height: 205,
//                           color: _surfaceSoft,
//                           alignment: Alignment.center,
//                           child: Icon(
//                             type == 'post'
//                                 ? Icons.image_rounded
//                                 : Icons.video_collection_rounded,
//                             size: 46,
//                             color: _textSecondary,
//                           ),
//                         ),
//                   if (type != 'post')
//                     const Icon(
//                       Icons.play_circle_fill_rounded,
//                       size: 48,
//                       color: Colors.white,
//                     ),
//                 ],
//               ),
//             ),
//             const SizedBox(height: 12),
//             Text(
//               data['title']?.toString() ??
//                   data['description']?.toString() ??
//                   '',
//               maxLines: 2,
//               overflow: TextOverflow.ellipsis,
//               style: const TextStyle(
//                 fontSize: 13,
//                 color: _textSecondary,
//                 height: 1.45,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildThumbnailList(
//     List<Map<String, dynamic>> items,
//     Widget Function(Map<String, dynamic>) builder,
//   ) {
//     return SizedBox(
//       height: 150,
//       child: ListView.separated(
//         physics: const ClampingScrollPhysics(),
//         scrollDirection: Axis.horizontal,
//         padding: const EdgeInsets.symmetric(horizontal: 14),
//         itemCount: items.length,
//         separatorBuilder: (_, __) => const SizedBox(width: 12),
//         itemBuilder: (context, index) => builder(items[index]),
//       ),
//     );
//   }
// }

// class _LuxuryIconButton extends StatelessWidget {
//   final IconData icon;
//   final VoidCallback onTap;

//   const _LuxuryIconButton({required this.icon, required this.onTap});

//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: _FriendsPageState._surface,
//       borderRadius: BorderRadius.circular(15),
//       child: InkWell(
//         onTap: onTap,
//         borderRadius: BorderRadius.circular(15),
//         child: Container(
//           width: 43,
//           height: 43,
//           decoration: BoxDecoration(
//             borderRadius: BorderRadius.circular(15),
//             border: Border.all(color: _FriendsPageState._border),
//           ),
//           child: const SizedBox(),
//         ),
//       ),
//     )._withCenteredIcon(icon);
//   }
// }

// class _CurrentUserProfileButton extends StatelessWidget {
//   final ImageProvider imageProvider;
//   final VoidCallback onTap;

//   const _CurrentUserProfileButton({
//     required this.imageProvider,
//     required this.onTap,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: _FriendsPageState._surface,
//       shape: const CircleBorder(),
//       child: InkWell(
//         onTap: onTap,
//         customBorder: const CircleBorder(),
//         child: Padding(
//           padding: const EdgeInsets.all(2),
//           child: CircleAvatar(
//             radius: 19.5,
//             backgroundColor: _FriendsPageState._surfaceSoft,
//             backgroundImage: imageProvider,
//             child: imageProvider is AssetImage
//                 ? const Icon(
//                     Icons.person_outline_rounded,
//                     color: _FriendsPageState._textPrimary,
//                     size: 20,
//                   )
//                 : null,
//           ),
//         ),
//       ),
//     );
//   }
// }

// extension _LuxuryIconButtonExtension on Widget {
//   Widget _withCenteredIcon(IconData icon) {
//     return Stack(
//       alignment: Alignment.center,
//       children: [
//         this,
//         IgnorePointer(
//           child: Icon(icon, color: _FriendsPageState._textPrimary, size: 20),
//         ),
//       ],
//     );
//   }
// }

// class _LuxuryBottomNav extends StatelessWidget {
//   final int currentIndex;
//   final ValueChanged<int> onTap;

//   const _LuxuryBottomNav({required this.currentIndex, required this.onTap});

//   @override
//   Widget build(BuildContext context) {
//     const items = [
//       (Icons.home_rounded, 'Home'),
//       (Icons.movie_creation_outlined, 'Reel'),
//       (Icons.add_circle_rounded, 'Upload'),
//       (Icons.group_rounded, 'Friends'),
//       (Icons.chat_bubble_outline_rounded, 'Message'),
//     ];

//     return SafeArea(
//       top: false,
//       child: Container(
//         height: 72,
//         margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
//         padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
//         decoration: BoxDecoration(
//           color: _FriendsPageState._surface,
//           borderRadius: BorderRadius.circular(23),
//           border: Border.all(color: _FriendsPageState._border),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withValues(alpha: 0.38),
//               blurRadius: 24,
//               offset: const Offset(0, 10),
//             ),
//           ],
//         ),
//         child: Row(
//           children: List.generate(items.length, (index) {
//             final selected = index == currentIndex;
//             final item = items[index];

//             return Expanded(
//               child: GestureDetector(
//                 onTap: () => onTap(index),
//                 behavior: HitTestBehavior.opaque,
//                 child: Column(
//                   mainAxisAlignment: MainAxisAlignment.center,
//                   children: [
//                     AnimatedContainer(
//                       duration: const Duration(milliseconds: 220),
//                       width: selected ? 38 : 31,
//                       height: 31,
//                       decoration: BoxDecoration(
//                         color: selected
//                             ? _FriendsPageState._purple.withValues(alpha: 0.16)
//                             : Colors.transparent,
//                         borderRadius: BorderRadius.circular(12),
//                       ),
//                       child: Icon(
//                         item.$1,
//                         size: selected ? 21 : 20,
//                         color: selected
//                             ? _FriendsPageState._purpleSoft
//                             : _FriendsPageState._textSecondary,
//                       ),
//                     ),
//                     const SizedBox(height: 2),
//                     Text(
//                       item.$2,
//                       style: TextStyle(
//                         color: selected
//                             ? _FriendsPageState._textPrimary
//                             : _FriendsPageState._textSecondary,
//                         fontSize: 9.5,
//                         fontWeight: selected
//                             ? FontWeight.w700
//                             : FontWeight.w500,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             );
//           }),
//         ),
//       ),
//     );
//   }
// }

// class _GlowOrb extends StatelessWidget {
//   final double size;
//   final Color color;

//   const _GlowOrb({required this.size, required this.color});

//   @override
//   Widget build(BuildContext context) {
//     return IgnorePointer(
//       child: Container(
//         width: size,
//         height: size,
//         decoration: BoxDecoration(
//           shape: BoxShape.circle,
//           color: color,
//           boxShadow: [
//             BoxShadow(color: color, blurRadius: 100, spreadRadius: 34),
//           ],
//         ),
//       ),
//     );
//   }
// }

// class _NoStretchScrollBehavior extends MaterialScrollBehavior {
//   const _NoStretchScrollBehavior();

//   @override
//   Widget buildOverscrollIndicator(
//     BuildContext context,
//     Widget child,
//     ScrollableDetails details,
//   ) {
//     return child;
//   }

//   @override
//   ScrollPhysics getScrollPhysics(BuildContext context) {
//     return const ClampingScrollPhysics();
//   }
// }
