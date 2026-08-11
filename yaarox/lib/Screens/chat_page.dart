import 'package:flutter/material.dart';
import '../Api_services/auth_service.dart';
import '../Api_services/api_config.dart';
import '../Api_services/message_service.dart';
import '../Api_services/post_service.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/user_service.dart';
import '../Main_page/profile_page.dart';
import '../Main_page/service_page/post_detail_page.dart';
import '../Main_page/reels_feature/reel_detail_page.dart';

class ChatPage extends StatefulWidget {
  final String userName;
  final String otherUserId;
  final String? userImage;

  const ChatPage({
    super.key,
    required this.userName,
    required this.otherUserId,
    this.userImage,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final MessageService _messageService = MessageService();
  final AuthService _authService = AuthService();

  bool isCoupleChatEnabled = false;
  bool isPrivateChatEnabled = false;
  bool isLoading = true;
  bool isSending = false;
  bool _conversationChanged = false;

  String? _currentUserId;

  List<Map<String, dynamic>> messages = [];
  Set<String> deletedMessageIds = {};
  final Map<String, Map<String, dynamic>> _sharedContentCache = {};

  static const Color _background = Color(0xFF07090F);
  static const Color _surface = Color(0xFF11141D);
  static const Color _surfaceLight = Color(0xFF181C27);
  static const Color _luxuryGold = Color(0xFFD9B66F);
  static const Color _lightGold = Color(0xFFF4D99B);
  static const Color _textPrimary = Color(0xFFF7F4EE);
  static const Color _textSecondary = Color(0xFFA9ADBA);
  static const Color _borderColor = Color(0xFF292E3A);
  static const Color _danger = Color(0xFFE56F6F);

  @override
  void initState() {
    super.initState();
    _initializeChat();
  }

  Future<void> _initializeChat() async {
    final currentUserId = await _authService.getUserId();

    if (!mounted) return;

    setState(() {
      _currentUserId = currentUserId;
    });

    await _loadConversation();
  }

  Future<void> _loadConversation() async {
    setState(() {
      isLoading = true;
    });

    final response = await _messageService.getConversation(widget.otherUserId);

    if (!mounted) return;

    if (response.success && response.data != null) {
      setState(() {
        messages = List<Map<String, dynamic>>.from(response.data!);
        isLoading = false;
      });
    } else {
      setState(() {
        messages = [];
        isLoading = false;
      });

      if (mounted && response.error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(response.error!)));
      }
    }
  }

