import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../Api_services/auth_service.dart';
import '../Api_services/api_config.dart';
import '../Api_services/message_service.dart';
import '../Api_services/post_service.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/user_service.dart';
import '../Main_page/profile_page.dart';
import '../Main_page/home_page.dart';
import '../Main_page/service_page/post_detail_page.dart';
import '../Main_page/reels_feature/reel_detail_page.dart';

class ChatPage extends StatefulWidget {
  final String userName;
  final String otherUserId;
  final String? userImage;
  final bool isVerified;

  const ChatPage({
    super.key,
    required this.userName,
    required this.otherUserId,
    this.userImage,
    this.isVerified = false,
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
  final TextEditingController _chatSearchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearchingChat = false;
  Set<String> deletedMessageIds = {};
  final Map<String, Map<String, dynamic>> _sharedContentCache = {};
  final ScrollController _messageScrollController = ScrollController();
  final Map<String, GlobalKey> _messageKeys = {};
  final Map<String, Timer> _disappearingTimers = {};

  String? _highlightedMessageId;
  Duration? _disappearingDuration;
  String _disappearingLabel = 'Off';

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

  @override
  void dispose() {
    _chatSearchController.dispose();
    _messageScrollController.dispose();
    for (final timer in _disappearingTimers.values) {
      timer.cancel();
    }
    _disappearingTimers.clear();
    super.dispose();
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
        _sortMessagesChronologically();
        isLoading = false;
      });
      _scrollToBottom();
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

  Future<void> _sendMessage(
    String content, {
    String messageType = 'text',
    Map<String, dynamic>? attachment,
    String? postId,
    String? reelId,
  }) async {
    if (content.isEmpty &&
        attachment == null &&
        postId == null &&
        reelId == null) {
      return;
    }

    debugPrint('[chat send] stage 1: send method called $messageType');
    debugPrint(
      '[chat send] stage 2: payload/messageType $messageType | attachment=${attachment != null} | postId=$postId | reelId=$reelId',
    );

    setState(() {
      isSending = true;
    });

    final response = await _messageService.sendMessage(
      receiverId: widget.otherUserId,
      content: content,
      messageType: messageType,
      attachment: attachment,
      postId: postId,
      reelId: reelId,
    );

    if (!mounted) return;

    setState(() {
      isSending = false;
    });

    if (response.success && response.data != null) {
      final newMessage = Map<String, dynamic>.from(response.data!);
      debugPrint(
        '[chat send] stage 7: message added to local state ${newMessage['_id'] ?? 'missing-id'}',
      );
      setState(() {
        messages.add(newMessage);
        _sortMessagesChronologically();
        _conversationChanged = true;
      });
      _scrollToBottom();
      debugPrint(
        '[chat send] stage 8: UI rebuild queued; message count=${messages.length}',
      );
      if (_disappearingDuration != null) {
        _scheduleDisappearingTimer(newMessage, _disappearingDuration!);
      }
    } else if (response.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(response.error!)));
    }
  }

  Future<void> _sendMediaAttachment(File file, String type) async {
    final uploadResponse = await _messageService.uploadChatMedia(
      type: type,
      file: file,
    );

    if (!mounted) return;

    if (!uploadResponse.success || uploadResponse.data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(uploadResponse.error ?? 'Failed to upload media'),
        ),
      );
      return;
    }

    final attachment = <String, dynamic>{
      'type': type,
      'url': uploadResponse.data!['url']?.toString() ?? '',
      'mediaId': uploadResponse.data!['mediaId']?.toString() ?? '',
      'name': uploadResponse.data!['fileName']?.toString() ?? '',
    };

    if (attachment['url']!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Media upload did not return a valid URL.'),
        ),
      );
      return;
    }

    await _sendMessage('', messageType: type, attachment: attachment);
  }

  Future<void> _deleteMessage(String messageId) async {
    final response = await _messageService.deleteMessage(messageId);

    if (!mounted) return;
    if (response.success) {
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

    if (!mounted) return;
    if (response.success) {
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
                    onCameraTap: _openCamera,
                    onGalleryTap: _pickFromGallery,
                    onStickerTap: _pickSticker,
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
                      builder: (context) =>
                          ProfilePage(viewUserId: widget.otherUserId),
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
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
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
                                ),
                                if (widget.isVerified) ...[
                                  const SizedBox(width: 5),
                                  const VerifiedBadge(size: 16),
                                ],
                              ],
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
      _showChatSearchDialog();
    } else if (selected == 'calendar') {
      _showCalendarSync();
    } else if (selected == 'disappear') {
      _showDisappearingMessageDialog();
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

  void _showChatSearchDialog() {
    _chatSearchController.text = '';
    _searchResults = [];
    _isSearchingChat = false;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.70),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 36,
          ),
          child: StatefulBuilder(
            builder: (context, setState) {
              return Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _surfaceLight,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _luxuryGold.withValues(alpha: 0.18),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Search chat',
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _chatSearchController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search messages',
                        hintStyle: const TextStyle(color: Colors.white54),
                        filled: true,
                        fillColor: _surface.withValues(alpha: 0.92),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Colors.white54,
                        ),
                      ),
                      onChanged: (value) async {
                        setState(() {
                          _isSearchingChat = true;
                        });
                        final results = _searchChatMessages(value);
                        setState(() {
                          _searchResults = results;
                          _isSearchingChat = false;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_isSearchingChat)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: CircularProgressIndicator(
                            color: Color(0xFFD9B66F),
                          ),
                        ),
                      )
                    else if (_searchResults.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No matching messages found',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white60),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _searchResults.length,
                          itemBuilder: (context, index) {
                            final message = _searchResults[index];
                            final messageId = message['_id']?.toString() ?? '';
                            final text = message['content']?.toString() ?? '';
                            final createdAt = _formatMessageDate(message);
                            return ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              tileColor: _surface.withValues(alpha: 0.88),
                              title: Text(
                                text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white),
                              ),
                              subtitle: Text(
                                createdAt,
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                              onTap: () {
                                Navigator.pop(context);
                                _scrollToMessage(messageId);
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _showCalendarSync() async {
    final firstDate = DateTime.now().subtract(const Duration(days: 365));
    final lastDate = DateTime.now().add(const Duration(days: 1));
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: _luxuryGold,
              onPrimary: Colors.black,
              surface: _surfaceLight,
              onSurface: _textPrimary,
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(foregroundColor: _luxuryGold),
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedDate == null) return;
    final candidate = _findNearestMessageForDate(selectedDate);
    if (candidate == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No messages found for ${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}',
          ),
        ),
      );
      return;
    }

    _scrollToMessage(candidate['_id']?.toString() ?? '');
  }

  void _showDisappearingMessageDialog() {
    final options = [
      {'label': 'Off', 'duration': null},
      {'label': '6 hours', 'duration': const Duration(hours: 6)},
      {'label': '12 hours', 'duration': const Duration(hours: 12)},
      {'label': '24 hours', 'duration': const Duration(hours: 24)},
      {'label': 'Custom', 'duration': 'custom'},
    ];

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 22),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _surfaceLight,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _luxuryGold.withValues(alpha: 0.16)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Disappearing messages',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ...options.map((option) {
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    tileColor: _surface.withValues(alpha: 0.9),
                    title: Text(
                      option['label'].toString(),
                      style: const TextStyle(color: Colors.white),
                    ),
                    trailing: option['label'] == _disappearingLabel
                        ? const Icon(Icons.check, color: Color(0xFFD9B66F))
                        : null,
                    onTap: () async {
                      Navigator.pop(context);
                      if (option['duration'] == 'custom') {
                        final custom = await _showCustomDurationDialog();
                        if (custom != null) {
                          setState(() {
                            _disappearingDuration = custom;
                            _disappearingLabel = _formatDurationLabel(custom);
                          });
                        }
                        return;
                      }
                      setState(() {
                        _disappearingDuration = option['duration'] as Duration?;
                        _disappearingLabel = option['label'].toString();
                      });
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<Duration?> _showCustomDurationDialog() async {
    final TextEditingController hoursController = TextEditingController();
    final TextEditingController minutesController = TextEditingController();
    Duration? result;

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 22),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surfaceLight,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _luxuryGold.withValues(alpha: 0.16)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Custom duration',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: hoursController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Hours',
                          labelStyle: const TextStyle(color: Colors.white54),
                          filled: true,
                          fillColor: _surface.withValues(alpha: 0.92),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: minutesController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Minutes',
                          labelStyle: const TextStyle(color: Colors.white54),
                          filled: true,
                          fillColor: _surface.withValues(alpha: 0.92),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    final hours =
                        int.tryParse(hoursController.text.trim()) ?? 0;
                    final minutes =
                        int.tryParse(minutesController.text.trim()) ?? 0;
                    if (hours == 0 && minutes == 0) {
                      Navigator.pop(context);
                      return;
                    }
                    result = Duration(hours: hours, minutes: minutes);
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _luxuryGold,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Set duration'),
                ),
              ],
            ),
          ),
        );
      },
    );

    return result;
  }

  String _formatDurationLabel(Duration duration) {
    if (duration.inHours >= 1 && duration.inMinutes % 60 == 0) {
      return '${duration.inHours} hours';
    }
    return '${duration.inHours}h ${duration.inMinutes.remainder(60)}m';
  }

  List<Map<String, dynamic>> _searchChatMessages(String query) {
    if (query.trim().isEmpty) return [];

    final lowerQuery = query.toLowerCase();
    return messages.where((message) {
      final content = message['content']?.toString().toLowerCase() ?? '';
      final createdAtString = _formatMessageDate(message).toLowerCase();
      return content.contains(lowerQuery) ||
          createdAtString.contains(lowerQuery);
    }).toList();
  }

  Map<String, dynamic>? _findNearestMessageForDate(DateTime date) {
    final candidates = messages.where((message) {
      final messageDate = _parseMessageDate(message);
      if (messageDate == null) return false;
      return messageDate.year == date.year &&
          messageDate.month == date.month &&
          messageDate.day == date.day;
    }).toList();

    if (candidates.isEmpty) {
      return null;
    }

    candidates.sort((a, b) {
      final aDate = _parseMessageDate(a)!;
      final bDate = _parseMessageDate(b)!;
      return aDate.compareTo(bDate);
    });

    return candidates.first;
  }

  DateTime? _parseMessageDate(Map<String, dynamic> message) {
    final raw = message['createdAt'];
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw);
    }
    return null;
  }

  void _sortMessagesChronologically() {
    messages.sort((a, b) {
      final aDate = _parseMessageDate(a);
      final bDate = _parseMessageDate(b);
      if (aDate == null || bDate == null) return 0;
      return aDate.compareTo(bDate);
    });
  }

  String _formatMessageDate(Map<String, dynamic> message) {
    final parsed = _parseMessageDate(message);
    if (parsed == null) return 'Unknown date';
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year} ${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildMediaBubble(Map<String, dynamic> mediaContent, bool isMine) {
    final type = mediaContent['type']?.toString().toLowerCase() ?? '';
    final url = getAbsoluteImageUrl(mediaContent['url']?.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (type == 'image')
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: url.isEmpty
                ? _mediaErrorBox('Image unavailable')
                : Image.network(
                    url,
                    width: 220,
                    height: 180,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) =>
                        progress == null ? child : _mediaLoadingBox(),
                    errorBuilder: (context, error, stackTrace) =>
                        _mediaErrorBox('Image failed to load'),
                  ),
          )
        else if (type == 'video')
          Container(
            width: 220,
            height: 180,
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (url.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox.expand(
                      child: _ChatVideoThumbnail(url: url),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
                if (url.isNotEmpty)
                  const Positioned(
                    bottom: 12,
                    child: Text(
                      'Tap to play',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
              ],
            ),
          )
        else
          Text(
            'Unsupported media',
            style: TextStyle(color: _textSecondary, fontSize: 13),
          ),
      ],
    );
  }

  Widget _mediaLoadingBox() {
    return Container(
      width: 220,
      height: 180,
      color: _surface,
      alignment: Alignment.center,
      child: const CircularProgressIndicator(color: _luxuryGold),
    );
  }

  Widget _mediaErrorBox(String label) {
    return Container(
      width: 220,
      height: 180,
      color: _surface,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.broken_image_rounded,
            color: Colors.white54,
            size: 40,
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: Colors.white54)),
        ],
      ),
    );
  }

  void _openImage(String url) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        child: InteractiveViewer(child: Image.network(url)),
      ),
    );
  }

  void _openVideo(String url) {
    showDialog<void>(
      context: context,
      builder: (_) => _ChatVideoViewer(url: url),
    );
  }

  Widget _buildStickerBubble(String stickerName) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        stickerName,
        style: const TextStyle(fontSize: 34, height: 1.0),
      ),
    );
  }

  Future<void> _pickMedia(ImageSource source, String type) async {
    final picker = ImagePicker();
    if (type == 'photo') {
      final file = await picker.pickImage(source: source, imageQuality: 80);
      if (file != null) {
        await _confirmAndSendMedia(File(file.path), 'image');
      }
      return;
    }
    final file = await picker.pickVideo(source: source);
    if (file != null) {
      await _confirmAndSendMedia(File(file.path), 'video');
    }
  }

  Future<void> _confirmAndSendMedia(File file, String type) async {
    final shouldSend = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final isImage = type == 'image';
        return AlertDialog(
          backgroundColor: _surfaceLight,
          title: Text(
            isImage ? 'Image preview' : 'Video preview',
            style: const TextStyle(color: _textPrimary),
          ),
          content: isImage
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.file(file, fit: BoxFit.contain),
                )
              : _ChatVideoPreview(file: file),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Send'),
            ),
          ],
        );
      },
    );

    if (shouldSend == true && mounted) {
      await _sendMediaAttachment(file, type);
    }
  }

  Future<void> _pickSticker() async {
    final sticker = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 22),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _surfaceLight,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _luxuryGold.withValues(alpha: 0.16)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Choose a sticker',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: ['😊', '😂', '😍', '🔥', '👍', '🥳', '💬', '🎉']
                      .map((sticker) {
                        return InkWell(
                          onTap: () {
                            Navigator.pop(context, sticker);
                          },
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: _surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _borderColor.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                sticker,
                                style: const TextStyle(fontSize: 28),
                              ),
                            ),
                          ),
                        );
                      })
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (sticker != null) {
      final stickerId = sticker.codeUnits.join('_');
      await _sendMessage(
        'sticker://$sticker',
        messageType: 'sticker',
        attachment: {
          'type': 'sticker',
          'url': 'sticker://$sticker',
          'mediaId': 'sticker_$stickerId',
          'name': sticker,
        },
      );
    }
  }

  Future<void> _pickFromGallery() async {
    final type = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _surfaceLight,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_rounded, color: Colors.white),
              title: const Text(
                'Choose image',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () => Navigator.pop(sheetContext, 'photo'),
            ),
            ListTile(
              leading: const Icon(
                Icons.video_library_rounded,
                color: Colors.white,
              ),
              title: const Text(
                'Choose video',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () => Navigator.pop(sheetContext, 'video'),
            ),
          ],
        ),
      ),
    );
    if (type != null) {
      await _pickMedia(ImageSource.gallery, type);
    }
  }

  Future<void> _openCamera() async {
    final option = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _surfaceLight,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                ),
                title: const Text(
                  'Take photo',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => Navigator.pop(context, 'photo'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.videocam_rounded,
                  color: Colors.white,
                ),
                title: const Text(
                  'Record video',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => Navigator.pop(context, 'video'),
              ),
            ],
          ),
        );
      },
    );
    if (option == 'photo') {
      await _pickMedia(ImageSource.camera, 'photo');
    } else if (option == 'video') {
      await _pickMedia(ImageSource.camera, 'video');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_messageScrollController.hasClients) return;
      final position = _messageScrollController.position;
      if (position.maxScrollExtent <= 0) return;
      _messageScrollController.animateTo(
        position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _scrollToMessage(String messageId) async {
    if (messageId.isEmpty || !_messageKeys.containsKey(messageId)) {
      return;
    }

    setState(() {
      _highlightedMessageId = messageId;
    });

    final contextToShow = _messageKeys[messageId]?.currentContext;
    if (contextToShow != null) {
      await Scrollable.ensureVisible(
        contextToShow,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
        alignment: 0.3,
      );
    }

    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _highlightedMessageId == messageId) {
        setState(() {
          _highlightedMessageId = null;
        });
      }
    });
  }

  void _scheduleDisappearingTimer(
    Map<String, dynamic> message,
    Duration duration,
  ) {
    final messageId = message['_id']?.toString() ?? '';
    if (messageId.isEmpty) return;
    if (_disappearingTimers.containsKey(messageId)) {
      _disappearingTimers[messageId]?.cancel();
    }

    final timer = Timer(duration, () {
      if (!mounted) return;
      setState(() {
        deletedMessageIds.add(messageId);
      });
      _disappearingTimers.remove(messageId);
      _messageService.deleteMessage(messageId);
    });

    _disappearingTimers[messageId] = timer;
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
        controller: _messageScrollController,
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

          final uniqueMessageKeyId = messageId.isNotEmpty
              ? messageId
              : 'local-$index-${msg['createdAt'] ?? DateTime.now().microsecondsSinceEpoch}';
          final messageKey = _messageKeys.putIfAbsent(
            uniqueMessageKeyId,
            () => GlobalKey(debugLabel: 'message-$uniqueMessageKeyId'),
          );

          return KeyedSubtree(
            key: messageKey,
            child: GestureDetector(
              onTap: () {
                _handleMessageTap(msg);
              },
              onLongPress: isMine
                  ? () {
                      _showDeleteMessageDialog(messageId);
                    }
                  : null,
              child: _buildMessageBubble(
                message: msg,
                senderPic: senderPic,
                isMine: isMine,
                isHighlighted: messageId == _highlightedMessageId,
              ),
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
    final postMatch = RegExp(
      r'yaarox://post/([0-9a-fA-F]{24})',
    ).firstMatch(text);
    if (postMatch != null) {
      final rawId = postMatch.group(1) ?? '';
      final id = _sanitizeShareId(rawId);
      if (id.isNotEmpty) {
        return {'type': 'post', 'id': id};
      }
    }

    final reelMatch = RegExp(
      r'yaarox://reel/([0-9a-fA-F]{24})',
    ).firstMatch(text);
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

  Map<String, dynamic>? _parseMediaContent(String content) {
    if (content.startsWith('image://')) {
      return {'type': 'image', 'url': content.substring('image://'.length)};
    }
    if (content.startsWith('video://')) {
      return {'type': 'video', 'url': content.substring('video://'.length)};
    }
    return null;
  }

  String? _parseSticker(String content) {
    if (content.startsWith('sticker://')) {
      return content.substring('sticker://'.length);
    }
    return null;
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
    required Map<String, dynamic> message,
    required String? senderPic,
    required bool isMine,
    bool isHighlighted = false,
  }) {
    final bool hasSenderPicture = senderPic != null && senderPic.isNotEmpty;
    final content = message['content'] ?? '';
    final messageText = content?.toString() ?? '';
    final attachment = message['attachment'];
    final persistedMedia = attachment is Map
        ? Map<String, dynamic>.from(attachment)
        : null;
    final mediaContent =
        persistedMedia != null &&
            (message['messageType'] == 'image' ||
                message['messageType'] == 'video')
        ? persistedMedia
        : _parseMediaContent(messageText);
    final stickerText = _parseSticker(messageText);
    final shareLink = _parseShareLink(messageText);
    final profileShare = _parseProfileShare(messageText);
    final bool isSticker = stickerText != null;
    final EdgeInsets contentPadding = isSticker
        ? const EdgeInsets.symmetric(vertical: 6)
        : const EdgeInsets.fromLTRB(15, 11, 15, 11);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(right: isMine && isSticker ? 12 : 0),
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
                  padding: contentPadding,
                  decoration: isSticker
                      ? null
                      : BoxDecoration(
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
                              : Border.all(
                                  color: _borderColor.withValues(alpha: 0.88),
                                ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 14,
                              offset: const Offset(0, 7),
                            ),
                          ],
                        ),
                  child: mediaContent != null
                      ? _buildMediaBubble(mediaContent, isMine)
                      : stickerText != null
                      ? _buildStickerBubble(stickerText)
                      : shareLink != null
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
                                      ? _extractPostPreviewImage(sharedData)
                                      : _extractReelPreviewImage(sharedData))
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
                                                  getAbsoluteImageUrl(
                                                    imageValue,
                                                  ),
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
                                ? profileData['profilePicture']?.toString() ??
                                      ''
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
                                        backgroundColor: const Color(
                                          0xFF161D29,
                                        ),
                                        backgroundImage:
                                            resolvedImage.isNotEmpty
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
      ),
    );
  }

  void _handleMessageTap(dynamic messageOrContent) async {
    final message = messageOrContent is Map
        ? Map<String, dynamic>.from(messageOrContent)
        : null;
    final content = message?['content'] ?? messageOrContent;
    final messageType = message?['messageType']?.toString().toLowerCase();
    final rawAttachment = message?['attachment'];
    if (rawAttachment is Map &&
        (messageType == 'image' || messageType == 'video')) {
      final attachment = Map<String, dynamic>.from(rawAttachment);
      final url = getAbsoluteImageUrl(attachment['url']?.toString());
      if (url.isEmpty) return;
      if (messageType == 'image') {
        _openImage(url);
      } else {
        _openVideo(url);
      }
      return;
    }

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

class _ChatVideoPreview extends StatelessWidget {
  final File file;

  const _ChatVideoPreview({required this.file});

  @override
  Widget build(BuildContext context) {
    return _ChatVideoSurface(file: file);
  }
}

class _ChatVideoViewer extends StatelessWidget {
  final String url;

  const _ChatVideoViewer({required this.url});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      child: _ChatVideoSurface(url: url),
    );
  }
}

