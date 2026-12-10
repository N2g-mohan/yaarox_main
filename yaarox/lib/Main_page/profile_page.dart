import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../Api_services/auth_service.dart';
import '../Api_services/api_config.dart';
import '../Api_services/message_service.dart';
import '../Api_services/post_service.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/user_service.dart';
import '../Screens/chat_page.dart';
import '../Login_signup/login_page.dart';
import 'massage_page.dart';
import 'friends_page.dart';
import 'reels_page.dart';
import 'post_screen/post_reel_upload.dart';
import 'service_page/edit_profile_page.dart';
import 'service_page/post_detail_page.dart';
import 'reels_feature/reel_detail_page.dart';
import '../Screens/setting_page.dart';
import 'post_screen/tagged_content_utils.dart';
import 'analytics/analytics_page.dart';
import '../Widgets/animated_skeleton.dart';
import '../Widgets/main_tab_route.dart';
import '../Widgets/main_bottom_navigation.dart';

class ProfilePage extends StatefulWidget {
  final String? viewUserId; // If null, show current user's profile

  const ProfilePage({super.key, this.viewUserId});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // ============================================================
  // Luxury UI Theme
  // ============================================================

  final int _currentIndex = -1; // Profile is outside the main tab selection
  int _selectedTabIndex = 0; // 0: Posts, 1: Reels, 2: Tags, 3: Saved
  String selectedPostView = 'My Posts'; // Default tab
  String? _username;
  bool _isLoadingProfile = true; // Track loading state

  // dynamic data from api / data base
  Map<String, dynamic> userProfile = {};

  List<Map<String, dynamic>> myPosts = [];
  List<Map<String, dynamic>> myReels = [];
  List<Map<String, dynamic>> myTagged = [];
  List<Map<String, dynamic>> mySaved = [];
  List<Map<String, dynamic>> mySavedReels = [];
  bool _isLoggedIn = false;
  String? _currentUserId;
  bool _isCurrentUserProfile = true;
  bool _isCheckingLogin = true;

  final PostService postService = PostService();
  final ReelService reelService = ReelService();
  final UserService userService = UserService();

  @override
  void initState() {
    super.initState();
    _initializeProfile();
  }

  String get _effectiveTargetUserId {
    final raw = (widget.viewUserId ?? '').trim();
    if (raw.isNotEmpty) return raw;
    return (_currentUserId ?? '').trim();
  }

  bool get _isEffectiveCurrentUser {
    final target = _effectiveTargetUserId;
    if (target.isEmpty) return true;
    if (_currentUserId != null && _currentUserId!.trim().isNotEmpty) {
      return target == _currentUserId!.trim();
    }
    return widget.viewUserId == null || widget.viewUserId!.trim().isEmpty;
  }

  Future<void> _initializeProfile() async {
    await _checkLoginStatus();
    if (!mounted) return;

    final authService = AuthService();
    final currentUserId = await authService.getUserId();
    if (!mounted) return;

    setState(() {
      _currentUserId = currentUserId;
      _isCurrentUserProfile = _isEffectiveCurrentUser;
    });

    await _loadProfileData(forceRefresh: true);

    final fetchedId =
        userProfile['id']?.toString() ?? userProfile['_id']?.toString();
    if ((widget.viewUserId == null || widget.viewUserId!.trim().isEmpty) &&
        (_currentUserId == null || _currentUserId!.isEmpty) &&
        fetchedId != null &&
        fetchedId.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('userId', fetchedId);
      if (!mounted) return;
      setState(() {
        _currentUserId = fetchedId;
        _isCurrentUserProfile = _isEffectiveCurrentUser;
      });
    }

    await _loadUserPosts();
    await _loadUserReels();
    await _loadTaggedContent();
    await _loadSavedPosts();
    await _loadSavedReels();
  }

