import 'dart:async';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../Main_page/massage_page.dart';
import '../Main_page/friends_page.dart';
import '../Main_page/reels_page.dart';
import '../Main_page/post_screen/post_reel_upload.dart';
import '../Main_page/service_page/post_detail_page.dart';
import '../Main_page/reels_feature/reel_detail_page.dart';
import '../Api_services/notification_service.dart';
import '../Api_services/user_service.dart';
import '../Widgets/animated_skeleton.dart';
import '../Widgets/main_tab_route.dart';
import '../Main_page/profile_page.dart';
import 'setting_page.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key, this.initialNotification});

  final Map<String, dynamic>? initialNotification;

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  final int _currentIndex = 0;
  final NotificationService notificationService = NotificationService();
  final UserService userService = UserService();

  List<Map<String, dynamic>> notifications = [];
  final Set<String> _followRequestActionsInProgress = {};
  bool isLoadingNotifications = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  bool _hasLoadError = false;
  String? _beforeAt;
  String? _beforeId;
  int _serverUnreadCount = 0;
  String _activeFilter = 'All';
  final ScrollController _scrollController = ScrollController();
  StreamSubscription<Map<String, dynamic>>? _notificationSubscription;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMoreWhenNearEnd);
    _loadNotifications();
    _refreshUnreadCount();
    if (widget.initialNotification != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final notification = widget.initialNotification!;
        final id = notification['_id']?.toString();
        if (id != null && id.isNotEmpty) {
          _markAsRead(id, isRead: true);
        }
        _handleNotificationTap(notification);
      });
    }
    _notificationSubscription = notificationService.watchEvents().listen(
      (event) {
        if (event['event'] == 'connected') {
          _refreshUnreadCount();
          _loadNotifications(refresh: true);
        }
        if (event['event'] == 'notification' && event['notification'] is Map) {
          final incoming = Map<String, dynamic>.from(
            event['notification'] as Map,
          );
          final id = incoming['_id']?.toString();
          if (id == null ||
              notifications.any((item) => item['_id']?.toString() == id)) {
            return;
          }
          if (!mounted) return;
          setState(() {
            notifications.insert(0, incoming);
          });
        }
        if (event['event'] == 'notification_updated') {
          final id = event['notificationId']?.toString();
          final index = notifications.indexWhere(
            (item) => item['_id']?.toString() == id,
          );
          if (index >= 0 && mounted) {
            setState(
              () => notifications[index]['isRead'] = event['isRead'] == true,
            );
          }
        } else if (event['event'] == 'notifications_read_all' && mounted) {
          setState(() {
            for (final notification in notifications) {
              notification['isRead'] = true;
            }
          });
        } else if (event['event'] == 'notification_deleted') {
          final id = event['notificationId']?.toString();
          if (mounted) {
            setState(
              () => notifications.removeWhere(
                (item) => item['_id']?.toString() == id,
              ),
            );
          }
        }
        if (event['unreadCount'] is num && mounted) {
          setState(() {
            _serverUnreadCount = (event['unreadCount'] as num).toInt();
          });
        }
      },
      onError: (Object error) =>
          debugPrint('Notification stream error: $error'),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    unawaited(_notificationSubscription?.cancel());
    super.dispose();
  }

  Future<void> _refreshUnreadCount() async {
    final response = await notificationService.getUnreadCount();
    if (!mounted || !response.success) return;
    setState(() => _serverUnreadCount = response.data ?? 0);
  }

  Future<void> _loadNotifications({bool refresh = false}) async {
    if (isLoadingNotifications || _isLoadingMore) return;
    if (refresh) {
      _beforeAt = null;
      _beforeId = null;
      _hasMore = true;
    }
    setState(() {
      isLoadingNotifications = refresh || notifications.isEmpty;
      _isLoadingMore = !isLoadingNotifications;
      _hasLoadError = false;
    });

    final response = await notificationService.getNotifications(
      before: _beforeAt,
      beforeId: _beforeId,
    );

    if (!mounted) return;
    setState(() {
      isLoadingNotifications = false;
      _isLoadingMore = false;
      if (response.success) {
        final loaded = response.data ?? [];
        if (refresh || _beforeAt == null) {
          notifications = loaded;
        } else {
          final seenIds = notifications
              .map((item) => item['_id']?.toString())
              .toSet();
          notifications.addAll(
            loaded.where((item) => !seenIds.contains(item['_id']?.toString())),
          );
        }
        _hasMore = response.hasMore ?? false;
        final nextBefore = response.metadata?['nextBefore'];
        if (nextBefore is Map) {
          _beforeAt = nextBefore['createdAt']?.toString();
          _beforeId = nextBefore['id']?.toString();
        }
      } else {
        _hasLoadError = notifications.isEmpty;
        debugPrint('Notification load failed: ${response.error}');
      }
    });
  }

  void _loadMoreWhenNearEnd() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 320 &&
        _hasMore &&
        !isLoadingNotifications &&
        !_isLoadingMore) {
      _loadNotifications();
    }
  }

  List<Map<String, dynamic>> get _visibleNotifications {
    switch (_activeFilter) {
      case 'Unread':
        return notifications.where((item) => item['isRead'] != true).toList();
      case 'Mentions':
        return notifications
            .where(
              (item) => (item['type']?.toString().toUpperCase() ?? '').contains(
                'MENTION',
              ),
            )
            .toList();
      case 'Requests':
        return notifications
            .where(
              (item) => const {
                'FOLLOW_REQUEST',
                'GROUP_INVITATION',
              }.contains(item['type']?.toString().toUpperCase()),
            )
            .toList();
      default:
        return notifications;
    }
  }

  String _dateSection(Map<String, dynamic> notification) {
    final value = DateTime.tryParse(
      notification['createdAt']?.toString() ?? '',
    );
    if (value == null) return 'Earlier';
    final now = DateTime.now();
    final date = DateTime(value.year, value.month, value.day);
    final today = DateTime(now.year, now.month, now.day);
    if (date == today) return 'Today';
    if (date == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return 'Earlier';
  }

  String _formatTimestamp(dynamic rawValue) {
    final value = DateTime.tryParse(rawValue?.toString() ?? '');
    if (value == null) return '';
    final difference = DateTime.now().difference(value.toLocal());
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m ago';
    if (difference.inDays < 1) return '${difference.inHours}h ago';
    if (difference.inDays < 7) return '${difference.inDays}d ago';
    return DateFormat('MMM d').format(value.toLocal());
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
    final type = notification['type']?.toString().toUpperCase() ?? 'UNKNOWN';
    final fromUser = notification['fromUserId'] ?? {};

    final username = fromUser is Map
        ? fromUser['username'] ?? 'YaaroX'
        : 'YaaroX';

    final profilePicture = fromUser is Map ? fromUser['profilePicture'] : null;

    final message = notification['message']?.toString() ?? '';
    final isRead = notification['isRead'] == true;

    String displayText = '';
    IconData icon = Icons.notifications_rounded;
    Color iconColor = AppColors.darkGoldGold;

    switch (type) {
      case 'LIKE':
      case 'POST_LIKE':
        displayText = '$username liked your post';
        icon = Icons.favorite_rounded;
        iconColor = AppColors.darkGoldPink;
        break;

      case 'COMMENT':
      case 'POST_COMMENT':
        displayText = '$username commented on your post';
        icon = Icons.chat_bubble_rounded;
        iconColor = AppColors.darkGoldBlue;
        break;

      case 'FOLLOW':
        displayText = '$username followed you';
        icon = Icons.person_add_alt_1_rounded;
        iconColor = AppColors.darkGoldSuccess;
        break;

      case 'FOLLOW_REQUEST':
        displayText = '$username requested to follow you';
        icon = Icons.person_add_alt_1_rounded;
        iconColor = AppColors.darkGoldSuccess;
        break;

      case 'FOLLOW_ACCEPTED':
        displayText = '$username accepted your follow request';
        icon = Icons.verified_user_rounded;
        iconColor = AppColors.darkGoldSuccess;
        break;

      case 'SHARE':
      case 'POST_SHARE':
        displayText = '$username shared your post';
        icon = Icons.share_rounded;
        iconColor = AppColors.darkGoldPurple;
        break;

      case 'MENTION':
      case 'POST_MENTION':
      case 'STORY_MENTION':
      case 'GROUP_MENTION':
        displayText = notification['postId'] != null
            ? '$username mentioned you in a post'
            : (notification['reelId'] != null
                  ? '$username mentioned you in a reel'
                  : '$username mentioned you');
        icon = Icons.alternate_email_rounded;
        iconColor = AppColors.darkGoldBlue;
        break;

      case 'COMMENT_REPLY':
      case 'REEL_COMMENT':
        displayText = '$username replied to you';
        icon = Icons.reply_rounded;
        iconColor = AppColors.darkGoldBlue;
        break;

      case 'REEL_LIKE':
        displayText = '$username liked your reel';
        icon = Icons.favorite_rounded;
        iconColor = AppColors.darkGoldPink;
        break;

      case 'STORY_REPLY':
      case 'STORY_REACTION':
        displayText = '$username interacted with your story';
        icon = Icons.auto_awesome_rounded;
        iconColor = AppColors.darkGoldPurple;
        break;

      case 'GROUP_INVITATION':
        displayText = '$username invited you to a group';
        icon = Icons.group_add_rounded;
        iconColor = AppColors.darkGoldBlue;
        break;

      case 'GROUP_JOIN_APPROVED':
        displayText = 'Your group request was approved';
        icon = Icons.groups_rounded;
        iconColor = AppColors.darkGoldSuccess;
        break;

      case 'GROUP_ROLE_CHANGED':
        displayText = 'Your group role has changed';
        icon = Icons.admin_panel_settings_rounded;
        iconColor = AppColors.darkGoldGold;
        break;

      case 'ACCOUNT_VERIFIED':
        displayText = 'Your account is verified';
        icon = Icons.verified_rounded;
        iconColor = AppColors.darkGoldSuccess;
        break;

      case 'SECURITY_ALERT':
        displayText = 'Security alert';
        icon = Icons.shield_rounded;
        iconColor = AppColors.darkGoldDanger;
        break;

      case 'SYSTEM_ANNOUNCEMENT':
        displayText =
            notification['title']?.toString() ?? 'YaaroX announcement';
        icon = Icons.campaign_rounded;
        iconColor = AppColors.darkGoldGold;
        break;

      default:
        displayText = notification['title']?.toString().isNotEmpty == true
            ? notification['title'].toString()
            : message.isNotEmpty
            ? message
            : 'New YaaroX activity';
    }

    final bool hasProfilePicture =
        profilePicture != null && profilePicture.toString().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isRead
              ? [
                  AppColors.darkGoldSurfaceLight.withValues(alpha: 0.94),
                  AppColors.darkGoldSurface.withValues(alpha: 0.94),
                ]
              : [
                  AppColors.darkGoldGold.withValues(alpha: 0.14),
                  AppColors.darkGoldSurfaceLight.withValues(alpha: 0.98),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(
          color: isRead
              ? AppColors.darkGoldBorder.withValues(alpha: 0.88)
              : AppColors.darkGoldGold.withValues(alpha: 0.26),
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
              final id = notification['_id']?.toString();
              if (id != null && id.isNotEmpty) {
                _markAsRead(id, isRead: true);
              }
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
                          colors: [
                            AppColors.darkGoldGold,
                            AppColors.darkGoldGoldLight,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: AppColors.darkGoldSurfaceLight,
                        backgroundImage: hasProfilePicture
                            ? NetworkImage(profilePicture.toString())
                            : null,
                        child: !hasProfilePicture
                            ? const Icon(
                                Icons.person_rounded,
                                color: AppColors.darkGoldTextSecondary,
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
                          border: Border.all(
                            color: AppColors.darkGoldSurface,
                            width: 2,
                          ),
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
                                color: AppColors.darkGoldTextPrimary,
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
                                color: AppColors.darkGoldGold,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.darkGoldGold.withValues(
                                      alpha: 0.45,
                                    ),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (message.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.darkGoldTextSecondary.withValues(
                              alpha: 0.88,
                            ),
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: AppColors.darkGoldTextSecondary.withValues(
                              alpha: 0.70,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _formatTimestamp(notification['createdAt']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.darkGoldTextSecondary
                                    .withValues(alpha: 0.76),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (type == 'FOLLOW_REQUEST') ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 38,
                                child: OutlinedButton(
                                  onPressed:
                                      _followRequestActionsInProgress.contains(
                                        notification['_id']?.toString() ?? '',
                                      )
                                      ? null
                                      : () => _respondToFollowRequest(
                                          notification,
                                          approve: false,
                                        ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    foregroundColor: AppColors.darkGoldDanger,
                                    side: BorderSide(
                                      color: AppColors.darkGoldDanger
                                          .withValues(alpha: 0.65),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Decline',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SizedBox(
                                height: 38,
                                child: FilledButton(
                                  onPressed:
                                      _followRequestActionsInProgress.contains(
                                        notification['_id']?.toString() ?? '',
                                      )
                                      ? null
                                      : () => _respondToFollowRequest(
                                          notification,
                                          approve: true,
                                        ),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    backgroundColor: AppColors.darkGoldSuccess,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Accept',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                PopupMenuButton<String>(
                  tooltip: 'Notification options',
                  color: AppColors.darkGoldSurfaceLight,
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    color: AppColors.darkGoldTextSecondary,
                    size: 21,
                  ),
                  onSelected: (action) {
                    final id = notification['_id']?.toString();
                    if (id == null || id.isEmpty) return;
                    if (action == 'read') _markAsRead(id, isRead: true);
                    if (action == 'unread') _markAsRead(id, isRead: false);
                    if (action == 'delete') _confirmDelete(id);
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: isRead ? 'unread' : 'read',
                      child: Text(
                        isRead ? 'Mark as unread' : 'Mark as read',
                        style: const TextStyle(
                          color: AppColors.darkGoldTextPrimary,
                        ),
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete notification',
                        style: TextStyle(color: AppColors.darkGoldDanger),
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

  Future<List<String>?> _showFollowRequestPermissionsDialog() async {
    const categories = <String, String>{
      'posts': 'Posts',
      'reels': 'Reels',
      'savedPosts': 'Saved posts',
      'savedReels': 'Saved reels',
      'tagged': 'Tagged content',
      'followers': 'Followers list',
      'following': 'Following list',
    };
    final selected = <String>{};
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: AppColors.darkGoldSurfaceLight,
          title: const Text(
            'Choose follower access',
            style: TextStyle(color: AppColors.darkGoldTextPrimary),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Select which parts of your profile this follower can view. No selection means no private sections are shared.',
                    style: TextStyle(color: AppColors.darkGoldTextSecondary),
                  ),
                  const SizedBox(height: 8),
                  ...categories.entries.map(
                    (entry) => CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        entry.value,
                        style: const TextStyle(
                          color: AppColors.darkGoldTextPrimary,
                        ),
                      ),
                      value: selected.contains(entry.key),
                      activeColor: AppColors.darkGoldGold,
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
              child: const Text('Accept'),
            ),
          ],
        ),
      ),
    );
    return approved == true ? selected.toList() : null;
  }

  Future<void> _respondToFollowRequest(
    Map<String, dynamic> notification, {
    required bool approve,
  }) async {
    final actor = notification['fromUserId'];
    final requesterId = actor is Map
        ? actor['_id']?.toString()
        : actor?.toString();
    final notificationId = notification['_id']?.toString();
    if (requesterId == null ||
        requesterId.isEmpty ||
        notificationId == null ||
        notificationId.isEmpty ||
        _followRequestActionsInProgress.contains(notificationId)) {
      return;
    }

    final permissions = approve
        ? await _showFollowRequestPermissionsDialog()
        : const <String>[];
    if (!mounted || (approve && permissions == null)) return;
    if (!_followRequestActionsInProgress.add(notificationId)) return;

    setState(() {});
    final response = approve
        ? await userService.approveFollowRequest(requesterId, permissions!)
        : await userService.rejectFollowRequest(requesterId);
    if (!mounted) return;
    _followRequestActionsInProgress.remove(notificationId);

    if (!response.success) {
      setState(() {});
      _showMessage(
        response.error ??
            (approve
                ? 'Unable to accept follow request.'
                : 'Unable to decline follow request.'),
      );
      return;
    }

    setState(() {
      notifications.removeWhere(
        (item) => item['_id']?.toString() == notificationId,
      );
    });
    await _refreshUnreadCount();
    _showMessage(
      approve ? 'Follow request accepted.' : 'Follow request declined.',
    );
  }

  Future<void> _markAsRead(
    String notificationId, {
    required bool isRead,
  }) async {
    final oldIndex = notifications.indexWhere(
      (item) => item['_id']?.toString() == notificationId,
    );
    if (oldIndex < 0) return;
    final previous = notifications[oldIndex]['isRead'] == true;
    setState(() => notifications[oldIndex]['isRead'] = isRead);
    final response = await notificationService.markAsRead(
      notificationId,
      isRead: isRead,
    );
    if (!mounted) return;
    if (!response.success) {
      final currentIndex = notifications.indexWhere(
        (item) => item['_id']?.toString() == notificationId,
      );
      if (currentIndex >= 0) {
        setState(() => notifications[currentIndex]['isRead'] = previous);
      }
      _showMessage(response.error ?? 'Unable to update notification.');
    } else {
      final unreadCount = response.metadata?['unreadCount'];
      if (unreadCount is num) {
        setState(() => _serverUnreadCount = unreadCount.toInt());
      }
    }
  }

  void _handleNotificationTap(Map<String, dynamic> notification) {
    final postPayload = notification['postId'];
    final reelPayload = notification['reelId'];
    final type = notification['type']?.toString().toUpperCase() ?? '';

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
      return;
    }

    final actor = notification['fromUserId'];
    final actorId = actor is Map ? actor['_id']?.toString() : actor?.toString();
    if (actorId != null &&
        actorId.isNotEmpty &&
        const {'FOLLOW', 'FOLLOW_ACCEPTED', 'FOLLOW_REQUEST'}.contains(type)) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfilePage(viewUserId: actorId)),
      );
      return;
    }

    final message = notification['message']?.toString();
    if (type == 'SYSTEM_ANNOUNCEMENT' &&
        message != null &&
        message.isNotEmpty) {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppColors.darkGoldSurfaceLight,
          title: Text(
            notification['title']?.toString() ?? 'YaaroX announcement',
            style: const TextStyle(color: AppColors.darkGoldTextPrimary),
          ),
          content: Text(
            message,
            style: const TextStyle(color: AppColors.darkGoldTextSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Close',
                style: TextStyle(color: AppColors.darkGoldGold),
              ),
            ),
          ],
        ),
      );
      return;
    }

    _showMessage('This destination is no longer available.');
  }

  Future<void> _confirmDelete(String notificationId) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.darkGoldSurfaceLight,
        title: const Text(
          'Delete notification?',
          style: TextStyle(color: AppColors.darkGoldTextPrimary),
        ),
        content: const Text(
          'This notification will be removed from your devices.',
          style: TextStyle(color: AppColors.darkGoldTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.darkGoldTextSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.darkGoldDanger),
            ),
          ),
        ],
      ),
    );
    if (shouldDelete != true) return;
    final index = notifications.indexWhere(
      (item) => item['_id']?.toString() == notificationId,
    );
    if (index < 0) return;
    final removed = notifications.removeAt(index);
    setState(() {});
    final response = await notificationService.deleteNotification(
      notificationId,
    );
    if (!mounted) return;
    if (!response.success) {
      setState(
        () => notifications.insert(
          index.clamp(0, notifications.length).toInt(),
          removed,
        ),
      );
      _showMessage(response.error ?? 'Unable to delete notification.');
    } else {
      final unreadCount = response.metadata?['unreadCount'];
      if (unreadCount is num) {
        setState(() => _serverUnreadCount = unreadCount.toInt());
      }
    }
  }

  Future<void> _markAllAsRead() async {
    final response = await notificationService.markAllAsRead();
    if (!mounted) return;
    if (response.success) {
      setState(() {
        _serverUnreadCount = 0;
        for (final notification in notifications) {
          notification['isRead'] = true;
        }
      });
    } else {
      _showMessage(response.error ?? 'Unable to mark notifications as read.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void threeDotOption(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: BoxDecoration(
            color: AppColors.darkGoldSurfaceLight,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(
                color: AppColors.darkGoldGold.withValues(alpha: 0.20),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.42),
                blurRadius: 40,
                offset: const Offset(0, -15),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 46,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.darkGoldTextSecondary.withValues(
                      alpha: 0.28,
                    ),
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _buildSheetOption(
                icon: Icons.done_all_rounded,
                label: 'Mark all as read',
                color: AppColors.darkGoldGold,
                onTap: () {
                  Navigator.pop(context);
                  _markAllAsRead();
                },
              ),
              _buildSheetOption(
                icon: Icons.settings_rounded,
                label: 'Notification settings',
                color: AppColors.darkGoldBlue,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    this.context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const SettingsPage(openNotificationSettings: true),
                    ),
                  );
                },
              ),
            ],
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
                  color: AppColors.darkGoldTextPrimary,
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
    final int unreadCount = _serverUnreadCount;

    return Scaffold(
      backgroundColor: AppColors.darkGoldBackground,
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
              AppColors.darkGoldSurfaceLight.withValues(alpha: 0.97),
              AppColors.darkGoldSurface.withValues(alpha: 0.95),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppColors.darkGoldGold.withValues(alpha: 0.16),
          ),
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
                    color: AppColors.darkGoldSurface.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: AppColors.darkGoldBorder.withValues(alpha: 0.75),
                    ),
                  ),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.darkGoldTextPrimary,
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
                    AppColors.darkGoldGold.withValues(alpha: 0.20),
                    AppColors.darkGoldGold.withValues(alpha: 0.07),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.16),
                ),
              ),
              child: const Icon(
                Icons.notifications_active_outlined,
                color: AppColors.darkGoldGold,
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
                      color: AppColors.darkGoldTextPrimary,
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
                      color: AppColors.darkGoldTextSecondary.withValues(
                        alpha: 0.82,
                      ),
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
                    color: AppColors.darkGoldBackground.withValues(alpha: 0.47),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: AppColors.darkGoldBorder),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: AppColors.darkGoldTextPrimary,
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

    final visible = _visibleNotifications;
    final entries = <Map<String, dynamic>>[];
    String? lastSection;
    for (final notification in visible) {
      final section = _dateSection(notification);
      if (section != lastSection) {
        entries.add({'_sectionHeader': section});
        lastSection = section;
      }
      entries.add(notification);
    }

    return Column(
      children: [
        SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              for (final filter in const [
                'All',
                'Unread',
                'Mentions',
                'Requests',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filter),
                    selected: _activeFilter == filter,
                    onSelected: (_) => setState(() => _activeFilter = filter),
                    selectedColor: AppColors.darkGoldGold.withValues(
                      alpha: 0.18,
                    ),
                    backgroundColor: AppColors.darkGoldSurface,
                    side: BorderSide(
                      color: _activeFilter == filter
                          ? AppColors.darkGoldGold.withValues(alpha: 0.48)
                          : AppColors.darkGoldBorder,
                    ),
                    labelStyle: TextStyle(
                      color: _activeFilter == filter
                          ? AppColors.darkGoldGold
                          : AppColors.darkGoldTextSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _hasLoadError
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.cloud_off_rounded,
                          color: AppColors.darkGoldGold,
                          size: 40,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Notifications could not be loaded.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.darkGoldTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => _loadNotifications(refresh: true),
                          child: const Text(
                            'Try again',
                            style: TextStyle(color: AppColors.darkGoldGold),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : visible.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  color: AppColors.darkGoldGold,
                  backgroundColor: AppColors.darkGoldSurfaceLight,
                  onRefresh: () => _loadNotifications(refresh: true),
                  child: ScrollConfiguration(
                    behavior: const _NoStretchScrollBehavior(),
                    child: ListView.builder(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: ClampingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 5, 16, 28),
                      itemCount: entries.length + (_isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= entries.length) {
                          return const Padding(
                            padding: EdgeInsets.all(18),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.darkGoldGold,
                                strokeWidth: 2,
                              ),
                            ),
                          );
                        }
                        final entry = entries[index];
                        if (entry.containsKey('_sectionHeader')) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(2, 14, 2, 10),
                            child: Text(
                              entry['_sectionHeader'].toString(),
                              style: const TextStyle(
                                color: AppColors.darkGoldGold,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          );
                        }
                        return _buildNotificationItem(entry);
                      },
                    ),
                  ),
                ),
        ),
      ],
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
            color: AppColors.darkGoldSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.darkGoldBorder),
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
                AppColors.darkGoldSurfaceLight.withValues(alpha: 0.96),
                AppColors.darkGoldSurface.withValues(alpha: 0.94),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.darkGoldBorder),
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
                      AppColors.darkGoldGold.withValues(alpha: 0.20),
                      AppColors.darkGoldGold.withValues(alpha: 0.06),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: AppColors.darkGoldGold.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: AppColors.darkGoldGold,
                  size: 39,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'No notifications yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.darkGoldTextPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              const Text(
                'Your likes, comments, followers and other updates will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.darkGoldTextSecondary,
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
        color: AppColors.darkGoldSurface.withValues(alpha: 0.98),
        border: Border(
          top: BorderSide(
            color: AppColors.darkGoldBorder.withValues(alpha: 0.82),
          ),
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
          selectedItemColor: AppColors.darkGoldGold,
          unselectedItemColor: AppColors.darkGoldTextSecondary,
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

class _NotificationBackground extends StatelessWidget {
  const _NotificationBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.darkGoldBackground,
                AppColors.chatBackgroundDeepCharcoal,
                AppColors.darkGoldBackground,
              ],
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
                  AppColors.darkGoldGold.withValues(alpha: 0.11),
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
                  AppColors.chatAccentBlue.withValues(alpha: 0.065),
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
