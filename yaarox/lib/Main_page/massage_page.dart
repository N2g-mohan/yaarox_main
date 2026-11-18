import 'package:flutter/material.dart';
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

enum FilterType { none, date, following, nonFollower, unseen }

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
  final Set<String> _hiddenConversationIds = {};
  final Set<String> _pinnedConversationIds = {};
  final Set<String> _importantConversationIds = {};
  final Set<String> _followedUserIds = {};
  final Set<String> _selectedConversationIds = {};

  static const Color _background = Color(0xFF080B16);
  static const Color _surface = Color(0xFF111626);
  static const Color _surfaceSoft = Color(0xFF171D31);
  static const Color _purple = Color(0xFF8B5CF6);
  static const Color _purpleSoft = Color(0xFFA78BFA);
  static const Color _gold = Color(0xFFF6C76B);
  static const Color _textPrimary = Color(0xFFF7F7FB);
  static const Color _textSecondary = Color(0xFF9CA5BA);
  static const Color _border = Color(0xFF252C42);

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
    Future.wait([
      _loadHiddenConversationIds(),
      _loadPinnedConversationIds(),
      _loadImportantConversationIds(),
      _initializeFilterData(),
    ]).then((_) {
      if (mounted) {
        _loadConversations();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _saveHiddenConversationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'hiddenConversationIds',
        _hiddenConversationIds.toList(),
      );
    } catch (e) {
      debugPrint('Failed to save hidden conversations: $e');
    }
  }

  Future<void> _loadHiddenConversationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hiddenIds = prefs.getStringList('hiddenConversationIds') ?? [];
      setState(() {
        _hiddenConversationIds
          ..clear()
          ..addAll(hiddenIds.where((id) => id.isNotEmpty));
      });
    } catch (e) {
      debugPrint('Failed to load hidden conversations: $e');
    }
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

      final response = await _userService.getFollowing(userId);
      if (response.success && response.data != null) {
        setState(() {
          _followedUserIds
            ..clear()
            ..addAll(
              response.data!
                  .map((item) => item['_id']?.toString() ?? '')
                  .where((id) => id.isNotEmpty),
            );
        });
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
        if (_hiddenConversationIds.contains(convId)) {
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
      });
    } else {
      setState(() => isLoadingConversations = false);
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
    setState(() {
      for (final id in _selectedConversationIds) {
        _hiddenConversationIds.add(id);
      }
      conversations.removeWhere((conversation) {
        return _selectedConversationIds.contains(
          conversation['conversationId']?.toString() ?? '',
        );
      });
      hiddenConversations.removeWhere((conversation) {
        return _selectedConversationIds.contains(
          conversation['conversationId']?.toString() ?? '',
        );
      });
      hiddenConversations.addAll(
        _allVisibleConversations.where((conversation) {
          return _selectedConversationIds.contains(
            conversation['conversationId']?.toString() ?? '',
          );
        }),
      );
    });
    await _saveHiddenConversationIds();
    _clearSelection();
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
      final response = await messageService.deleteConversation(otherUserId);
      if (response.success) {
        setState(() {
          _hiddenConversationIds.remove(id);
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
    await _saveHiddenConversationIds();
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

  void _hideConversation(String conversationId) {
    final conversation = conversations.firstWhere(
      (conversation) =>
          conversation['conversationId']?.toString() == conversationId,
      orElse: () => {},
    );

    setState(() {
      _hiddenConversationIds.add(conversationId);
      conversations.removeWhere(
        (conversation) =>
            conversation['conversationId']?.toString() == conversationId,
      );
      if (conversation.isNotEmpty) {
        hiddenConversations.add(conversation);
      }
    });

    _saveHiddenConversationIds();
  }

  void _unhideConversation(String conversationId) {
    setState(() {
      _hiddenConversationIds.remove(conversationId);
      hiddenConversations.removeWhere(
        (conversation) =>
            conversation['conversationId']?.toString() == conversationId,
      );
    });
    _saveHiddenConversationIds();
    _loadConversations();
  }

  Future<void> _deleteConversation(
    String conversationId,
    String otherUserId,
  ) async {
    if (!mounted) return;

    bool clearMessages = false;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF111626),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: const BorderSide(color: Color(0xFF2C344C)),
              ),
              title: const Text(
                'Delete chat list',
                style: TextStyle(
                  color: Color(0xFFF7F7FB),
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Choose what to remove from this chat list:',
                    style: TextStyle(color: Color(0xFF9CA5BA), fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    value: clearMessages,
                    contentPadding: EdgeInsets.zero,
                    activeColor: const Color(0xFFA78BFA),
                    checkColor: const Color(0xFFF7F7FB),
                    title: const Text(
                      'Clear all chats',
                      style: TextStyle(
                        color: Color(0xFFF7F7FB),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Delete the stored chat history too',
                      style: TextStyle(color: Color(0xFF9CA5BA)),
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
                    style: TextStyle(color: Color(0xFFA78BFA)),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(
                    dialogContext,
                  ).pop({'confirm': true, 'clearMessages': clearMessages}),
                  child: const Text(
                    'Delete',
                    style: TextStyle(color: Color(0xFFFF8A98)),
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
          _hiddenConversationIds.remove(conversationId);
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
          _hiddenConversationIds.remove(conversationId);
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

      await _saveHiddenConversationIds();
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
      color: _surfaceSoft,
      elevation: 14,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _border),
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
              Icon(Icons.group_add_rounded, color: _purpleSoft),
              SizedBox(width: 12),
              Text('Create Group', style: TextStyle(color: _textPrimary)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'channel',
          child: Row(
            children: [
              Icon(Icons.campaign_rounded, color: _gold),
              SizedBox(width: 12),
              Text('Create Channel', style: TextStyle(color: _textPrimary)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'hiddenChats',
          child: Row(
            children: [
              Icon(Icons.visibility_off_rounded, color: _gold),
              SizedBox(width: 12),
              Text('Hidden Chats', style: TextStyle(color: _textPrimary)),
            ],
          ),
        ),
      ],
    ).then((value) {
      if (value == 'group') {
        debugPrint('Create Group tapped');
      } else if (value == 'channel') {
        debugPrint('Create Channel tapped');
      } else if (value == 'hiddenChats') {
        _navigateToHiddenChats();
      }
    });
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
                    color: _textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Stay connected with your people',
                  style: TextStyle(
                    color: _textSecondary,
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
                  colors: [Color(0xFF7C3AED), Color(0xFF9D5CFF)],
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x557C3AED),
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
        color: const Color(0xFF111626),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${_selectedConversationIds.length} selected',
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            onPressed: _batchTogglePinSelected,
            icon: const Icon(Icons.push_pin_rounded, color: _purpleSoft),
            tooltip: 'Pin/Unpin selected',
          ),
          IconButton(
            padding: EdgeInsets.zero,
            onPressed: _batchToggleImportantSelected,
            icon: const Icon(Icons.star_rounded, color: _gold),
            tooltip: 'Mark/Unmark important',
          ),
          IconButton(
            padding: EdgeInsets.zero,
            onPressed: () async {
              await _batchHideSelected();
            },
            icon: const Icon(
              Icons.visibility_off_rounded,
              color: _textSecondary,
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
            icon: const Icon(Icons.clear_rounded, color: _textSecondary),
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
          color: _surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x42000000),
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
                cursorColor: _purpleSoft,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(
                  hintText: 'Search messages...',
                  hintStyle: TextStyle(
                    color: _textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: _textSecondary,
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
                    colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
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
              color: _surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _border),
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
                  colors: [Color(0xFF21183B), Color(0xFF111626)],
                ),
                border: Border.all(color: const Color(0xFF3B2D65)),
              ),
              child: const Icon(
                Icons.forum_outlined,
                color: _purpleSoft,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No conversations yet',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Your conversations will appear here once you start chatting.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textSecondary,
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
            final conversationUpdated = await Navigator.push<bool>(
              context,
              MaterialPageRoute(
                builder: (context) => ChatPage(
                  userName: userName,
                  otherUserId: userId,
                  userImage: userImage.isNotEmpty ? userImage : null,
                  isVerified: _isUserVerified(conversation),
                ),
              ),
            );
            if (conversationUpdated == true) {
              _loadConversations();
            }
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
        color: _purple,
        backgroundColor: _surfaceSoft,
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
            final lastMessage =
                conversation['lastMessage'] ?? 'No messages yet';
            final timestamp = conversation['lastMessageTime'] ?? '';
            final userImage = getAbsoluteImageUrl(
              conversation['profilePicture'] as String?,
            );
            final bool remoteSeenStatusEnabled =
                conversation['chatSeenStatus'] ?? true;
            final String? lastSeenAt = conversation['lastSeenAt']?.toString();

            return ChatUserTile(
              userName: userName,
              userId: userId,
              conversationId: conversation['conversationId']?.toString() ?? '',
              lastMessage: lastMessage,
              timestamp: timestamp,
              userImage: userImage.isNotEmpty ? userImage : null,
              seenStatusEnabled: remoteSeenStatusEnabled,
              lastSeenAt: lastSeenAt,
              isVerified: _isUserVerified(conversation),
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
                final conversationUpdated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatPage(
                      userName: userName,
                      otherUserId: userId,
                      userImage: userImage,
                      isVerified: _isUserVerified(conversation),
                    ),
                  ),
                );
                if (conversationUpdated == true) {
                  _loadConversations();
                }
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
      backgroundColor: _background,
      extendBody: true,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          color: _background,
          gradient: RadialGradient(
            center: Alignment.topRight,
            radius: 1.2,
            colors: [Color(0x302C1958), _background],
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
                      color: const Color(0xFF172A46),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF274F80)),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFF7DB7FF),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'You have new message requests',
                            style: TextStyle(color: _textPrimary),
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
  final bool seenStatusEnabled;
  final String? lastSeenAt;
  final bool isPinned;
  final bool isImportant;
  final bool isSelected;
  final bool isVerified;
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
    required this.onTap,
    this.onLongPress,
    required this.lastMessage,
    required this.timestamp,
    this.seenStatusEnabled = true,
    this.lastSeenAt,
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
      final date = DateTime.parse(dateString);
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
                ? const Color(0xFF1F1640)
                : const Color(0xFF111626),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFA78BFA)
                  : isPinned || isImportant
                  ? const Color(0xFF49367A)
                  : const Color(0xFF252C42),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 18,
                offset: Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: isImportant
                        ? const [Color(0xFFF6C76B), Color(0xFFD6923D)]
                        : const [Color(0xFF8B5CF6), Color(0xFF5B35B5)],
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Color(0xFF111626),
                    shape: BoxShape.circle,
                  ),
                  child: userImage != null
                      ? CircleAvatar(backgroundImage: NetworkImage(userImage!))
                      : CircleAvatar(
                          backgroundColor: const Color(0xFF211A38),
                          child: Text(
                            userName.isEmpty ? '?' : userName[0].toUpperCase(),
                            style: const TextStyle(
                              color: Color(0xFFD8CBFF),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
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
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFF7F7FB),
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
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
                            color: Color(0xFF858EA4),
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
                              color: Color(0xFFA78BFA),
                            ),
                          if (isImportant)
                            const _StatusPill(
                              icon: Icons.star_rounded,
                              label: 'Important',
                              color: Color(0xFFF6C76B),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF9CA5BA),
                        fontSize: 13,
                        height: 1.2,
                      ),
                    ),
                    if (seenStatusEnabled &&
                        lastSeenAt != null &&
                        lastSeenAt!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.done_all_rounded,
                            color: Color(0xFFF6C76B),
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Seen',
                            style: const TextStyle(
                              color: Color(0xFFF6C76B),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatTimestamp(lastSeenAt!),
                            style: const TextStyle(
                              color: Color(0xFF858EA4),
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
                    color: const Color(0xFF171D31),
                    elevation: 16,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: Color(0xFF2C344C)),
                    ),
                  ),
                ),
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    size: 20,
                    color: Color(0xFF858EA4),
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
                            color: const Color(0xFFA78BFA),
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            isPinned ? 'Unpin chat' : 'Pin chat',
                            style: const TextStyle(color: Color(0xFFF7F7FB)),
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
                            color: const Color(0xFFF6C76B),
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            isImportant ? 'Unmark important' : 'Mark important',
                            style: const TextStyle(color: Color(0xFFF7F7FB)),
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
                            color: Color(0xFF9CA5BA),
                            size: 18,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Hide chat',
                            style: TextStyle(color: Color(0xFFF7F7FB)),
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
                            color: Color(0xFFFF6B7D),
                            size: 18,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete chat list',
                            style: TextStyle(color: Color(0xFFFF8A98)),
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
      color: const Color(0xFF171D31),
      elevation: 16,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF2C344C)),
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
                color: Color(0xFFA78BFA),
              ),
              SizedBox(width: 10),
              Text('Date', style: TextStyle(color: Color(0xFFF7F7FB))),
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
                color: Color(0xFF9CA5BA),
              ),
              SizedBox(width: 10),
              Text('Non follower', style: TextStyle(color: Color(0xFFF7F7FB))),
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
                color: Color(0xFF7EE2B8),
              ),
              SizedBox(width: 10),
              Text('Following', style: TextStyle(color: Color(0xFFF7F7FB))),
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
                color: Color(0xFFF6C76B),
              ),
              SizedBox(width: 10),
              Text('Unseen', style: TextStyle(color: Color(0xFFF7F7FB))),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'Clear',
          child: Row(
            children: [
              Icon(Icons.clear_all_rounded, size: 19, color: Color(0xFF9CA5BA)),
              SizedBox(width: 10),
              Text('Clear Filter', style: TextStyle(color: Color(0xFFF7F7FB))),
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
      backgroundColor: const Color(0xFF111626),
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
                    color: const Color(0xFF3A4259),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 16, 18, 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        color: Color(0xFFA78BFA),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Select Date',
                        style: TextStyle(
                          color: Color(0xFFF7F7FB),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFF252C42)),
                Flexible(
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme: const ColorScheme.dark(
                        primary: Color(0xFF9D6BFF),
                        onPrimary: Colors.white,
                        surface: Color(0xFF111626),
                        onSurface: Color(0xFFF7F7FB),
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
                    color: const Color(0xFF111626),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF252C42)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 17,
                        color: Color(0xFFA78BFA),
                      ),
                      SizedBox(width: 7),
                      Text(
                        'Filter By',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFF7F7FB),
                        ),
                      ),
                      SizedBox(width: 3),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: Color(0xFF858EA4),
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
                      color: const Color(0xFF211A38),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF49367A)),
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
                          color: const Color(0xFFD0C1FF),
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
                              color: Color(0xFFD8CBFF),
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
            color: const Color(0xFF111626),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF252C42)),
          ),
          child: Icon(icon, color: const Color(0xFFE7E9F2), size: 20),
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