  Future<void> _refreshProfileContent() async {
    if (!mounted) return;

    setState(() {
      _isLoadingProfile = true;
    });

    try {
      await _loadProfileData(forceRefresh: true);
      await _loadUserPosts(forceRefresh: true);
      await _loadUserReels(forceRefresh: true);
      await _loadTaggedContent();
      await _loadSavedPosts();
      await _loadSavedReels();
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingProfile = false;
        });
      }
    }
  }

  /// ✅ Check login status
  Future<void> _checkLoginStatus() async {
    final authService = AuthService();
    final isLoggedIn = await authService.isLoggedIn();

    if (!mounted) return;

    setState(() {
      _isLoggedIn = isLoggedIn;
      _isCheckingLogin = false;
    });
  }

  /// ✅ Load profile data from API
  Future<void> _loadProfileData({bool forceRefresh = false}) async {
    try {
      final authService = AuthService();

      // If no viewUserId passed, or it's the same as current user → own profile
      final rawViewId = (widget.viewUserId ?? '').trim();
      final rawCurrentId = (_currentUserId ?? '').trim();
      final isOtherUser =
          rawViewId.isNotEmpty &&
          (rawCurrentId.isEmpty || rawViewId != rawCurrentId);

      var response = isOtherUser
          ? await userService.getUserById(rawViewId, forceRefresh: forceRefresh)
          : await authService.getProfile(forceRefresh: forceRefresh);

      debugPrint('========== PROFILE DEBUG ==========');
      debugPrint('widget.viewUserId: ${widget.viewUserId}');
      debugPrint('_currentUserId: $_currentUserId');
      debugPrint('_effectiveTargetUserId: $_effectiveTargetUserId');
      debugPrint('_isEffectiveCurrentUser: $_isEffectiveCurrentUser');
      debugPrint('rawViewId: $rawViewId');
      debugPrint('rawCurrentId: $rawCurrentId');
      debugPrint('isOtherUser: $isOtherUser');
      debugPrint('===================================');

      debugPrint(
        '🔍 Calling API: ${isOtherUser ? 'getUserById($rawViewId)' : 'getProfile()'}',
      );

      if (response.success) {
        if (!mounted) return;
        setState(() {
          userProfile = response.data ?? {};
          _username = response.data?['username'];
          _isLoadingProfile = false;
          _isCurrentUserProfile = _isEffectiveCurrentUser;
        });
        debugPrint('✅ Profile loaded: ${response.data?['username']}');
        debugPrint(
          '✅ Profile picture URL: ${response.data?['profilePicture']}',
        );
        debugPrint('✅ Full profile data: $userProfile');
      } else {
        debugPrint('❌ Profile load failed: ${response.error}');
        if (!mounted) return;

        final errorText = response.error?.toString() ?? '';
        if (errorText.contains('Session expired') ||
            errorText.contains('Authentication required')) {
          await authService.logout();
          setState(() {
            _isLoggedIn = false;
            _isLoadingProfile = false;
          });
          return;
        }

        debugPrint('🔍 response.success = ${response.success}');
        debugPrint('🔍 response.data = ${response.data}');
        debugPrint('🔍 response.error = ${response.error}');
        setState(() {
          _isLoadingProfile = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading profile: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingProfile = false;
      });
    }
  }

  /// ✅ Load user's posts from API
  Future<void> _loadUserPosts({bool forceRefresh = false}) async {
    if (!_canViewPosts) {
      if (mounted) setState(() => myPosts = []);
      return;
    }
    try {
      final targetUserId = _contentTargetUserId;
      final response = await postService.getUserPosts(
        targetUserId,
        forceRefresh: forceRefresh,
      );
      if (response.success && response.data != null) {
        if (!mounted) return;
        setState(() {
          myPosts = response.data ?? [];
        });
        debugPrint('✅ Loaded ${myPosts.length} posts');
      }
    } catch (e) {
      debugPrint('❌ Error loading posts: $e');
    }
  }

  /// ✅ Load user's reels from API
  Future<void> _loadUserReels({bool forceRefresh = false}) async {
    if (!_canViewReels) {
      if (mounted) setState(() => myReels = []);
      return;
    }
    try {
      final targetUserId = _contentTargetUserId;
      final response = await reelService.getUserReels(
        targetUserId,
        forceRefresh: forceRefresh,
      );
      if (response.success && response.data != null) {
        if (!mounted) return;
        setState(() {
          myReels = response.data ?? [];
        });
        debugPrint('✅ Loaded ${myReels.length} reels');
      }
    } catch (e) {
      debugPrint('❌ Error loading reels: $e');
    }
  }

  String get _contentTargetUserId {
    final viewUserId = (widget.viewUserId ?? '').trim();
    if (viewUserId.isNotEmpty) return viewUserId;

    final currentUserId = (_currentUserId ?? '').trim();
    if (currentUserId.isNotEmpty) return currentUserId;

    return (userProfile['id'] ?? userProfile['_id'] ?? '').toString().trim();
  }

  /// ✅ Load content that mentions the viewed profile user
  Future<void> _loadTaggedContent() async {
    if (!_canViewTagged) {
      if (mounted) setState(() => myTagged = []);
      return;
    }
    try {
      final targetUserId = widget.viewUserId?.isNotEmpty == true
          ? widget.viewUserId!
          : (_currentUserId ?? '');

      if (targetUserId.isEmpty) {
        return;
      }

      final postsResponse = await postService.getAllPosts();
      final reelsResponse = await reelService.getAllReels();

      if (!mounted) return;

      final taggedPosts = <Map<String, dynamic>>[];
      if (postsResponse.success && postsResponse.data != null) {
        for (final post in (postsResponse.data ?? [])) {
          if (containsMentionInAnyField(post, targetUserId)) {
            taggedPosts.add({
              ...post,
              'contentType': 'post',
              'contentLabel': 'Post',
            });
          }
        }
      }

      final taggedReels = <Map<String, dynamic>>[];
      if (reelsResponse.success && reelsResponse.data != null) {
        for (final reel in (reelsResponse.data ?? [])) {
          if (containsMentionInAnyField(reel, targetUserId)) {
            taggedReels.add({
              ...reel,
              'contentType': 'reel',
              'contentLabel': 'Reel',
            });
          }
        }
      }

      final combinedTagged = [...taggedPosts, ...taggedReels]
        ..sort((a, b) {
          final aDate = a['createdAt']?.toString() ?? '';
          final bDate = b['createdAt']?.toString() ?? '';
          return bDate.compareTo(aDate);
        });

      setState(() {
        myTagged = combinedTagged;
      });
    } catch (e) {
      debugPrint('❌ Error loading tagged content: $e');
    }
  }

  /// ✅ Load saved posts from API
  Future<void> _loadSavedPosts() async {
    if (!_canViewSavedPosts) {
      if (mounted) setState(() => mySaved = []);
      return;
    }
    try {
      final response = await postService.getSavedPosts(
        userId: _isCurrentUserProfile ? null : _contentTargetUserId,
      );
      if (response.success && response.data != null) {
        if (!mounted) return;
        setState(() {
          mySaved = response.data ?? [];
        });
        debugPrint('✅ Loaded ${mySaved.length} saved posts');
      }
    } catch (e) {
      debugPrint('❌ Error loading saved posts: $e');
    }
  }

  /// ✅ Load saved reels from API
  Future<void> _loadSavedReels() async {
    if (!_canViewSavedReels) {
      if (mounted) setState(() => mySavedReels = []);
      return;
    }
    try {
      final response = await reelService.getSavedReels(
        userId: _isCurrentUserProfile ? null : _contentTargetUserId,
      );
      if (response.success && response.data != null) {
        if (!mounted) return;
        setState(() {
          mySavedReels = response.data ?? [];
        });
        debugPrint('✅ Loaded ${mySavedReels.length} saved reels');
      }
    } catch (e) {
      debugPrint('❌ Error loading saved reels: $e');
    }
  }

  void _refreshSavedContent() {
    _loadSavedPosts();
    _loadSavedReels();
  }

  bool get _otherUserIsFollowing {
    return userProfile['isFollowing'] == true;
  }

  bool get _otherUserFollowRequestPending {
    return userProfile['hasPendingFollowRequest'] == true;
  }

  bool get _hasIncomingFollowRequest {
    return userProfile['hasIncomingFollowRequest'] == true;
  }

  bool get _canViewPosts =>
      _isCurrentUserProfile || userProfile['canViewPosts'] != false;

  bool get _canViewReels =>
      _isCurrentUserProfile || userProfile['canViewReels'] != false;

  bool get _canViewTagged =>
      _isCurrentUserProfile || userProfile['canViewTagged'] != false;

  bool get _canViewSavedPosts =>
      _isCurrentUserProfile || userProfile['canViewSavedPosts'] == true;

  bool get _canViewSavedReels =>
      _isCurrentUserProfile || userProfile['canViewSavedReels'] == true;

  bool get _canViewFollowers =>
      _isCurrentUserProfile || userProfile['canViewFollowers'] != false;

  bool get _canViewFollowing =>
      _isCurrentUserProfile || userProfile['canViewFollowing'] != false;

  Future<void> _followUser() async {
    if (widget.viewUserId == null || widget.viewUserId!.isEmpty) return;

    final response = await userService.followUser(widget.viewUserId!);
    if (response.success && response.data != null) {
      if (!mounted) return;
      final requestPending = response.data?['followRequestPending'] == true;
      setState(() {
        userProfile['hasPendingFollowRequest'] = requestPending;
        if (!requestPending) {
          userProfile['isFollowing'] = true;
          final int currentFollowers =
              int.tryParse(userProfile['followers']?.toString() ?? '0') ?? 0;
          userProfile['followers'] = currentFollowers + 1;
        }
      });
      _showLuxurySnackBar(
        message: requestPending
            ? 'Follow request sent.'
            : 'Followed successfully!',
        icon: requestPending
            ? Icons.schedule_send_rounded
            : Icons.person_add_alt_1_rounded,
        accentColor: AppColors.profileAccentGreen,
      );
    } else {
      _showLuxurySnackBar(
        message: response.error ?? 'Failed to follow user',
        icon: Icons.error_outline_rounded,
        accentColor: AppColors.charcoalDanger,
      );
    }
  }

  Future<void> _unfollowUser() async {
    if (widget.viewUserId == null || widget.viewUserId!.isEmpty) return;

    final response = await userService.unfollowUser(widget.viewUserId!);
    if (response.success && response.data != null) {
      if (!mounted) return;
      final wasFollowing = _otherUserIsFollowing;
      setState(() {
        userProfile['hasPendingFollowRequest'] = false;
        userProfile['isFollowing'] = false;
        if (wasFollowing) {
          final int currentFollowers =
              int.tryParse(userProfile['followers']?.toString() ?? '0') ?? 0;
          userProfile['followers'] = currentFollowers > 0
              ? currentFollowers - 1
              : 0;
        }
      });
      _showLuxurySnackBar(
        message: wasFollowing
            ? 'Unfollowed successfully'
            : 'Follow request cancelled',
        icon: Icons.person_remove_alt_1_rounded,
        accentColor: AppColors.luxuryGold,
      );
    } else {
      _showLuxurySnackBar(
        message: response.error ?? 'Failed to unfollow user',
        icon: Icons.error_outline_rounded,
        accentColor: AppColors.charcoalDanger,
      );
    }
  }

  Future<void> _acceptIncomingFollowRequest() async {
    final requesterId = widget.viewUserId;
    if (requesterId == null || requesterId.isEmpty) return;

    final permissions = await _showProfilePermissionDialog(
      const [],
      actionLabel: 'Approve',
    );
    if (permissions == null) return;

    final response = await userService.approveFollowRequest(
      requesterId,
      permissions,
    );
    if (!mounted) return;
    if (!response.success) {
      _showLuxurySnackBar(
        message: response.error ?? 'Unable to accept follow request.',
        icon: Icons.error_outline_rounded,
        accentColor: AppColors.charcoalDanger,
      );
      return;
    }

    setState(() {
      userProfile['hasIncomingFollowRequest'] = false;
      userProfile['isFollowing'] = true;
    });
    await _loadProfileData(forceRefresh: true);
  }

  Future<void> _declineIncomingFollowRequest() async {
    final requesterId = widget.viewUserId;
    if (requesterId == null || requesterId.isEmpty) return;

    final response = await userService.rejectFollowRequest(requesterId);
    if (!mounted) return;
    if (!response.success) {
      _showLuxurySnackBar(
        message: response.error ?? 'Unable to decline follow request.',
        icon: Icons.error_outline_rounded,
        accentColor: AppColors.charcoalDanger,
      );
      return;
    }

    setState(() {
      userProfile['hasIncomingFollowRequest'] = false;
    });
    await _loadProfileData(forceRefresh: true);
  }

  Future<List<String>?> _showProfilePermissionDialog(
    List<String> initialPermissions, {
    required String actionLabel,
  }) async {
    const categories = <String, String>{
      'posts': 'Posts',
      'reels': 'Reels',
      'savedPosts': 'Saved posts',
      'savedReels': 'Saved reels',
      'tagged': 'Tagged content',
      'followers': 'Followers list',
      'following': 'Following list',
    };
    final selected = initialPermissions.toSet();
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: AppColors.profileBackgroundDeepBlue,
          title: Text(
            actionLabel == 'Approve'
                ? 'Choose follower access'
                : 'Manage follower access',
            style: const TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Select which parts of your profile this follower can view. No selection means no private sections are shared.',
                    style: TextStyle(color: AppColors.luxuryTextSecondary),
                  ),
                  const SizedBox(height: 8),
                  ...categories.entries.map(
                    (entry) => CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        entry.value,
                        style: const TextStyle(color: Colors.white),
                      ),
                      value: selected.contains(entry.key),
                      activeColor: AppColors.luxuryPrimary,
                      onChanged: (enabled) => setDialogState(() {
                        if (enabled == true) {
                          selected.add(entry.key);
                        } else {
                          selected.remove(entry.key);
                        }
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
    return approved == true ? selected.toList() : null;
  }

  Future<void> _showFollowRequests() async {
    final response = await userService.getFollowRequests();
    if (!mounted) return;
    if (!response.success || response.data == null) {
      _showLuxurySnackBar(
        message: response.error ?? 'Unable to load follow requests.',
        icon: Icons.error_outline_rounded,
        accentColor: AppColors.charcoalDanger,
      );
      return;
    }

    final requests = List<Map<String, dynamic>>.from(response.data!);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.profileBackgroundDeepBlue,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Follow requests',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                if (requests.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Text(
                        'No pending requests.',
                        style: TextStyle(color: AppColors.luxuryTextSecondary),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: requests.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final request = requests[index];
                        final requesterId = request['id']?.toString() ?? '';
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage:
                                request['profilePicture']
                                        ?.toString()
                                        .isNotEmpty ==
                                    true
                                ? NetworkImage(
                                    getAbsoluteImageUrl(
                                      request['profilePicture'].toString(),
                                    ),
                                  )
                                : null,
                            child:
                                request['profilePicture']
                                        ?.toString()
                                        .isNotEmpty ==
                                    true
                                ? null
                                : const Icon(Icons.person),
                          ),
                          title: Text(
                            request['username']?.toString() ?? 'User',
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            request['fullName']?.toString() ?? '',
                            style: const TextStyle(
                              color: AppColors.luxuryTextSecondary,
                            ),
                          ),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                tooltip: 'Approve and choose access',
                                onPressed: requesterId.isEmpty
                                    ? null
                                    : () async {
                                        final permissions =
                                            await _showProfilePermissionDialog(
                                              const [],
                                              actionLabel: 'Approve',
                                            );
                                        if (permissions == null) return;
                                        final result = await userService
                                            .approveFollowRequest(
                                              requesterId,
                                              permissions,
                                            );
                                        if (!mounted) return;
                                        if (!result.success) {
                                          _showLuxurySnackBar(
                                            message:
                                                result.error ??
                                                'Unable to approve request.',
                                            icon: Icons.error_outline_rounded,
                                            accentColor:
                                                AppColors.charcoalDanger,
                                          );
                                          return;
                                        }
                                        setSheetState(
                                          () => requests.removeAt(index),
                                        );
                                        await _loadProfileData(
                                          forceRefresh: true,
                                        );
                                      },
                                icon: const Icon(
                                  Icons.check_circle_outline,
                                  color: AppColors.profileAccentGreen,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Decline request',
                                onPressed: requesterId.isEmpty
                                    ? null
                                    : () async {
                                        final result = await userService
                                            .rejectFollowRequest(requesterId);
                                        if (!mounted) return;
                                        if (!result.success) {
                                          _showLuxurySnackBar(
                                            message:
                                                result.error ??
                                                'Unable to decline request.',
                                            icon: Icons.error_outline_rounded,
                                            accentColor:
                                                AppColors.charcoalDanger,
                                          );
                                          return;
                                        }
                                        setSheetState(
                                          () => requests.removeAt(index),
                                        );
                                        await _loadProfileData(
                                          forceRefresh: true,
                                        );
                                      },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.charcoalDanger,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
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

  /// ✅ Upload profile picture
  Future<void> _uploadProfilePicture() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image == null) return;

    // Show loading
    if (mounted) {
      _showLuxurySnackBar(
        message: 'Uploading profile picture...',
        icon: Icons.cloud_upload_rounded,
        accentColor: AppColors.luxuryBlue,
        duration: const Duration(seconds: 10),
      );
    }

    try {
      final authService = AuthService();
      final response = await authService.uploadProfilePicture(File(image.path));

      if (response.success) {
        // Reload profile data
        await _loadProfileData();

        if (mounted) {
          _showLuxurySnackBar(
            message: 'Profile picture updated successfully',
            icon: Icons.check_circle_outline_rounded,
            accentColor: AppColors.profileAccentGreen,
          );
        }
      } else {
        if (mounted) {
          _showLuxurySnackBar(
            message: response.error ?? 'Unable to update profile picture',
            icon: Icons.error_outline_rounded,
            accentColor: AppColors.charcoalDanger,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _showLuxurySnackBar(
          message: 'Upload failed: $e',
          icon: Icons.error_outline_rounded,
          accentColor: AppColors.charcoalDanger,
        );
      }
    }
  }

  void _showLuxurySnackBar({
    required String message,
    IconData icon = Icons.info_outline_rounded,
    Color accentColor = AppColors.luxuryPrimary,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          padding: EdgeInsets.zero,
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.profileAccentDarkBlueShade2,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accentColor.withValues(alpha: 0.32)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accentColor, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    message,
                    style: const TextStyle(
                      color: AppColors.luxuryTextPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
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

  Widget _buildAuthenticationLoadingScreen() {
    return Scaffold(
      backgroundColor: AppColors.luxuryBackground,
      body: Stack(
        children: [_buildLuxuryBackground(), _buildProfileSkeleton()],
      ),
    );
  }

  Widget _buildProfileSkeleton() {
    return AnimatedSkeleton(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 90, 16, 30),
        child: Column(
          children: [
            const SkeletonBox(width: 104, height: 104, radius: 52),
            const SizedBox(height: 16),
            const SkeletonBox(width: 150, height: 18),
            const SizedBox(height: 10),
            const SkeletonBox(width: 230, height: 11),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                SkeletonBox(width: 82, height: 38, radius: 14),
                SizedBox(width: 10),
                SkeletonBox(width: 82, height: 38, radius: 14),
                SizedBox(width: 10),
                SkeletonBox(width: 82, height: 38, radius: 14),
              ],
            ),
            const SizedBox(height: 28),
            const SkeletonBox(width: double.infinity, height: 52, radius: 16),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 6,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 7,
                crossAxisSpacing: 7,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (_, __) =>
                  const SkeletonBox(height: 120, radius: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileLoadingOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: true,
        child: Container(
          color: AppColors.luxuryBackground,
          child: _buildProfileSkeleton(),
        ),
      ),
    );
  }

  Widget _buildLuxuryBackground() {
    return Positioned.fill(
      child: Stack(
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.profileAccentDeepNavy,
                  AppColors.luxuryBackground,
                  AppColors.profileAccentDeepBlue,
                ],
              ),
            ),
            child: SizedBox.expand(),
          ),

          Positioned(
            top: -120,
            right: -80,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.luxuryPurple.withValues(alpha: 0.12),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.luxuryPurple.withValues(alpha: 0.10),
                    blurRadius: 100,
                    spreadRadius: 30,
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            top: 260,
            left: -120,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.luxuryPrimary.withValues(alpha: 0.08),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.luxuryPrimary.withValues(alpha: 0.08),
                    blurRadius: 100,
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

  Widget _buildLuxuryAppBarButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Ink(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Icon(icon, size: 21, color: AppColors.luxuryTextPrimary),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileAvatar(bool hasProfilePicture) {
    final fullName = userProfile['fullName']?.toString().trim() ?? '';
    final username = userProfile['username']?.toString().trim() ?? '';
    final avatarName = fullName.isNotEmpty && fullName != 'Yaarox Member'
        ? fullName
        : (username.isNotEmpty ? username : 'Y');

    return GestureDetector(
      onTap: _isCurrentUserProfile ? _uploadProfilePicture : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 112,
            height: 112,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.luxuryGold,
                  AppColors.luxuryPrimary,
                  AppColors.luxuryGold,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.luxuryPrimary.withValues(alpha: 0.25),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.luxuryBackground,
              ),
              child: CircleAvatar(
                radius: 45,
                backgroundColor: AppColors.profileBackgroundGreen,
                backgroundImage: hasProfilePicture
                    ? NetworkImage(
                        getAbsoluteImageUrl(userProfile['profilePicture']),
                      )
                    : null,
                onBackgroundImageError: hasProfilePicture
                    ? (exception, stackTrace) {
                        debugPrint('❌ Image load error: $exception');
                        debugPrint(
                          'Profile picture URL: '
                          '${userProfile['profilePicture']}',
                        );
                        debugPrint(
                          'Absolute URL: '
                          '${getAbsoluteImageUrl(userProfile["profilePicture"])}',
                        );
                      }
                    : null,
                child: hasProfilePicture
                    ? null
                    : Text(
                        avatarName.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 48,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
              ),
            ),
          ),

          if (_isCurrentUserProfile)
            Positioned(
              right: -1,
              bottom: 2,
              child: Container(
                width: 33,
                height: 33,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.luxuryPrimary,
                      AppColors.profileGradientOrange,
                    ],
                  ),
                  border: Border.all(
                    color: AppColors.luxuryBackground,
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.luxuryPrimary.withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLuxuryStat({
    required String value,
    required String label,
    required VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.luxuryTextPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.luxuryTextSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileStatDivider() {
    return Container(
      width: 1,
      height: 43,
      color: Colors.white.withValues(alpha: 0.10),
    );
  }

  bool _isUserVerified(Map<String, dynamic> user) {
    final status =
        (user['verificationStatus'] ?? user['verification_status'] ?? '')
            .toString()
            .toLowerCase();
    return status == 'verified' || user['isVerified'] == true;
  }

  String _profileContentCount(dynamic value, int fallback) {
    final count = int.tryParse(value?.toString() ?? '') ?? 0;
    return (count > 0 ? count : fallback).toString();
  }

  Widget _buildVerifiedBadge() {
    return const Icon(
      Icons.verified_rounded,
      color: AppColors.homeLuxuryCyan,
      size: 18,
    );
  }

  Widget _buildLuxuryProfileHeader(bool hasProfilePicture) {
    final rawFullName = userProfile['fullName']?.toString().trim() ?? '';
    final rawUsername = userProfile['username']?.toString().trim() ?? '';
    final displayName =
        (rawFullName.isNotEmpty && rawFullName != 'Yaarox Member')
        ? rawFullName
        : (rawUsername.isNotEmpty ? rawUsername : 'Yaarox Member');
    final bio = userProfile['bio']?.toString().trim() ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildProfileAvatar(hasProfilePicture),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.luxuryTextPrimary,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      bio.isNotEmpty ? bio : 'Your short bio goes here...',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.profileTextLightOrange,
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),
          Container(
            decoration: BoxDecoration(
              color: AppColors.luxurySurface.withValues(alpha: 0.68),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                _buildLuxuryStat(
                  value: _canViewPosts
                      ? _profileContentCount(
                          userProfile['posts'],
                          myPosts.length,
                        )
                      : '—',
                  label: 'Post',
                  onTap: _canViewPosts ? () {} : null,
                ),
                _buildProfileStatDivider(),
                _buildLuxuryStat(
                  value: _canViewReels
                      ? _profileContentCount(
                          userProfile['reels'],
                          myReels.length,
                        )
                      : '—',
                  label: 'Reel',
                  onTap: _canViewReels ? () {} : null,
                ),
                _buildProfileStatDivider(),
                _buildLuxuryStat(
                  value: _canViewFollowers
                      ? (userProfile['followers'] ?? 0).toString()
                      : '—',
                  label: 'Followers',
                  onTap: _canViewFollowers
                      ? () => _showFollowList('followers')
                      : null,
                ),
                _buildProfileStatDivider(),
                _buildLuxuryStat(
                  value: _canViewFollowing
                      ? (userProfile['following'] ?? 0).toString()
                      : '—',
                  label: 'Following',
                  onTap: _canViewFollowing
                      ? () => _showFollowList('following')
                      : null,
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          _isCurrentUserProfile
              ? _buildCurrentUserProfileActions()
              : _buildOtherUserProfileActions(),
        ],
      ),
    );
  }

  Widget _buildCurrentUserProfileActions() {
    final profileId =
        (_currentUserId ?? userProfile['_id'] ?? widget.viewUserId ?? '')
            .toString();
    final profileName =
        userProfile['username']?.toString().trim().isNotEmpty == true
        ? userProfile['username'].toString()
        : userProfile['fullName']?.toString().trim().isNotEmpty == true
        ? userProfile['fullName'].toString()
        : 'My Profile';
    final profileImage = userProfile['profilePicture']?.toString() ?? '';

    final pendingFollowRequests =
        int.tryParse(userProfile['pendingFollowRequests']?.toString() ?? '0') ??
        0;
    return Column(
      children: [
        if (pendingFollowRequests > 0) ...[
          SizedBox(
            width: double.infinity,
            height: 45,
            child: OutlinedButton.icon(
              onPressed: _showFollowRequests,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: Text('Follow requests ($pendingFollowRequests)'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.luxuryPrimary,
                side: const BorderSide(color: AppColors.luxuryBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 47,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            EditProfilePage(userProfile: userProfile),
                      ),
                    );

                    if (result == true) {
                      await _loadProfileData();
                    }
                  },
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Edit Profile'),
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: AppColors.luxuryPrimary,
                    foregroundColor: AppColors.profileForegroundDeepBlack,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 47,
                child: OutlinedButton.icon(
                  onPressed: _showProfileAnalyticsOptions,
                  icon: const Icon(Icons.insights_rounded, size: 18),
                  label: const Text('Analytics'),
                  style: OutlinedButton.styleFrom(
                    elevation: 0,
                    foregroundColor: AppColors.luxuryPrimary,
                    side: const BorderSide(color: AppColors.luxuryBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ProfileMenuWidget(
              profileId: profileId,
              profileName: profileName,
              profileImage: profileImage,
              isCurrentUserProfile: true,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showProfileAnalyticsOptions() async {
    if (!_isCurrentUserProfile) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AnalyticsPage()),
      );
      return;
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.profileBackgroundDeepBlue,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Analytics',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Choose how you want to view your creator insights.',
                style: TextStyle(
                  color: AppColors.luxuryTextSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              _analyticsOptionTile(
                context,
                icon: Icons.insights_rounded,
                title: 'Creator overview',
                subtitle: 'Combined posts and reels analytics',
                value: 'owner',
              ),
              _analyticsOptionTile(
                context,
                icon: Icons.grid_view_rounded,
                title: 'Post analytics',
                subtitle: 'See analytics for all your posts',
                value: 'posts',
              ),
              _analyticsOptionTile(
                context,
                icon: Icons.movie_creation_outlined,
                title: 'Reel analytics',
                subtitle: 'See analytics for all your reels',
                value: 'reels',
              ),
              _analyticsOptionTile(
                context,
                icon: Icons.search_rounded,
                title: 'Select specific post/reel',
                subtitle: 'Choose a single item for engagement insights',
                value: 'select',
              ),
              const SizedBox(height: 18),
            ],
          ),
        );
      },
    );

    if (!mounted) return;

    if (action == null) return;

    if (action == 'owner') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AnalyticsPage()),
      );
      return;
    }

    if (action == 'posts') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const AnalyticsPage(contentType: 'post'),
        ),
      );
      return;
    }

    if (action == 'reels') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const AnalyticsPage(contentType: 'reel'),
        ),
      );
      return;
    }

    if (action == 'select') {
      _showSelectContentAnalyticsDialog();
    }
  }

  Future<void> _showFollowList(String type) async {
    final userIdToLoad = widget.viewUserId?.toString().isNotEmpty == true
        ? widget.viewUserId!
        : _currentUserId ?? '';
    if (userIdToLoad.isEmpty) return;

    final isFollowers = type == 'followers';
    final title = isFollowers ? 'Followers' : 'Following';
    final UserService userService = UserService();
    final List<Map<String, dynamic>> followUsers = [];
    bool hasLoaded = false;
    bool isLoading = false;
    String errorMessage = '';

    Future<void> loadFollowUsers(StateSetter setter) async {
      setter(() {
        isLoading = true;
        errorMessage = '';
      });

      final response = isFollowers
          ? await userService.getFollowers(userIdToLoad)
          : await userService.getFollowing(userIdToLoad);

      if (!mounted) return;
      if (response.success && response.data != null) {
        setter(() {
          followUsers
            ..clear()
            ..addAll(response.data!);
          isLoading = false;
          errorMessage = '';
        });
      } else {
        setter(() {
          followUsers.clear();
          isLoading = false;
          errorMessage = response.error ?? 'Failed to load $title';
        });
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setter) {
            if (!hasLoaded) {
              hasLoaded = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                loadFollowUsers(setter);
              });
            }

            return Container(
              height: MediaQuery.of(sheetContext).size.height * 0.78,
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
              ),
              decoration: const BoxDecoration(
                color: AppColors.darkGoldSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (isLoading) ...[
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ] else if (errorMessage.isNotEmpty) ...[
                    Expanded(
                      child: Center(
                        child: Text(
                          errorMessage,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ] else if (followUsers.isEmpty) ...[
                    Expanded(
                      child: Center(
                        child: Text(
                          'No $title found',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    Expanded(
                      child: ListView.separated(
                        itemCount: followUsers.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final user = followUsers[index];
                          final userId =
                              user['_id']?.toString() ??
                              user['id']?.toString() ??
                              user['userId']?.toString() ??
                              '';
                          final username =
                              user['username']?.toString() ??
                              user['fullName']?.toString() ??
                              'Unknown';
                          final fullName = user['fullName']?.toString() ?? '';
                          final profilePicture =
                              user['profilePicture']?.toString() ?? '';

                          return Container(
                            decoration: BoxDecoration(
                              color: AppColors.profileAccentDarkBlueShade1,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              leading: CircleAvatar(
                                radius: 24,
                                backgroundColor:
                                    AppColors.profileBackgroundDarkBlue,
                                backgroundImage: profilePicture.isNotEmpty
                                    ? NetworkImage(
                                        getAbsoluteImageUrl(profilePicture),
                                      )
                                    : null,
                                child: profilePicture.isEmpty
                                    ? const Icon(
                                        Icons.person_rounded,
                                        color: Colors.white54,
                                      )
                                    : null,
                              ),
                              title: Text(
                                username,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: fullName.isNotEmpty
                                  ? Text(
                                      fullName,
                                      style: const TextStyle(
                                        color: AppColors.luxuryTextSecondary,
                                        fontSize: 13,
                                      ),
                                    )
                                  : null,
                              trailing: _isCurrentUserProfile
                                  ? PopupMenuButton<String>(
                                      tooltip: 'Manage follower access',
                                      icon: const Icon(
                                        Icons.more_vert_rounded,
                                        color: Colors.white70,
                                      ),
                                      itemBuilder: (context) => [
                                        PopupMenuItem(
                                          value: 'permissions',
                                          enabled:
                                              isFollowers ||
                                              user['isFollowerOfYou'] == true,
                                          child: Text(
                                            isFollowers ||
                                                    user['isFollowerOfYou'] ==
                                                        true
                                                ? 'Manage profile access'
                                                : 'Not your follower',
                                          ),
                                        ),
                                        const PopupMenuItem(
                                          value: 'remove',
                                          child: Text(
                                            'Remove from both sides',
                                            style: TextStyle(
                                              color: AppColors.charcoalDanger,
                                            ),
                                          ),
                                        ),
                                      ],
                                      onSelected: (action) async {
                                        if (action == 'remove' &&
                                            userId.isNotEmpty) {
                                          final confirmed = await showDialog<bool>(
                                            context: sheetContext,
                                            builder: (dialogContext) => AlertDialog(
                                              backgroundColor: AppColors
                                                  .darkGoldSurfaceLight,
                                              title: const Text(
                                                'Remove connection?',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                ),
                                              ),
                                              content: Text(
                                                'Remove $username from both followers and following lists?',
                                                style: const TextStyle(
                                                  color: AppColors
                                                      .luxuryTextSecondary,
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                        dialogContext,
                                                        false,
                                                      ),
                                                  child: const Text('Cancel'),
                                                ),
                                                FilledButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                        dialogContext,
                                                        true,
                                                      ),
                                                  style: FilledButton.styleFrom(
                                                    backgroundColor: AppColors
                                                        .charcoalDanger,
                                                  ),
                                                  child: const Text('Remove'),
                                                ),
                                              ],
                                            ),
                                          );
                                          if (confirmed != true) return;
                                          final result = await userService
                                              .removeFollowConnection(userId);
                                          if (!mounted) return;
                                          if (!result.success) {
                                            _showLuxurySnackBar(
                                              message:
                                                  result.error ??
                                                  'Unable to remove connection.',
                                              icon: Icons.error_outline_rounded,
                                              accentColor:
                                                  AppColors.charcoalDanger,
                                            );
                                            return;
                                          }
                                          _showLuxurySnackBar(
                                            message: 'Removed from both sides.',
                                            icon: Icons.person_remove_rounded,
                                            accentColor:
                                                AppColors.profileAccentGreen,
                                          );
                                          await loadFollowUsers(setter);
                                          await _loadProfileData(
                                            forceRefresh: true,
                                          );
                                          return;
                                        }
                                        if (action != 'permissions' ||
                                            userId.isEmpty) {
                                          return;
                                        }
                                        final permissions =
                                            await _showProfilePermissionDialog(
                                              List<String>.from(
                                                user['permissions'] as List? ??
                                                    const [],
                                              ),
                                              actionLabel: 'Save',
                                            );
                                        if (permissions == null) return;
                                        final result = await userService
                                            .updateFollowerPermissions(
                                              userId,
                                              permissions,
                                            );
                                        if (!mounted) return;
                                        if (!result.success) {
                                          _showLuxurySnackBar(
                                            message:
                                                result.error ??
                                                'Unable to update access.',
                                            icon: Icons.error_outline_rounded,
                                            accentColor:
                                                AppColors.charcoalDanger,
                                          );
                                          return;
                                        }
                                        _showLuxurySnackBar(
                                          message: 'Profile access updated.',
                                          icon: Icons.check_circle_outline,
                                          accentColor:
                                              AppColors.profileAccentGreen,
                                        );
                                        await loadFollowUsers(setter);
                                      },
                                    )
                                  : null,
                              onTap: userId.isNotEmpty
                                  ? () {
                                      if (userId != _currentUserId) {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ProfilePage(viewUserId: userId),
                                          ),
                                        );
                                      }
                                    }
                                  : null,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _analyticsOptionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: () => Navigator.pop(context, value),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        tileColor: AppColors.luxurySurface,
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.profileAccentMutedBlue,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: AppColors.luxuryPrimary, size: 22),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.luxuryTextSecondary,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Future<void> _showSelectContentAnalyticsDialog() async {
    final selectedType = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.profileBackgroundDeepBlue,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select content type',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              _analyticsOptionTile(
                context,
                icon: Icons.grid_view_rounded,
                title: 'Post',
                subtitle: 'Pick a post for detailed analytics',
                value: 'post',
              ),
              _analyticsOptionTile(
                context,
                icon: Icons.movie_creation_outlined,
                title: 'Reel',
                subtitle: 'Pick a reel for detailed analytics',
                value: 'reel',
              ),
            ],
          ),
        );
      },
    );

    if (selectedType == null) return;

    final contentList = selectedType == 'post' ? myPosts : myReels;
    if (!mounted) return;
    final itemId = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.profileBackgroundDeepBlue,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                selectedType == 'post' ? 'Select a post' : 'Select a reel',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (contentList.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    selectedType == 'post'
                        ? 'No posts available yet.'
                        : 'No reels available yet.',
                    style: const TextStyle(
                      color: AppColors.luxuryTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                )
              else
                ...contentList.take(6).map((item) {
                  final title = selectedType == 'post'
                      ? (item['caption'] ?? item['title'] ?? 'Untitled Post')
                            .toString()
                      : (item['caption'] ?? item['title'] ?? 'Untitled Reel')
                            .toString();
                  final views = item['views'] ?? 0;
                  return ListTile(
                    onTap: () => Navigator.pop(
                      context,
                      item['_id']?.toString() ?? item['id']?.toString(),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    tileColor: AppColors.luxurySurface,
                    title: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      '$views views',
                      style: const TextStyle(
                        color: AppColors.luxuryTextSecondary,
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
    if (!mounted) return;
    if (itemId == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            AnalyticsPage(contentType: selectedType, contentId: itemId),
      ),
    );
  }

  Widget _buildOtherUserProfileActions() {
    final isFollowPending = _otherUserFollowRequestPending;
    final isFollowingOrPending = _otherUserIsFollowing || isFollowPending;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 47,
                child: ElevatedButton.icon(
                  onPressed: () {
                    final otherUserId = widget.viewUserId;

                    if (otherUserId != null && otherUserId.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatPage(
                            userName: userProfile['username'] ?? 'Chat',
                            otherUserId: otherUserId,
                            userImage: userProfile['profilePicture']
                                ?.toString(),
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                  label: const Text('Message'),
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: AppColors.luxuryPurple,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: SizedBox(
                height: 47,
                child: _hasIncomingFollowRequest
                    ? Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _declineIncomingFollowRequest,
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                foregroundColor: AppColors.charcoalDanger,
                                side: const BorderSide(
                                  color: AppColors.charcoalDanger,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: const Text(
                                'Decline',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _acceptIncomingFollowRequest,
                              style: ElevatedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                elevation: 0,
                                backgroundColor: AppColors.profileAccentGreen,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: const Text(
                                'Accept',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      )
                    : ElevatedButton.icon(
                        onPressed: _otherUserIsFollowing || isFollowPending
                            ? _unfollowUser
                            : _followUser,
                        icon: Icon(
                          isFollowPending
                              ? Icons.cancel_outlined
                              : _otherUserIsFollowing
                              ? Icons.people_alt_rounded
                              : Icons.person_add_alt_1_rounded,
                          size: 18,
                        ),
                        label: Text(
                          isFollowPending
                              ? 'Cancel request'
                              : _otherUserIsFollowing
                              ? 'Following'
                              : 'Follow',
                        ),
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: isFollowingOrPending
                              ? AppColors.luxurySurfaceLight
                              : AppColors.luxuryPrimary,
                          foregroundColor: isFollowingOrPending
                              ? AppColors.luxuryTextPrimary
                              : AppColors.profileForegroundDeepBlack,
                          side: BorderSide(
                            color: isFollowingOrPending
                                ? AppColors.luxuryBorder
                                : Colors.transparent,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              ),
            ),

            const SizedBox(width: 10),

            ProfileMenuWidget(
              profileId:
                  (widget.viewUserId ??
                          userProfile['_id'] ??
                          _currentUserId ??
                          '')
                      .toString(),
              profileName:
                  userProfile['username']?.toString().trim().isNotEmpty == true
                  ? userProfile['username'].toString()
                  : userProfile['fullName']?.toString().trim().isNotEmpty ==
                        true
                  ? userProfile['fullName'].toString()
                  : 'User Profile',
              profileImage: userProfile['profilePicture']?.toString() ?? '',
              isCurrentUserProfile: false,
            ),
          ],
        ),

        const SizedBox(height: 12),

        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.luxuryBlue.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.visibility_outlined,
                size: 15,
                color: AppColors.luxuryBlue,
              ),
            ),
            const SizedBox(width: 9),
            const Text(
              'View-only profile',
              style: TextStyle(
                color: AppColors.luxuryTextSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSectionTitle({
    required String title,
    String? subtitle,
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          if (icon != null)
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.luxuryPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: AppColors.luxuryPrimary.withValues(alpha: 0.18),
                ),
              ),
              child: Icon(icon, size: 19, color: AppColors.luxuryPrimary),
            ),
          if (icon != null) const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.luxuryTextPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.luxuryTextSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLuxuryEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 42),
      decoration: BoxDecoration(
        color: AppColors.luxurySurface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  AppColors.luxuryPrimary.withValues(alpha: 0.18),
                  AppColors.luxuryPurple.withValues(alpha: 0.12),
                ],
              ),
              border: Border.all(
                color: AppColors.luxuryPrimary.withValues(alpha: 0.18),
              ),
            ),
            child: Icon(icon, size: 30, color: AppColors.luxuryPrimary),
          ),
          const SizedBox(height: 17),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.luxuryTextPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.luxuryTextSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLuxuryProfileTabs() {
    final tabs = <Map<String, dynamic>>[
      {'icon': Icons.grid_view_rounded, 'label': 'Posts', 'index': 0},
      {'icon': Icons.smart_display_rounded, 'label': 'Reels', 'index': 1},
      {'icon': Icons.person_pin_rounded, 'label': 'Tagged', 'index': 2},
      if (_isCurrentUserProfile || _canViewSavedPosts || _canViewSavedReels)
        {'icon': Icons.bookmark_rounded, 'label': 'Saved', 'index': 3},
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.luxurySurface.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: tabs.map((tab) {
          final int index = tab['index'] as int;
          final bool isSelected = _selectedTabIndex == index;

          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedTabIndex = index;
                });
                if (index == 3) {
                  _refreshSavedContent();
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                height: 52,
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? const LinearGradient(
                          colors: [
                            AppColors.luxuryPrimary,
                            AppColors.profileGradientOrange,
                          ],
                        )
                      : null,
                  color: isSelected ? null : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.luxuryPrimary.withValues(
                              alpha: 0.22,
                            ),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tab['icon'] as IconData,
                      size: 20,
                      color: isSelected
                          ? AppColors.profileAccentDeepBlack
                          : AppColors.luxuryTextSecondary,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tab['label'].toString(),
                      style: TextStyle(
                        color: isSelected
                            ? AppColors.profileAccentDeepBlack
                            : AppColors.luxuryTextSecondary,
                        fontSize: 10,
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLuxuryLoginRequiredScreen() {
    return Scaffold(
      backgroundColor: AppColors.luxuryBackground,
      body: Stack(
        children: [
          _buildLuxuryBackground(),

          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 16, 0),
                  child: Row(
                    children: [
                      _buildLuxuryAppBarButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          }
                        },
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Profile',
                        style: TextStyle(
                          color: AppColors.luxuryTextPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(22),
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxWidth: 430),
                        padding: const EdgeInsets.fromLTRB(24, 34, 24, 28),
                        decoration: BoxDecoration(
                          color: AppColors.luxurySurface.withValues(
                            alpha: 0.90,
                          ),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.07),
                              Colors.white.withValues(alpha: 0.025),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.38),
                              blurRadius: 32,
                              offset: const Offset(0, 18),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 98,
                              height: 98,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.luxuryPrimary.withValues(
                                      alpha: 0.18,
                                    ),
                                    AppColors.luxuryPurple.withValues(
                                      alpha: 0.18,
                                    ),
                                  ],
                                ),
                                border: Border.all(
                                  color: AppColors.luxuryPrimary.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.luxuryPrimary.withValues(
                                      alpha: 0.14,
                                    ),
                                    blurRadius: 28,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.lock_person_rounded,
                                size: 43,
                                color: AppColors.luxuryPrimary,
                              ),
                            ),

                            const SizedBox(height: 24),

                            const Text(
                              'Login Required',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.luxuryTextPrimary,
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),

                            const SizedBox(height: 10),

                            const Text(
                              'Please login to view your profile, posts, reels and saved memories.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.luxuryTextSecondary,
                                fontSize: 14,
                                height: 1.55,
                              ),
                            ),

                            const SizedBox(height: 26),

                            Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                color: AppColors.luxurySurfaceLight.withValues(
                                  alpha: 0.72,
                                ),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.06),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 21,
                                    color: AppColors.luxuryBlue,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Your account keeps your profile and activity secure.',
                                      style: TextStyle(
                                        color: AppColors.luxuryTextSecondary,
                                        fontSize: 12,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 24),

                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const LoginPage(),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.login_rounded, size: 20),
                                label: const Text('Go to Login'),
                                style: ElevatedButton.styleFrom(
                                  elevation: 0,
                                  backgroundColor: AppColors.luxuryPrimary,
                                  foregroundColor:
                                      AppColors.profileAccentDeepBlack,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(17),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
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

  @override
  Widget build(BuildContext context) {
    final bool hasProfilePicture =
        userProfile['profilePicture'] != null &&
        userProfile['profilePicture'].toString().isNotEmpty;

    if (_isCheckingLogin) {
      return _buildAuthenticationLoadingScreen();
    }

    // ✅ If NOT logged in - show login required screen
    if (!_isLoggedIn) {
      return _buildLuxuryLoginRequiredScreen();
    }

    // ✅ If logged in - show normal profile
    return Scaffold(
      backgroundColor: AppColors.luxuryBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: _buildLuxuryAppBarButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            },
          ),
        ),
        titleSpacing: 4,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    _isLoadingProfile ? 'Loading...' : (_username ?? 'Profile'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.luxuryTextPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (!_isLoadingProfile && _isUserVerified(userProfile)) ...[
                  const SizedBox(width: 6),
                  _buildVerifiedBadge(),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              _isCurrentUserProfile ? 'Your profile' : 'Yaarox member',
              style: const TextStyle(
                color: AppColors.luxuryTextSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          _buildLuxuryAppBarButton(
            icon: Icons.settings_rounded,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsPage()),
              );
            },
          ),
          const SizedBox(width: 12),
        ],
      ),

      body: Stack(
        children: [
          _buildLuxuryBackground(),

          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: AppColors.luxuryPrimary,
              backgroundColor: AppColors.luxurySurface,
              onRefresh: _refreshProfileContent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 10, bottom: 30),
                child: Column(
                  children: [
                    _buildLuxuryProfileHeader(hasProfilePicture),

                    const SizedBox(height: 20),

                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),

                    const SizedBox(height: 12),

                    _buildSectionTitle(
                      title: 'Profile Gallery',
                      subtitle: 'Explore posts, reels and memories',
                      icon: Icons.auto_awesome_rounded,
                    ),

                    const SizedBox(height: 14),

                    _buildLuxuryProfileTabs(),

                    const SizedBox(height: 4),

                    if (_selectedTabIndex == 0) _buildMyPosts(),
                    if (_selectedTabIndex == 1) _buildReels(),
                    if (_selectedTabIndex == 2) _buildTaggedPosts(),
                    if ((_isCurrentUserProfile ||
                            _canViewSavedPosts ||
                            _canViewSavedReels) &&
                        _selectedTabIndex == 3)
                      _buildSavedPosts(),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
          if (_isLoadingProfile) _buildProfileLoadingOverlay(),
        ],
      ),

      // Bottom Navigation Bar
      bottomNavigationBar: MainBottomNavigation(
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
      ),
    );
  }

  Widget _buildMyPosts() {
    if (!_canViewPosts) {
      return _buildLuxuryEmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Posts are private',
        subtitle: 'This user has not shared access to their posts with you.',
      );
    }
    if (myPosts.isEmpty) {
      return _buildLuxuryEmptyState(
        icon: Icons.photo_library_outlined,
        title: 'No posts yet',
        subtitle: _isCurrentUserProfile
            ? 'Your shared moments will appear here.'
            : 'This user has not shared any posts yet.',
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: myPosts.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 7,
          crossAxisSpacing: 7,
          childAspectRatio: 0.92,
        ),
        itemBuilder: (context, index) {
          final post = myPosts[index];
          final mediaList =
              (post['media'] is List && (post['media'] as List).isNotEmpty)
              ? post['media'] as List
              : ((post['images'] is List && (post['images'] as List).isNotEmpty)
                    ? post['images'] as List
                    : ((post['image'] != null &&
                              post['image'].toString().isNotEmpty)
                          ? [post['image']]
                          : []));
          final imageUrl = getAbsoluteImageUrl(
            mediaList.isNotEmpty
                ? (mediaList.first is Map && mediaList.first['url'] != null
                      ? mediaList.first['url']?.toString()
                      : mediaList.first?.toString())
                : '',
          );

          return GestureDetector(
            onTap: () async {
              final updatedPost = await Navigator.push<Map<String, dynamic>>(
                context,
                MaterialPageRoute(
                  builder: (context) => PostDetailPage(post: post),
                ),
              );

              if (updatedPost != null && mounted) {
                setState(() {
                  myPosts[index] = updatedPost;
                });
              }
            },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: AppColors.luxurySurfaceLight,
                          child: const Icon(
                            Icons.image_not_supported_rounded,
                            color: AppColors.luxuryTextSecondary,
                          ),
                        );
                      },
                    ),

                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            AppColors.messageBorderOverlayBlackShade1,
                          ],
                        ),
                      ),
                    ),

                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        width: 25,
                        height: 25,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.42),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.photo_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.50),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.remove_red_eye,
                              size: 12,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${post['views'] ?? 0}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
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

  Widget _buildReels() {
    if (!_canViewReels) {
      return _buildLuxuryEmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Reels are private',
        subtitle: 'This user has not shared access to their reels with you.',
      );
    }
    if (myReels.isEmpty) {
      return _buildLuxuryEmptyState(
        icon: Icons.smart_display_outlined,
        title: 'No reels yet',
        subtitle: _isCurrentUserProfile
            ? 'Your creative reels will appear here.'
            : 'This user has not uploaded any reels yet.',
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: myReels.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 7,
          crossAxisSpacing: 7,
          childAspectRatio: 0.76,
        ),
        itemBuilder: (context, index) {
          final reel = myReels[index];
          final thumbnail = reel['thumbnail']?.toString();

          final hasThumbnail = thumbnail != null && thumbnail.isNotEmpty;

          final thumbnailUrl = hasThumbnail
              ? getAbsoluteImageUrl(thumbnail)
              : null;

          return GestureDetector(
            onTap: () async {
              final updatedReel = await Navigator.push<Map<String, dynamic>>(
                context,
                MaterialPageRoute(
                  builder: (context) => ReelDetailPage(reel: reel),
                ),
              );

              if (updatedReel != null && mounted) {
                setState(() {
                  myReels[index] = updatedReel;
                });
              }
            },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(color: AppColors.luxurySurfaceLight),

                    if (thumbnailUrl != null)
                      Image.network(
                        thumbnailUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(
                              Icons.video_library_rounded,
                              color: AppColors.luxuryTextSecondary,
                              size: 34,
                            ),
                          );
                        },
                      )
                    else
                      const Center(
                        child: Icon(
                          Icons.video_library_rounded,
                          color: AppColors.luxuryTextSecondary,
                          size: 34,
                        ),
                      ),

                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.profileAccentOverlayBlack,
                            Colors.transparent,
                            AppColors.profileAccentGlowBlack,
                          ],
                        ),
                      ),
                    ),

                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 27,
                        height: 27,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),

                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.50),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.remove_red_eye,
                                  size: 12,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${reel['views'] ?? 0}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: const [
                              Icon(
                                Icons.smart_display_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Reel',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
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

  Widget _buildTaggedPosts() {
    if (!_canViewTagged) {
      return _buildLuxuryEmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Tagged content is private',
        subtitle:
            'This user has not shared access to their tagged content with you.',
      );
    }
    if (myTagged.isEmpty) {
      return _buildLuxuryEmptyState(
        icon: Icons.person_pin_outlined,
        title: 'No tagged content',
        subtitle:
            'Posts and reels where this profile is tagged will appear here.',
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: myTagged.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 7,
          crossAxisSpacing: 7,
          childAspectRatio: 0.92,
        ),
        itemBuilder: (context, index) {
          final item = myTagged[index];
          final isReel = item['contentType'] == 'reel';
          final contentLabel =
              item['contentLabel']?.toString() ?? (isReel ? 'Reel' : 'Post');

          final mediaList = isReel
              ? []
              : ((item['media'] is List && (item['media'] as List).isNotEmpty)
                    ? item['media'] as List
                    : ((item['images'] is List &&
                              (item['images'] as List).isNotEmpty)
                          ? item['images'] as List
                          : ((item['image'] != null &&
                                    item['image'].toString().isNotEmpty)
                                ? [item['image']]
                                : [])));

          final imageUrl = isReel
              ? getAbsoluteImageUrl(item['thumbnail']?.toString() ?? '')
              : getAbsoluteImageUrl(
                  mediaList.isNotEmpty
                      ? (mediaList.first is Map &&
                                mediaList.first['url'] != null
                            ? mediaList.first['url']?.toString()
                            : mediaList.first?.toString())
                      : '',
                );

          return GestureDetector(
            onTap: () async {
              if (isReel) {
                final updatedReel = await Navigator.push<Map<String, dynamic>>(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ReelDetailPage(reel: item, showRelatedContent: false),
                  ),
                );

                if (updatedReel != null && mounted) {
                  setState(() {
                    myTagged[index] = updatedReel;
                  });
                }
              } else {
                final updatedPost = await Navigator.push<Map<String, dynamic>>(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        PostDetailPage(post: item, showRelatedContent: false),
                  ),
                );

                if (updatedPost != null && mounted) {
                  setState(() {
                    myTagged[index] = updatedPost;
                  });
                }
              }
            },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (isReel)
                      (imageUrl.isNotEmpty
                          ? Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  color: AppColors.luxurySurfaceLight,
                                  child: const Icon(
                                    Icons.video_library_rounded,
                                    color: AppColors.luxuryTextSecondary,
                                  ),
                                );
                              },
                            )
                          : Container(
                              color: AppColors.luxurySurfaceLight,
                              child: const Icon(
                                Icons.video_library_rounded,
                                color: AppColors.luxuryTextSecondary,
                              ),
                            ))
                    else
                      Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: AppColors.luxurySurfaceLight,
                            child: const Icon(
                              Icons.image_not_supported_rounded,
                              color: AppColors.luxuryTextSecondary,
                            ),
                          );
                        },
                      ),
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isReel
                                  ? Icons.play_arrow_rounded
                                  : Icons.person_pin_rounded,
                              color: Colors.white,
                              size: 11,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              contentLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 7,
                      bottom: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Tagged',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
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
      ),
    );
  }

  Widget _buildSavedPosts() {
    if (!_canViewSavedPosts && !_canViewSavedReels) {
      return _buildLuxuryEmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Saved content is private',
        subtitle:
            'This user has not shared access to their saved posts or reels.',
      );
    }

    final hasSavedPosts = _canViewSavedPosts && mySaved.isNotEmpty;
    final hasSavedReels = _canViewSavedReels && mySavedReels.isNotEmpty;

    if (!hasSavedPosts && !hasSavedReels) {
      return _buildLuxuryEmptyState(
        icon: Icons.bookmark_border_rounded,
        title: 'No saved content',
        subtitle: 'Saved posts and reels will appear here for quick access.',
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_canViewSavedPosts && hasSavedPosts) ...[
            Text(
              'Saved Posts (${mySaved.length})',
              style: TextStyle(
                color: AppColors.luxuryTextPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: mySaved.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 7,
                crossAxisSpacing: 7,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (context, index) {
                final post = mySaved[index];
                final mediaList =
                    (post['media'] is List &&
                        (post['media'] as List).isNotEmpty)
                    ? post['media'] as List
                    : ((post['images'] is List &&
                              (post['images'] as List).isNotEmpty)
                          ? post['images'] as List
                          : ((post['image'] != null &&
                                    post['image'].toString().isNotEmpty)
                                ? [post['image']]
                                : []));
                final imageUrl = getAbsoluteImageUrl(
                  mediaList.isNotEmpty
                      ? (mediaList.first is Map
                            ? mediaList.first['url']?.toString()
                            : mediaList.first?.toString())
                      : '',
                );

                return GestureDetector(
                  onTap: () async {
                    final updatedPost =
                        await Navigator.push<Map<String, dynamic>>(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PostDetailPage(
                              post: post,
                              showRelatedContent: false,
                            ),
                          ),
                        );

                    if (!mounted) return;
                    if (updatedPost != null) {
                      await _loadSavedPosts();
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: AppColors.luxurySurfaceLight,
                                child: const Icon(
                                  Icons.image_not_supported_rounded,
                                  color: AppColors.luxuryTextSecondary,
                                ),
                              );
                            },
                          ),
                          Positioned(
                            top: 7,
                            right: 7,
                            child: Container(
                              width: 25,
                              height: 25,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.bookmark_rounded,
                                color: AppColors.luxuryGold,
                                size: 14,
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
            const SizedBox(height: 16),
          ],
          if (_canViewSavedReels && hasSavedReels) ...[
            Text(
              'Saved Reels (${mySavedReels.length})',
              style: TextStyle(
                color: AppColors.luxuryTextPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: mySavedReels.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 7,
                crossAxisSpacing: 7,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (context, index) {
                final reel = mySavedReels[index];
                final thumbnailUrl =
                    reel['thumbnailUrl']?.toString() ??
                    reel['videoUrl']?.toString() ??
                    '';
                final imageUrl = getAbsoluteImageUrl(thumbnailUrl);

                return GestureDetector(
                  onTap: () async {
                    final updatedReel =
                        await Navigator.push<Map<String, dynamic>>(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ReelDetailPage(
                              reel: reel,
                              showRelatedContent: false,
                            ),
                          ),
                        );

                    if (!mounted) return;
                    if (updatedReel != null) {
                      await _loadSavedReels();
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: AppColors.luxurySurfaceLight,
                                child: const Icon(
                                  Icons.play_circle_outline_rounded,
                                  color: AppColors.luxuryTextSecondary,
                                ),
                              );
                            },
                          ),
                          Positioned(
                            top: 7,
                            right: 7,
                            child: Container(
                              width: 25,
                              height: 25,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.video_library_rounded,
                                color: AppColors.luxuryGold,
                                size: 14,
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
          ],
        ],
      ),
    );
  }
}

class ProfileMenuWidget extends StatefulWidget {
  final String profileId;
  final String profileName;
  final String profileImage;
  final bool isCurrentUserProfile;

  const ProfileMenuWidget({
    super.key,
    required this.profileId,
    required this.profileName,
    required this.profileImage,
    required this.isCurrentUserProfile,
  });

  @override
  State<ProfileMenuWidget> createState() => _ProfileMenuWidgetState();
}

class _ProfileMenuWidgetState extends State<ProfileMenuWidget> {
  final GlobalKey _menuKey = GlobalKey();
  bool isPrivate = true;
  bool isHiddenFromCurrentUser = false;

  String get _profileLink =>
      'https://yaaroxapp.example/user/${widget.profileId}';

  String get _profileDeepLink {
    final encodedName = Uri.encodeComponent(widget.profileName);
    final encodedImage = Uri.encodeComponent(widget.profileImage);
    return 'yaarox://user/${widget.profileId}?name=$encodedName&image=$encodedImage';
  }

  Future<void> _copyProfileLink() async {
    await Clipboard.setData(ClipboardData(text: _profileLink));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile link copied to clipboard')),
    );
  }

  Future<void> _shareProfileExternally() async {
    final text = 'Check out ${widget.profileName} on YaaroX:\n$_profileLink';
    await SharePlus.instance.share(ShareParams(text: text));
  }

  Future<void> _shareProfileInChat() async {
    if (widget.profileId.isEmpty) return;

    final authService = AuthService();
    final userService = UserService();
    final messageService = MessageService();
    final currentUserId = await authService.getUserId();
    if (!mounted || currentUserId == null || currentUserId.isEmpty) return;

    final TextEditingController searchController = TextEditingController();
    final List<Map<String, dynamic>> followingUsers = [];
    final List<Map<String, dynamic>> searchResults = [];
    bool hasLoadedFollowing = false;
    bool isSearching = false;
    bool isSending = false;
    final Set<String> selectedUserIds = <String>{};
    StateSetter? sheetSetter;

    Map<String, dynamic> normalizeUser(Map<String, dynamic> user) {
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

    Future<void> loadFollowing() async {
      if (currentUserId.isEmpty) return;
      final response = await userService.getFollowing(currentUserId);
      if (!mounted) return;
      if (response.success && response.data != null) {
        final users = (response.data ?? [])
            .map((item) {
              return normalizeUser(Map<String, dynamic>.from(item as Map));
            })
            .where((user) => user['_id']?.toString().isNotEmpty == true)
            .toList();

        sheetSetter?.call(() {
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
    }

    Future<void> searchFollowing(String query) async {
      final trimmed = query.trim();
      if (trimmed.isEmpty) {
        sheetSetter?.call(() {
          searchResults
            ..clear()
            ..addAll(followingUsers);
          isSearching = false;
        });
        return;
      }

      sheetSetter?.call(() {
        isSearching = true;
      });

      final response = await userService.searchUsers(trimmed);
      if (!mounted) return;
      if (response.success) {
        final results = (response.data ?? []).map((item) {
          return normalizeUser(Map<String, dynamic>.from(item as Map));
        }).toList();
        sheetSetter?.call(() {
          searchResults
            ..clear()
            ..addAll(results);
          isSearching = false;
        });
      } else {
        sheetSetter?.call(() {
          searchResults.clear();
          isSearching = false;
        });
      }
    }

    Future<void> sendToUsers() async {
      if (selectedUserIds.isEmpty) return;

      sheetSetter?.call(() {
        isSending = true;
      });

      final message = _profileDeepLink;
      final List<Future<ApiResponse<Map<String, dynamic>>>> sendFutures = [];

      for (final userId in selectedUserIds) {
        sendFutures.add(
          messageService.sendMessage(
            receiverId: userId,
            content: message,
            messageType: 'profile',
          ),
        );
      }

      final responses = await Future.wait(sendFutures);

      if (!mounted) return;
      if (responses.every((response) => response.success)) {
        Navigator.pop(context);
        if (selectedUserIds.length == 1) {
          final selectedUser = searchResults.firstWhere(
            (user) => user['_id']?.toString() == selectedUserIds.first,
            orElse: () => <String, dynamic>{},
          );
          if (selectedUser.isNotEmpty) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatPage(
                  userName: selectedUser['username']?.toString() ?? 'User',
                  otherUserId: selectedUserIds.first,
                  userImage: selectedUser['profilePicture']?.toString(),
                ),
              ),
            );
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              selectedUserIds.length == 1
                  ? 'Profile shared in chat'
                  : 'Profile shared to ${selectedUserIds.length} chats',
            ),
          ),
        );
      } else {
        sheetSetter?.call(() {
          isSending = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unable to send in some chats')),
          );
        }
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, sheetState) {
            sheetSetter = sheetState;
            if (!hasLoadedFollowing) {
              hasLoadedFollowing = true;
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                await loadFollowing();
              });
            }

            return Container(
              height: MediaQuery.of(sheetContext).size.height * 0.75,
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
              ),
              decoration: const BoxDecoration(
                color: AppColors.darkGoldSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Share profile in chat',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: searchController,
                    onChanged: searchFollowing,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      hintText: 'Search followers or users',
                      hintStyle: const TextStyle(
                        color: AppColors.luxuryTextSecondary,
                      ),
                      filled: true,
                      fillColor: AppColors.luxurySurfaceLight,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: isSearching
                        ? const Center(child: CircularProgressIndicator())
                        : searchResults.isEmpty
                        ? const Center(
                            child: Text(
                              'No users found',
                              style: TextStyle(color: Colors.white70),
                            ),
                          )
                        : ListView.separated(
                            itemCount: searchResults.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final user = searchResults[index];
                              final userName =
                                  user['username']?.toString() ?? 'Unknown';
                              final imageUrl =
                                  user['profilePicture']?.toString() ?? '';

                              final userId = user['_id']?.toString() ?? '';
                              final isSelected = userId.isNotEmpty
                                  ? selectedUserIds.contains(userId)
                                  : false;

                              return Container(
                                decoration: BoxDecoration(
                                  color: AppColors.profileAccentDarkBlueShade1,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.luxuryPrimary
                                        : Colors.white12,
                                  ),
                                ),
                                child: ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  leading: CircleAvatar(
                                    radius: 22,
                                    backgroundColor:
                                        AppColors.profileBackgroundDarkBlue,
                                    backgroundImage: imageUrl.isNotEmpty
                                        ? NetworkImage(
                                            getAbsoluteImageUrl(imageUrl),
                                          )
                                        : null,
                                    child: imageUrl.isEmpty
                                        ? const Icon(
                                            Icons.person_rounded,
                                            color: Colors.white54,
                                          )
                                        : null,
                                  ),
                                  title: Text(
                                    userName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  trailing: Checkbox(
                                    value: isSelected,
                                    activeColor: AppColors.luxuryPrimary,
                                    checkColor:
                                        AppColors.profileForegroundDeepBlack,
                                    onChanged: (value) {
                                      if (userId.isEmpty) return;
                                      sheetState(() {
                                        if (value == true) {
                                          selectedUserIds.add(userId);
                                        } else {
                                          selectedUserIds.remove(userId);
                                        }
                                      });
                                    },
                                  ),
                                  onTap: () {
                                    if (userId.isEmpty) return;
                                    sheetState(() {
                                      if (selectedUserIds.contains(userId)) {
                                        selectedUserIds.remove(userId);
                                      } else {
                                        selectedUserIds.add(userId);
                                      }
                                    });
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: selectedUserIds.isEmpty || isSending
                          ? null
                          : sendToUsers,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.luxuryPrimary,
                        foregroundColor: AppColors.profileForegroundDeepBlack,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: Text(
                        isSending
                            ? 'Sending...'
                            : selectedUserIds.length == 1
                            ? 'Send in chat'
                            : 'Send to ${selectedUserIds.length} chats',
                        style: const TextStyle(fontWeight: FontWeight.w700),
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

  Future<void> _showProfileShareSheet() async {
    if (widget.profileId.isEmpty) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          height: MediaQuery.of(sheetContext).size.height * 0.7,
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
          ),
          decoration: const BoxDecoration(
            color: AppColors.darkGoldSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Share ${widget.profileName.isNotEmpty ? widget.profileName : 'profile'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.profileName,
                          style: const TextStyle(
                            color: AppColors.luxuryTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.profileImage.isNotEmpty)
                    CircleAvatar(
                      radius: 22,
                      backgroundImage: NetworkImage(
                        getAbsoluteImageUrl(widget.profileImage),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.profileAccentDarkCharcoal,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: QrImageView(
                    data: _profileLink,
                    version: QrVersions.auto,
                    size: 182,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.profileAccentDarkBlueShade1,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _profileLink,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: _copyProfileLink,
                      icon: const Icon(
                        Icons.copy_rounded,
                        color: AppColors.luxuryPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _shareProfileExternally,
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Share externally'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.luxuryBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _shareProfileInChat,
                      icon: const Icon(Icons.chat_rounded),
                      label: const Text('Share in chat'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.luxuryPrimary,
                        foregroundColor: AppColors.profileForegroundDeepBlack,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showPopupMenu(BuildContext context) async {
    final RenderBox button =
        _menuKey.currentContext!.findRenderObject() as RenderBox;
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final Offset position = button.localToGlobal(
      Offset.zero,
      ancestor: overlay,
    );

    final value = await showMenu(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy + button.size.height + 4,
        0,
        0,
      ),
      color: AppColors.luxurySurfaceLight,
      elevation: 20,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.luxuryBorder),
      ),
      items: [
        PopupMenuItem(
          value: 'share',
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.share_rounded, color: AppColors.luxuryPrimary),
            title: Text('Share Profile', style: TextStyle(color: Colors.white)),
          ),
        ),
        PopupMenuItem(
          value: 'visibility',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              widget.isCurrentUserProfile
                  ? (isPrivate ? Icons.lock_rounded : Icons.public_rounded)
                  : (isHiddenFromCurrentUser
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded),
              color: AppColors.luxuryPurple,
            ),
            title: Text(
              widget.isCurrentUserProfile
                  ? 'Profile Status: ${isPrivate ? 'Private' : 'Public'}'
                  : (isHiddenFromCurrentUser
                        ? 'Unhide profile from current user'
                        : 'Hide profile from current user'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ],
    );

    if (!mounted) return;

    if (value == 'share') {
      _showProfileShareSheet();
    } else if (value == 'visibility') {
      setState(() {
        if (widget.isCurrentUserProfile) {
          isPrivate = !isPrivate;
        } else {
          isHiddenFromCurrentUser = !isHiddenFromCurrentUser;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 47,
      height: 47,
      child: OutlinedButton(
        key: _menuKey,
        onPressed: () => _showPopupMenu(context),
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: AppColors.luxurySurfaceLight,
          foregroundColor: Colors.white,
          side: const BorderSide(color: AppColors.luxuryBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: const Icon(Icons.menu_rounded, size: 21),
      ),
    );
  }
}

class ProfileStatWidget extends StatelessWidget {
  final String value;
  final String label;
  final VoidCallback? onTap;

  const ProfileStatWidget({
    super.key,
    required this.value,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap, // optional tap action
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),
        ],
      ),
    );
  }
}