  Future<void> _sendMessage(String content) async {
    if (content.isEmpty) return;

    setState(() {
      isSending = true;
    });

    final response = await _messageService.sendMessage(
      receiverId: widget.otherUserId,
      content: content,
    );

    if (!mounted) return;

    setState(() {
      isSending = false;
    });

    if (response.success && response.data != null) {
      setState(() {
        messages.add(Map<String, dynamic>.from(response.data!));
        _conversationChanged = true;
      });
    } else if (response.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(response.error!)));
    }
  }

  Future<void> _deleteMessage(String messageId) async {
    final response = await _messageService.deleteMessage(messageId);

    if (response.success) {
      if (!mounted) return;

      setState(() {
        deletedMessageIds.add(messageId);
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message deleted')));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Failed to delete message')),
      );
    }
  }

  Future<void> _clearAllChat() async {
    final response = await _messageService.deleteConversation(
      widget.otherUserId,
    );

    if (response.success) {
      if (!mounted) return;

      setState(() {
        messages = [];
        _conversationChanged = true;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Chat cleared')));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Failed to clear chat')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.pop(context, _conversationChanged);
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: _background,
        body: Stack(
          children: [
            const Positioned.fill(child: _ChatLuxuryBackground()),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _buildLuxuryChatHeader(),
                  Expanded(
                    child: isLoading
                        ? _buildLoadingState()
                        : messages.isEmpty
                        ? _buildEmptyChatState()
                        : _buildMessageList(),
                  ),
                  ChatInputArea(
                    onSend: (String message) async {
                      await _sendMessage(message);
                    },
                    isSending: isSending,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLuxuryChatHeader() {
    final bool hasUserImage =
        widget.userImage != null && widget.userImage!.isNotEmpty;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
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
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildHeaderIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () {
              Navigator.pop(context, _conversationChanged);
            },
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => UserProfileDetailPage(
                        userId: widget.otherUserId,
                        userName: widget.userName,
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 3,
                  ),
                  child: Row(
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
                          boxShadow: [
                            BoxShadow(
                              color: _luxuryGold.withValues(alpha: 0.20),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 21,
                          backgroundColor: _surfaceLight,
                          backgroundImage: hasUserImage
                              ? NetworkImage(
                                  getAbsoluteImageUrl(widget.userImage),
                                )
                              : null,
                          child: !hasUserImage
                              ? const Icon(
                                  Icons.person_rounded,
                                  color: _textSecondary,
                                  size: 22,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF62D49C),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isPrivateChatEnabled
                                      ? 'Private conversation'
                                      : 'Active now',
                                  style: TextStyle(
                                    color: _textSecondary.withValues(
                                      alpha: 0.80,
                                    ),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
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
            ),
          ),
          _buildHeaderIconButton(icon: Icons.videocam_rounded, onTap: () {}),
          const SizedBox(width: 5),
          _buildHeaderIconButton(icon: Icons.call_rounded, onTap: () {}),
          const SizedBox(width: 5),
          _buildHeaderIconButton(
            icon: Icons.more_vert_rounded,
            onTap: _showChatOptions,
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Ink(
          width: 41,
          height: 41,
          decoration: BoxDecoration(
            color: _background.withValues(alpha: 0.46),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _borderColor.withValues(alpha: 0.86)),
          ),
          child: Icon(icon, color: _textPrimary, size: 19),
        ),
      ),
    );
  }

  Future<void> _showChatOptions() async {
    final selected = await showMenu<String>(
      context: context,
      color: _surfaceLight,
      elevation: 18,
      position: const RelativeRect.fromLTRB(1000, 80, 10, 0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _luxuryGold.withValues(alpha: 0.16)),
      ),
      items: [
        PopupMenuItem<String>(
          value: 'couple',
          child: _buildMenuItem(
            icon: Icons.favorite_rounded,
            iconColor: const Color(0xFFF278A0),
            title: isCoupleChatEnabled
                ? 'Disable Couple Chat'
                : 'Enable Couple Chat',
          ),
        ),
        PopupMenuItem<String>(
          value: 'clear',
          child: _buildMenuItem(
            icon: Icons.delete_sweep_outlined,
            iconColor: _danger,
            title: 'Clear Chat',
          ),
        ),
        PopupMenuItem<String>(
          value: 'search',
          child: _buildMenuItem(
            icon: Icons.search_rounded,
            iconColor: _luxuryGold,
            title: 'Chat Search',
          ),
        ),
        PopupMenuItem<String>(
          value: 'calendar',
          child: _buildMenuItem(
            icon: Icons.calendar_month_outlined,
            iconColor: const Color(0xFF8F8BFF),
            title: 'Calendar Sync',
          ),
        ),
        PopupMenuItem<String>(
          value: 'disappear',
          child: _buildMenuItem(
            icon: Icons.timer_off_outlined,
            iconColor: const Color(0xFFF3A45D),
            title: 'Disappearing Message',
          ),
        ),
        PopupMenuItem<String>(
          value: 'private',
          child: _buildMenuItem(
            icon: Icons.lock_outline_rounded,
            iconColor: _textSecondary,
            title: isPrivateChatEnabled
                ? 'Disable Private Chat'
                : 'Enable Private Chat',
          ),
        ),
      ],
    );

    if (!mounted) return;

    if (selected == 'couple') {
      setState(() {
        isCoupleChatEnabled = !isCoupleChatEnabled;
      });
    } else if (selected == 'clear') {
      _showClearChatDialog();
    } else if (selected == 'search') {
      // TODO: Enable chat search logic
    } else if (selected == 'calendar') {
      // TODO: Calendar sync logic
    } else if (selected == 'disappear') {
      // TODO: Disappearing message logic
    } else if (selected == 'private') {
      setState(() {
        isPrivateChatEnabled = !isPrivateChatEnabled;
      });
    }
  }

  Widget _buildMenuItem({
    required IconData icon,
    required Color iconColor,
    required String title,
  }) {
    return Row(
      children: [
        Container(
          width: 35,
          height: 35,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  void _showClearChatDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 26),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: _surfaceLight,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _danger.withValues(alpha: 0.18)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.40),
                  blurRadius: 38,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: _danger.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.delete_sweep_outlined,
                    color: _danger,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Clear Chat?',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'Are you sure you want to delete all messages in this chat?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textPrimary,
                          side: const BorderSide(color: _borderColor),
                          minimumSize: const Size(double.infinity, 49),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          _clearAllChat();
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: _danger,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 49),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Delete',
                          style: TextStyle(fontWeight: FontWeight.w700),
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
  }

  Widget _buildLoadingState() {
    return Center(
      child: Container(
        width: 86,
        height: 86,
        decoration: BoxDecoration(
          color: _surface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(27),
          border: Border.all(color: _luxuryGold.withValues(alpha: 0.14)),
        ),
        child: const Center(
          child: SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: _luxuryGold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyChatState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _borderColor.withValues(alpha: 0.88)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _luxuryGold.withValues(alpha: 0.20),
                      _luxuryGold.withValues(alpha: 0.07),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: _luxuryGold,
                  size: 32,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Start a conversation',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Send a message to ${widget.userName} and begin your conversation.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    return ScrollConfiguration(
      behavior: const _NoStretchScrollBehavior(),
      child: ListView.builder(
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
        itemCount: messages.length,
        itemBuilder: (context, index) {
          final msg = messages[index];
          final messageId = msg['_id']?.toString() ?? '';

          if (deletedMessageIds.contains(messageId)) {
            return const SizedBox.shrink();
          }

          final sender = msg['senderId'];

          final String? senderId = sender is Map<String, dynamic>
              ? sender['_id'] as String?
              : sender?.toString();

          final String? senderPic = sender is Map<String, dynamic>
              ? sender['profilePicture'] as String?
              : null;

          final bool isMine = senderId == _currentUserId;

          return GestureDetector(
            onTap: () {
              _handleMessageTap(msg['content'] ?? '');
            },
            onLongPress: isMine
                ? () {
                    _showDeleteMessageDialog(messageId);
                  }
                : null,
            child: _buildMessageBubble(
              content: msg['content'] ?? '',
              senderPic: senderPic,
              isMine: isMine,
            ),
          );
        },
      ),
    );
  }

  String _sanitizeShareId(String rawId) {
    return rawId.replaceAll(RegExp(r'[.,;!?\)\]]+$'), '');
  }

  Map<String, String>? _parseShareLink(String content) {
    final text = content.trim();
    final postMatch = RegExp(r'yaarox://post/([^\s]+)').firstMatch(text);
    if (postMatch != null) {
      final rawId = postMatch.group(1) ?? '';
      final id = _sanitizeShareId(rawId);
      if (id.isNotEmpty) {
        return {'type': 'post', 'id': id};
      }
    }

    final reelMatch = RegExp(r'yaarox://reel/([^\s]+)').firstMatch(text);
    if (reelMatch != null) {
      final rawId = reelMatch.group(1) ?? '';
      final id = _sanitizeShareId(rawId);
      if (id.isNotEmpty) {
        return {'type': 'reel', 'id': id};
      }
    }

    return null;
  }

  Map<String, String>? _parseProfileShare(String content) {
    final text = content.trim();
    final profileMatch = RegExp(r'yaarox://user/[^\s]+').firstMatch(text);
    if (profileMatch == null) {
      return null;
    }

    final link = profileMatch.group(0) ?? '';
    final uri = link.isEmpty ? null : Uri.tryParse(link);
    if (uri == null) {
      return null;
    }

    final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
    if (id.isEmpty) {
      return null;
    }

    final rawName = uri.queryParameters['name'] ?? '';
    final rawImage = uri.queryParameters['image'] ?? '';

    return {
      'type': 'profile',
      'id': id,
      'name': rawName.isEmpty ? 'Profile' : Uri.decodeComponent(rawName),
      'image': rawImage.isEmpty ? '' : Uri.decodeComponent(rawImage),
    };
  }

  String _resolveImageValue(dynamic value) {
    if (value == null) return '';

    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final url = map['url'] ?? map['image'] ?? map['mediaUrl'] ?? map['src'];
      return url?.toString() ?? '';
    }

    return value.toString().trim();
  }

  String _extractPostPreviewImage(Map<String, dynamic> post) {
    final media = post['media'];
    if (media is List && media.isNotEmpty) {
      final first = media.first;
      if (first is Map) {
        final value = _resolveImageValue(first['url'] ?? first['image']);
        if (value.isNotEmpty) return value;
      } else {
        final value = _resolveImageValue(first);
        if (value.isNotEmpty) return value;
      }
    }

    final images = post['images'];
    if (images is List && images.isNotEmpty) {
      final first = images.first;
      if (first is Map) {
        final value = _resolveImageValue(first['url'] ?? first['image']);
        if (value.isNotEmpty) return value;
      } else {
        final value = _resolveImageValue(first);
        if (value.isNotEmpty) return value;
      }
    }

    final image = post['image'];
    if (image is List && image.isNotEmpty) {
      final first = image.first;
      final value = _resolveImageValue(first);
      if (value.isNotEmpty) return value;
    }

    final single = _resolveImageValue(image);
    if (single.isNotEmpty) return single;

    return '';
  }

  String _extractReelPreviewImage(Map<String, dynamic> reel) {
    final candidates = [
      reel['thumbnail'],
      reel['thumbnailUrl'],
      reel['cover'],
      reel['videoUrl'],
    ];

    for (final candidate in candidates) {
      final value = _resolveImageValue(candidate);
      if (value.isNotEmpty) return value;
    }

    return '';
  }

  Future<Map<String, dynamic>?> _loadSharedProfile(String id) async {
    final cacheKey = 'profile:$id';
    if (_sharedContentCache.containsKey(cacheKey)) {
      return _sharedContentCache[cacheKey];
    }

    final response = await UserService().getUserById(id);
    Map<String, dynamic>? content;

    if (response.success && response.data != null) {
      content = Map<String, dynamic>.from(response.data!);
      _sharedContentCache[cacheKey] = content;
    }

    return content;
  }

  Future<Map<String, dynamic>?> _loadSharedContent(
    String type,
    String id,
  ) async {
    final cacheKey = '$type:$id';
    if (_sharedContentCache.containsKey(cacheKey)) {
      return _sharedContentCache[cacheKey];
    }

    Map<String, dynamic>? content;
    if (type == 'post') {
      final response = await PostService().getPost(id);
      if (response.success && response.data != null) {
        content = Map<String, dynamic>.from(response.data!);
      }
    } else if (type == 'reel') {
      final response = await ReelService().getReel(id);
      if (response.success && response.data != null) {
        content = Map<String, dynamic>.from(response.data!);
      }
    }

    if (content != null) {
      _sharedContentCache[cacheKey] = content;
    }
    return content;
  }

  Widget _buildMessageBubble({
    required dynamic content,
    required String? senderPic,
    required bool isMine,
  }) {
    final bool hasSenderPicture = senderPic != null && senderPic.isNotEmpty;
    final shareLink = _parseShareLink(content?.toString() ?? '');
    final profileShare = _parseProfileShare(content?.toString() ?? '');

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: isMine
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            if (!isMine) ...[
              CircleAvatar(
                radius: 15,
                backgroundColor: _surfaceLight,
                backgroundImage: hasSenderPicture
                    ? NetworkImage(getAbsoluteImageUrl(senderPic))
                    : null,
                child: !hasSenderPicture
                    ? const Icon(
                        Icons.person_rounded,
                        color: _textSecondary,
                        size: 15,
                      )
                    : null,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Container(
                padding: const EdgeInsets.fromLTRB(15, 11, 15, 11),
                decoration: BoxDecoration(
                  gradient: isMine
                      ? const LinearGradient(
                          colors: [_luxuryGold, _lightGold],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            _surfaceLight,
                            _surface.withValues(alpha: 0.98),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: Radius.circular(isMine ? 20 : 5),
                    bottomRight: Radius.circular(isMine ? 5 : 20),
                  ),
                  border: isMine
                      ? null
                      : Border.all(color: _borderColor.withValues(alpha: 0.88)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 14,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: shareLink != null
                    ? FutureBuilder<Map<String, dynamic>?>(
                        future: _loadSharedContent(
                          shareLink['type'] ?? '',
                          shareLink['id'] ?? '',
                        ),
                        builder: (context, snapshot) {
                          final sharedData = snapshot.data;
                          final isLoading =
                              snapshot.connectionState ==
                              ConnectionState.waiting;
                          final isPost = shareLink['type'] == 'post';
                          final title = sharedData != null
                              ? (isPost
                                    ? sharedData['caption']?.toString() ??
                                          sharedData['title']?.toString() ??
                                          'Shared a post'
                                    : sharedData['caption']?.toString() ??
                                          sharedData['title']?.toString() ??
                                          'Shared a reel')
                              : (isPost ? 'Shared a post' : 'Shared a reel');

                          final imageValue = sharedData != null
                              ? (isPost
                                    ? sharedData['image']?.toString() ??
                                          sharedData['mediaUrl']?.toString() ??
                                          ''
                                    : sharedData['thumbnail']?.toString() ??
                                          sharedData['thumbnailUrl']
                                              ?.toString() ??
                                          sharedData['videoUrl']?.toString() ??
                                          '')
                              : '';

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isPost
                                        ? Icons.image_rounded
                                        : Icons.ondemand_video_rounded,
                                    size: 16,
                                    color: isMine
                                        ? const Color(0xFF19140B)
                                        : _lightGold,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      isPost
                                          ? 'Shared a post'
                                          : 'Shared a reel',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: isMine
                                            ? const Color(0xFF19140B)
                                            : _lightGold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isMine
                                      ? const Color(
                                          0xFF22190C,
                                        ).withValues(alpha: 0.12)
                                      : const Color(0xFF232A3A),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        width: 56,
                                        height: 56,
                                        color: const Color(0xFF161D29),
                                        child: imageValue.isNotEmpty
                                            ? Image.network(
                                                getAbsoluteImageUrl(imageValue),
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stackTrace,
                                                    ) {
                                                      return const Icon(
                                                        Icons
                                                            .broken_image_rounded,
                                                        color: Colors.white54,
                                                      );
                                                    },
                                              )
                                            : const Icon(
                                                Icons
                                                    .image_not_supported_rounded,
                                                color: Colors.white54,
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: isMine
                                                  ? const Color(0xFF19140B)
                                                  : _textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            isLoading
                                                ? 'Loading preview...'
                                                : 'Tap to view ${isPost ? 'post' : 'reel'}',
                                            style: TextStyle(
                                              fontSize: 12.2,
                                              fontWeight: FontWeight.w600,
                                              color: isMine
                                                  ? const Color(
                                                      0xFF22190C,
                                                    ).withValues(alpha: 0.8)
                                                  : _textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      )
                    : profileShare != null
                    ? FutureBuilder<Map<String, dynamic>?>(
                        future: _loadSharedProfile(
                          profileShare['id']?.toString() ?? '',
                        ),
                        builder: (context, snapshot) {
                          final profileData = snapshot.data;
                          final bool isLoading =
                              snapshot.connectionState ==
                              ConnectionState.waiting;
                          final String resolvedName = profileData != null
                              ? profileData['username']?.toString() ??
                                    profileShare['name'] ??
                                    'Profile'
                              : profileShare['name'] ?? 'Profile';
                          final String resolvedImage = profileData != null
                              ? profileData['profilePicture']?.toString() ?? ''
                              : profileShare['image'] ?? '';

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.person_rounded,
                                    size: 16,
                                    color: Color(0xFF19140B),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Shared a profile',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: isMine
                                            ? const Color(0xFF19140B)
                                            : _lightGold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isMine
                                      ? const Color(
                                          0xFF22190C,
                                        ).withValues(alpha: 0.12)
                                      : const Color(0xFF232A3A),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 16,
                                      backgroundColor: const Color(0xFF161D29),
                                      backgroundImage: resolvedImage.isNotEmpty
                                          ? NetworkImage(
                                              getAbsoluteImageUrl(
                                                resolvedImage,
                                              ),
                                            )
                                          : null,
                                      child: resolvedImage.isEmpty
                                          ? const Icon(
                                              Icons.person_rounded,
                                              color: Colors.white54,
                                              size: 16,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        resolvedName,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: isMine
                                              ? const Color(0xFF19140B)
                                              : _textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isLoading
                                    ? 'Loading profile...'
                                    : 'Tap to view profile',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: isMine
                                      ? const Color(
                                          0xFF22190C,
                                        ).withValues(alpha: 0.82)
                                      : _textSecondary,
                                ),
                              ),
                            ],
                          );
                        },
                      )
                    : Text(
                        content.toString(),
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: isMine
                              ? const Color(0xFF19140B)
                              : _textPrimary,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleMessageTap(dynamic content) async {
    final text = content?.toString() ?? '';
    final profileMatch = RegExp(r'yaarox://user/[^\s]+').firstMatch(text);
    final postMatch = RegExp(
      r'yaarox://post/([0-9a-fA-F]{24})',
    ).firstMatch(text);
    final reelMatch = RegExp(
      r'yaarox://reel/([0-9a-fA-F]{24})',
    ).firstMatch(text);

    if (profileMatch != null) {
      final link = profileMatch.group(0) ?? '';
      final uri = link.isEmpty ? null : Uri.tryParse(link);
      final profileId = uri?.pathSegments.isNotEmpty == true
          ? uri!.pathSegments.last
          : '';
      if (profileId.isEmpty) return;

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfilePage(viewUserId: profileId)),
      );
      return;
    }

    if (postMatch != null) {
      final postId = _sanitizeShareId(postMatch.group(1) ?? '');
      if (postId.isEmpty) return;

      final response = await PostService().getPost(postId);
      if (!mounted) return;
      if (response.success && response.data != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PostDetailPage(post: response.data!),
          ),
        );
      }
      return;
    }

    if (reelMatch != null) {
      final reelId = _sanitizeShareId(reelMatch.group(1) ?? '');
      if (reelId.isEmpty) return;

      final response = await ReelService().getReel(reelId);
      if (!mounted) return;
      if (response.success && response.data != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReelDetailPage(reel: response.data!),
          ),
        );
      }
    }
  }

  void _showDeleteMessageDialog(String messageId) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.70),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _surfaceLight,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  tileColor: _danger.withValues(alpha: 0.08),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _danger.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: _danger,
                    ),
                  ),
                  title: const Text(
                    'Delete Message',
                    style: TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Remove this message from chat',
                    style: TextStyle(color: _textSecondary, fontSize: 11),
                  ),
                  onTap: () {
                    _deleteMessage(messageId);
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ChatInputArea extends StatefulWidget {
  final Function(String) onSend;
  final bool isSending;

  const ChatInputArea({
    super.key,
    required this.onSend,
    this.isSending = false,
  });

  @override
  State<ChatInputArea> createState() => _ChatInputAreaState();
}

class _ChatInputAreaState extends State<ChatInputArea> {
  final TextEditingController _controller = TextEditingController();

  bool _isTyping = false;

  static const Color _background = Color(0xFF07090F);
  static const Color _surface = Color(0xFF11141D);
  static const Color _surfaceLight = Color(0xFF181C27);
  static const Color _luxuryGold = Color(0xFFD9B66F);
  static const Color _lightGold = Color(0xFFF4D99B);
  static const Color _textPrimary = Color(0xFFF7F4EE);
  static const Color _textSecondary = Color(0xFFA9ADBA);
  static const Color _borderColor = Color(0xFF292E3A);

  void _handleSendMessage() {
    String message = _controller.text.trim();

    if (message.isNotEmpty && !widget.isSending) {
      widget.onSend(message);

      _controller.clear();

      setState(() {
        _isTyping = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
        decoration: BoxDecoration(
          color: _background.withValues(alpha: 0.97),
          border: Border(
            top: BorderSide(color: _borderColor.withValues(alpha: 0.74)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
              blurRadius: 20,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _buildInputActionButton(
              icon: Icons.camera_alt_outlined,
              onTap: () {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Camera clicked')));
              },
            ),
            const SizedBox(width: 5),
            _buildInputActionButton(
              icon: Icons.emoji_emotions_outlined,
              onTap: () {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Emoji picker')));
              },
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: 48,
                  maxHeight: 118,
                ),
                decoration: BoxDecoration(
                  color: _surfaceLight,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _isTyping
                        ? _luxuryGold.withValues(alpha: 0.55)
                        : _borderColor,
                  ),
                ),
                child: TextField(
                  controller: _controller,
                  enabled: !widget.isSending,
                  minLines: 1,
                  maxLines: 4,
                  cursorColor: _luxuryGold,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                  onChanged: (text) {
                    setState(() {
                      _isTyping = text.trim().isNotEmpty;
                    });
                  },
                  onSubmitted: (_) {
                    _handleSendMessage();
                  },
                  decoration: const InputDecoration(
                    hintText: 'Type a message...',
                    hintStyle: TextStyle(color: _textSecondary, fontSize: 13),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 13,
                    ),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _isTyping
                  ? _buildSendButton()
                  : _buildInputActionButton(
                      key: const ValueKey('mic'),
                      icon: Icons.mic_none_rounded,
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Voice message logic')),
                        );
                      },
                    ),
            ),
            const SizedBox(width: 5),
            _buildInputActionButton(
              icon: Icons.image_outlined,
              onTap: () {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Image picker')));
              },
            ),
            const SizedBox(width: 5),
            _buildInputActionButton(
              icon: Icons.add_circle_outline_rounded,
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Attachment logic')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputActionButton({
    Key? key,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      key: key,
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.isSending ? null : onTap,
        borderRadius: BorderRadius.circular(15),
        child: Ink(
          width: 40,
          height: 46,
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _borderColor),
          ),
          child: Icon(icon, color: _textSecondary, size: 20),
        ),
      ),
    );
  }

  Widget _buildSendButton() {
    return Material(
      key: const ValueKey('send'),
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.isSending ? null : _handleSendMessage,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          width: 44,
          height: 46,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_luxuryGold, _lightGold],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: _luxuryGold.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: widget.isSending
              ? const Padding(
                  padding: EdgeInsets.all(13),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF19140B),
                  ),
                )
              : const Icon(
                  Icons.send_rounded,
                  color: Color(0xFF19140B),
                  size: 20,
                ),
        ),
      ),
    );
  }
}