class HiddenChatsPage extends StatelessWidget {
  final List<Map<String, dynamic>> hiddenConversations;
  final ValueChanged<String> onUnhide;
  final Future<void> Function(Map<String, dynamic>) onOpenChat;

  const HiddenChatsPage({
    super.key,
    required this.hiddenConversations,
    required this.onUnhide,
    required this.onOpenChat,
  });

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
      final date = DateTime.parse(dateString);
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
      backgroundColor: const Color(0xFF080B16),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111626),
        elevation: 0,
        title: const Text(
          'Hidden Chats',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: hiddenConversations.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 28),
                child: Text(
                  'No hidden chats yet. Hidden conversations will appear here until you unhide them.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF9CA5BA), fontSize: 14),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              itemCount: hiddenConversations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final conversation = hiddenConversations[index];
                final userName = conversation['username'] ?? 'Unknown User';
                final lastMessage =
                    conversation['lastMessage'] ?? 'No messages yet';
                final timestamp = conversation['lastMessageTime'] ?? '';
                final userImage = getAbsoluteImageUrl(
                  conversation['profilePicture'] as String?,
                );

                return Material(
                  color: const Color(0xFF111626),
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => onOpenChat(conversation),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF211A38),
                            ),
                            child: userImage.isNotEmpty
                                ? CircleAvatar(
                                    backgroundImage: NetworkImage(userImage),
                                  )
                                : Center(
                                    child: Text(
                                      userName.isEmpty
                                          ? '?'
                                          : userName[0].toUpperCase(),
                                      style: const TextStyle(
                                        color: Color(0xFFD8CBFF),
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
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
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              userName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Color(0xFFF7F7FB),
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          if (_isUserVerified(
                                            conversation,
                                          )) ...[
                                            const SizedBox(width: 5),
                                            const VerifiedBadge(size: 15),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _formatTimestamp(timestamp),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF858EA4),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  lastMessage,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF9CA5BA),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              final conversationId =
                                  conversation['conversationId']?.toString() ??
                                  '';
                              if (conversationId.isNotEmpty) {
                                onUnhide(conversationId);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Chat unhidden'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.visibility,
                              color: Color(0xFF7EE2B8),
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
}
