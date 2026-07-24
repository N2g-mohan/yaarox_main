import 'package:flutter/material.dart';
import 'friends_page.dart';
import 'reels_page.dart';
import 'home_page.dart';
import '../Screens/chat_page.dart';
import '../Screens/ai_chat_page.dart';
import 'post_screen/post_reel_upload.dart';
import 'package:intl/intl.dart';
import '../Api_services/api_config.dart';
import '../Api_services/message_service.dart';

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
  List<Map<String, dynamic>> conversations = [];
  bool isLoadingConversations = false;
  final Set<String> _hiddenConversationIds = {};
  final Set<String> _pinnedConversationIds = {};
  final Set<String> _importantConversationIds = {};

  static const Color _background = Color(0xFF080B16);
  static const Color _surface = Color(0xFF111626);
  static const Color _surfaceSoft = Color(0xFF171D31);
  static const Color _purple = Color(0xFF8B5CF6);
  static const Color _purpleSoft = Color(0xFFA78BFA);
  static const Color _gold = Color(0xFFF6C76B);
  static const Color _textPrimary = Color(0xFFF7F7FB);
  static const Color _textSecondary = Color(0xFF9CA5BA);
  static const Color _border = Color(0xFF252C42);

  @override
  void initState() {
    super.initState();
    messageService = MessageService();
    _loadConversations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadConversations() async {
    setState(() => isLoadingConversations = true);
    final response = await messageService.getAllConversations();
    if (response.success) {
      final rawConversations = response.data ?? [];
      final uniqueMap = <String, Map<String, dynamic>>{};

      for (final conversation in rawConversations) {
        final convId = conversation['conversationId']?.toString() ?? '';
        if (convId.isEmpty || _hiddenConversationIds.contains(convId)) continue;
        uniqueMap[convId] = conversation;
      }

      final uniqueConversations = uniqueMap.values.toList();
      uniqueConversations.sort((a, b) {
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

      setState(() {
        conversations = uniqueConversations;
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
    _loadConversations();
  }

  void _hideConversation(String conversationId) {
    setState(() {
      _hiddenConversationIds.add(conversationId);
      conversations.removeWhere(
        (conversation) =>
            conversation['conversationId']?.toString() == conversationId,
      );
    });
  }

  Future<void> _deleteConversation(
    String conversationId,
    String otherUserId,
  ) async {
    final response = await messageService.deleteConversation(otherUserId);
    if (response.success) {
      setState(() {
        _hiddenConversationIds.add(conversationId);
        _pinnedConversationIds.remove(conversationId);
        _importantConversationIds.remove(conversationId);
        conversations.removeWhere(
          (conversation) =>
              conversation['conversationId']?.toString() == conversationId,
        );
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chat deleted successfully')),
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
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
          (route) => false,
        );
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

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => destination),
    );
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
      ],
    ).then((value) {
      if (value == 'group') {
        debugPrint('Create Group tapped');
      } else if (value == 'channel') {
        debugPrint('Create Channel tapped');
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
                MaterialPageRoute(builder: (context) => const AIChatPage()),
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
    return const Center(
      child: SizedBox(
        width: 32,
        height: 32,
        child: CircularProgressIndicator(strokeWidth: 2.6, color: _purpleSoft),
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

            return ChatUserTile(
              userName: userName,
              userId: userId,
              conversationId: conversation['conversationId']?.toString() ?? '',
              lastMessage: lastMessage,
              timestamp: timestamp,
              userImage: userImage.isNotEmpty ? userImage : null,
              isPinned: _pinnedConversationIds.contains(
                conversation['conversationId']?.toString() ?? '',
              ),
              isImportant: _importantConversationIds.contains(
                conversation['conversationId']?.toString() ?? '',
              ),
              onTap: () async {
                final conversationUpdated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatPage(
                      userName: userName,
                      otherUserId: userId,
                      userImage: userImage,
                    ),
                  ),
                );
                if (conversationUpdated == true) {
                  _loadConversations();
                }
              },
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
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xF2111626),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 28,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: _onTabTapped,
            backgroundColor: Colors.transparent,
            elevation: 0,
            type: BottomNavigationBarType.fixed,
            selectedItemColor: _purpleSoft,
            unselectedItemColor: const Color(0xFF747D92),
            selectedLabelStyle: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.movie_creation_outlined),
                activeIcon: Icon(Icons.movie_creation_rounded),
                label: 'Reel',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.add_circle_outline_rounded),
                activeIcon: Icon(Icons.add_circle_rounded),
                label: 'Upload',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.people_outline_rounded),
                activeIcon: Icon(Icons.people_rounded),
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
              _buildSearchBar(),
              const FilterSection(),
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
  final bool isPinned;
  final bool isImportant;
  final VoidCallback onTap;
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
    required this.onTap,
    required this.lastMessage,
    required this.timestamp,
    this.isPinned = false,
    this.isImportant = false,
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
        child: Ink(
          padding: const EdgeInsets.fromLTRB(13, 13, 7, 13),
          decoration: BoxDecoration(
            color: const Color(0xFF111626),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isPinned || isImportant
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
                            'Delete chat',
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
  const FilterSection({super.key});

  @override
  State<FilterSection> createState() => _FilterSectionState();
}

class _FilterSectionState extends State<FilterSection> {
  DateTime? _selectedDate;

  void _showFilterMenu(BuildContext context, Offset tapPosition) async {
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final messenger = ScaffoldMessenger.of(context);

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
      ],
    );

    if (selected != null) {
      if (selected == 'Date') {
        _openDateBottomSheet();
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text('Selected Filter: $selected')),
        );
      }
    }
  }

  void _openDateBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF111626),
      barrierColor: Colors.black.withOpacity(0.72),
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
      child: Row(
        children: [
          GestureDetector(
            onTapDown: (details) {
              _showFilterMenu(context, details.globalPosition);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFF111626),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF252C42)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune_rounded, size: 17, color: Color(0xFFA78BFA)),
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
          if (_selectedDate != null) ...[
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
                    const Icon(
                      Icons.event_available_rounded,
                      size: 16,
                      color: Color(0xFFD0C1FF),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        DateFormat('dd MMM yyyy').format(_selectedDate!),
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
        color: color.withOpacity(0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.25)),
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
