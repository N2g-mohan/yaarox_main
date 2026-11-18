import 'package:flutter/material.dart';
import '../Main_page/massage_page.dart';
import '../Main_page/friends_page.dart';
import '../Main_page/reels_page.dart';
import '../Main_page/post_screen/post_reel_upload.dart';
import '../Main_page/service_page/post_detail_page.dart';
import '../Main_page/reels_feature/reel_detail_page.dart';
import '../Api_services/notification_service.dart';
import '../Widgets/animated_skeleton.dart';
import '../Widgets/main_tab_route.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  final int _currentIndex = 0;
  final NotificationService notificationService = NotificationService();

  List<Map<String, dynamic>> notifications = [];
  bool isLoadingNotifications = false;

  static const Color _background = Color(0xFF07090F);
  static const Color _surface = Color(0xFF11141D);
  static const Color _surfaceLight = Color(0xFF181C27);
  static const Color _luxuryGold = Color(0xFFD9B66F);
  static const Color _lightGold = Color(0xFFF4D99B);
  static const Color _textPrimary = Color(0xFFF7F4EE);
  static const Color _textSecondary = Color(0xFFA9ADBA);
  static const Color _borderColor = Color(0xFF292E3A);
  static const Color _danger = Color(0xFFE56F6F);
  static const Color _success = Color(0xFF68D6A4);
  static const Color _pink = Color(0xFFF278A0);
  static const Color _blue = Color(0xFF72A7F8);
  static const Color _purple = Color(0xFF9B8CFF);

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  void _loadNotifications() async {
    setState(() => isLoadingNotifications = true);

    final response = await notificationService.getNotifications();

    if (response.success) {
      setState(() {
        notifications = response.data ?? [];
        isLoadingNotifications = false;
      });

      debugPrint('✅ Loaded ${notifications.length} notifications');
      await _markAllUnreadNotificationsAsRead();
    } else {
      debugPrint('❌ Error loading notifications: ${response.error}');

      setState(() => isLoadingNotifications = false);
    }
  }

  Future<void> _markAllUnreadNotificationsAsRead() async {
    final unreadIds = notifications
        .where((notification) => notification['isRead'] != true)
        .map(
          (notification) =>
              notification['_id']?.toString() ??
              notification['id']?.toString() ??
              '',
        )
        .where((id) => id.isNotEmpty)
        .toList();

    if (unreadIds.isEmpty) return;

    for (final id in unreadIds) {
      await notificationService.markAsRead(id);
    }

    if (!mounted) return;
    _loadNotifications();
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

  Widget _buildNotificationItem(Map<String, dynamic> notification) {
    final type = notification['type'] ?? 'unknown';
    final fromUser = notification['fromUserId'] ?? {};

    final username = fromUser is Map
        ? fromUser['username'] ?? 'Unknown'
        : 'Unknown';

    final profilePicture = fromUser is Map ? fromUser['profilePicture'] : null;

    final message = notification['message'] ?? '';
    final isRead = notification['isRead'] ?? false;

    String displayText = '';
    IconData icon = Icons.notifications_rounded;
    Color iconColor = _luxuryGold;

    switch (type) {
      case 'like':
        displayText = '$username liked your post';
        icon = Icons.favorite_rounded;
        iconColor = _pink;
        break;

      case 'comment':
        displayText = '$username commented on your post';
        icon = Icons.chat_bubble_rounded;
        iconColor = _blue;
        break;

      case 'follow':
        displayText = '$username followed you';
        icon = Icons.person_add_alt_1_rounded;
        iconColor = _success;
        break;

      case 'share':
        displayText = '$username shared your post';
        icon = Icons.share_rounded;
        iconColor = _purple;
        break;

      case 'mention':
        displayText = notification['postId'] != null
            ? '$username mentioned you in a post'
            : (notification['reelId'] != null
                  ? '$username mentioned you in a reel'
                  : '$username mentioned you');
        icon = Icons.alternate_email_rounded;
        iconColor = _blue;
        break;

      default:
        displayText = message;
    }

    final bool hasProfilePicture =
        profilePicture != null && profilePicture.toString().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isRead
              ? [
                  _surfaceLight.withValues(alpha: 0.94),
                  _surface.withValues(alpha: 0.94),
                ]
              : [
                  _luxuryGold.withValues(alpha: 0.14),
                  _surfaceLight.withValues(alpha: 0.98),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(
          color: isRead
              ? _borderColor.withValues(alpha: 0.88)
              : _luxuryGold.withValues(alpha: 0.26),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(23),
          onTap: () {
            if (!isRead) {
              _markAsRead(notification['_id']);
            }
            _handleNotificationTap(notification);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 13, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [_luxuryGold, _lightGold],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: _surfaceLight,
                        backgroundImage: hasProfilePicture
                            ? NetworkImage(profilePicture.toString())
                            : null,
                        child: !hasProfilePicture
                            ? const Icon(
                                Icons.person_rounded,
                                color: _textSecondary,
                                size: 24,
                              )
                            : null,
                      ),
                    ),
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: Container(
                        width: 23,
                        height: 23,
                        decoration: BoxDecoration(
                          color: iconColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: _surface, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: iconColor.withValues(alpha: 0.30),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Icon(icon, color: Colors.white, size: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              displayText,
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: 14,
                                fontWeight: isRead
                                    ? FontWeight.w600
                                    : FontWeight.w800,
                                height: 1.4,
                              ),
                            ),
                          ),
                          if (!isRead) ...[
                            const SizedBox(width: 9),
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(top: 5),
                              decoration: BoxDecoration(
                                color: _luxuryGold,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: _luxuryGold.withValues(alpha: 0.45),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: _textSecondary.withValues(alpha: 0.70),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              notification['createdAt']?.toString() ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _textSecondary.withValues(alpha: 0.76),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: iconColor.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: _textSecondary,
                    size: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _markAsRead(String notificationId) async {
    final response = await notificationService.markAsRead(notificationId);

    if (response.success) {
      _loadNotifications();
    }
  }

  void _handleNotificationTap(Map<String, dynamic> notification) {
    final postPayload = notification['postId'];
    final reelPayload = notification['reelId'];

    if (postPayload != null) {
      final postData = postPayload is Map
          ? Map<String, dynamic>.from(postPayload)
          : {'_id': postPayload.toString()};

      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => PostDetailPage(post: postData)),
      );
      return;
    }

    if (reelPayload != null) {
      final reelData = reelPayload is Map
          ? Map<String, dynamic>.from(reelPayload)
          : {'_id': reelPayload.toString()};

      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => ReelDetailPage(reel: reelData)),
      );
    }
  }

  void threeDotOption(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
          decoration: BoxDecoration(
            color: _surfaceLight,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(color: _luxuryGold.withValues(alpha: 0.20)),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.42),
                blurRadius: 40,
                offset: const Offset(0, -15),
              ),
            ],
          ),
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      color: _textSecondary.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Row(
                  children: [
                    _SheetHeaderIcon(icon: Icons.tune_rounded),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Notification Controls',
                            style: TextStyle(
                              color: _textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 19,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Filter and manage your activity',
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'FILTER NOTIFICATIONS',
                  style: TextStyle(
                    color: _luxuryGold,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    _buildSheetOption(
                      icon: Icons.calendar_month_rounded,
                      label: 'By Date',
                      color: _luxuryGold,
                      onTap: () async {
                        DateTime? pickedDate = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: const ColorScheme.dark(
                                  primary: _luxuryGold,
                                  surface: _surfaceLight,
                                  onSurface: _textPrimary,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );

                        if (pickedDate != null) {
                          debugPrint('Selected date: $pickedDate');
                        }
                      },
                    ),
                    _buildSheetOption(
                      icon: Icons.person_add_alt_1_rounded,
                      label: 'Follower',
                      color: _success,
                      onTap: () {},
                    ),
                    _buildSheetOption(
                      icon: Icons.person_off_outlined,
                      label: 'Non-Follower',
                      color: _blue,
                      onTap: () {},
                    ),
                    _buildSheetOption(
                      icon: Icons.security_rounded,
                      label: 'Security',
                      color: _purple,
                      onTap: () {},
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        _borderColor,
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 23),
                const Text(
                  'CLEAR NOTIFICATIONS',
                  style: TextStyle(
                    color: _danger,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    _buildSheetOption(
                      icon: Icons.event_busy_rounded,
                      label: 'By Date',
                      color: _danger,
                      onTap: () async {
                        DateTime? pickedDate = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: const ColorScheme.dark(
                                  primary: _danger,
                                  surface: _surfaceLight,
                                  onSurface: _textPrimary,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );

                        if (pickedDate != null) {
                          debugPrint(
                            'Clear notifications for date: $pickedDate',
                          );
                        }
                      },
                    ),
                    _buildSheetOption(
                      icon: Icons.delete_sweep_outlined,
                      label: 'Clear All',
                      color: _danger,
                      onTap: () {},
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSheetOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: color.withValues(alpha: 0.17)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int unreadCount = notifications
        .where((notification) => notification['isRead'] != true)
        .length;

    return Scaffold(
      backgroundColor: _background,
      body: Stack(
        children: [
          const Positioned.fill(child: _NotificationBackground()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildLuxuryHeader(unreadCount),
                Expanded(child: _buildNotificationBody()),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  Widget _buildLuxuryHeader(int unreadCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 9, 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _surfaceLight.withValues(alpha: 0.97),
              _surface.withValues(alpha: 0.95),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _luxuryGold.withValues(alpha: 0.16)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 25,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.maybePop(context);
                },
                borderRadius: BorderRadius.circular(15),
                child: Ink(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: _surface.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: _borderColor.withValues(alpha: 0.75),
                    ),
                  ),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    color: _textPrimary,
                    size: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    _luxuryGold.withValues(alpha: 0.20),
                    _luxuryGold.withValues(alpha: 0.07),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _luxuryGold.withValues(alpha: 0.16)),
              ),
              child: const Icon(
                Icons.notifications_active_outlined,
                color: _luxuryGold,
                size: 23,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Notifications',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    unreadCount > 0
                        ? '$unreadCount unread updates'
                        : 'You are all caught up',
                    style: TextStyle(
                      color: _textSecondary.withValues(alpha: 0.82),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  threeDotOption(context);
                },
                borderRadius: BorderRadius.circular(15),
                child: Ink(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _background.withValues(alpha: 0.47),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: _borderColor),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: _textPrimary,
                    size: 19,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationBody() {
    if (isLoadingNotifications) {
      return _buildLoadingState();
    }

    if (notifications.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      color: _luxuryGold,
      backgroundColor: _surfaceLight,
      onRefresh: () async {
        _loadNotifications();
      },
      child: ScrollConfiguration(
        behavior: const _NoStretchScrollBehavior(),
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          itemCount: notifications.length,
          itemBuilder: (context, index) {
            return _buildNotificationItem(notifications[index]);
          },
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return AnimatedSkeleton(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        itemCount: 6,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: const [
              SkeletonBox(width: 46, height: 46, radius: 16),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 190, height: 13),
                    SizedBox(height: 9),
                    SkeletonBox(width: 240, height: 10),
                    SizedBox(height: 8),
                    SkeletonBox(width: 75, height: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.all(28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 370),
          padding: const EdgeInsets.fromLTRB(28, 31, 28, 29),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _surfaceLight.withValues(alpha: 0.96),
                _surface.withValues(alpha: 0.94),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.26),
                blurRadius: 32,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _luxuryGold.withValues(alpha: 0.20),
                      _luxuryGold.withValues(alpha: 0.06),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: _luxuryGold.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: _luxuryGold,
                  size: 39,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'No notifications yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              const Text(
                'Your likes, comments, followers and other updates will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textSecondary,
                  fontSize: 12.5,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.98),
        border: Border(
          top: BorderSide(color: _borderColor.withValues(alpha: 0.82)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onTabTapped,
          backgroundColor: Colors.transparent,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: _luxuryGold,
          unselectedItemColor: _textSecondary,
          selectedFontSize: 10.5,
          unselectedFontSize: 10,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.movie_outlined),
              activeIcon: Icon(Icons.movie_rounded),
              label: 'Reel',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.add_circle_outline_rounded),
              activeIcon: Icon(Icons.add_circle_rounded),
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
    );
  }
}

class _SheetHeaderIcon extends StatelessWidget {
  final IconData icon;

  const _SheetHeaderIcon({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 47,
      height: 47,
      decoration: BoxDecoration(
        color: const Color(0xFFD9B66F).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFD9B66F).withValues(alpha: 0.17),
        ),
      ),
      child: Icon(icon, color: const Color(0xFFD9B66F), size: 22),
    );
  }
}

class _NotificationBackground extends StatelessWidget {
  const _NotificationBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF07090F), Color(0xFF0C1018), Color(0xFF07090F)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SizedBox.expand(),
        ),
        Positioned(
          top: -125,
          right: -100,
          child: Container(
            width: 285,
            height: 285,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFD9B66F).withValues(alpha: 0.11),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 50,
          left: -150,
          child: Container(
            width: 330,
            height: 330,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF6C63FF).withValues(alpha: 0.065),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoStretchScrollBehavior extends ScrollBehavior {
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