class _ChatVideoThumbnail extends StatefulWidget {
  final String url;

  const _ChatVideoThumbnail({required this.url});

  @override
  State<_ChatVideoThumbnail> createState() => _ChatVideoThumbnailState();
}

class _ChatVideoThumbnailState extends State<_ChatVideoThumbnail> {
  late final VideoPlayerController _controller;
  late final Future<void> _initialize;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initialize = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialize,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done ||
            snapshot.hasError) {
          return Container(color: const Color(0xFF11141D));
        }
        return SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: _controller.value.size.width,
              height: _controller.value.size.height,
              child: VideoPlayer(_controller),
            ),
          ),
        );
      },
    );
  }
}

class _ChatVideoSurface extends StatefulWidget {
  final File? file;
  final String? url;

  const _ChatVideoSurface({this.file, this.url});

  @override
  State<_ChatVideoSurface> createState() => _ChatVideoSurfaceState();
}

class _ChatVideoSurfaceState extends State<_ChatVideoSurface> {
  late final VideoPlayerController _controller;
  late final Future<void> _initialize;

  @override
  void initState() {
    super.initState();
    _controller = widget.file != null
        ? VideoPlayerController.file(widget.file!)
        : VideoPlayerController.networkUrl(Uri.parse(widget.url!));
    _initialize = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialize,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SizedBox(
            height: 180,
            child: Center(
              child: Text(
                'Video failed to load',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 180,
            child: Center(
              child: CircularProgressIndicator(color: Color(0xFFD9B66F)),
            ),
          );
        }
        return AspectRatio(
          aspectRatio: _controller.value.aspectRatio,
          child: Stack(
            alignment: Alignment.center,
            children: [
              VideoPlayer(_controller),
              IconButton.filled(
                onPressed: () {
                  setState(() {
                    _controller.value.isPlaying
                        ? _controller.pause()
                        : _controller.play();
                  });
                },
                icon: Icon(
                  _controller.value.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ChatInputArea extends StatefulWidget {
  final Function(String) onSend;
  final Future<void> Function()? onCameraTap;
  final Future<void> Function()? onGalleryTap;
  final Future<void> Function()? onStickerTap;
  final bool isSending;

  const ChatInputArea({
    super.key,
    required this.onSend,
    this.onCameraTap,
    this.onGalleryTap,
    this.onStickerTap,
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
              onTap: () async {
                if (widget.onCameraTap != null) {
                  await widget.onCameraTap!();
                }
              },
            ),
            const SizedBox(width: 5),
            _buildInputActionButton(
              icon: Icons.emoji_emotions_outlined,
              onTap: () async {
                if (widget.onStickerTap != null) {
                  await widget.onStickerTap!();
                }
              },
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: 58,
                  maxHeight: 150,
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
                  maxLines: 5,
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
              onTap: () async {
                if (widget.onGalleryTap != null) {
                  await widget.onGalleryTap!();
                }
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
