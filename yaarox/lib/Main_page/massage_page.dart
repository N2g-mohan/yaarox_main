import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'friends_page.dart';
import 'reels_page.dart';
import 'home_page.dart';
import '../Screens/chat_page.dart';
import '../Screens/ai_chat_page.dart';
import 'post_screen/post_reel_upload.dart';
import 'package:intl/intl.dart';
import '../Api_services/api_config.dart';
import '../Api_services/auth_service.dart';
import '../Api_services/message_service.dart';
import '../Api_services/user_service.dart';
import '../Widgets/animated_skeleton.dart';
import '../Widgets/main_bottom_navigation.dart';
import '../Widgets/main_tab_route.dart';
import '../Widgets/unread_message_indicator.dart';

enum FilterType { none, date, following, nonFollower, unseen }

String _conversationPreview(Map<String, dynamic> conversation) {
  final preview = conversation['lastMessage']?.toString().trim();
  return preview == null || preview.isEmpty ? 'No messages yet' : preview;
}

class MessagePage extends StatefulWidget {
  const MessagePage({super.key});

  @override
  State<MessagePage> createState() => _MessagePageState();
}

class _MessagePageState extends State<MessagePage> {
  final TextEditingController _searchController = TextEditingController();
  final int _currentIndex = 4;
  final bool _showRequestMessage = false;
  late MessageService messageService;
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  List<Map<String, dynamic>> conversations = [];
  List<Map<String, dynamic>> hiddenConversations = [];
  List<Map<String, dynamic>> _allVisibleConversations = [];
  DateTime? _filterDate;
  FilterType _activeFilter = FilterType.none;
  bool isLoadingConversations = false;
  bool _hasLoadedConversations = false;
  bool _reloadAfterConversationLoad = false;
  final Set<String> _pinnedConversationIds = {};
  final Set<String> _importantConversationIds = {};
  final Set<String> _followedUserIds = {};
  final Set<String> _selectedConversationIds = {};
  String? _currentUserId;
  List<Map<String, dynamic>> _followerUsers = [];
  List<Map<String, dynamic>> _followingUsers = [];
  Future<void> _connectionsLoadFuture = Future<void>.value();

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
    messageService = MessageService();
    MessageService.unreadMessageCount.addListener(
      _handleUnreadMessageCountChanged,
    );
    MessageService.conversationUpdateRevision.addListener(
      _handleConversationUpdate,
    );
    _connectionsLoadFuture = _initializeFilterData();
    Future.wait([
      _loadPinnedConversationIds(),
      _loadImportantConversationIds(),
      _connectionsLoadFuture,
    ]).then((_) {
      if (mounted) {
        _loadConversations();
      }
    });
  }

  @override
  void dispose() {
    MessageService.unreadMessageCount.removeListener(
      _handleUnreadMessageCountChanged,
    );
    MessageService.conversationUpdateRevision.removeListener(
      _handleConversationUpdate,
    );
    _searchController.dispose();
    super.dispose();
  }

  void _handleUnreadMessageCountChanged() {
    _queueConversationRefresh();
  }

  void _handleConversationUpdate() {
    _queueConversationRefresh();
  }

  void _queueConversationRefresh() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (isLoadingConversations || !_hasLoadedConversations) {
      _reloadAfterConversationLoad = true;
      return;
    }
    unawaited(_loadConversations());
  }

  void _loadPendingConversationRefresh() {
    if (!_reloadAfterConversationLoad || !mounted) return;
    _reloadAfterConversationLoad = false;
    unawaited(_loadConversations());
  }

  Future<void> _loadPinnedConversationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pinnedIds = prefs.getStringList('pinnedConversationIds') ?? [];
      setState(() {
        _pinnedConversationIds
          ..clear()
          ..addAll(pinnedIds.where((id) => id.isNotEmpty));
      });
    } catch (e) {
      debugPrint('Failed to load pinned conversations: $e');
    }
  }

  Future<void> _loadImportantConversationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final importantIds =
          prefs.getStringList('importantConversationIds') ?? [];
      setState(() {
        _importantConversationIds
          ..clear()
          ..addAll(importantIds.where((id) => id.isNotEmpty));
      });
    } catch (e) {
      debugPrint('Failed to load important conversations: $e');
    }
  }

  Future<void> _initializeFilterData() async {
    try {
      final userId = await _authService.getUserId();
      if (userId == null || userId.isEmpty) return;

      final responses = await Future.wait([
        _userService.getFollowing(userId),
        _userService.getFollowers(userId),
      ]);
      if (!mounted) return;
      setState(() {
        _currentUserId = userId;
        _followingUsers = responses[0].success ? responses[0].data ?? [] : [];
        _followerUsers = responses[1].success ? responses[1].data ?? [] : [];
        if (responses[0].success) {
          _followedUserIds
            ..clear()
            ..addAll(
              _followingUsers
                  .map((item) => item['_id']?.toString() ?? '')
                  .where((id) => id.isNotEmpty),
            );
        }
      });
      if (!responses[0].success || !responses[1].success) {
        debugPrint(
          'Failed to load group picker connections: '
          '${responses[0].error ?? responses[1].error}',
        );
      }
    } catch (e) {
      debugPrint('Failed to load following list for filters: $e');
    }
  }

  List<Map<String, dynamic>> _applyFilter(List<Map<String, dynamic>> items) {
    if (_activeFilter == FilterType.none) return items;

    return items.where((conversation) {
      final otherUserId = conversation['userId']?.toString() ?? '';
      final lastMessageTime = conversation['lastMessageTime'];
      final unreadCount = conversation['unreadCount'] ?? 0;

      switch (_activeFilter) {
        case FilterType.date:
          if (_filterDate == null) return true;
          if (lastMessageTime == null) return false;
          final convTime = DateTime.tryParse(lastMessageTime.toString());
          if (convTime == null) return false;
          return convTime.year == _filterDate!.year &&
              convTime.month == _filterDate!.month &&
              convTime.day == _filterDate!.day;
        case FilterType.following:
          return _followedUserIds.contains(otherUserId);
        case FilterType.nonFollower:
          return otherUserId.isNotEmpty &&
              !_followedUserIds.contains(otherUserId);
        case FilterType.unseen:
          return unreadCount is int && unreadCount > 0;
        case FilterType.none:
          return true;
      }
    }).toList();
  }

  void _setFilter(FilterType filter, [DateTime? date]) {
    setState(() {
      _activeFilter = filter;
      if (filter == FilterType.date) {
        _filterDate = date;
      } else {
        _filterDate = null;
      }
    });

    setState(() {
      conversations = _applyFilter(_allVisibleConversations);
    });
  }

  Future<void> _savePinnedConversationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'pinnedConversationIds',
        _pinnedConversationIds.toList(),
      );
    } catch (e) {
      debugPrint('Failed to save pinned conversations: $e');
    }
  }

  Future<void> _saveImportantConversationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'importantConversationIds',
        _importantConversationIds.toList(),
      );
    } catch (e) {
      debugPrint('Failed to save important conversations: $e');
    }
  }

  Future<void> _loadConversations() async {
    setState(() => isLoadingConversations = true);
    final response = await messageService.getAllConversations();
    if (!mounted) return;
    if (response.success) {
      final rawConversations = response.data ?? [];
      final uniqueVisible = <String, Map<String, dynamic>>{};
      final uniqueHidden = <String, Map<String, dynamic>>{};

      for (final conversation in rawConversations) {
        final convId = conversation['conversationId']?.toString() ?? '';
        if (convId.isEmpty) continue;
        if (conversation['isHiddenForCurrentUser'] == true) {
          uniqueHidden[convId] = conversation;
        } else {
          uniqueVisible[convId] = conversation;
        }
      }

      final visibleConversations = uniqueVisible.values.toList();
      final hiddenConversationsList = uniqueHidden.values.toList();

      visibleConversations.sort((a, b) {
        final aConvId = a['conversationId']?.toString() ?? '';
        final bConvId = b['conversationId']?.toString() ?? '';
        final aPinned = _pinnedConversationIds.contains(aConvId);
        final bPinned = _pinnedConversationIds.contains(bConvId);
        if (aPinned != bPinned) return aPinned ? -1 : 1;

        final aImportant = _importantConversationIds.contains(aConvId);
        final bImportant = _importantConversationIds.contains(bConvId);
        if (aImportant != bImportant) return aImportant ? -1 : 1;

        final aTime =
            DateTime.tryParse(a['lastMessageTime']?.toString() ?? '') ??
            DateTime(1970);
        final bTime =
            DateTime.tryParse(b['lastMessageTime']?.toString() ?? '') ??
            DateTime(1970);
        return bTime.compareTo(aTime);
      });

      hiddenConversationsList.sort((a, b) {
        final aTime =
            DateTime.tryParse(a['lastMessageTime']?.toString() ?? '') ??
            DateTime(1970);
        final bTime =
            DateTime.tryParse(b['lastMessageTime']?.toString() ?? '') ??
            DateTime(1970);
        return bTime.compareTo(aTime);
      });

      setState(() {
        _allVisibleConversations = visibleConversations;
        conversations = _applyFilter(visibleConversations);
        hiddenConversations = hiddenConversationsList;
        isLoadingConversations = false;
        _hasLoadedConversations = true;
      });
      _loadPendingConversationRefresh();
    } else {
      setState(() {
        isLoadingConversations = false;
        _hasLoadedConversations = true;
      });
      _loadPendingConversationRefresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Failed to load messages')),
      );
    }
  }

  void _togglePinConversation(String conversationId) {
    setState(() {
      if (_pinnedConversationIds.contains(conversationId)) {
        _pinnedConversationIds.remove(conversationId);
      } else {
        _pinnedConversationIds.add(conversationId);
      }
    });
    _savePinnedConversationIds();
    _loadConversations();
  }

  void _toggleImportantConversation(String conversationId) {
    setState(() {
      if (_importantConversationIds.contains(conversationId)) {
        _importantConversationIds.remove(conversationId);
      } else {
        _importantConversationIds.add(conversationId);
      }
    });
    _saveImportantConversationIds();
    _loadConversations();
  }

  bool get _isSelectionModeActive => _selectedConversationIds.isNotEmpty;

  void _toggleConversationSelection(String conversationId) {
    setState(() {
      if (_selectedConversationIds.contains(conversationId)) {
        _selectedConversationIds.remove(conversationId);
      } else {
        _selectedConversationIds.add(conversationId);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedConversationIds.clear();
    });
  }

  void _batchTogglePinSelected() {
    final allPinned = _selectedConversationIds.every(
      _pinnedConversationIds.contains,
    );
    setState(() {
      for (final id in _selectedConversationIds) {
        if (allPinned) {
          _pinnedConversationIds.remove(id);
        } else {
          _pinnedConversationIds.add(id);
        }
      }
    });
    _savePinnedConversationIds();
    _loadConversations();
    _clearSelection();
  }

  void _batchToggleImportantSelected() {
    final allImportant = _selectedConversationIds.every(
      _importantConversationIds.contains,
    );
    setState(() {
      for (final id in _selectedConversationIds) {
        if (allImportant) {
          _importantConversationIds.remove(id);
        } else {
          _importantConversationIds.add(id);
        }
      }
    });
    _saveImportantConversationIds();
    _loadConversations();
    _clearSelection();
  }

  Future<void> _batchHideSelected() async {
    final selectedConversations = _allVisibleConversations.where((
      conversation,
    ) {
      return _selectedConversationIds.contains(
            conversation['conversationId']?.toString() ?? '',
          ) &&
          conversation['isGroup'] != true;
    }).toList();
    final responses = await Future.wait(
      selectedConversations.map((conversation) {
        return messageService.updateConversationPrivacy(
          conversation['userId']?.toString() ?? '',
          'hide_for_me',
        );
      }),
    );
    _clearSelection();
    await _loadConversations();
    final failedResponse = responses.where((response) => !response.success);
    if (failedResponse.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failedResponse.first.error ?? 'Some chats could not be hidden.',
          ),
        ),
      );
    }
  }

  Future<void> _batchDeleteSelected() async {
    final selectedIds = _selectedConversationIds.toList();
    for (final id in selectedIds) {
      final conversation = conversations.firstWhere(
        (conversation) => conversation['conversationId']?.toString() == id,
        orElse: () => {},
      );
      final otherUserId = conversation['userId']?.toString() ?? '';
      if (otherUserId.isEmpty) continue;
      final response = conversation['isGroup'] == true
          ? conversation['myGroupRole'] == 'main_admin'
                ? await messageService.deleteGroup(otherUserId)
                : await messageService.leaveGroup(otherUserId)
          : await messageService.deleteConversation(otherUserId);
      if (response.success) {
        setState(() {
          _pinnedConversationIds.remove(id);
          _importantConversationIds.remove(id);
          for (final conversation in conversations) {
            if (conversation['conversationId']?.toString() == id) {
              conversation['lastMessage'] = '';
              conversation['lastMessageTime'] = null;
              conversation['unreadCount'] = 0;
            }
          }
          for (final conversation in hiddenConversations) {
            if (conversation['conversationId']?.toString() == id) {
              conversation['lastMessage'] = '';
              conversation['lastMessageTime'] = null;
              conversation['unreadCount'] = 0;
            }
          }
        });
      }
    }
    await _savePinnedConversationIds();
    await _saveImportantConversationIds();
    _clearSelection();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selected chat messages cleared')),
      );
    }
    _loadConversations();
  }

  Future<void> _hideConversation(String conversationId) async {
    final conversation = conversations.firstWhere(
      (conversation) =>
          conversation['conversationId']?.toString() == conversationId,
      orElse: () => {},
    );
    final otherUserId = conversation['userId']?.toString() ?? '';
    if (otherUserId.isEmpty) return;
    if (conversation['isGroup'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mute this group from its group information.'),
        ),
      );
      return;
    }

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.socialSurfaceSoft,
        title: const Text(
          'Hide chat',
          style: TextStyle(color: AppColors.socialTextPrimary),
        ),
        content: const Text(
          'Hide for me only affects your account. Requesting a shared hide hides it for you now; the other person must approve before it is hidden for them. Only the requester can restore a shared hide.',
          style: TextStyle(color: AppColors.socialTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'hide_for_me'),
            child: const Text('Hide for me'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, 'request_shared_hide'),
            child: const Text('Request hide for both'),
          ),
        ],
      ),
    );
    if (action == null) return;

    final response = await messageService.updateConversationPrivacy(
      otherUserId,
      action,
    );
    if (!mounted) return;
    if (!response.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Unable to hide this chat.')),
      );
      return;
    }
    await _loadConversations();
    if (mounted && action == 'request_shared_hide') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chat hidden for you. Approval request sent.'),
        ),
      );
    }
  }

  Future<bool> _unhideConversation(String conversationId) async {
    final conversation = hiddenConversations.firstWhere(
      (conversation) =>
          conversation['conversationId']?.toString() == conversationId,
      orElse: () => {},
    );
    final otherUserId = conversation['userId']?.toString() ?? '';
    if (otherUserId.isEmpty || conversation['canUnhide'] == false) return false;
    final wasSharedHidden = conversation['isSharedHidden'] == true;
    final wasAwaitingApproval =
        conversation['sharedHideRequestStatus'] == 'pending';

    final response = await messageService.updateConversationPrivacy(
      otherUserId,
      'unhide_for_me',
    );
    if (!mounted) return false;
    if (!response.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response.error ?? 'Unable to unhide this chat.'),
        ),
      );
      return false;
    }
    await _loadConversations();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasSharedHidden
                ? 'Chat restored for both accounts.'
                : wasAwaitingApproval
                ? 'Chat unhidden and approval request cancelled.'
                : 'Chat unhidden for you.',
          ),
        ),
      );
    }
    return true;
  }

  Future<void> _deleteConversation(
    String conversationId,
    String otherUserId,
  ) async {
    if (!mounted) return;

    final selectedConversation = _allVisibleConversations.firstWhere(
      (conversation) =>
          conversation['conversationId']?.toString() == conversationId,
      orElse: () => {},
    );
    if (selectedConversation['isGroup'] == true) {
      final isMainAdmin = selectedConversation['myGroupRole'] == 'main_admin';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(isMainAdmin ? 'Delete group?' : 'Leave group?'),
          content: Text(
            isMainAdmin
                ? 'This permanently deletes the group and its messages for everyone.'
                : 'You will leave this group and stop receiving messages.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(isMainAdmin ? 'Delete' : 'Leave'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final result = isMainAdmin
          ? await messageService.deleteGroup(otherUserId)
          : await messageService.leaveGroup(otherUserId);
      if (!mounted) return;
      if (!result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Unable to update group')),
        );
        return;
      }
      await _loadConversations();
      return;
    }

    bool clearMessages = false;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: AppColors.socialSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: const BorderSide(
                  color: AppColors.messageBorderMutedBlueShade2,
                ),
              ),
              title: const Text(
                'Delete chat list',
                style: TextStyle(
                  color: AppColors.socialTextPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Choose what to remove from this chat list:',
                    style: TextStyle(
                      color: AppColors.socialTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    value: clearMessages,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.midnightPurpleSoft,
                    checkColor: AppColors.socialTextPrimary,
                    title: const Text(
                      'Clear all chats',
                      style: TextStyle(
                        color: AppColors.socialTextPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Delete the stored chat history too',
                      style: TextStyle(color: AppColors.socialTextSecondary),
                    ),
                    onChanged: (value) {
                      setState(() {
                        clearMessages = value ?? false;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(
                    dialogContext,
                  ).pop({'confirm': false, 'clearMessages': false}),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: AppColors.midnightPurpleSoft),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(
                    dialogContext,
                  ).pop({'confirm': true, 'clearMessages': clearMessages}),
                  child: const Text(
                    'Delete',
                    style: TextStyle(color: AppColors.messageTextRed),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null || result['confirm'] != true) return;

    final deleteAllMessages = result['clearMessages'] == true;
    final response = await messageService.deleteConversation(
      otherUserId,
      clearMessages: deleteAllMessages,
    );

    if (response.success) {
      if (deleteAllMessages) {
        setState(() {
          _pinnedConversationIds.remove(conversationId);
          _importantConversationIds.remove(conversationId);
          conversations.removeWhere(
            (conversation) =>
                conversation['conversationId']?.toString() == conversationId,
          );
          hiddenConversations.removeWhere(
            (conversation) =>
                conversation['conversationId']?.toString() == conversationId,
          );
        });
      } else {
        setState(() {
          _pinnedConversationIds.remove(conversationId);
          _importantConversationIds.remove(conversationId);
          conversations.removeWhere(
            (conversation) =>
                conversation['conversationId']?.toString() == conversationId,
          );
          hiddenConversations.removeWhere(
            (conversation) =>
                conversation['conversationId']?.toString() == conversationId,
          );
        });
      }

      await _savePinnedConversationIds();
      await _saveImportantConversationIds();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deleteAllMessages
                ? 'Chat list and messages cleared successfully'
                : 'Chat list removed successfully',
          ),
        ),
      );
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Failed to delete chat')),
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
        destination = ReelsPage();
        break;
      case 2:
        destination = PostPage();
        break;
      case 3:
        destination = FriendsPage();
        break;
      case 4:
        return;
      default:
        return;
    }

    replaceWithMainTab(context, destination);
  }

  void _showMenuOptions(BuildContext context, TapDownDetails details) {
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final Offset tapPosition = details.globalPosition;

    showMenu(
      context: context,
      color: AppColors.socialSurfaceSoft,
      elevation: 14,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.socialBorder),
      ),
      position: RelativeRect.fromLTRB(
        tapPosition.dx,
        tapPosition.dy,
        overlay.size.width - tapPosition.dx,
        overlay.size.height - tapPosition.dy,
      ),
      items: const [
        PopupMenuItem(
          value: 'group',
          child: Row(
            children: [
              Icon(
                Icons.group_add_rounded,
                color: AppColors.midnightPurpleSoft,
              ),
              SizedBox(width: 12),
              Text(
                'Create Group',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'channel',
          child: Row(
            children: [
              Icon(Icons.campaign_rounded, color: AppColors.socialGold),
              SizedBox(width: 12),
              Text(
                'Create Channel',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'groupInvitations',
          child: Row(
            children: [
              Icon(
                Icons.mark_email_unread_outlined,
                color: AppColors.socialGold,
              ),
              SizedBox(width: 12),
              Text(
                'Group invitations',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'joinGroup',
          child: Row(
            children: [
              Icon(Icons.link_rounded, color: AppColors.midnightPurpleSoft),
              SizedBox(width: 12),
              Text(
                'Join with invite link',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'hiddenChats',
          child: Row(
            children: [
              Icon(Icons.visibility_off_rounded, color: AppColors.socialGold),
              SizedBox(width: 12),
              Text(
                'Hidden Chats',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
      ],
    ).then((value) {
      if (value == 'group') {
        _showCreateGroupDialog();
      } else if (value == 'channel') {
        debugPrint('Create Channel tapped');
      } else if (value == 'hiddenChats') {
        _navigateToHiddenChats();
      } else if (value == 'groupInvitations') {
        _showGroupInvitations();
      } else if (value == 'joinGroup') {
        _showJoinGroupDialog();
      }
    });
  }

  Widget _connectionTab({
    required String label,
    required int count,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: active
                ? AppColors.socialGold.withValues(alpha: 0.13)
                : AppColors.socialSurfaceSoft,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: active
                  ? AppColors.socialGold.withValues(alpha: 0.52)
                  : AppColors.socialBorder,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                label == 'Following'
                    ? Icons.person_add_alt_1_rounded
                    : Icons.people_alt_rounded,
                size: 15,
                color: active
                    ? AppColors.socialGold
                    : AppColors.socialTextSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '$label · $count',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active
                        ? AppColors.socialGold
                        : AppColors.socialTextSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCreateGroupDialog() async {
    await _connectionsLoadFuture;
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final currentUserId = _currentUserId;
    final nameController = TextEditingController();
    final searchController = TextEditingController();
    final selectedUsers = <String, Map<String, dynamic>>{};
    List<Map<String, dynamic>> searchResults = [];
    final followers = List<Map<String, dynamic>>.of(_followerUsers);
    final following = List<Map<String, dynamic>>.of(_followingUsers);
    XFile? pickedImage;
    bool searching = false;
    bool creating = false;
    String activeList = 'Following';
    String? listLoadError;
    Timer? searchDebounce;
    var searchRequestId = 0;
    final searchFocusNode = FocusNode();
    bool searchExpanded = false;
    bool searchFocusListenerInstalled = false;
    bool closing = false;
    VoidCallback? searchFocusListener;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _DialogResourceScope(
        controllers: [nameController, searchController],
        focusNodes: [searchFocusNode],
        onDispose: () {
          searchDebounce?.cancel();
          final listener = searchFocusListener;
          if (listener != null) searchFocusNode.removeListener(listener);
        },
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            void closeDialog() {
              if (creating || closing) return;
              closing = true;
              searchDebounce?.cancel();
              searchRequestId++;
              searchFocusNode.unfocus();
              Navigator.of(dialogContext).pop();
            }

            if (!searchFocusListenerInstalled) {
              searchFocusListenerInstalled = true;
              searchFocusListener = () {
                if (closing || !context.mounted) return;
                setDialogState(() => searchExpanded = searchFocusNode.hasFocus);
              };
              searchFocusNode.addListener(searchFocusListener!);
            }

            Future<void> searchUsers(String query) async {
              searchDebounce?.cancel();
              final requestId = ++searchRequestId;
              if (closing) return;
              if (query.trim().length < 2) {
                setDialogState(() {
                  searchResults = [];
                  searching = false;
                });
                return;
              }
              searchDebounce = Timer(
                const Duration(milliseconds: 300),
                () async {
                  if (closing ||
                      !context.mounted ||
                      ModalRoute.of(dialogContext)?.isCurrent != true) {
                    return;
                  }
                  setDialogState(() => searching = true);
                  final result = await _userService.searchUsers(query.trim());
                  if (closing ||
                      !context.mounted ||
                      ModalRoute.of(dialogContext)?.isCurrent != true ||
                      requestId != searchRequestId) {
                    return;
                  }
                  setDialogState(() {
                    searching = false;
                    searchResults = result.success ? result.data ?? [] : [];
                    if (!result.success) listLoadError = result.error;
                  });
                },
              );
            }

            Future<void> createGroup() async {
              final name = nameController.text.trim();
              if (name.isEmpty || creating) return;
              setDialogState(() => creating = true);
              String? imageUrl;
              if (pickedImage != null) {
                final uploaded = await messageService.uploadChatMedia(
                  type: 'image',
                  file: File(pickedImage!.path),
                );
                if (!uploaded.success) {
                  if (!closing &&
                      context.mounted &&
                      ModalRoute.of(dialogContext)?.isCurrent == true) {
                    setDialogState(() => creating = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          uploaded.error ?? 'Group photo upload failed',
                        ),
                      ),
                    );
                  }
                  return;
                }
                if (closing ||
                    !context.mounted ||
                    ModalRoute.of(dialogContext)?.isCurrent != true) {
                  return;
                }
                imageUrl = uploaded.data?['url']?.toString();
              }
              final created = await messageService.createGroup(
                groupName: name,
                memberIds: selectedUsers.keys.toList(),
                groupImage: imageUrl,
              );
              if (closing ||
                  !context.mounted ||
                  !mounted ||
                  ModalRoute.of(dialogContext)?.isCurrent != true) {
                return;
              }
              if (!created.success || created.data?['group'] is! Map) {
                setDialogState(() => creating = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(created.error ?? 'Could not create group'),
                  ),
                );
                return;
              }
              final group = Map<String, dynamic>.from(
                created.data!['group'] as Map,
              );
              await _loadConversations();
              if (closing ||
                  !context.mounted ||
                  !mounted ||
                  ModalRoute.of(dialogContext)?.isCurrent != true) {
                return;
              }
              closing = true;
              searchDebounce?.cancel();
              searchFocusNode.unfocus();
              Navigator.of(dialogContext).pop();
              await navigator.push<bool>(
                MaterialPageRoute(
                  builder: (_) => ChatPage(
                    userName: name,
                    otherUserId: group['_id'].toString(),
                    userImage: imageUrl,
                    isGroupChat: true,
                    groupFollowers: _followerUsers,
                    groupFollowing: _followingUsers,
                  ),
                ),
              );
              _loadConversations();
            }

            final query = searchController.text.trim();
            final usersToShow = query.length >= 2
                ? searchResults
                : activeList == 'Followers'
                ? followers
                : following;
            final dialogHeight =
                (MediaQuery.sizeOf(context).height -
                        MediaQuery.viewInsetsOf(context).bottom -
                        32)
                    .clamp(280.0, MediaQuery.sizeOf(context).height * 0.92)
                    .toDouble();

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 16,
              ),
              child: Container(
                width: 520,
                constraints: BoxConstraints(maxHeight: dialogHeight),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.socialSurfaceSoft,
                      AppColors.socialSurface,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: AppColors.socialGold.withValues(alpha: 0.38),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 32,
                      offset: Offset(0, 18),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.socialGold,
                                  AppColors.darkGoldGold,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.groups_rounded,
                              color: AppColors.socialSurface,
                              size: 25,
                            ),
                          ),
                          const SizedBox(width: 13),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Create a group',
                                  style: TextStyle(
                                    color: AppColors.socialTextPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Bring your people together',
                                  style: TextStyle(
                                    color: AppColors.socialTextSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: creating ? null : closeDialog,
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.socialTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.socialBorder),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!searchExpanded) ...[
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: creating
                                        ? null
                                        : () async {
                                            final image = await ImagePicker()
                                                .pickImage(
                                                  source: ImageSource.gallery,
                                                  imageQuality: 85,
                                                );
                                            if (image != null &&
                                                !closing &&
                                                context.mounted &&
                                                ModalRoute.of(
                                                      dialogContext,
                                                    )?.isCurrent ==
                                                    true) {
                                              setDialogState(
                                                () => pickedImage = image,
                                              );
                                            }
                                          },
                                    child: Container(
                                      width: 68,
                                      height: 68,
                                      decoration: BoxDecoration(
                                        color: AppColors.socialSurfaceSoft,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.socialGold
                                              .withValues(alpha: 0.7),
                                          width: 1.5,
                                        ),
                                        image: pickedImage == null
                                            ? null
                                            : DecorationImage(
                                                image: FileImage(
                                                  File(pickedImage!.path),
                                                ),
                                                fit: BoxFit.cover,
                                              ),
                                      ),
                                      child: pickedImage == null
                                          ? const Icon(
                                              Icons.add_a_photo_outlined,
                                              color: AppColors.socialGold,
                                            )
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: TextField(
                                      controller: nameController,
                                      maxLength: 80,
                                      onChanged: (_) => setDialogState(() {}),
                                      style: const TextStyle(
                                        color: AppColors.socialTextPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'Group name',
                                        hintText: 'Give your group a name',
                                        counterText: '',
                                        filled: true,
                                        fillColor: AppColors.socialSurfaceSoft,
                                        prefixIcon: const Icon(
                                          Icons.edit_rounded,
                                          color: AppColors.socialGold,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: const BorderSide(
                                            color: AppColors.socialBorder,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: const BorderSide(
                                            color: AppColors.socialBorder,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: const BorderSide(
                                            color: AppColors.socialGold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Add people',
                                      style: TextStyle(
                                        color: AppColors.socialTextPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.socialGold.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.socialGold.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      '${selectedUsers.length} selected',
                                      style: const TextStyle(
                                        color: AppColors.socialGold,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9),
                            ],
                            TextField(
                              controller: searchController,
                              focusNode: searchFocusNode,
                              onChanged: searchUsers,
                              style: const TextStyle(
                                color: AppColors.socialTextPrimary,
                                fontSize: 13,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Find members by name',
                                hintStyle: const TextStyle(
                                  color: AppColors.socialTextSecondary,
                                ),
                                prefixIcon: searchExpanded
                                    ? IconButton(
                                        tooltip: 'Back to group details',
                                        onPressed: searchFocusNode.unfocus,
                                        icon: const Icon(
                                          Icons.arrow_back_rounded,
                                          color: AppColors.socialGold,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.search_rounded,
                                        color: AppColors.socialGold,
                                      ),
                                suffixIcon: searching
                                    ? const Padding(
                                        padding: EdgeInsets.all(13),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.socialGold,
                                          ),
                                        ),
                                      )
                                    : query.isNotEmpty
                                    ? IconButton(
                                        tooltip: 'Clear search',
                                        onPressed: () {
                                          searchController.clear();
                                          setDialogState(
                                            () => searchResults = [],
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          color: AppColors.socialTextSecondary,
                                        ),
                                      )
                                    : null,
                                filled: true,
                                fillColor: AppColors.socialSurfaceSoft,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: const BorderSide(
                                    color: AppColors.socialBorder,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: const BorderSide(
                                    color: AppColors.socialBorder,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: const BorderSide(
                                    color: AppColors.socialGold,
                                  ),
                                ),
                              ),
                            ),
                            if (!searchExpanded &&
                                selectedUsers.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 68,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: selectedUsers.entries.map((entry) {
                                    final image = entry.value['profilePicture']
                                        ?.toString();
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 12),
                                      child: Column(
                                        children: [
                                          Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              CircleAvatar(
                                                radius: 20,
                                                backgroundColor:
                                                    AppColors.socialSurfaceSoft,
                                                backgroundImage:
                                                    image != null &&
                                                        image.isNotEmpty
                                                    ? NetworkImage(
                                                        getAbsoluteImageUrl(
                                                          image,
                                                        ),
                                                      )
                                                    : null,
                                                child:
                                                    image == null ||
                                                        image.isEmpty
                                                    ? const Icon(
                                                        Icons.person_outline,
                                                        color: AppColors
                                                            .socialTextSecondary,
                                                        size: 19,
                                                      )
                                                    : null,
                                              ),
                                              Positioned(
                                                right: -5,
                                                top: -5,
                                                child: GestureDetector(
                                                  onTap: () => setDialogState(
                                                    () => selectedUsers.remove(
                                                      entry.key,
                                                    ),
                                                  ),
                                                  child: const CircleAvatar(
                                                    radius: 9,
                                                    backgroundColor:
                                                        AppColors.socialGold,
                                                    child: Icon(
                                                      Icons.close,
                                                      size: 11,
                                                      color: AppColors
                                                          .socialSurface,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          SizedBox(
                                            width: 58,
                                            child: Text(
                                              entry.value['username']
                                                      ?.toString() ??
                                                  'Member',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: AppColors
                                                    .socialTextSecondary,
                                                fontSize: 9,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                            if (searchExpanded)
                              Container(
                                margin: const EdgeInsets.only(
                                  top: 8,
                                  bottom: 4,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.socialGold.withValues(
                                    alpha: 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      query.length >= 2
                                          ? Icons.search_rounded
                                          : Icons.person_add_alt_1_rounded,
                                      color: AppColors.socialGold,
                                      size: 15,
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        query.length >= 2
                                            ? 'Search results'
                                            : 'Choose people to add',
                                        style: const TextStyle(
                                          color: AppColors.socialTextSecondary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${usersToShow.length}',
                                      style: const TextStyle(
                                        color: AppColors.socialGold,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (query.length < 2) ...[
                              if (!searchExpanded) ...[
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    _connectionTab(
                                      label: 'Following',
                                      count: following.length,
                                      active: activeList == 'Following',
                                      onTap: () => setDialogState(
                                        () => activeList = 'Following',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _connectionTab(
                                      label: 'Followers',
                                      count: followers.length,
                                      active: activeList == 'Followers',
                                      onTap: () => setDialogState(
                                        () => activeList = 'Followers',
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  activeList == 'Following'
                                      ? 'People you follow'
                                      : 'People who follow you',
                                  style: const TextStyle(
                                    color: AppColors.socialTextSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                            const SizedBox(height: 5),
                            if (listLoadError != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: Text(
                                  listLoadError!,
                                  style: const TextStyle(
                                    color: Colors.orangeAccent,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            Expanded(
                              child: usersToShow.isEmpty
                                  ? Center(
                                      child: Text(
                                        query.length >= 2
                                            ? searching
                                                  ? 'Searching members…'
                                                  : listLoadError != null
                                                  ? 'Search is unavailable right now.'
                                                  : 'No users found. Try another name.'
                                            : activeList == 'Following'
                                            ? 'You are not following anyone yet.'
                                            : 'You do not have followers yet.',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: AppColors.socialTextSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    )
                                  : ListView.builder(
                                      itemCount: usersToShow.length,
                                      itemBuilder: (context, index) {
                                        final user = usersToShow[index];
                                        final id =
                                            user['_id']?.toString() ??
                                            user['id']?.toString() ??
                                            user['userId']?.toString() ??
                                            '';
                                        if (id.isEmpty || id == currentUserId) {
                                          return const SizedBox.shrink();
                                        }
                                        final selected = selectedUsers
                                            .containsKey(id);
                                        final image = user['profilePicture']
                                            ?.toString();
                                        return Container(
                                          margin: const EdgeInsets.only(
                                            bottom: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? AppColors.socialGold
                                                      .withValues(alpha: 0.10)
                                                : AppColors.socialSurfaceSoft
                                                      .withValues(alpha: 0.72),
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                            border: Border.all(
                                              color: selected
                                                  ? AppColors.socialGold
                                                        .withValues(alpha: 0.55)
                                                  : AppColors.socialBorder,
                                            ),
                                          ),
                                          child: ListTile(
                                            dense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 11,
                                                  vertical: 1,
                                                ),
                                            leading: CircleAvatar(
                                              radius: 21,
                                              backgroundColor:
                                                  AppColors.socialSurface,
                                              backgroundImage:
                                                  image != null &&
                                                      image.isNotEmpty
                                                  ? NetworkImage(
                                                      getAbsoluteImageUrl(
                                                        image,
                                                      ),
                                                    )
                                                  : null,
                                              child:
                                                  image == null || image.isEmpty
                                                  ? const Icon(
                                                      Icons.person_outline,
                                                      color: AppColors
                                                          .socialTextSecondary,
                                                    )
                                                  : null,
                                            ),
                                            title: Text(
                                              user['username']?.toString() ??
                                                  'Member',
                                              style: const TextStyle(
                                                color:
                                                    AppColors.socialTextPrimary,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            subtitle: Text(
                                              user['fullName']?.toString() ??
                                                  '',
                                              style: const TextStyle(
                                                color: AppColors
                                                    .socialTextSecondary,
                                                fontSize: 10,
                                              ),
                                            ),
                                            trailing: Icon(
                                              selected
                                                  ? Icons.check_circle_rounded
                                                  : Icons
                                                        .add_circle_outline_rounded,
                                              color: selected
                                                  ? AppColors.socialGold
                                                  : AppColors
                                                        .socialTextSecondary,
                                            ),
                                            onTap: creating
                                                ? null
                                                : () => setDialogState(() {
                                                    if (selected) {
                                                      selectedUsers.remove(id);
                                                    } else {
                                                      selectedUsers[id] = user;
                                                    }
                                                  }),
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.socialBorder),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: creating ? null : closeDialog,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.socialTextSecondary,
                                side: const BorderSide(
                                  color: AppColors.socialBorder,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed:
                                  creating || nameController.text.trim().isEmpty
                                  ? null
                                  : createGroup,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.socialGold,
                                foregroundColor: AppColors.socialSurface,
                                disabledBackgroundColor: AppColors.socialGold
                                    .withValues(alpha: 0.35),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              icon: creating
                                  ? const SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.socialSurface,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.group_add_rounded,
                                      size: 18,
                                    ),
                              label: Text(
                                creating ? 'Creating group…' : 'Create group',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    searchDebounce?.cancel();
  }

  Future<void> _showGroupInvitations() async {
    final response = await messageService.getGroupInvitations();
    if (!mounted) return;
    final rawInvitations = response.data?['invitations'];
    final invitations = rawInvitations is List
        ? rawInvitations
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList()
        : <Map<String, dynamic>>[];
    if (!response.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response.error ?? 'Unable to load group invitations'),
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 24,
          ),
          child: Container(
            width: 480,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.78,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.socialSurfaceSoft, AppColors.socialSurface],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: AppColors.socialGold.withValues(alpha: 0.36),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 30,
                  offset: Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(19, 18, 12, 16),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppColors.socialGold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.mark_email_unread_rounded,
                          color: AppColors.socialGold,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Group invitations',
                              style: TextStyle(
                                color: AppColors.socialTextPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${invitations.length} waiting for your response',
                              style: const TextStyle(
                                color: AppColors.socialTextSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.socialTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.socialBorder),
                Flexible(
                  child: invitations.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 42,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.mark_email_read_outlined,
                                size: 42,
                                color: AppColors.socialTextSecondary,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'All caught up',
                                style: TextStyle(
                                  color: AppColors.socialTextPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 5),
                              Text(
                                'New group invitations will appear here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.socialTextSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(16),
                          itemCount: invitations.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 9),
                          itemBuilder: (context, index) {
                            final invitation = invitations[index];
                            final groupId =
                                invitation['groupId']?.toString() ?? '';
                            final groupImage = invitation['groupImage']
                                ?.toString();
                            bool responding = false;
                            return StatefulBuilder(
                              builder: (context, setCardState) {
                                Future<void> respond(String action) async {
                                  if (responding) return;
                                  setCardState(() => responding = true);
                                  final result = await messageService
                                      .respondToGroupInvitation(
                                        groupId,
                                        action,
                                      );
                                  if (!dialogContext.mounted) return;
                                  if (!result.success) {
                                    setCardState(() => responding = false);
                                    ScaffoldMessenger.of(
                                      dialogContext,
                                    ).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          result.error ??
                                              'Unable to respond to invitation',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  setDialogState(
                                    () => invitations.remove(invitation),
                                  );
                                  if (action == 'accept') {
                                    await _loadConversations();
                                  }
                                }

                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.socialSurfaceSoft,
                                    borderRadius: BorderRadius.circular(17),
                                    border: Border.all(
                                      color: AppColors.socialBorder,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: AppColors.socialGold
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                              image:
                                                  groupImage != null &&
                                                      groupImage.isNotEmpty
                                                  ? DecorationImage(
                                                      image: NetworkImage(
                                                        getAbsoluteImageUrl(
                                                          groupImage,
                                                        ),
                                                      ),
                                                      fit: BoxFit.cover,
                                                    )
                                                  : null,
                                            ),
                                            child:
                                                groupImage == null ||
                                                    groupImage.isEmpty
                                                ? const Icon(
                                                    Icons.groups_rounded,
                                                    color: AppColors.socialGold,
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(width: 11),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  invitation['groupName']
                                                          ?.toString() ??
                                                      'YaaroX group',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AppColors
                                                        .socialTextPrimary,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                const Text(
                                                  'Invited you to join this group',
                                                  style: TextStyle(
                                                    color: AppColors
                                                        .socialTextSecondary,
                                                    fontSize: 11,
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
                                          Expanded(
                                            child: OutlinedButton(
                                              onPressed: responding
                                                  ? null
                                                  : () => respond('decline'),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: AppColors
                                                    .socialTextSecondary,
                                                side: const BorderSide(
                                                  color: AppColors.socialBorder,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                              child: const Text('Decline'),
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: FilledButton(
                                              onPressed: responding
                                                  ? null
                                                  : () => respond('accept'),
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.socialGold,
                                                foregroundColor:
                                                    AppColors.socialSurface,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                              child: responding
                                                  ? const SizedBox(
                                                      width: 16,
                                                      height: 16,
                                                      child:
                                                          CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color: AppColors
                                                                .socialSurface,
                                                          ),
                                                    )
                                                  : const Text('Accept'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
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

  Future<void> _showJoinGroupDialog() async {
    final linkController = TextEditingController();
    bool joining = false;
    bool closing = false;
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _DialogResourceScope(
        controllers: [linkController],
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            void closeDialog() {
              if (joining || closing) return;
              closing = true;
              FocusScope.of(context).unfocus();
              Navigator.of(dialogContext).pop();
            }

            final hasLink = linkController.text.trim().isNotEmpty;
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                width: 440,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.socialSurfaceSoft,
                      AppColors.socialSurface,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: AppColors.socialGold.withValues(alpha: 0.38),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 30,
                      offset: Offset(0, 16),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.socialGold,
                                  AppColors.darkGoldGold,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.link_rounded,
                              color: AppColors.socialSurface,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Join a group',
                                  style: TextStyle(
                                    color: AppColors.socialTextPrimary,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Use an invite link to connect',
                                  style: TextStyle(
                                    color: AppColors.socialTextSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: joining ? null : closeDialog,
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.socialTextSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: AppColors.socialGold.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: AppColors.socialGold.withValues(alpha: 0.2),
                          ),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: AppColors.socialGold,
                            ),
                            SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Private groups may ask an admin to approve your request before you can join.',
                                style: TextStyle(
                                  color: AppColors.socialTextSecondary,
                                  fontSize: 11,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: linkController,
                        onChanged: (_) => setDialogState(() {}),
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.done,
                        style: const TextStyle(
                          color: AppColors.socialTextPrimary,
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Invite link',
                          hintText: 'Paste your group link here',
                          prefixIcon: const Icon(
                            Icons.link_rounded,
                            color: AppColors.socialGold,
                          ),
                          suffixIcon: IconButton(
                            tooltip: 'Paste from clipboard',
                            onPressed: joining
                                ? null
                                : () async {
                                    final clipboard = await Clipboard.getData(
                                      'text/plain',
                                    );
                                    if (!dialogContext.mounted ||
                                        closing ||
                                        ModalRoute.of(
                                              dialogContext,
                                            )?.isCurrent !=
                                            true ||
                                        clipboard?.text == null) {
                                      return;
                                    }
                                    linkController.text = clipboard!.text!
                                        .trim();
                                    setDialogState(() {});
                                  },
                            icon: const Icon(
                              Icons.content_paste_rounded,
                              color: AppColors.socialTextSecondary,
                            ),
                          ),
                          filled: true,
                          fillColor: AppColors.socialSurfaceSoft,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: AppColors.socialBorder,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: AppColors.socialBorder,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: AppColors.socialGold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: joining ? null : closeDialog,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.socialTextSecondary,
                                side: const BorderSide(
                                  color: AppColors.socialBorder,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: !hasLink || joining
                                  ? null
                                  : () async {
                                      setDialogState(() => joining = true);
                                      final rawLink = linkController.text
                                          .trim();
                                      final withoutQueryOrFragment = rawLink
                                          .split(RegExp(r'[?#]'))
                                          .first;
                                      final normalizedLink =
                                          withoutQueryOrFragment.replaceAll(
                                            RegExp(r'/+$'),
                                            '',
                                          );
                                      final token = normalizedLink
                                          .split('/')
                                          .last
                                          .trim();
                                      if (token.isEmpty) {
                                        setDialogState(() => joining = false);
                                        return;
                                      }
                                      try {
                                        final result = await messageService
                                            .joinGroupByInviteLink(token);
                                        if (closing ||
                                            !context.mounted ||
                                            ModalRoute.of(
                                                  dialogContext,
                                                )?.isCurrent !=
                                                true) {
                                          return;
                                        }
                                        if (!result.success) {
                                          setDialogState(() => joining = false);
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                result.error ??
                                                    'Unable to join group',
                                              ),
                                            ),
                                          );
                                          return;
                                        }
                                        await _loadConversations();
                                        if (closing ||
                                            !context.mounted ||
                                            !mounted ||
                                            ModalRoute.of(
                                                  dialogContext,
                                                )?.isCurrent !=
                                                true) {
                                          return;
                                        }
                                        closing = true;
                                        FocusScope.of(context).unfocus();
                                        Navigator.of(dialogContext).pop();
                                        scaffoldMessenger.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              result.data?['requestPending'] ==
                                                      true
                                                  ? 'Join request sent'
                                                  : 'Joined group',
                                            ),
                                          ),
                                        );
                                      } catch (error) {
                                        if (closing ||
                                            !context.mounted ||
                                            ModalRoute.of(
                                                  dialogContext,
                                                )?.isCurrent !=
                                                true) {
                                          return;
                                        }
                                        setDialogState(() => joining = false);
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Could not join this group: $error',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.socialGold,
                                foregroundColor: AppColors.socialSurface,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: joining
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.socialSurface,
                                      ),
                                    )
                                  : const Icon(Icons.login_rounded, size: 18),
                              label: Text(joining ? 'Joining…' : 'Join group'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: Row(
        children: [
          _LuxuryIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () {
              if (Navigator.canPop(context)) Navigator.pop(context);
            },
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Messages',
                  style: TextStyle(
                    color: AppColors.socialTextPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Stay connected with your people',
                  style: TextStyle(
                    color: AppColors.socialTextSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ComingSoonPage()),
              );
            },
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppColors.messageGradientIndigoShade1,
                    AppColors.messageGradientIndigoShade2,
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.messageBorderOverlayIndigo,
                    blurRadius: 18,
                    offset: Offset(0, 7),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 17,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'AI Chat',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTapDown: (details) => _showMenuOptions(context, details),
            child: const _LuxuryIconButton(icon: Icons.more_horiz_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionToolbar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.socialSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.socialBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${_selectedConversationIds.length} selected',
              style: const TextStyle(
                color: AppColors.socialTextPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            onPressed: _batchTogglePinSelected,
            icon: const Icon(
              Icons.push_pin_rounded,
              color: AppColors.midnightPurpleSoft,
            ),
            tooltip: 'Pin/Unpin selected',
          ),
          IconButton(
            padding: EdgeInsets.zero,
            onPressed: _batchToggleImportantSelected,
            icon: const Icon(Icons.star_rounded, color: AppColors.socialGold),
            tooltip: 'Mark/Unmark important',
          ),
          IconButton(
            padding: EdgeInsets.zero,
            onPressed: () async {
              await _batchHideSelected();
            },
            icon: const Icon(
              Icons.visibility_off_rounded,
              color: AppColors.socialTextSecondary,
            ),
            tooltip: 'Hide selected',
          ),
          IconButton(
            padding: EdgeInsets.zero,
            onPressed: () async {
              await _batchDeleteSelected();
            },
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Colors.redAccent,
            ),
            tooltip: 'Delete selected',
          ),
          IconButton(
            padding: EdgeInsets.zero,
            onPressed: _clearSelection,
            icon: const Icon(
              Icons.clear_rounded,
              color: AppColors.socialTextSecondary,
            ),
            tooltip: 'Clear selection',
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppColors.socialSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.socialBorder),
          boxShadow: const [
            BoxShadow(
              color: AppColors.messageBorderOverlayBlackShade2,
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                cursorColor: AppColors.midnightPurpleSoft,
                style: const TextStyle(
                  color: AppColors.socialTextPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(
                  hintText: 'Search messages...',
                  hintStyle: TextStyle(
                    color: AppColors.socialTextSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: AppColors.socialTextSecondary,
                    size: 21,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                String query = _searchController.text.trim();
                if (query.isNotEmpty) {
                  debugPrint('Searching for: $query');
                }
              },
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.messageGradientIndigoShade1,
                      AppColors.messageGradientMutedIndigo,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'Search',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return AnimatedSkeleton(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
        itemCount: 6,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          return Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.socialSurface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.socialBorder),
            ),
            child: Row(
              children: const [
                SkeletonBox(width: 54, height: 54, radius: 27),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 150, height: 14),
                      SizedBox(height: 9),
                      SkeletonBox(width: 210, height: 10),
                      SizedBox(height: 8),
                      SkeletonBox(width: 80, height: 9),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.messageSurfaceDarkIndigo,
                    AppColors.socialSurface,
                  ],
                ),
                border: Border.all(color: AppColors.messageBorderMutedIndigo),
              ),
              child: const Icon(
                Icons.forum_outlined,
                color: AppColors.midnightPurpleSoft,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No conversations yet',
              style: TextStyle(
                color: AppColors.socialTextPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Your conversations will appear here once you start chatting.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.socialTextSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToHiddenChats() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HiddenChatsPage(
          hiddenConversations: hiddenConversations,
          onUnhide: _unhideConversation,
          onOpenChat: (conversation) async {
            final userName = conversation['username'] ?? 'Unknown User';
            final userId = conversation['userId'] ?? '';
            final userImage = getAbsoluteImageUrl(
              conversation['profilePicture'] as String?,
            );
            await Navigator.push<bool>(
              context,
              MaterialPageRoute(
                builder: (context) => ChatPage(
                  userName: userName,
                  otherUserId: userId,
                  userImage: userImage.isNotEmpty ? userImage : null,
                  isVerified: _isUserVerified(conversation),
                  isGroupChat: conversation['isGroup'] == true,
                  groupFollowers: _followerUsers,
                  groupFollowing: _followingUsers,
                ),
              ),
            );
            _loadConversations();
          },
        ),
      ),
    );
  }

  Widget _buildConversationList() {
    return ScrollConfiguration(
      behavior: const _NoStretchScrollBehavior(),
      child: RefreshIndicator(
        onRefresh: _loadConversations,
        color: AppColors.luxuryPurple,
        backgroundColor: AppColors.socialSurfaceSoft,
        displacement: 34,
        edgeOffset: 4,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
          itemCount: conversations.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final conversation = conversations[index];
            final userName = conversation['username'] ?? 'Unknown User';
            final userId = conversation['userId'] ?? '';
            final incomingHideRequest =
                conversation['canRespondToSharedHideRequest'] == true;
            final lastMessage = incomingHideRequest
                ? 'Shared hide request — tap to review'
                : _conversationPreview(conversation);
            final timestamp = conversation['lastMessageTime'] ?? '';
            final userImage = getAbsoluteImageUrl(
              conversation['profilePicture'] as String?,
            );
            final isGroup = conversation['isGroup'] == true;
            final unreadCount =
                (conversation['unreadCount'] as num?)?.toInt() ?? 0;
            final bool remoteSeenStatusEnabled =
                conversation['chatSeenStatus'] ?? true;
            final String? lastSeenAt = conversation['lastSeenAt']?.toString();
            final String? lastMessageStatus = incomingHideRequest
                ? null
                : conversation['lastMessageStatus']?.toString() ??
                      (lastSeenAt != null && lastSeenAt.isNotEmpty
                          ? 'seen'
                          : null);
            final String? lastMessageStatusAt =
                conversation['lastMessageStatusAt']?.toString() ?? lastSeenAt;

            return ChatUserTile(
              userName: userName,
              userId: userId,
              conversationId: conversation['conversationId']?.toString() ?? '',
              lastMessage: lastMessage,
              timestamp: timestamp,
              unreadCount: unreadCount,
              userImage: userImage.isNotEmpty ? userImage : null,
              seenStatusEnabled: remoteSeenStatusEnabled,
              lastMessageStatus: lastMessageStatus,
              lastMessageStatusAt: lastMessageStatusAt,
              isVerified: _isUserVerified(conversation),
              isGroup: isGroup,
              isDeactivated: conversation['isDeactivated'] == true,
              isOnline: conversation['isOnline'] == true,
              showActiveStatus: conversation['showActiveStatus'] != false,
              isPinned: _pinnedConversationIds.contains(
                conversation['conversationId']?.toString() ?? '',
              ),
              isImportant: _importantConversationIds.contains(
                conversation['conversationId']?.toString() ?? '',
              ),
              onTap: () async {
                final conversationId =
                    conversation['conversationId']?.toString() ?? '';
                if (_isSelectionModeActive) {
                  _toggleConversationSelection(conversationId);
                  return;
                }
                await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatPage(
                      userName: userName,
                      otherUserId: userId,
                      userImage: userImage,
                      isVerified: _isUserVerified(conversation),
                      isGroupChat: isGroup,
                      groupFollowers: _followerUsers,
                      groupFollowing: _followingUsers,
                    ),
                  ),
                );
                _loadConversations();
              },
              onLongPress: () {
                _toggleConversationSelection(
                  conversation['conversationId']?.toString() ?? '',
                );
              },
              isSelected: _selectedConversationIds.contains(
                conversation['conversationId']?.toString() ?? '',
              ),
              onPin: () => _togglePinConversation(
                conversation['conversationId']?.toString() ?? '',
              ),
              onImportant: () => _toggleImportantConversation(
                conversation['conversationId']?.toString() ?? '',
              ),
              onHide: () => _hideConversation(
                conversation['conversationId']?.toString() ?? '',
              ),
              onDelete: () => _deleteConversation(
                conversation['conversationId']?.toString() ?? '',
                userId,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return MainBottomNavigation(
      currentIndex: _currentIndex,
      onTap: _onTabTapped,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.socialBackground,
      extendBody: true,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.socialBackground,
          gradient: RadialGradient(
            center: Alignment.topRight,
            radius: 1.2,
            colors: [
              AppColors.messageBackgroundOverlayIndigo,
              AppColors.socialBackground,
            ],
            stops: [0, 0.66],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              if (_isSelectionModeActive) _buildSelectionToolbar(),
              _buildSearchBar(),
              FilterSection(
                selectedDate: _filterDate,
                activeFilter: _activeFilter,
                onFilterSelected: _setFilter,
              ),
              if (_showRequestMessage)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: AppColors.messageAccentDarkBlue,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.messageBorderMutedBlueShade1,
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: AppColors.messageIconBlue,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'You have new message requests',
                            style: TextStyle(
                              color: AppColors.socialTextPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: isLoadingConversations
                    ? _buildLoadingState()
                    : conversations.isEmpty
                    ? _buildEmptyState()
                    : _buildConversationList(),
              ),
              const SizedBox(height: 86),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }
}

class ChatUserTile extends StatelessWidget {
  final String userName;
  final String userId;
  final String conversationId;
  final String? userImage;
  final String lastMessage;
  final String timestamp;
  final int unreadCount;
  final bool seenStatusEnabled;
  final String? lastMessageStatus;
  final String? lastMessageStatusAt;
  final bool isPinned;
  final bool isImportant;
  final bool isSelected;
  final bool isVerified;
  final bool isGroup;
  final bool isDeactivated;
  final bool isOnline;
  final bool showActiveStatus;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback onPin;
  final VoidCallback onImportant;
  final VoidCallback onHide;
  final VoidCallback onDelete;

  const ChatUserTile({
    super.key,
    required this.userName,
    required this.userId,
    required this.conversationId,
    this.userImage,
    this.isVerified = false,
    this.isGroup = false,
    this.isDeactivated = false,
    this.isOnline = false,
    this.showActiveStatus = true,
    required this.onTap,
    this.onLongPress,
    required this.lastMessage,
    required this.timestamp,
    this.unreadCount = 0,
    this.seenStatusEnabled = true,
    this.lastMessageStatus,
    this.lastMessageStatusAt,
    this.isPinned = false,
    this.isImportant = false,
    this.isSelected = false,
    required this.onPin,
    required this.onImportant,
    required this.onHide,
    required this.onDelete,
  });

  String _formatTimestamp(String dateString) {
    if (dateString.isEmpty) return '';
    try {
      final date = DateTime.parse(dateString).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final date2 = DateTime(date.year, date.month, date.day);

      if (date2 == today) {
        return DateFormat('HH:mm').format(date);
      } else if (date2 == yesterday) {
        return 'Yesterday';
      } else {
        return DateFormat('dd MMM').format(date);
      }
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLastMessageSeen = lastMessageStatus == 'seen' && seenStatusEnabled;
    final showLastMessageStatus =
        lastMessageStatus == 'sent' || lastMessageStatus == 'seen';
    final statusTimestamp = isLastMessageSeen || lastMessageStatus == 'sent'
        ? lastMessageStatusAt ?? timestamp
        : timestamp;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(13, 13, 7, 13),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.messageAccentDarkIndigo
                : AppColors.socialSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isSelected
                  ? AppColors.midnightPurpleSoft
                  : isPinned || isImportant
                  ? AppColors.messageAccentMutedIndigoShade1
                  : AppColors.socialBorder,
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.messageBorderOverlayBlackShade1,
                blurRadius: 18,
                offset: Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: isImportant
                            ? const [
                                AppColors.socialGold,
                                AppColors.messageAccentOrange,
                              ]
                            : const [
                                AppColors.luxuryPurple,
                                AppColors.messageAccentMutedIndigoShade2,
                              ],
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: AppColors.socialSurface,
                        shape: BoxShape.circle,
                      ),
                      child: isDeactivated
                          ? const CircleAvatar(
                              backgroundImage: AssetImage(
                                'assets/images/deactivate_heartbreak.png',
                              ),
                            )
                          : userImage != null
                          ? CircleAvatar(
                              backgroundImage: NetworkImage(userImage!),
                            )
                          : CircleAvatar(
                              backgroundColor:
                                  AppColors.messageBackgroundDarkIndigo,
                              child: isGroup
                                  ? const Icon(
                                      Icons.groups_rounded,
                                      color: AppColors.messageTextLightIndigo,
                                    )
                                  : Text(
                                      userName.isEmpty
                                          ? '?'
                                          : userName[0].toUpperCase(),
                                      style: const TextStyle(
                                        color: AppColors.messageTextLightIndigo,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                    ),
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: UnreadMessageIndicator(
                        isVisible: true,
                        size: 11,
                        borderColor: AppColors.socialSurface,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.socialTextPrimary,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (!isGroup)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Tooltip(
                                    message: showActiveStatus && isOnline
                                        ? 'Active now'
                                        : 'Offline',
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: showActiveStatus && isOnline
                                            ? AppColors.chatAccentGreen
                                            : Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                ),
                              if (isVerified) ...[
                                const SizedBox(width: 5),
                                const VerifiedBadge(size: 15),
                              ],
                            ],
                          ),
                        ),
                        Text(
                          _formatTimestamp(timestamp),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.messageTextBlue,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    if (isPinned || isImportant) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (isPinned)
                            const _StatusPill(
                              icon: Icons.push_pin_rounded,
                              label: 'Pinned',
                              color: AppColors.midnightPurpleSoft,
                            ),
                          if (isImportant)
                            const _StatusPill(
                              icon: Icons.star_rounded,
                              label: 'Important',
                              color: AppColors.socialGold,
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: unreadCount > 0
                            ? AppColors.socialTextPrimary
                            : AppColors.socialTextSecondary,
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: unreadCount > 0
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                    if (showLastMessageStatus) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            isLastMessageSeen
                                ? Icons.done_all_rounded
                                : Icons.done_rounded,
                            color: isLastMessageSeen
                                ? AppColors.chatAccentGreen
                                : AppColors.darkGoldBlue,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isLastMessageSeen ? 'Seen' : 'Sent',
                            style: TextStyle(
                              color: isLastMessageSeen
                                  ? AppColors.chatAccentGreen
                                  : AppColors.darkGoldBlue,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatTimestamp(statusTimestamp),
                            style: const TextStyle(
                              color: AppColors.messageTextBlue,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Theme(
                data: Theme.of(context).copyWith(
                  popupMenuTheme: PopupMenuThemeData(
                    color: AppColors.socialSurfaceSoft,
                    elevation: 16,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(
                        color: AppColors.messageBorderMutedBlueShade2,
                      ),
                    ),
                  ),
                ),
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    size: 20,
                    color: AppColors.messageTextBlue,
                  ),
                  onSelected: (value) {
                    if (value == 'pin') {
                      onPin();
                    } else if (value == 'important') {
                      onImportant();
                    } else if (value == 'hide') {
                      onHide();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'pin',
                      child: Row(
                        children: [
                          Icon(
                            isPinned
                                ? Icons.push_pin_outlined
                                : Icons.push_pin_rounded,
                            color: AppColors.midnightPurpleSoft,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            isPinned ? 'Unpin chat' : 'Pin chat',
                            style: const TextStyle(
                              color: AppColors.socialTextPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'important',
                      child: Row(
                        children: [
                          Icon(
                            isImportant
                                ? Icons.star_border_rounded
                                : Icons.star_rounded,
                            color: AppColors.socialGold,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            isImportant ? 'Unmark important' : 'Mark important',
                            style: const TextStyle(
                              color: AppColors.socialTextPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'hide',
                      child: Row(
                        children: [
                          Icon(
                            Icons.visibility_off_rounded,
                            color: AppColors.socialTextSecondary,
                            size: 18,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Hide chat',
                            style: TextStyle(
                              color: AppColors.socialTextPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.messageIconRed,
                            size: 18,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete chat list',
                            style: TextStyle(color: AppColors.messageTextRed),
                          ),
                        ],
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
  }
}

class FilterSection extends StatefulWidget {
  final DateTime? selectedDate;
  final FilterType activeFilter;
  final void Function(FilterType filter, [DateTime? date]) onFilterSelected;

  const FilterSection({
    super.key,
    required this.selectedDate,
    required this.activeFilter,
    required this.onFilterSelected,
  });

  @override
  State<FilterSection> createState() => _FilterSectionState();
}

class _FilterSectionState extends State<FilterSection> {
  DateTime? _selectedDate;

  void _showFilterMenu(BuildContext context, Offset tapPosition) async {
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;

    final selected = await showMenu<String>(
      context: context,
      color: AppColors.socialSurfaceSoft,
      elevation: 16,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.messageBorderMutedBlueShade2),
      ),
      position: RelativeRect.fromRect(
        Rect.fromPoints(tapPosition, tapPosition),
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem(
          value: 'Date',
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 19,
                color: AppColors.midnightPurpleSoft,
              ),
              SizedBox(width: 10),
              Text(
                'Date',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'Non follower',
          child: Row(
            children: [
              Icon(
                Icons.person_off_outlined,
                size: 19,
                color: AppColors.socialTextSecondary,
              ),
              SizedBox(width: 10),
              Text(
                'Non follower',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'Following',
          child: Row(
            children: [
              Icon(
                Icons.people_alt_outlined,
                size: 19,
                color: AppColors.messageIconLightGreen,
              ),
              SizedBox(width: 10),
              Text(
                'Following',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'Unseen',
          child: Row(
            children: [
              Icon(
                Icons.visibility_off_outlined,
                size: 19,
                color: AppColors.socialGold,
              ),
              SizedBox(width: 10),
              Text(
                'Unseen',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'Clear',
          child: Row(
            children: [
              Icon(
                Icons.clear_all_rounded,
                size: 19,
                color: AppColors.socialTextSecondary,
              ),
              SizedBox(width: 10),
              Text(
                'Clear Filter',
                style: TextStyle(color: AppColors.socialTextPrimary),
              ),
            ],
          ),
        ),
      ],
    );

    if (selected != null) {
      if (selected == 'Date') {
        _openDateBottomSheet();
      } else if (selected == 'Non follower') {
        widget.onFilterSelected(FilterType.nonFollower);
      } else if (selected == 'Following') {
        widget.onFilterSelected(FilterType.following);
      } else if (selected == 'Unseen') {
        widget.onFilterSelected(FilterType.unseen);
      } else if (selected == 'Clear') {
        widget.onFilterSelected(FilterType.none);
      }
    }
  }

  void _openDateBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.socialSurface,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext context) {
        final height = MediaQuery.sizeOf(context).height;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height * 0.58),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.messageAccentMutedBlue,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 16, 18, 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        color: AppColors.midnightPurpleSoft,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Select Date',
                        style: TextStyle(
                          color: AppColors.socialTextPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.socialBorder),
                Flexible(
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme: const ColorScheme.dark(
                        primary: AppColors.messageAccentIndigo,
                        onPrimary: Colors.white,
                        surface: AppColors.socialSurface,
                        onSurface: AppColors.socialTextPrimary,
                      ),
                    ),
                    child: CalendarDatePicker(
                      initialDate: _selectedDate ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                      onDateChanged: (DateTime date) {
                        setState(() {
                          _selectedDate = date;
                        });
                        widget.onFilterSelected(FilterType.date, date);
                        Navigator.pop(context);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTapDown: (details) {
                  _showFilterMenu(context, details.globalPosition);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.socialSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.socialBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 17,
                        color: AppColors.midnightPurpleSoft,
                      ),
                      SizedBox(width: 7),
                      Text(
                        'Filter By',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.socialTextPrimary,
                        ),
                      ),
                      SizedBox(width: 3),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: AppColors.messageTextBlue,
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.activeFilter != FilterType.none) ...[
                const SizedBox(width: 9),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.messageBackgroundDarkIndigo,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.messageAccentMutedIndigoShade1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          widget.activeFilter == FilterType.date
                              ? Icons.event_available_rounded
                              : widget.activeFilter == FilterType.following
                              ? Icons.people_alt_rounded
                              : widget.activeFilter == FilterType.nonFollower
                              ? Icons.person_off_rounded
                              : Icons.visibility_off_rounded,
                          size: 16,
                          color: AppColors.messageIconLightIndigo,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            widget.activeFilter == FilterType.date
                                ? DateFormat(
                                    'dd MMM yyyy',
                                  ).format(widget.selectedDate!)
                                : widget.activeFilter == FilterType.following
                                ? 'Following'
                                : widget.activeFilter == FilterType.nonFollower
                                ? 'Non-follower'
                                : 'Unseen',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.messageTextLightIndigo,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DialogResourceScope extends StatefulWidget {
  const _DialogResourceScope({
    required this.child,
    this.controllers = const [],
    this.focusNodes = const [],
    this.onDispose,
  });

  final Widget child;
  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final VoidCallback? onDispose;

  @override
  State<_DialogResourceScope> createState() => _DialogResourceScopeState();
}

class _DialogResourceScopeState extends State<_DialogResourceScope> {
  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void dispose() {
    widget.onDispose?.call();
    for (final focusNode in widget.focusNodes) {
      focusNode.dispose();
    }
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }
}

class _LuxuryIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _LuxuryIconButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.socialSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.socialBorder),
          ),
          child: Icon(icon, color: AppColors.messageBorderPaleWhite, size: 20),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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

class HiddenChatsPage extends StatefulWidget {
  final List<Map<String, dynamic>> hiddenConversations;
  final Future<bool> Function(String) onUnhide;
  final Future<void> Function(Map<String, dynamic>) onOpenChat;

  const HiddenChatsPage({
    super.key,
    required this.hiddenConversations,
    required this.onUnhide,
    required this.onOpenChat,
  });

  @override
  State<HiddenChatsPage> createState() => _HiddenChatsPageState();
}

class _HiddenChatsPageState extends State<HiddenChatsPage> {
  late List<Map<String, dynamic>> _hiddenConversations;
  String? _unhidingConversationId;

  @override
  void initState() {
    super.initState();
    _hiddenConversations = List<Map<String, dynamic>>.of(
      widget.hiddenConversations,
    );
  }

  @override
  void didUpdateWidget(covariant HiddenChatsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.hiddenConversations, widget.hiddenConversations)) {
      _hiddenConversations = List<Map<String, dynamic>>.of(
        widget.hiddenConversations,
      );
    }
  }

  Future<void> _confirmUnhide(Map<String, dynamic> conversation) async {
    final conversationId = conversation['conversationId']?.toString() ?? '';
    if (conversationId.isEmpty || conversation['canUnhide'] == false) return;

    final sharedHide = conversation['isSharedHidden'] == true;
    final pendingRequest = conversation['sharedHideRequestStatus'] == 'pending';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.socialSurfaceSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.socialBorder),
        ),
        title: Text(
          sharedHide ? 'Restore chat for both?' : 'Unhide this chat?',
          style: const TextStyle(
            color: AppColors.socialTextPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          sharedHide
              ? "This will restore the conversation to both users' chat lists."
              : pendingRequest
              ? 'This will restore the chat for you and cancel your pending request.'
              : "This conversation will return to your chat list. The other user's chat list will not change.",
          style: const TextStyle(
            color: AppColors.socialTextSecondary,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Unhide'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _unhidingConversationId = conversationId);
    var succeeded = false;
    try {
      succeeded = await widget.onUnhide(conversationId);
    } finally {
      if (mounted) {
        setState(() => _unhidingConversationId = null);
      }
    }
    if (!mounted || !succeeded) return;

    setState(() {
      _hiddenConversations.removeWhere(
        (item) => item['conversationId']?.toString() == conversationId,
      );
    });
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.fromLTRB(26, 28, 26, 30),
          decoration: BoxDecoration(
            color: AppColors.socialSurface.withValues(alpha: 0.84),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.socialBorder),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.visibility_off_rounded,
                color: AppColors.midnightPurpleSoft,
                size: 42,
              ),
              SizedBox(height: 14),
              Text(
                'No hidden chats',
                style: TextStyle(
                  color: AppColors.socialTextPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 7),
              Text(
                'Chats you hide for yourself will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.socialTextSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHiddenConversationCard(Map<String, dynamic> conversation) {
    final userName = conversation['username']?.toString() ?? 'Unknown User';
    final conversationId = conversation['conversationId']?.toString() ?? '';
    final timestamp = conversation['lastMessageTime']?.toString() ?? '';
    final imageUrl = getAbsoluteImageUrl(
      conversation['profilePicture']?.toString(),
    );
    final status =
        conversation['sharedHideRequestStatus']?.toString() ?? 'none';
    final canUnhide = conversation['canUnhide'] != false;
    final isUnhiding = _unhidingConversationId == conversationId;
    final statusLabel = status == 'pending'
        ? 'Waiting for approval'
        : status == 'approved'
        ? 'Hidden for both'
        : status == 'rejected'
        ? 'Request declined'
        : 'Hidden for you';
    final statusColor = status == 'approved'
        ? AppColors.chatAccentGreen
        : status == 'pending'
        ? AppColors.darkGoldBlue
        : AppColors.midnightPurpleSoft;
    final statusIcon = status == 'approved'
        ? Icons.lock_rounded
        : status == 'pending'
        ? Icons.hourglass_top_rounded
        : Icons.visibility_off_rounded;

    return Material(
      color: AppColors.socialSurface,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.22),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: statusColor.withValues(alpha: 0.24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onOpenChat(conversation),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                padding: const EdgeInsets.all(1.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.64),
                  ),
                  color: AppColors.messageBackgroundDarkIndigo,
                ),
                child: ClipOval(
                  child: imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _avatarFallback(userName),
                        )
                      : _avatarFallback(userName),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.socialTextPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (_isUserVerified(conversation)) ...[
                          const SizedBox(width: 5),
                          const VerifiedBadge(size: 15),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _formatTimestamp(timestamp),
                      style: const TextStyle(
                        color: AppColors.messageTextBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _conversationPreview(conversation),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.socialTextSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(statusIcon, color: statusColor, size: 12),
                          const SizedBox(width: 5),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              if (canUnhide)
                IconButton(
                  tooltip: 'Unhide chat',
                  onPressed: isUnhiding
                      ? null
                      : () => _confirmUnhide(conversation),
                  icon: isUnhiding
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.visibility_rounded,
                          color: AppColors.chatAccentGreen,
                          size: 21,
                        ),
                )
              else
                const Tooltip(
                  message: 'Only the requester can restore this shared hide',
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.socialTextSecondary,
                      size: 20,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatarFallback(String userName) {
    return ColoredBox(
      color: AppColors.messageBackgroundDarkIndigo,
      child: Center(
        child: Text(
          userName.isEmpty ? '?' : userName[0].toUpperCase(),
          style: const TextStyle(
            color: AppColors.messageTextLightIndigo,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  bool _isUserVerified(Map<dynamic, dynamic>? user) {
    if (user == null) return false;
    final status =
        (user['verificationStatus'] ?? user['verification_status'] ?? '')
            .toString()
            .toLowerCase();
    return status == 'verified' || user['isVerified'] == true;
  }

  String _formatTimestamp(String dateString) {
    if (dateString.isEmpty) return '';
    try {
      final date = DateTime.parse(dateString).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final date2 = DateTime(date.year, date.month, date.day);

      if (date2 == today) {
        return DateFormat('HH:mm').format(date);
      } else if (date2 == yesterday) {
        return 'Yesterday';
      } else {
        return DateFormat('dd MMM').format(date);
      }
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.socialBackground,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.socialSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 58,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.socialTextPrimary,
            size: 23,
          ),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hidden Chats',
              style: TextStyle(
                color: AppColors.socialTextPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Your private conversations',
              style: TextStyle(
                color: AppColors.socialTextSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (_hiddenConversations.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.messageAccentDarkIndigo,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.socialBorder),
                  ),
                  child: Text(
                    '${_hiddenConversations.length}',
                    style: const TextStyle(
                      color: AppColors.socialTextPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.socialBackground,
              AppColors.messageBackgroundDarkIndigo,
            ],
          ),
        ),
        child: Column(
          children: [
            if (_hiddenConversations.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.midnightPurpleSoft,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Hidden chats are visible only to you unless shared hiding was approved.',
                        style: TextStyle(
                          color: AppColors.socialTextSecondary.withValues(
                            alpha: 0.9,
                          ),
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _hiddenConversations.isEmpty
                  ? _buildEmptyState()
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                      itemCount: _hiddenConversations.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final conversation = _hiddenConversations[index];
                        return _buildHiddenConversationCard(conversation);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