class UserProfileDetailPage extends StatelessWidget {
  final String userId;
  final String userName;

  const UserProfileDetailPage({
    super.key,
    required this.userId,
    required this.userName,
  });

  static const Color _background = Color(0xFF07090F);
  static const Color _surface = Color(0xFF11141D);
  static const Color _surfaceLight = Color(0xFF181C27);
  static const Color _luxuryGold = Color(0xFFD9B66F);
  static const Color _lightGold = Color(0xFFF4D99B);
  static const Color _textPrimary = Color(0xFFF7F4EE);
  static const Color _textSecondary = Color(0xFFA9ADBA);
  static const Color _borderColor = Color(0xFF292E3A);
  static const Color _danger = Color(0xFFE56F6F);

  @override
  Widget build(BuildContext context) {
    final List<String> sharedMedia = [
      'assets/sample1.jpg',
      'assets/sample2.jpg',
      'assets/sample3.jpg',
      'assets/sample4.jpg',
    ];

    return Scaffold(
      backgroundColor: _background,
      body: Stack(
        children: [
          const Positioned.fill(child: _ChatLuxuryBackground()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildProfileHeader(context),
                Expanded(
                  child: ScrollConfiguration(
                    behavior: const _NoStretchScrollBehavior(),
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 34),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Column(
                            children: [
                              _buildProfileHero(),
                              const SizedBox(height: 17),
                              _buildProfileActions(),
                              const SizedBox(height: 18),
                              _buildSharedMediaSection(sharedMedia),
                            ],
                          ),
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

  Widget _buildProfileHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: SizedBox(
        height: 56,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  borderRadius: BorderRadius.circular(17),
                  child: Ink(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: _borderColor),
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: _textPrimary,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$userName\'s Profile',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 27,
                  height: 3,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_luxuryGold, _lightGold],
                    ),
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _surfaceLight.withValues(alpha: 0.97),
            _surface.withValues(alpha: 0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _luxuryGold.withValues(alpha: 0.17)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(colors: [_luxuryGold, _lightGold]),
              boxShadow: [
                BoxShadow(
                  color: _luxuryGold.withValues(alpha: 0.22),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: const CircleAvatar(
              radius: 52,
              backgroundColor: _surfaceLight,
              child: Icon(
                Icons.person_rounded,
                size: 52,
                color: _textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            userName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: _luxuryGold.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(color: _luxuryGold.withValues(alpha: 0.16)),
            ),
            child: Text(
              '@$userId',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _luxuryGold,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileActions() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: _borderColor),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              Expanded(
                child: _actionButton(
                  Icons.person_add_alt_1_rounded,
                  'Follow',
                  _luxuryGold,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionButton(Icons.block_rounded, 'Block', _danger),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionButton(
                  Icons.favorite_rounded,
                  'Couple Chat',
                  const Color(0xFFF278A0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionButton(
                  Icons.delete_outline_rounded,
                  'Delete Media',
                  _danger,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSharedMediaSection(List<String> sharedMedia) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _luxuryGold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.photo_library_outlined,
                  color: _luxuryGold,
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shared Media',
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Photos shared in this conversation',
                      style: TextStyle(color: _textSecondary, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sharedMedia.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 9,
              crossAxisSpacing: 9,
            ),
            itemBuilder: (context, index) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  color: _surfaceLight,
                  child: Image.asset(
                    sharedMedia[index],
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        decoration: BoxDecoration(
                          color: _surfaceLight,
                          border: Border.all(color: _borderColor),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.image_not_supported_outlined,
                            color: _textSecondary,
                            size: 25,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _actionButton(IconData icon, String label, Color color) {
    return InkWell(
      onTap: () {
        debugPrint('$label button clicked');
      },
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
        decoration: BoxDecoration(
          color: _background.withValues(alpha: 0.48),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 39,
              height: 39,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatLuxuryBackground extends StatelessWidget {
  const _ChatLuxuryBackground();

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
          bottom: 40,
          left: -145,
          child: Container(
            width: 320,
            height: 320,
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
