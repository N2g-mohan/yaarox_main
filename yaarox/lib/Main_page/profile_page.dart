import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../Api_services/auth_service.dart';
import '../Api_services/api_config.dart';
import '../Api_services/post_service.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/user_service.dart';
import '../Screens/chat_page.dart';
import '../Login_signup/login_page.dart';
import 'massage_page.dart';
import 'friends_page.dart';
import 'reels_page.dart';
import 'home_page.dart';
import 'service_page/edit_profile_page.dart';
import 'service_page/post_detail_page.dart';
import 'reels_feature/reel_detail_page.dart';
import '../Screens/setting_page.dart';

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

  static const Color _luxuryBackground = Color(0xFF070A12);
  static const Color _luxurySurface = Color(0xFF111827);
  static const Color _luxurySurfaceLight = Color(0xFF1A2234);
  static const Color _luxuryPrimary = Color(0xFFFFB547);
  static const Color _luxuryGold = Color(0xFFFFD28A);
  static const Color _luxuryPurple = Color(0xFF8B5CF6);
  static const Color _luxuryBlue = Color(0xFF4F8CFF);
  static const Color _luxuryTextPrimary = Color(0xFFF8FAFC);
  static const Color _luxuryTextSecondary = Color(0xFF94A3B8);
  static const Color _luxuryBorder = Color(0xFF263248);

  final int _currentIndex = 0; // HomePage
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

  Future<void> _initializeProfile() async {
    await _checkLoginStatus();
    if (!mounted) return;

    final authService = AuthService();
    final currentUserId = await authService.getUserId();
    if (!mounted) return;

    setState(() {
      _currentUserId = currentUserId;
      _isCurrentUserProfile =
          widget.viewUserId == null || widget.viewUserId == currentUserId;
    });

    await _loadProfileData();
    await _loadUserPosts();
    await _loadUserReels();
    if (_isCurrentUserProfile) {
      await _loadSavedPosts();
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
  Future<void> _loadProfileData() async {
    try {
      final authService = AuthService();
      final response =
          widget.viewUserId != null && widget.viewUserId != _currentUserId
          ? await userService.getUserById(widget.viewUserId!)
          : await authService.getProfile();

      if (response.success) {
        if (!mounted) return;
        setState(() {
          userProfile = response.data ?? {};
          _username = response.data?['username'];
          _isLoadingProfile = false;
          _isCurrentUserProfile =
              widget.viewUserId == null || widget.viewUserId == _currentUserId;
        });
        print('✅ Profile loaded: ${response.data?['username']}');
        print('✅ Profile picture URL: ${response.data?['profilePicture']}');
        print('✅ Full profile data: $userProfile');
      } else {
        print('❌ Profile load failed: ${response.error}');
        if (!mounted) return;
        if (response.error?.toString().contains('Token is not valid') == true ||
            response.error?.toString().contains(
                  'No authentication token found',
                ) ==
                true) {
          await authService.logout();
          setState(() {
            _isLoggedIn = false;
            _isLoadingProfile = false;
          });
          return;
        }
        setState(() {
          _isLoadingProfile = false;
        });
      }
    } catch (e) {
      print('❌ Error loading profile: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingProfile = false;
      });
    }
  }

  /// ✅ Load user's posts from API
  Future<void> _loadUserPosts() async {
    try {
      final response = await postService.getUserPosts(widget.viewUserId ?? '');
      if (response.success && response.data != null) {
        if (!mounted) return;
        setState(() {
          myPosts = response.data ?? [];
        });
        print('✅ Loaded ${myPosts.length} posts');
      }
    } catch (e) {
      print('❌ Error loading posts: $e');
    }
  }

  /// ✅ Load user's reels from API
  Future<void> _loadUserReels() async {
    try {
      final response = await reelService.getUserReels(widget.viewUserId ?? '');
      if (response.success && response.data != null) {
        if (!mounted) return;
        setState(() {
          myReels = response.data ?? [];
        });
        print('✅ Loaded ${myReels.length} reels');
      }
    } catch (e) {
      print('❌ Error loading reels: $e');
    }
  }

  /// ✅ Load saved posts from API
  Future<void> _loadSavedPosts() async {
    try {
      final response = await postService.getSavedPosts();
      if (response.success && response.data != null) {
        if (!mounted) return;
        setState(() {
          mySaved = response.data ?? [];
        });
        print('✅ Loaded ${mySaved.length} saved posts');
      }
    } catch (e) {
      print('❌ Error loading saved posts: $e');
    }
  }

  bool get _otherUserIsFollowing {
    return userProfile['isFollowing'] == true;
  }

  Future<void> _followUser() async {
    if (widget.viewUserId == null || widget.viewUserId!.isEmpty) return;

    final response = await userService.followUser(widget.viewUserId!);
    if (response.success && response.data != null) {
      if (!mounted) return;
      setState(() {
        userProfile['isFollowing'] = true;
        final int currentFollowers =
            int.tryParse(userProfile['followers']?.toString() ?? '0') ?? 0;

        userProfile['followers'] = currentFollowers + 1;
      });
      _showLuxurySnackBar(
        message: 'Followed successfully!',
        icon: Icons.person_add_alt_1_rounded,
        accentColor: const Color(0xFF4ADE80),
      );
    } else {
      _showLuxurySnackBar(
        message: response.error ?? 'Failed to follow user',
        icon: Icons.error_outline_rounded,
        accentColor: const Color(0xFFFF6B6B),
      );
    }
  }

  Future<void> _unfollowUser() async {
    if (widget.viewUserId == null || widget.viewUserId!.isEmpty) return;

    final response = await userService.unfollowUser(widget.viewUserId!);
    if (response.success && response.data != null) {
      if (!mounted) return;
      setState(() {
        userProfile['isFollowing'] = false;
        final int currentFollowers =
            int.tryParse(userProfile['followers']?.toString() ?? '0') ?? 0;

        userProfile['followers'] = currentFollowers > 0
            ? currentFollowers - 1
            : 0;
      });
      _showLuxurySnackBar(
        message: 'Unfollowed successfully',
        icon: Icons.person_remove_alt_1_rounded,
        accentColor: _luxuryGold,
      );
    } else {
      _showLuxurySnackBar(
        message: response.error ?? 'Failed to unfollow user',
        icon: Icons.error_outline_rounded,
        accentColor: const Color(0xFFFF6B6B),
      );
    }
  }

  Future<void> _shareProfile() async {
    final profileId = widget.viewUserId ?? _currentUserId ?? '';
    if (profileId.isEmpty) return;

    final profileLink = 'https://yaaroxapp.example/user/$profileId';
    await Clipboard.setData(ClipboardData(text: profileLink));

    if (!mounted) return;
    _showLuxurySnackBar(
      message: 'Profile link copied to clipboard',
      icon: Icons.content_copy_rounded,
      accentColor: _luxuryBlue,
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
        destination = ReelsPage();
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
        accentColor: _luxuryBlue,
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
            accentColor: const Color(0xFF4ADE80),
          );
        }
      } else {
        if (mounted) {
          _showLuxurySnackBar(
            message: response.error ?? 'Unable to update profile picture',
            icon: Icons.error_outline_rounded,
            accentColor: const Color(0xFFFF6B6B),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _showLuxurySnackBar(
          message: 'Upload failed: $e',
          icon: Icons.error_outline_rounded,
          accentColor: const Color(0xFFFF6B6B),
        );
      }
    }
  }

  void _showLuxurySnackBar({
    required String message,
    IconData icon = Icons.info_outline_rounded,
    Color accentColor = _luxuryPrimary,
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
              color: const Color(0xFF151D2D),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accentColor.withOpacity(0.32)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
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
                    color: accentColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accentColor, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    message,
                    style: const TextStyle(
                      color: _luxuryTextPrimary,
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
      backgroundColor: _luxuryBackground,
      body: Stack(
        children: [
          _buildLuxuryBackground(),
          const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 46,
                  height: 46,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: _luxuryPrimary,
                    backgroundColor: _luxurySurfaceLight,
                  ),
                ),
                SizedBox(height: 18),
                Text(
                  'Preparing your profile',
                  style: TextStyle(
                    color: _luxuryTextPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileLoadingOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: false,
        child: Container(
          color: _luxuryBackground.withOpacity(0.82),
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 30),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 26),
              decoration: BoxDecoration(
                color: _luxurySurface,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.40),
                    blurRadius: 30,
                    offset: const Offset(0, 15),
                  ),
                ],
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: _luxuryPrimary,
                      backgroundColor: _luxurySurfaceLight,
                    ),
                  ),
                  SizedBox(height: 18),
                  Text(
                    'Loading profile',
                    style: TextStyle(
                      color: _luxuryTextPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Getting everything ready for you...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _luxuryTextSecondary,
                      fontSize: 12,
                      height: 1.4,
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
                  Color(0xFF090D18),
                  Color(0xFF070A12),
                  Color(0xFF0B1020),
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
                color: _luxuryPurple.withOpacity(0.12),
                boxShadow: [
                  BoxShadow(
                    color: _luxuryPurple.withOpacity(0.10),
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
                color: _luxuryPrimary.withOpacity(0.08),
                boxShadow: [
                  BoxShadow(
                    color: _luxuryPrimary.withOpacity(0.08),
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
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: Icon(icon, size: 21, color: _luxuryTextPrimary),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileAvatar(bool hasProfilePicture) {
    return GestureDetector(
      onTap: _isCurrentUserProfile ? _uploadProfilePicture : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 102,
            height: 102,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_luxuryGold, _luxuryPrimary, _luxuryPurple],
              ),
              boxShadow: [
                BoxShadow(
                  color: _luxuryPrimary.withOpacity(0.25),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: _luxuryBackground,
              ),
              child: CircleAvatar(
                radius: 45,
                backgroundColor: _luxurySurfaceLight,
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
                    : const Icon(
                        Icons.person_rounded,
                        size: 48,
                        color: _luxuryTextSecondary,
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
                    colors: [_luxuryPrimary, Color(0xFFFF8A3D)],
                  ),
                  border: Border.all(color: _luxuryBackground, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: _luxuryPrimary.withOpacity(0.35),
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
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.035),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.06)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _luxuryTextPrimary,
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
                  color: _luxuryTextSecondary,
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

  Widget _buildLuxuryProfileHeader(bool hasProfilePicture) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _luxurySurface.withOpacity(0.88),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 30,
            offset: const Offset(0, 16),
          ),
        ],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.07),
            Colors.white.withOpacity(0.025),
          ],
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildProfileAvatar(hasProfilePicture),
              const SizedBox(width: 16),

              Expanded(
                child: Row(
                  children: [
                    _buildLuxuryStat(
                      value: (userProfile['posts'] ?? 0).toString(),
                      label: 'Posts',
                      onTap: () {
                        debugPrint('Posts clicked');
                      },
                    ),
                    const SizedBox(width: 8),
                    _buildLuxuryStat(
                      value: (userProfile['followers'] ?? 0).toString(),
                      label: 'Followers',
                      onTap: () {
                        debugPrint('Followers clicked');
                      },
                    ),
                    const SizedBox(width: 8),
                    _buildLuxuryStat(
                      value: (userProfile['following'] ?? 0).toString(),
                      label: 'Following',
                      onTap: () {
                        debugPrint('Following clicked');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              userProfile['username']?.toString().trim().isNotEmpty == true
                  ? userProfile['username'].toString()
                  : 'Your Name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _luxuryTextPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),

          if (userProfile['fullName'] != null &&
              userProfile['fullName'].toString().trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                userProfile['fullName'].toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _luxuryGold,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],

          const SizedBox(height: 10),

          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              userProfile['bio']?.toString().trim().isNotEmpty == true
                  ? userProfile['bio'].toString()
                  : 'Your short bio goes here...',
              style: const TextStyle(
                color: _luxuryTextSecondary,
                fontSize: 14,
                height: 1.5,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),

          const SizedBox(height: 18),

          _isCurrentUserProfile
              ? _buildCurrentUserProfileActions()
              : _buildOtherUserProfileActions(),
        ],
      ),
    );
  }

  Widget _buildCurrentUserProfileActions() {
    return Row(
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
                backgroundColor: _luxuryPrimary,
                foregroundColor: const Color(0xFF15100A),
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
        const ProfileMenuWidget(),
      ],
    );
  }

  Widget _buildOtherUserProfileActions() {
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
                    backgroundColor: _luxuryPurple,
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
                child: ElevatedButton.icon(
                  onPressed: _otherUserIsFollowing
                      ? _unfollowUser
                      : _followUser,
                  icon: Icon(
                    _otherUserIsFollowing
                        ? Icons.people_alt_rounded
                        : Icons.person_add_alt_1_rounded,
                    size: 18,
                  ),
                  label: Text(_otherUserIsFollowing ? 'Friends' : 'Follow'),
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: _otherUserIsFollowing
                        ? _luxurySurfaceLight
                        : _luxuryPrimary,
                    foregroundColor: _otherUserIsFollowing
                        ? _luxuryTextPrimary
                        : const Color(0xFF15100A),
                    side: BorderSide(
                      color: _otherUserIsFollowing
                          ? _luxuryBorder
                          : Colors.transparent,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 10),

            Container(
              width: 47,
              height: 47,
              decoration: BoxDecoration(
                color: _luxurySurfaceLight,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: _luxuryBorder),
              ),
              child: PopupMenuButton<String>(
                color: _luxurySurfaceLight,
                elevation: 18,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: _luxuryTextPrimary,
                ),
                onSelected: (value) {
                  if (value == 'share') {
                    _shareProfile();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem<String>(
                    value: 'share',
                    child: Row(
                      children: [
                        Icon(
                          Icons.share_rounded,
                          size: 19,
                          color: _luxuryPrimary,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Share profile',
                          style: TextStyle(color: _luxuryTextPrimary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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
                color: _luxuryBlue.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.visibility_outlined,
                size: 15,
                color: _luxuryBlue,
              ),
            ),
            const SizedBox(width: 9),
            const Text(
              'View-only profile',
              style: TextStyle(
                color: _luxuryTextSecondary,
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
                color: _luxuryPrimary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _luxuryPrimary.withOpacity(0.18)),
              ),
              child: Icon(icon, size: 19, color: _luxuryPrimary),
            ),
          if (icon != null) const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _luxuryTextPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: _luxuryTextSecondary,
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
        color: _luxurySurface.withOpacity(0.82),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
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
                  _luxuryPrimary.withOpacity(0.18),
                  _luxuryPurple.withOpacity(0.12),
                ],
              ),
              border: Border.all(color: _luxuryPrimary.withOpacity(0.18)),
            ),
            child: Icon(icon, size: 30, color: _luxuryPrimary),
          ),
          const SizedBox(height: 17),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _luxuryTextPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _luxuryTextSecondary,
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
      if (_isCurrentUserProfile)
        {'icon': Icons.bookmark_rounded, 'label': 'Saved', 'index': 3},
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _luxurySurface.withOpacity(0.90),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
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
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                height: 52,
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? const LinearGradient(
                          colors: [_luxuryPrimary, Color(0xFFFF8A3D)],
                        )
                      : null,
                  color: isSelected ? null : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: _luxuryPrimary.withOpacity(0.22),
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
                          ? const Color(0xFF17110A)
                          : _luxuryTextSecondary,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tab['label'].toString(),
                      style: TextStyle(
                        color: isSelected
                            ? const Color(0xFF17110A)
                            : _luxuryTextSecondary,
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
      backgroundColor: _luxuryBackground,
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
                          color: _luxuryTextPrimary,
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
                          color: _luxurySurface.withOpacity(0.90),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.08),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withOpacity(0.07),
                              Colors.white.withOpacity(0.025),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.38),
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
                                    _luxuryPrimary.withOpacity(0.18),
                                    _luxuryPurple.withOpacity(0.18),
                                  ],
                                ),
                                border: Border.all(
                                  color: _luxuryPrimary.withOpacity(0.25),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _luxuryPrimary.withOpacity(0.14),
                                    blurRadius: 28,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.lock_person_rounded,
                                size: 43,
                                color: _luxuryPrimary,
                              ),
                            ),

                            const SizedBox(height: 24),

                            const Text(
                              'Login Required',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _luxuryTextPrimary,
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
                                color: _luxuryTextSecondary,
                                fontSize: 14,
                                height: 1.55,
                              ),
                            ),

                            const SizedBox(height: 26),

                            Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                color: _luxurySurfaceLight.withOpacity(0.72),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.06),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 21,
                                    color: _luxuryBlue,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Your account keeps your profile and activity secure.',
                                      style: TextStyle(
                                        color: _luxuryTextSecondary,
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
                                  backgroundColor: _luxuryPrimary,
                                  foregroundColor: const Color(0xFF17110A),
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
      backgroundColor: _luxuryBackground,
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
            Text(
              _isLoadingProfile ? 'Loading...' : (_username ?? 'Profile'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _luxuryTextPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _isCurrentUserProfile ? 'Your profile' : 'Yaarox member',
              style: const TextStyle(
                color: _luxuryTextSecondary,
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
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.only(top: 10, bottom: 30),
              child: Column(
                children: [
                  _buildLuxuryProfileHeader(hasProfilePicture),

                  const SizedBox(height: 20),

                  // Existing HighlightSection yahan se rahega
                  HighlightSection(editable: _isCurrentUserProfile),

                  const SizedBox(height: 6),

                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: Colors.white.withOpacity(0.08),
                  ),

                  const SizedBox(height: 12),

                  // Post Tabs
                  // Row of clickable icons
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
                  if (_isCurrentUserProfile && _selectedTabIndex == 3)
                    _buildSavedPosts(),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          if (_isLoadingProfile) _buildProfileLoadingOverlay(),
        ],
      ),

      // Bottom Navigation Bar
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0C111D),
          border: Border(
            top: BorderSide(color: Colors.white.withOpacity(0.07)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 22,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 70,
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: _onTabTapped,
              type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.transparent,
              elevation: 0,
              selectedItemColor: _luxuryPrimary,
              unselectedItemColor: _luxuryTextSecondary,
              selectedFontSize: 11,
              unselectedFontSize: 10,
              selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w800),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_rounded),
                  activeIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.movie_outlined),
                  activeIcon: Icon(Icons.movie_rounded),
                  label: 'Reel',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.add_circle_outline_rounded, size: 29),
                  activeIcon: Icon(Icons.add_circle_rounded, size: 29),
                  label: 'Upload',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.group_outlined),
                  activeIcon: Icon(Icons.group_rounded),
                  label: 'Friends',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.chat_bubble_outline_rounded),
                  activeIcon: Icon(Icons.chat_bubble_rounded),
                  label: 'Message',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMyPosts() {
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
          final imageUrl = getAbsoluteImageUrl(post['image']);

          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PostDetailPage(post: post),
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.22),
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
                          color: _luxurySurfaceLight,
                          child: const Icon(
                            Icons.image_not_supported_rounded,
                            color: _luxuryTextSecondary,
                          ),
                        );
                      },
                    ),

                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x33000000)],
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
                          color: Colors.black.withOpacity(0.42),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.photo_rounded,
                          size: 13,
                          color: Colors.white,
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
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ReelDetailPage(reel: reel),
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.25),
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
                    Container(color: _luxurySurfaceLight),

                    if (thumbnailUrl != null)
                      Image.network(
                        thumbnailUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(
                              Icons.video_library_rounded,
                              color: _luxuryTextSecondary,
                              size: 34,
                            ),
                          );
                        },
                      )
                    else
                      const Center(
                        child: Icon(
                          Icons.video_library_rounded,
                          color: _luxuryTextSecondary,
                          size: 34,
                        ),
                      ),

                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x11000000),
                            Colors.transparent,
                            Color(0x88000000),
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
                          color: Colors.black.withOpacity(0.45),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),

                    const Positioned(
                      left: 8,
                      bottom: 8,
                      child: Row(
                        children: [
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
    if (myTagged.isEmpty) {
      return _buildLuxuryEmptyState(
        icon: Icons.person_pin_outlined,
        title: 'No tagged posts',
        subtitle: 'Posts where this profile is tagged will appear here.',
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
          final post = myTagged[index];
          final imageUrl = getAbsoluteImageUrl(post['image']);

          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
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
                        color: _luxurySurfaceLight,
                        child: const Icon(
                          Icons.image_not_supported_rounded,
                          color: _luxuryTextSecondary,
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
                        color: Colors.black.withOpacity(0.45),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_pin_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSavedPosts() {
    if (mySaved.isEmpty) {
      return _buildLuxuryEmptyState(
        icon: Icons.bookmark_border_rounded,
        title: 'No saved posts',
        subtitle:
            'Posts you save for later will appear in this private collection.',
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: GridView.builder(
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
          final imageUrl = getAbsoluteImageUrl(post['image']);

          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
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
                        color: _luxurySurfaceLight,
                        child: const Icon(
                          Icons.image_not_supported_rounded,
                          color: _luxuryTextSecondary,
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
                        color: Colors.black.withOpacity(0.45),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.bookmark_rounded,
                        color: _luxuryGold,
                        size: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class ProfileMenuWidget extends StatefulWidget {
  const ProfileMenuWidget({super.key});

  @override
  State<ProfileMenuWidget> createState() => _ProfileMenuWidgetState();
}

class _ProfileMenuWidgetState extends State<ProfileMenuWidget> {
  final GlobalKey _menuKey = GlobalKey();
  bool isPrivate = true;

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
      color: const Color(0xFF1A2234),
      elevation: 20,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF263248)),
      ),
      items: [
        PopupMenuItem(
          value: 'share',
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.share_rounded, color: Color(0xFFFFB547)),
            title: Text('Share Profile', style: TextStyle(color: Colors.white)),
          ),
        ),
        PopupMenuItem(
          value: 'status',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              isPrivate ? Icons.lock_rounded : Icons.public_rounded,
              color: const Color(0xFF8B5CF6),
            ),
            title: Text(
              'Profile Status: ${isPrivate ? 'Private' : 'Public'}',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ],
    );

    if (!mounted) return;

    if (value == 'share') {
      // ✅ Safe snackbar usage without context warning
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Profile Share clicked")),
          );
        }
      });
    } else if (value == 'status') {
      setState(() {
        isPrivate = !isPrivate;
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
          backgroundColor: const Color(0xFF1A2234),
          foregroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFF263248)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: const Icon(Icons.menu_rounded, size: 21),
      ),
    );
  }
}

class HighlightSection extends StatefulWidget {
  final bool editable;

  const HighlightSection({super.key, this.editable = true});

  @override
  HighlightSectionState createState() => HighlightSectionState();
}

class HighlightSectionState extends State<HighlightSection> {
  static const Color _highlightBackground = Color(0xFF111827);
  static const Color _highlightSurface = Color(0xFF1A2234);
  static const Color _highlightPrimary = Color(0xFFFFB547);
  static const Color _highlightGold = Color(0xFFFFD28A);
  static const Color _highlightPurple = Color(0xFF8B5CF6);
  static const Color _highlightText = Color(0xFFF8FAFC);
  static const Color _highlightTextSecondary = Color(0xFF94A3B8);

  List<Map<String, dynamic>> highlights = [];

  Future<void> _addHighlightFromGallery() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      String title = '';
      File imageFile = File(image.path);

      await showDialog(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            backgroundColor: const Color(0xFF151D2D),
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.white.withOpacity(0.08)),
            ),
            title: const Text(
              'Add Highlight',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.file(
                    imageFile,
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  style: const TextStyle(color: Colors.white),
                  cursorColor: const Color(0xFFFFB547),
                  decoration: InputDecoration(
                    labelText: 'Enter title',
                    labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: const BorderSide(color: Color(0xFFFFB547)),
                    ),
                  ),
                  onChanged: (value) => title = value,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF94A3B8)),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  if (title.trim().isEmpty) return;

                  setState(() {
                    highlights.insert(0, {'title': title, 'image': imageFile});
                  });

                  Navigator.of(ctx).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFB547),
                  foregroundColor: const Color(0xFF17110A),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: const Text(
                  'Add',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
        },
      );
    }
  }

  Future<void> _editHighlightTitle(int index) async {
    String updatedTitle = highlights[index]['title']?.toString() ?? '';

    final TextEditingController titleController = TextEditingController(
      text: updatedTitle,
    );

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151D2D),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withOpacity(0.08)),
          ),
          title: const Text(
            'Edit Highlight',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
          ),
          content: TextField(
            controller: titleController,
            style: const TextStyle(color: Colors.white),
            cursorColor: const Color(0xFFFFB547),
            decoration: InputDecoration(
              labelText: 'New title',
              labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: Color(0xFFFFB547)),
              ),
            ),
            onChanged: (value) {
              updatedTitle = value;
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Color(0xFF94A3B8)),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final String cleanTitle = titleController.text.trim();

                if (cleanTitle.isNotEmpty) {
                  setState(() {
                    highlights[index]['title'] = cleanTitle;
                  });
                }

                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFB547),
                foregroundColor: const Color(0xFF17110A),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: const Text(
                'Update',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );

    titleController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(16, 17, 16, 14),
      decoration: BoxDecoration(
        color: _highlightBackground.withOpacity(0.88),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.22),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  color: _highlightPrimary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: _highlightPrimary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Highlights',
                      style: TextStyle(
                        color: _highlightText,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Your favourite moments',
                      style: TextStyle(
                        color: _highlightTextSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              children: [
                ...List.generate(highlights.length, (index) {
                  final item = highlights[index];

                  return Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: GestureDetector(
                      onTap: widget.editable
                          ? () => _editHighlightTitle(index)
                          : null,
                      child: SizedBox(
                        width: 67,
                        child: Column(
                          children: [
                            Container(
                              width: 62,
                              height: 62,
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    _highlightGold,
                                    _highlightPrimary,
                                    _highlightPurple,
                                  ],
                                ),
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: _highlightBackground,
                                  shape: BoxShape.circle,
                                ),
                                child: CircleAvatar(
                                  backgroundColor: _highlightSurface,
                                  backgroundImage: FileImage(item['image']),
                                ),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              item['title'].toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _highlightText,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),

                if (widget.editable)
                  GestureDetector(
                    onTap: _addHighlightFromGallery,
                    child: SizedBox(
                      width: 67,
                      child: Column(
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              color: _highlightSurface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _highlightPrimary.withOpacity(0.5),
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              color: _highlightPrimary,
                              size: 27,
                            ),
                          ),
                          const SizedBox(height: 7),
                          const Text(
                            'New',
                            style: TextStyle(
                              color: _highlightText,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (!widget.editable && highlights.isEmpty)
                  Container(
                    width: 230,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(
                      color: _highlightSurface.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.collections_bookmark_outlined,
                          color: _highlightTextSecondary,
                          size: 24,
                        ),
                        SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            'No highlights available',
                            style: TextStyle(
                              color: _highlightTextSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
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
