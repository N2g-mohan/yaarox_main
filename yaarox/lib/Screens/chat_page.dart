import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screen_security/screen_security.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
import 'chat_media_page.dart';
import 'group_info_page.dart';
import 'setting_page.dart';

class ChatPage extends StatefulWidget {
  final String userName;
  final String otherUserId;
  final String? userImage;
  final bool isVerified;
  final bool isDeveloperChat;
  final bool isGroupChat;
  final List<Map<String, dynamic>>? groupFollowers;
  final List<Map<String, dynamic>>? groupFollowing;

  const ChatPage({
    super.key,
    required this.userName,
    required this.otherUserId,
    this.userImage,
    this.isVerified = false,
    this.isDeveloperChat = false,
    this.isGroupChat = false,
    this.groupFollowers,
    this.groupFollowing,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final MessageService _messageService = MessageService();
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final ScreenSecurity _screenSecurity = ScreenSecurity();

  bool isCoupleChatEnabled = false;
  bool isPrivateChatEnabled = false;
  bool isLoading = true;
  bool isSending = false;
  bool _conversationChanged = false;
  bool _remoteSeenStatusEnabled = true;
  bool _isRefreshingConversation = false;
  bool _conversationRefreshQueued = false;
  bool _isUpdatingConversationPrivacy = false;

  String? _currentUserId;
  Map<String, dynamic> _conversationPrivacy = {};
  Map<String, dynamic> _groupData = {};

  List<Map<String, dynamic>> messages = [];
  final TextEditingController _chatSearchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearchingChat = false;
  bool _otherAccountDeactivated = false;
  bool _otherUserIsOnline = false;
  bool _otherUserShowsActiveStatus = true;
  bool _otherUserTyping = false;
  DateTime? _otherUserLastActiveAt;
  Set<String> deletedMessageIds = {};
  final Map<String, Map<String, dynamic>> _sharedContentCache = {};
  final ScrollController _messageScrollController = ScrollController();
  final Map<String, GlobalKey> _messageKeys = {};
  final Map<String, Timer> _disappearingTimers = {};
  Future<void> _pendingMediaSaveQueue = Future<void>.value();
  final AudioRecorder _voiceRecorder = AudioRecorder();
  Timer? _voiceRecordingTimer;
  Stopwatch? _voiceRecordingStopwatch;
  String? _voiceRecordingPath;
  bool _isRecordingVoice = false;
  bool _isTyping = false;
  bool _isStartingVoiceRecording = false;
  Duration _voiceRecordingDuration = Duration.zero;
  String? _groupTypingUser;
  Map<String, dynamic>? _replyToMessage;
  Timer? _groupTypingExpiry;
  Timer? _conversationTypingExpiry;
  Timer? _typingStopTimer;
  DateTime? _lastTypingEventSentAt;

  String? _highlightedMessageId;

  String get _pendingMediaPreferenceKey =>
      'chat_pending_media_${_currentUserId ?? 'unknown'}_${widget.otherUserId}';
  String? get _directConversationId {
    final currentUserId = _currentUserId;
    if (currentUserId == null) return null;
    final participantIds = [currentUserId, widget.otherUserId]..sort();
    return participantIds.join('_');
  }

  @override
  void initState() {
    super.initState();
    MessageService.conversationUpdateRevision.addListener(
      _handleConversationUpdate,
    );
    MessageService.groupTypingEvent.addListener(_handleGroupTypingEvent);
    MessageService.conversationTypingEvent.addListener(
      _handleConversationTypingEvent,
    );
    unawaited(_initializeChat());
  }

  Future<void> _applyChatScreenshotSecurity(bool enabled) async {
    try {
      if (enabled) {
        await _screenSecurity.enable();
      } else {
        await _screenSecurity.disable();
      }
    } catch (_) {
      debugPrint('[chat security] unable to set screenshot protection state');
    }
  }

  @override
  void dispose() {
    MessageService.conversationUpdateRevision.removeListener(
      _handleConversationUpdate,
    );
    MessageService.groupTypingEvent.removeListener(_handleGroupTypingEvent);
    MessageService.conversationTypingEvent.removeListener(
      _handleConversationTypingEvent,
    );
    _groupTypingExpiry?.cancel();
    _conversationTypingExpiry?.cancel();
    _typingStopTimer?.cancel();
    if (_isTyping) {
      unawaited(_sendTypingStatus(false));
    }
    unawaited(_applyChatScreenshotSecurity(false));

    _chatSearchController.dispose();
    _messageScrollController.dispose();
    for (final timer in _disappearingTimers.values) {
      timer.cancel();
    }
    _disappearingTimers.clear();
    _voiceRecordingTimer?.cancel();
    unawaited(_disposeVoiceRecorder());
    super.dispose();
  }

  Future<void> _disposeVoiceRecorder() async {
    try {
      if (_isRecordingVoice) {
        final stoppedPath = await _voiceRecorder.stop();
        await _deletePendingMediaFile(stoppedPath ?? _voiceRecordingPath);
      }
      await _voiceRecorder.dispose();
    } catch (error) {
      debugPrint('[chat audio] unable to clean up recorder: $error');
    }
  }

  Future<void> _toggleVoiceRecording() async {
    if (_isRecordingVoice) {
      await _stopVoiceRecording();
    } else {
      await _startVoiceRecording();
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_otherAccountDeactivated || _isStartingVoiceRecording) return;
    _isStartingVoiceRecording = true;
    String? recordingPath;

    try {
      if (!await _voiceRecorder.hasPermission()) {
        throw StateError(
          'Microphone permission is required to record a voice message.',
        );
      }

      final supportDirectory = await getApplicationSupportDirectory();
      final pendingDirectory = Directory(
        '${supportDirectory.path}${Platform.pathSeparator}pending_chat_media',
      );
      await pendingDirectory.create(recursive: true);
      recordingPath =
          '${pendingDirectory.path}${Platform.pathSeparator}voice_${DateTime.now().microsecondsSinceEpoch}.m4a';

      await _voiceRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: recordingPath,
      );

      if (!mounted) {
        final stoppedPath = await _voiceRecorder.stop();
        await _deletePendingMediaFile(stoppedPath ?? recordingPath);
        return;
      }

      _voiceRecordingPath = recordingPath;
      _voiceRecordingStopwatch = Stopwatch()..start();
      setState(() {
        _isRecordingVoice = true;
        _voiceRecordingDuration = Duration.zero;
      });
      _voiceRecordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _voiceRecordingStopwatch == null) return;
        setState(() {
          _voiceRecordingDuration = _voiceRecordingStopwatch!.elapsed;
        });
      });
    } catch (error) {
      if (recordingPath != null) {
        await _deletePendingMediaFile(recordingPath);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Bad state: ', '')),
          ),
        );
      }
    } finally {
      _isStartingVoiceRecording = false;
    }
  }

  Future<void> _stopVoiceRecording() async {
    if (!_isRecordingVoice) return;
    _voiceRecordingTimer?.cancel();
    _voiceRecordingTimer = null;
    _voiceRecordingStopwatch?.stop();
    final duration = _voiceRecordingStopwatch?.elapsed ?? Duration.zero;
    final expectedPath = _voiceRecordingPath;

    try {
      final stoppedPath = await _voiceRecorder.stop();
      if (mounted) {
        setState(() {
          _isRecordingVoice = false;
          _voiceRecordingDuration = duration;
        });
      } else {
        _isRecordingVoice = false;
      }
      _voiceRecordingPath = null;

      final path = stoppedPath ?? expectedPath;
      if (path == null || duration < const Duration(milliseconds: 500)) {
        await _deletePendingMediaFile(path);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Voice message was too short to send.'),
            ),
          );
        }
        return;
      }

      if (!mounted) {
        await _deletePendingMediaFile(path);
        return;
      }

      final shouldSend = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.darkGoldSurfaceLight,
          surfaceTintColor: Colors.transparent,
          title: const Text(
            'Send voice message?',
            style: TextStyle(
              color: AppColors.darkGoldTextPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Preview the recording before sending it.',
                style: TextStyle(color: AppColors.darkGoldTextSecondary),
              ),
              const SizedBox(height: 12),
              _ChatAudioMessagePlayer(
                file: File(path),
                url: '',
                durationMs: duration.inMilliseconds,
                isMine: false,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Discard'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.send_rounded, size: 17),
              label: const Text('Send'),
            ),
          ],
        ),
      );
      if (!mounted || shouldSend != true) {
        await _deletePendingMediaFile(path);
        return;
      }

      await _sendMediaAttachment(
        File(path),
        'audio',
        durationMs: duration.inMilliseconds,
        localMediaPersisted: true,
      );
    } catch (error) {
      _voiceRecordingPath = null;
      await _deletePendingMediaFile(expectedPath);
      if (mounted) {
        setState(() {
          _isRecordingVoice = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not finish voice recording: '
              '${error.toString().replaceFirst('Bad state: ', '')}',
            ),
          ),
        );
      }
    }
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

    if (widget.isGroupChat) {
      final response = await _messageService.getGroupConversation(
        widget.otherUserId,
      );
      if (!mounted) return;
      final payload = response.data;
      if (response.success && payload != null) {
        final rawMessages = payload['messages'];
        setState(() {
          _groupData = Map<String, dynamic>.from(
            payload['group'] as Map? ?? {},
          );
          messages = rawMessages is List
              ? rawMessages
                    .map((item) => Map<String, dynamic>.from(item as Map))
                    .toList()
              : [];
          isLoading = false;
          _sortMessagesChronologically();
        });
        _scrollToBottom();
        return;
      }
      setState(() => isLoading = false);
      if (response.error != null && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(response.error!)));
      }
      return;
    }

    final response = await _messageService.getConversation(widget.otherUserId);
    if (!mounted) return;
    final pendingMedia = _mergePendingMedia(await _restorePendingMedia());
    if (!mounted) return;

    if (response.success && response.data != null) {
      final bool chatScreenshotProtection =
          (response.metadata?['chatScreenshotProtection'] ?? false) == true;
      final bool chatSeenStatusEnabled =
          (response.metadata?['chatSeenStatus'] ?? true) == true;

      _remoteSeenStatusEnabled = chatSeenStatusEnabled;
      _conversationPrivacy = Map<String, dynamic>.from(
        response.metadata?['conversationPrivacy'] as Map? ?? {},
      );
      await _applyChatScreenshotSecurity(chatScreenshotProtection);
      if (!mounted) return;

      setState(() {
        _applyRemotePresence(response.metadata);
        messages = [
          ...List<Map<String, dynamic>>.from(response.data!),
          ...pendingMedia,
        ];
        _otherAccountDeactivated = response.metadata?['isDeactivated'] == true;
        _sortMessagesChronologically();
        isLoading = false;
      });
      await _markUnreadIncomingMessagesAsRead();
      _scrollToBottom();
      if (_conversationRefreshQueued) {
        unawaited(_refreshConversationMessages());
      }
    } else {
      setState(() {
        messages = pendingMedia;
        isLoading = false;
      });

      if (mounted && response.error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(response.error!)));
      }
    }
  }

  Future<void> _respondToSharedHideRequest(bool approve) async {
    if (_isUpdatingConversationPrivacy) return;
    setState(() => _isUpdatingConversationPrivacy = true);
    if (widget.isGroupChat) return;
    final response = await _messageService.updateConversationPrivacy(
      widget.otherUserId,
      approve ? 'approve_shared_hide' : 'reject_shared_hide',
    );
    if (!mounted) return;

    setState(() {
      _isUpdatingConversationPrivacy = false;
      if (response.success && response.data != null) {
        _conversationPrivacy = response.data!;
        _conversationChanged = true;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          response.success
              ? approve
                    ? 'Chat hidden for both accounts.'
                    : 'Shared hide request declined.'
              : response.error ?? 'Unable to update the hide request.',
        ),
      ),
    );
  }

  Widget _buildConversationPrivacyNotice() {
    final status = _conversationPrivacy['sharedHideRequestStatus']?.toString();
    if (!['pending', 'approved', 'rejected'].contains(status)) {
      return const SizedBox.shrink();
    }

    final canRespond =
        _conversationPrivacy['canRespondToSharedHideRequest'] == true;
    final requestedByMe =
        _conversationPrivacy['sharedHideRequestedBy']?.toString() ==
        _currentUserId;
    final title = status == 'pending'
        ? 'Shared hide request'
        : status == 'approved'
        ? 'Chat hidden for both'
        : 'Shared hide request declined';
    final description = status == 'pending'
        ? canRespond
              ? '${widget.userName} requested to hide this chat for both accounts. Approving hides it from your chat list too; only the requester can restore it.'
              : 'Your request is waiting for ${widget.userName} to approve. The chat is hidden for you while you wait.'
        : status == 'approved'
        ? requestedByMe
              ? 'You requested this shared hide. Restore the chat from Hidden Chats whenever you choose.'
              : 'Only the person who requested the shared hide can restore this chat.'
        : requestedByMe
        ? 'The other person declined. This chat remains hidden only for you.'
        : '${widget.userName} requested a shared hide, but it was declined.';

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.darkGoldSurfaceLight.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.darkGoldGold.withValues(alpha: 0.32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.darkGoldGoldLight,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: const TextStyle(
              color: AppColors.darkGoldTextSecondary,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          if (status == 'pending' && canRespond) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: _isUpdatingConversationPrivacy
                        ? null
                        : () => _respondToSharedHideRequest(false),
                    child: const Text('Decline'),
                  ),
                  FilledButton(
                    onPressed: _isUpdatingConversationPrivacy
                        ? null
                        : () => _respondToSharedHideRequest(true),
                    child: const Text('Approve'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _applyRemotePresence(Map<String, dynamic>? metadata) {
    _otherUserShowsActiveStatus = metadata?['showActiveStatus'] != false;
    _otherUserIsOnline = metadata?['isOnline'] == true;
    final lastActiveAt = metadata?['lastActiveAt'];
    _otherUserLastActiveAt = lastActiveAt is String
        ? DateTime.tryParse(lastActiveAt)
        : lastActiveAt is DateTime
        ? lastActiveAt
        : null;
  }

  String _formatPresenceStatus() {
    if (!_otherUserShowsActiveStatus) return 'Active status hidden';
    if (_otherUserIsOnline) return 'Active now';

    final lastActiveAt = _otherUserLastActiveAt?.toLocal();
    if (lastActiveAt == null) return 'Offline';

    final now = DateTime.now();
    final elapsed = now.difference(lastActiveAt);
    if (elapsed.inMinutes < 1) return 'Last active just now';
    if (elapsed.inHours < 1) {
      return 'Last active ${elapsed.inMinutes}m ago';
    }
    if (DateUtils.isSameDay(now, lastActiveAt)) {
      return 'Last active ${DateFormat('h:mm a').format(lastActiveAt)}';
    }
    if (DateUtils.isSameDay(
      now.subtract(const Duration(days: 1)),
      lastActiveAt,
    )) {
      return 'Last active yesterday, ${DateFormat('h:mm a').format(lastActiveAt)}';
    }
    return 'Last active ${DateFormat('MMM d, h:mm a').format(lastActiveAt)}';
  }

  void _handleGroupTypingEvent() {
    final event = MessageService.groupTypingEvent.value;
    if (!mounted ||
        !widget.isGroupChat ||
        event == null ||
        event['groupId']?.toString() != widget.otherUserId ||
        event['userId']?.toString() == _currentUserId) {
      return;
    }
    _groupTypingExpiry?.cancel();
    setState(() {
      _groupTypingUser = event['isTyping'] == true
          ? event['username']?.toString() ?? 'A group member'
          : null;
    });
    if (_groupTypingUser != null) {
      _groupTypingExpiry = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _groupTypingUser = null);
      });
    }
  }

  void _handleConversationTypingEvent() {
    final event = MessageService.conversationTypingEvent.value;
    if (!mounted ||
        widget.isGroupChat ||
        event == null ||
        event['conversationId']?.toString() != _directConversationId ||
        event['userId']?.toString() == _currentUserId) {
      return;
    }

    _conversationTypingExpiry?.cancel();
    final isTyping = event['isTyping'] == true;
    setState(() => _otherUserTyping = isTyping);
    if (isTyping) {
      _conversationTypingExpiry = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _otherUserTyping = false);
      });
    }
  }

  void _updateTyping(bool isTyping) {
    _typingStopTimer?.cancel();
    if (!isTyping) {
      if (!_isTyping) return;
      _isTyping = false;
      _lastTypingEventSentAt = null;
      unawaited(_sendTypingStatus(false));
      return;
    }

    _isTyping = true;
    final now = DateTime.now();
    if (_lastTypingEventSentAt == null ||
        now.difference(_lastTypingEventSentAt!) >= const Duration(seconds: 2)) {
      _lastTypingEventSentAt = now;
      unawaited(_sendTypingStatus(true));
    }
    _typingStopTimer = Timer(const Duration(seconds: 4), () {
      _updateTyping(false);
    });
  }

  Future<void> _sendTypingStatus(bool isTyping) async {
    final response = widget.isGroupChat
        ? await _messageService.sendGroupTyping(widget.otherUserId, isTyping)
        : await _messageService.sendConversationTyping(
            widget.otherUserId,
            isTyping,
          );
    if (!response.success) {
      debugPrint(
        '[chat typing] unable to update typing state: ${response.error}',
      );
    }
  }

  void _handleConversationUpdate() {
    if (!mounted) return;
    if (isLoading || _currentUserId == null) {
      _conversationRefreshQueued = true;
      return;
    }
    unawaited(_refreshConversationMessages());
  }

  Future<void> _refreshConversationMessages() async {
    if (!mounted || _currentUserId == null) return;
    if (_isRefreshingConversation) {
      _conversationRefreshQueued = true;
      return;
    }

    _isRefreshingConversation = true;
    try {
      do {
        _conversationRefreshQueued = false;
        if (widget.isGroupChat) {
          final response = await _messageService.getGroupConversation(
            widget.otherUserId,
          );
          if (!mounted) return;
          final payload = response.data;
          if (!response.success || payload == null) {
            debugPrint('[group chat] unable to refresh: ${response.error}');
            return;
          }
          final rawMessages = payload['messages'];
          setState(() {
            _groupData = Map<String, dynamic>.from(
              payload['group'] as Map? ?? {},
            );
            messages = rawMessages is List
                ? rawMessages
                      .map((item) => Map<String, dynamic>.from(item as Map))
                      .toList()
                : [];
            _sortMessagesChronologically();
          });
          continue;
        }
        final response = await _messageService.getConversation(
          widget.otherUserId,
        );
        if (!mounted) return;
        if (!response.success || response.data == null) {
          debugPrint(
            '[chat receipts] unable to refresh conversation: ${response.error}',
          );
          return;
        }

        final refreshedMessages = response.data!;
        final refreshedClientMessageIds = refreshedMessages
            .map((message) => message['clientMessageId']?.toString())
            .whereType<String>()
            .toSet();
        final pendingMedia = messages.where((message) {
          if (message['_isLocalPendingMedia'] != true) return false;
          return !refreshedClientMessageIds.contains(
            message['_id']?.toString(),
          );
        });

        setState(() {
          messages = [...refreshedMessages, ...pendingMedia];
          _remoteSeenStatusEnabled =
              (response.metadata?['chatSeenStatus'] ?? true) == true;
          _conversationPrivacy = Map<String, dynamic>.from(
            response.metadata?['conversationPrivacy'] as Map? ?? {},
          );
          _applyRemotePresence(response.metadata);
          _otherAccountDeactivated =
              response.metadata?['isDeactivated'] == true;
          _sortMessagesChronologically();
        });
      } while (_conversationRefreshQueued && mounted);
    } finally {
      _isRefreshingConversation = false;
    }
  }

  Future<List<Map<String, dynamic>>> _restorePendingMedia() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_pendingMediaPreferenceKey);
    if (encoded == null || encoded.isEmpty) return [];

    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! List) {
        throw const FormatException('Pending media queue is not a list');
      }

      return decoded.whereType<Map>().map((item) {
        final message = Map<String, dynamic>.from(item);
        final attachment = message['attachment'];
        if (attachment is Map) {
          final localAttachment = Map<String, dynamic>.from(attachment)
            ..['localStatus'] = 'failed'
            ..['uploadProgress'] = 0.0
            ..['localError'] = 'Upload interrupted. Tap to retry.';
          message['attachment'] = localAttachment;
        }
        message['_isLocalPendingMedia'] = true;
        return message;
      }).toList();
    } on FormatException catch (error) {
      debugPrint('[chat media] invalid saved retry queue: $error');
      await preferences.remove(_pendingMediaPreferenceKey);
      return [];
    }
  }

  List<Map<String, dynamic>> _mergePendingMedia(
    List<Map<String, dynamic>> restoredMedia,
  ) {
    final pendingById = <String, Map<String, dynamic>>{};
    for (final message in [
      ...restoredMedia,
      ...messages.where((message) => message['_isLocalPendingMedia'] == true),
    ]) {
      final id = message['_id']?.toString();
      if (id != null && id.isNotEmpty) {
        pendingById[id] = message;
      }
    }
    return pendingById.values.toList();
  }

  Future<void> _persistPendingMediaMessages() {
    final pendingMessages = messages
        .where((message) => message['_isLocalPendingMedia'] == true)
        .map((message) => Map<String, dynamic>.from(message))
        .toList();
    final save = _pendingMediaSaveQueue.then((_) async {
      final preferences = await SharedPreferences.getInstance();
      if (pendingMessages.isEmpty) {
        await preferences.remove(_pendingMediaPreferenceKey);
      } else {
        final saved = await preferences.setString(
          _pendingMediaPreferenceKey,
          jsonEncode(pendingMessages),
        );
        if (!saved) {
          throw StateError('Unable to save the local media retry queue');
        }
      }
    });
    _pendingMediaSaveQueue = save.catchError((Object error) {
      debugPrint('[chat media] unable to save retry queue: $error');
    });
    return save;
  }

  void _updateLocalPendingMedia(
    String localId, {
    String? status,
    double? progress,
    String? error,
    bool clearError = false,
    Map<String, dynamic>? attachmentUpdates,
  }) {
    if (!mounted) return;
    final index = messages.indexWhere(
      (message) => message['_id']?.toString() == localId,
    );
    if (index < 0) return;

    final message = messages[index];
    final attachment = Map<String, dynamic>.from(message['attachment'] as Map);
    if (status != null) attachment['localStatus'] = status;
    if (progress != null) attachment['uploadProgress'] = progress;
    if (error != null) attachment['localError'] = error;
    if (clearError) attachment.remove('localError');
    if (attachmentUpdates != null) attachment.addAll(attachmentUpdates);

    setState(() {
      messages[index] = {...message, 'attachment': attachment};
    });
  }

  Future<void> _markUnreadIncomingMessagesAsRead() async {
    if (widget.isGroupChat) return;
    if (_currentUserId == null || messages.isEmpty) return;

    for (final message in messages) {
      final sender = message['senderId'];
      final senderId = sender is Map<String, dynamic>
          ? sender['_id']?.toString()
          : sender?.toString();
      final messageId = message['_id']?.toString();
      final bool isIncoming = senderId != null && senderId != _currentUserId;
      final bool isUnread = message['isRead'] != true;

      if (!isIncoming || !isUnread || messageId == null || messageId.isEmpty) {
        continue;
      }

      final response = await _messageService.markAsRead(messageId);
      if (response.success && mounted) {
        message['isRead'] = true;
        message['readAt'] = DateTime.now().toIso8601String();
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
    if (_otherAccountDeactivated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This account is currently deactivated.')),
      );
      return;
    }

    final outgoingContent = widget.isDeveloperChat && messageType == 'text'
        ? '[YaaroX Developer Request]\n${content.trim()}'
        : content;

    if (outgoingContent.isEmpty &&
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

    final response = widget.isGroupChat
        ? await _messageService.sendGroupMessage(
            groupId: widget.otherUserId,
            content: outgoingContent,
            messageType: messageType,
            attachment: attachment,
            postId: postId,
            reelId: reelId,
            replyTo: _replyToMessage?['_id']?.toString(),
          )
        : await _messageService.sendMessage(
            receiverId: widget.otherUserId,
            content: outgoingContent,
            messageType: widget.isDeveloperChat && messageType == 'text'
                ? 'feature_request'
                : messageType,
            attachment: attachment,
            postId: postId,
            reelId: reelId,
          );

    if (!mounted) return;

    setState(() {
      isSending = false;
    });

    if (response.success && response.data != null) {
      final messagePayload = widget.isGroupChat
          ? response.data!['data']
          : response.data;
      if (messagePayload is! Map) return;
      final newMessage = Map<String, dynamic>.from(messagePayload);
      debugPrint(
        '[chat send] stage 7: message added to local state ${newMessage['_id'] ?? 'missing-id'}',
      );
      setState(() {
        messages.add(newMessage);
        _replyToMessage = null;
        _sortMessagesChronologically();
        _conversationChanged = true;
      });
      _scrollToBottom();
      debugPrint(
        '[chat send] stage 8: UI rebuild queued; message count=${messages.length}',
      );
    } else if (response.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(response.error!)));
    }
  }

  Future<void> _sendMediaAttachment(
    File file,
    String type, {
    int? durationMs,
    bool localMediaPersisted = false,
  }) async {
    if (_otherAccountDeactivated) return;

    final replyToId = _replyToMessage?['_id']?.toString();
    final localId = 'local-${DateTime.now().microsecondsSinceEpoch}';
    final fileName = type == 'audio'
        ? 'Voice message'
        : file.uri.pathSegments.isEmpty
        ? 'media'
        : file.uri.pathSegments.last;
    final pendingMessage = <String, dynamic>{
      '_id': localId,
      '_isLocalPendingMedia': true,
      'senderId': {'_id': _currentUserId},
      'receiverId': {'_id': widget.otherUserId},
      'messageType': type,
      'content': '',
      'replyTo': replyToId,
      'createdAt': DateTime.now().toIso8601String(),
      'isRead': false,
      'attachment': <String, dynamic>{
        'type': type,
        'url': '',
        'mediaId': '',
        'name': fileName,
        'localPath': file.path,
        'localMediaPersisted': localMediaPersisted,
        'localStatus': 'uploading',
        'uploadProgress': 0.0,
        if (durationMs != null) 'durationMs': durationMs,
      },
    };

    setState(() {
      messages.add(pendingMessage);
      _sortMessagesChronologically();
    });
    _scrollToBottom();

    try {
      await _persistPendingMediaMessages();
    } catch (error) {
      _updateLocalPendingMedia(
        localId,
        status: 'failed',
        error: 'Could not save this media for retry: $error',
      );
      return;
    }

    await _processPendingMedia(localId);
  }

  Future<void> _retryPendingMedia(String localId) async {
    if (_otherAccountDeactivated) return;
    await _processPendingMedia(localId);
  }

  Future<void> _processPendingMedia(String localId) async {
    final messageIndex = messages.indexWhere(
      (message) => message['_id']?.toString() == localId,
    );
    if (messageIndex < 0) return;

    final currentMessage = messages[messageIndex];
    final initialAttachment = Map<String, dynamic>.from(
      currentMessage['attachment'] as Map,
    );
    final type = initialAttachment['type']?.toString() ?? 'image';
    var mediaUrl = initialAttachment['url']?.toString() ?? '';

    try {
      if (mediaUrl.isEmpty) {
        _updateLocalPendingMedia(
          localId,
          status: 'uploading',
          progress: 0,
          clearError: true,
        );
        await _persistPendingMediaMessages();

        final currentAttachment = Map<String, dynamic>.from(
          _findLocalPendingMedia(localId)!['attachment'] as Map,
        );
        var localFile = File(currentAttachment['localPath']?.toString() ?? '');
        if (currentAttachment['localMediaPersisted'] != true ||
            !await localFile.exists()) {
          localFile = await _savePendingMediaFile(localId, localFile);
        }

        final uploadResponse = await _messageService.uploadChatMedia(
          type: type,
          file: localFile,
          onProgress: (progress) {
            final pending = _findLocalPendingMedia(localId);
            final attachment = pending?['attachment'];
            final previousProgress = attachment is Map
                ? (attachment['uploadProgress'] as num?)?.toDouble() ?? 0
                : 0;
            if ((progress * 100).floor() != (previousProgress * 100).floor()) {
              _updateLocalPendingMedia(localId, progress: progress);
            }
          },
        );

        if (!uploadResponse.success || uploadResponse.data == null) {
          throw StateError(uploadResponse.error ?? 'Failed to upload media');
        }

        mediaUrl = uploadResponse.data!['url']?.toString() ?? '';
        if (mediaUrl.isEmpty) {
          throw StateError('Media upload did not return a valid URL.');
        }

        _updateLocalPendingMedia(
          localId,
          status: 'sending',
          progress: 1,
          clearError: true,
          attachmentUpdates: {
            'url': mediaUrl,
            'mediaId': uploadResponse.data!['mediaId']?.toString() ?? '',
            'name': type == 'audio'
                ? initialAttachment['name']?.toString() ?? 'Voice message'
                : uploadResponse.data!['fileName']?.toString() ??
                      initialAttachment['name']?.toString() ??
                      'media',
          },
        );
      } else {
        _updateLocalPendingMedia(
          localId,
          status: 'sending',
          progress: 1,
          clearError: true,
        );
      }

      await _persistPendingMediaMessages();
      final pending = _findLocalPendingMedia(localId);
      if (pending == null) return;
      final uploadedAttachment = Map<String, dynamic>.from(
        pending['attachment'] as Map,
      );
      final attachment = <String, dynamic>{
        'type': type,
        'url': mediaUrl,
        'mediaId': uploadedAttachment['mediaId']?.toString() ?? '',
        'name': uploadedAttachment['name']?.toString() ?? 'media',
        if (uploadedAttachment['durationMs'] is num)
          'durationMs': uploadedAttachment['durationMs'],
      };
      final response = widget.isGroupChat
          ? await _messageService.sendGroupMessage(
              groupId: widget.otherUserId,
              content: '',
              messageType: type,
              attachment: attachment,
              clientMessageId: localId,
              replyTo: pending['replyTo']?.toString(),
            )
          : await _messageService.sendMessage(
              receiverId: widget.otherUserId,
              content: '',
              messageType: type,
              attachment: attachment,
              clientMessageId: localId,
            );

      if (!mounted) return;
      if (!response.success || response.data == null) {
        throw StateError(response.error ?? 'Failed to send media message');
      }

      final savedFilePath = uploadedAttachment['localPath']?.toString();
      setState(() {
        final index = messages.indexWhere(
          (message) => message['_id']?.toString() == localId,
        );
        if (index >= 0) {
          final messagePayload = widget.isGroupChat
              ? response.data!['data']
              : response.data;
          if (messagePayload is! Map) return;
          messages[index] = Map<String, dynamic>.from(messagePayload);
          if (_replyToMessage?['_id']?.toString() ==
              pending['replyTo']?.toString()) {
            _replyToMessage = null;
          }
          _sortMessagesChronologically();
          _conversationChanged = true;
        }
      });
      await _persistPendingMediaMessages();
      await _deletePendingMediaFile(savedFilePath);
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      _updateLocalPendingMedia(
        localId,
        status: 'failed',
        error: error.toString().replaceFirst('Bad state: ', ''),
      );
      try {
        await _persistPendingMediaMessages();
      } catch (saveError) {
        debugPrint('[chat media] unable to retain failed upload: $saveError');
      }
    }
  }

  Map<String, dynamic>? _findLocalPendingMedia(String localId) {
    for (final message in messages) {
      if (message['_id']?.toString() == localId &&
          message['_isLocalPendingMedia'] == true) {
        return message;
      }
    }
    return null;
  }

  Future<File> _savePendingMediaFile(String localId, File source) async {
    if (!await source.exists()) {
      throw StateError('The selected media file is no longer available.');
    }

    final supportDirectory = await getApplicationSupportDirectory();
    final pendingDirectory = Directory(
      '${supportDirectory.path}${Platform.pathSeparator}pending_chat_media',
    );
    await pendingDirectory.create(recursive: true);

    final fileName = source.uri.pathSegments.isEmpty
        ? 'media'
        : source.uri.pathSegments.last;
    final extensionIndex = fileName.lastIndexOf('.');
    final extension = extensionIndex > 0
        ? fileName.substring(extensionIndex)
        : '';
    final target = File(
      '${pendingDirectory.path}${Platform.pathSeparator}$localId$extension',
    );
    final savedFile = source.absolute.path == target.absolute.path
        ? source
        : await source.copy(target.path);
    _updateLocalPendingMedia(
      localId,
      attachmentUpdates: {
        'localPath': savedFile.path,
        'localMediaPersisted': true,
      },
    );
    await _persistPendingMediaMessages();
    return savedFile;
  }

  Future<void> _deletePendingMediaFile(String? path) async {
    if (path == null || path.isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<bool> _deleteMessage(
    String messageId, {
    bool permanentlyDelete = true,
  }) async {
    final response = permanentlyDelete
        ? widget.isGroupChat
              ? await _messageService.deleteGroupMessage(
                  widget.otherUserId,
                  messageId,
                )
              : await _messageService.deleteMessage(messageId)
        : await _messageService.hideChatMedia(messageId);

    if (!mounted) return false;
    if (response.success) {
      setState(() {
        deletedMessageIds.add(messageId);
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message deleted')));
      return true;
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Failed to delete message')),
      );
      return false;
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
        backgroundColor: AppColors.darkGoldBackground,
        body: Stack(
          children: [
            const Positioned.fill(child: _ChatLuxuryBackground()),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _buildLuxuryChatHeader(),
                  if ((widget.isGroupChat && _groupTypingUser != null) ||
                      (!widget.isGroupChat && _otherUserTyping))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        widget.isGroupChat
                            ? '$_groupTypingUser is typing…'
                            : '${widget.userName} is typing…',
                        style: const TextStyle(
                          color: AppColors.darkGoldTextSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  if (widget.isGroupChat && _replyToMessage != null)
                    _buildReplyBanner(),
                  if (_otherAccountDeactivated)
                    _buildDeactivatedAccountNotice(),
                  _buildConversationPrivacyNotice(),
                  Expanded(
                    child: isLoading
                        ? _buildLoadingState()
                        : messages.isEmpty
                        ? _buildEmptyChatState()
                        : _buildMessageList(),
                  ),
                  if (!_otherAccountDeactivated)
                    ChatInputArea(
                      onSend: (String message) async {
                        await _sendMessage(message);
                      },
                      onCameraTap: _openCamera,
                      onGalleryTap: _pickFromGallery,
                      onStickerTap: _pickSticker,
                      onVoiceTap: _toggleVoiceRecording,
                      onTypingChanged: _updateTyping,
                      isVoiceRecording: _isRecordingVoice,
                      voiceRecordingDuration: _voiceRecordingDuration,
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
    final headerImage = widget.isGroupChat
        ? _groupData['groupImage']?.toString() ?? widget.userImage
        : widget.userImage;
    final bool hasUserImage =
        !_otherAccountDeactivated &&
        headerImage != null &&
        headerImage.isNotEmpty;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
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
                  if (_otherAccountDeactivated) return;
                  if (widget.isGroupChat) {
                    _showGroupInfo();
                    return;
                  }
                  if (widget.isDeveloperChat) {
                    showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        backgroundColor: AppColors.darkGoldSurfaceLight,
                        title: const Text(
                          'YaaroX Developer',
                          style: TextStyle(
                            color: AppColors.darkGoldTextPrimary,
                          ),
                        ),
                        content: const Text(
                          'This is super admin chat profile are not available.',
                          style: TextStyle(
                            color: AppColors.darkGoldTextSecondary,
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text(
                              'OK',
                              style: TextStyle(color: AppColors.darkGoldGold),
                            ),
                          ),
                        ],
                      ),
                    );
                    return;
                  }

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChatMediaPage(
                        userName: widget.userName,
                        userId: widget.otherUserId,
                        userImage: headerImage,
                        currentUserId: _currentUserId ?? '',
                        initialMuted: _conversationPrivacy['isMuted'] == true,
                        messages: List<Map<String, dynamic>>.of(messages),
                        onDeleteMedia: (messageId, permanentlyDelete) =>
                            _deleteMessage(
                              messageId,
                              permanentlyDelete: permanentlyDelete,
                            ),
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
                            colors: [
                              AppColors.darkGoldGold,
                              AppColors.darkGoldGoldLight,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.darkGoldGold.withValues(
                                alpha: 0.20,
                              ),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 21,
                          backgroundColor: AppColors.darkGoldSurfaceLight,
                          child: ClipOval(
                            child: _otherAccountDeactivated
                                ? Image.asset(
                                    'assets/images/deactivate_heartbreak.png',
                                    width: 42,
                                    height: 42,
                                    fit: BoxFit.cover,
                                  )
                                : hasUserImage
                                ? Image.network(
                                    getAbsoluteImageUrl(headerImage),
                                    width: 42,
                                    height: 42,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      debugPrint(
                                        '[chat image] header image unavailable: $error',
                                      );
                                      return const Icon(
                                        Icons.person_rounded,
                                        color: AppColors.darkGoldTextSecondary,
                                        size: 22,
                                      );
                                    },
                                  )
                                : const Icon(
                                    Icons.person_rounded,
                                    color: AppColors.darkGoldTextSecondary,
                                    size: 22,
                                  ),
                          ),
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
                                    _otherAccountDeactivated
                                        ? 'Deactivated Account'
                                        : widget.isGroupChat
                                        ? _groupData['groupName']?.toString() ??
                                              widget.userName
                                        : widget.userName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.darkGoldTextPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                ),
                                if (widget.isVerified &&
                                    !_otherAccountDeactivated) ...[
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
                                  decoration: BoxDecoration(
                                    color: _otherAccountDeactivated
                                        ? Colors.white38
                                        : widget.isGroupChat ||
                                              (_otherUserIsOnline &&
                                                  _otherUserShowsActiveStatus)
                                        ? AppColors.chatAccentGreen
                                        : Colors.red,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _otherAccountDeactivated
                                        ? 'Account deactivated'
                                        : widget.isGroupChat
                                        ? '${(_groupData['groupMembers'] as List?)?.length ?? 0} members'
                                        : isPrivateChatEnabled
                                        ? 'Private conversation'
                                        : _formatPresenceStatus(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.darkGoldTextSecondary
                                          .withValues(alpha: 0.80),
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
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!widget.isGroupChat) ...[
            _buildHeaderIconButton(icon: Icons.videocam_rounded, onTap: () {}),
            const SizedBox(width: 5),
            _buildHeaderIconButton(icon: Icons.call_rounded, onTap: () {}),
            const SizedBox(width: 5),
          ],
          _buildHeaderIconButton(
            icon: Icons.more_vert_rounded,
            onTap: _showChatOptions,
          ),
        ],
      ),
    );
  }

  Future<void> _refreshGroupData() async {
    final response = await _messageService.getGroupConversation(
      widget.otherUserId,
    );
    if (!mounted || !response.success || response.data == null) return;
    final payload = response.data!;
    final rawMessages = payload['messages'];
    setState(() {
      _groupData = Map<String, dynamic>.from(payload['group'] as Map? ?? {});
      messages = rawMessages is List
          ? rawMessages
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList()
          : [];
      _sortMessagesChronologically();
    });
  }

  Widget _groupConnectionTab({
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

  Future<void> _addGroupMember({bool sendInvitation = false}) async {
    final storedUserId = _currentUserId;
    final currentUserId = storedUserId == null || storedUserId.isEmpty
        ? await _authService.getUserId()
        : storedUserId;
    if (!mounted) return;
    List<Map<String, dynamic>> followers = [...?widget.groupFollowers];
    List<Map<String, dynamic>> following = [...?widget.groupFollowing];
    List<Map<String, dynamic>> searchResults = [];
    bool searching = false;
    bool loadingConnections =
        currentUserId != null && (followers.isEmpty || following.isEmpty);
    bool connectionsLoadStarted = false;
    String activeList = 'Following';
    String searchQuery = '';
    String? listError;
    String? searchError;
    String? addingUserId;
    Timer? searchDebounce;
    var searchRequestVersion = 0;
    var dialogIsClosing = false;

    void stopPendingSearch() {
      dialogIsClosing = true;
      searchDebounce?.cancel();
      searchRequestVersion++;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> loadConnections() async {
            if (currentUserId == null) {
              setDialogState(() {
                loadingConnections = false;
                listError = 'Sign in again to select your connections.';
              });
              return;
            }
            try {
              final responses = await Future.wait([
                _userService.getFollowing(currentUserId),
                _userService.getFollowers(currentUserId),
              ]);
              if (!dialogContext.mounted || dialogIsClosing) return;
              setDialogState(() {
                if (responses[0].success) {
                  following = responses[0].data ?? [];
                }
                if (responses[1].success) {
                  followers = responses[1].data ?? [];
                }
                loadingConnections = false;
                final errors = [
                  if (!responses[0].success)
                    responses[0].error ?? 'Could not load following.',
                  if (!responses[1].success)
                    responses[1].error ?? 'Could not load followers.',
                ];
                listError = errors.isEmpty ? null : errors.join('\n');
              });
            } catch (error) {
              if (!dialogContext.mounted || dialogIsClosing) return;
              setDialogState(() {
                loadingConnections = false;
                listError = 'Could not load your followers and following.';
              });
              debugPrint('Failed to load group member connections: $error');
            }
          }

          if (!connectionsLoadStarted) {
            connectionsLoadStarted = true;
            unawaited(loadConnections());
          }

          Future<void> searchUsers(String query) async {
            searchDebounce?.cancel();
            final requestVersion = ++searchRequestVersion;
            final normalizedQuery = query.trim();
            if (normalizedQuery.length < 2) {
              setDialogState(() {
                searching = false;
                searchResults = [];
                searchError = null;
              });
              return;
            }
            setDialogState(() {
              searching = true;
              searchError = null;
            });
            searchDebounce = Timer(const Duration(milliseconds: 300), () async {
              if (!dialogContext.mounted ||
                  dialogIsClosing ||
                  requestVersion != searchRequestVersion) {
                return;
              }
              final response = await _userService.searchUsers(normalizedQuery);
              if (!dialogContext.mounted ||
                  dialogIsClosing ||
                  requestVersion != searchRequestVersion) {
                return;
              }
              setDialogState(() {
                searching = false;
                searchResults = response.success ? response.data ?? [] : [];
                searchError = response.success ? null : response.error;
              });
            });
          }

          Future<void> selectMember(Map<String, dynamic> user) async {
            final id =
                user['_id']?.toString() ??
                user['id']?.toString() ??
                user['userId']?.toString() ??
                '';
            if (id.isEmpty || addingUserId != null) return;
            setDialogState(() => addingUserId = id);
            final response = sendInvitation
                ? await _messageService.inviteGroupMember(
                    widget.otherUserId,
                    id,
                  )
                : await _messageService.addGroupMember(widget.otherUserId, id);
            if (!dialogContext.mounted || dialogIsClosing) return;
            if (!response.success) {
              setDialogState(() => addingUserId = null);
              ScaffoldMessenger.of(dialogContext).showSnackBar(
                SnackBar(
                  content: Text(response.error ?? 'Unable to add this member'),
                ),
              );
              return;
            }
            Navigator.pop(dialogContext);
            await _refreshGroupData();
          }

          final query = searchQuery.trim();
          final visibleError = query.length >= 2
              ? searchError
              : query.isEmpty
              ? listError
              : null;
          final candidates = query.isEmpty
              ? activeList == 'Followers'
                    ? followers
                    : following
              : searchResults;
          final existingMemberIds = (_groupData['groupMembers'] is List)
              ? (_groupData['groupMembers'] as List).whereType<Map>().map((
                  member,
                ) {
                  final user = member['userId'];
                  return user is Map
                      ? user['_id']?.toString() ??
                            user['id']?.toString() ??
                            user['userId']?.toString() ??
                            ''
                      : user?.toString() ?? '';
                }).toSet()
              : <String>{};
          final visibleCandidates = candidates.where((user) {
            final id =
                user['_id']?.toString() ??
                user['id']?.toString() ??
                user['userId']?.toString() ??
                '';
            return id.isNotEmpty && id != currentUserId;
          }).toList();

          return PopScope<void>(
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) stopPendingSearch();
            },
            child: Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 24,
              ),
              child: Container(
                width: 480,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.82,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.socialSurfaceSoft,
                      AppColors.socialSurface,
                    ],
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(19, 17, 12, 14),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppColors.socialGold.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              sendInvitation
                                  ? Icons.mark_email_unread_rounded
                                  : Icons.person_add_alt_1_rounded,
                              color: AppColors.socialGold,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sendInvitation
                                      ? 'Invite to group'
                                      : 'Add people',
                                  style: const TextStyle(
                                    color: AppColors.socialTextPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                const Text(
                                  'Choose from your connections or search',
                                  style: TextStyle(
                                    color: AppColors.socialTextSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: addingUserId == null
                                ? () => Navigator.pop(dialogContext)
                                : null,
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.socialTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.socialBorder),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                      child: TextField(
                        onChanged: (value) {
                          searchQuery = value;
                          unawaited(searchUsers(value));
                        },
                        style: const TextStyle(
                          color: AppColors.socialTextPrimary,
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Find members by name',
                          hintStyle: const TextStyle(
                            color: AppColors.socialTextSecondary,
                          ),
                          prefixIcon: const Icon(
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
                              : null,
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
                    ),
                    if (query.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                        child: Row(
                          children: [
                            _groupConnectionTab(
                              label: 'Following',
                              count: following.length,
                              active: activeList == 'Following',
                              onTap: () => setDialogState(
                                () => activeList = 'Following',
                              ),
                            ),
                            const SizedBox(width: 8),
                            _groupConnectionTab(
                              label: 'Followers',
                              count: followers.length,
                              active: activeList == 'Followers',
                              onTap: () => setDialogState(
                                () => activeList = 'Followers',
                              ),
                            ),
                          ],
                        ),
                      ),
                    Flexible(
                      child: loadingConnections && query.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: CircularProgressIndicator(
                                  color: AppColors.socialGold,
                                ),
                              ),
                            )
                          : visibleCandidates.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  query.isNotEmpty && query.length < 2
                                      ? 'Enter at least 2 characters to search.'
                                      : query.length >= 2
                                      ? searching
                                            ? 'Searching members…'
                                            : 'No matching members found.'
                                      : 'No available ${activeList.toLowerCase()} to show.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.socialTextSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                              itemCount: visibleCandidates.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (context, index) {
                                final user = visibleCandidates[index];
                                final id =
                                    user['_id']?.toString() ??
                                    user['id']?.toString() ??
                                    user['userId']?.toString() ??
                                    '';
                                final image = user['profilePicture']
                                    ?.toString();
                                final isAdding = addingUserId == id;
                                final isAlreadyMember = existingMemberIds
                                    .contains(id);
                                return Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.socialSurfaceSoft,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.socialBorder,
                                    ),
                                  ),
                                  child: ListTile(
                                    dense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 1,
                                    ),
                                    leading: CircleAvatar(
                                      radius: 21,
                                      backgroundColor: AppColors.socialSurface,
                                      backgroundImage:
                                          image != null && image.isNotEmpty
                                          ? NetworkImage(
                                              getAbsoluteImageUrl(image),
                                            )
                                          : null,
                                      child: image == null || image.isEmpty
                                          ? const Icon(
                                              Icons.person_outline_rounded,
                                              color:
                                                  AppColors.socialTextSecondary,
                                            )
                                          : null,
                                    ),
                                    title: Text(
                                      user['username']?.toString() ?? 'Member',
                                      style: const TextStyle(
                                        color: AppColors.socialTextPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      user['fullName']?.toString() ?? '',
                                      style: const TextStyle(
                                        color: AppColors.socialTextSecondary,
                                        fontSize: 10,
                                      ),
                                    ),
                                    trailing: isAdding
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.socialGold,
                                            ),
                                          )
                                        : isAlreadyMember
                                        ? const Text(
                                            'In group',
                                            style: TextStyle(
                                              color:
                                                  AppColors.socialTextSecondary,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          )
                                        : Icon(
                                            sendInvitation
                                                ? Icons.send_rounded
                                                : Icons.add_circle_outline,
                                            color: AppColors.socialGold,
                                            size: 20,
                                          ),
                                    onTap:
                                        addingUserId != null || isAlreadyMember
                                        ? null
                                        : () => selectMember(user),
                                  ),
                                );
                              },
                            ),
                    ),
                    if (visibleError != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                        child: Text(
                          visibleError,
                          style: const TextStyle(
                            color: Colors.orangeAccent,
                            fontSize: 11,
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
    stopPendingSearch();
  }

  Future<void> _showGroupInfo() async {
    if (!widget.isGroupChat) return;
    await _refreshGroupData();
    if (!mounted) return;

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GroupInfoPage(
          groupId: widget.otherUserId,
          groupName: widget.userName,
          initialGroup: _groupData,
          messages: messages,
          currentUserId: _currentUserId,
          onAddMembers: (sendInvitation) =>
              _addGroupMember(sendInvitation: sendInvitation),
          onMemberAction: _handleGroupMemberAction,
          onOpenProfile: (userId) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfilePage(viewUserId: userId),
              ),
            );
          },
          onMessageMember: (member) {
            final user = member['userId'];
            final userData = user is Map
                ? Map<String, dynamic>.from(user)
                : <String, dynamic>{};
            final memberId =
                userData['_id']?.toString() ?? user?.toString() ?? '';
            if (memberId.isEmpty || memberId == _currentUserId) return;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatPage(
                  userName: userData['username']?.toString() ?? 'Member',
                  otherUserId: memberId,
                  userImage: userData['profilePicture']?.toString(),
                ),
              ),
            );
          },
          onOpenMedia: (message) {
            final type = message['messageType']?.toString().toLowerCase();
            if (type == 'image' || type == 'video') {
              _handleMessageTap(message);
            } else {
              final messageId = message['_id']?.toString() ?? '';
              if (messageId.isNotEmpty) unawaited(_scrollToMessage(messageId));
            }
          },
        ),
      ),
    );
    if (mounted) await _refreshGroupData();
  }

  Future<void> _handleGroupMemberAction(
    Map<String, dynamic> member,
    String action,
  ) async {
    final user = member['userId'];
    final memberId = user is Map
        ? user['_id']?.toString() ?? ''
        : user?.toString() ?? '';
    if (memberId.isEmpty) return;
    final result = action == 'remove'
        ? await _messageService.removeGroupMember(widget.otherUserId, memberId)
        : await _messageService.setGroupMemberRole(
            widget.otherUserId,
            memberId,
            action,
          );
    if (!mounted) return;
    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Unable to update member.')),
      );
      return;
    }
    await _refreshGroupData();
  }

  Widget _buildDeactivatedAccountNotice() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.darkGoldSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.darkGoldBorder),
      ),
      child: const Text(
        'This account is currently deactivated. You can still view your existing conversation, but new messages are unavailable.',
        style: TextStyle(color: AppColors.darkGoldTextSecondary, height: 1.4),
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
            color: AppColors.darkGoldBackground.withValues(alpha: 0.46),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: AppColors.darkGoldBorder.withValues(alpha: 0.86),
            ),
          ),
          child: Icon(icon, color: AppColors.darkGoldTextPrimary, size: 19),
        ),
      ),
    );
  }

  Future<void> _showChatOptions() async {
    if (widget.isGroupChat) {
      await _showGroupOptions();
      return;
    }
    final selected = await showMenu<String>(
      context: context,
      color: AppColors.darkGoldSurfaceLight,
      elevation: 18,
      position: const RelativeRect.fromLTRB(1000, 80, 10, 0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppColors.darkGoldGold.withValues(alpha: 0.16)),
      ),
      items: [
        PopupMenuItem<String>(
          value: 'couple',
          child: _buildMenuItem(
            icon: Icons.favorite_rounded,
            iconColor: AppColors.darkGoldPink,
            title: isCoupleChatEnabled
                ? 'Disable Couple Chat'
                : 'Enable Couple Chat',
          ),
        ),
        PopupMenuItem<String>(
          value: 'clear',
          child: _buildMenuItem(
            icon: Icons.delete_sweep_outlined,
            iconColor: AppColors.darkGoldDanger,
            title: 'Clear Chat',
          ),
        ),
        PopupMenuItem<String>(
          value: 'search',
          child: _buildMenuItem(
            icon: Icons.search_rounded,
            iconColor: AppColors.darkGoldGold,
            title: 'Chat Search',
          ),
        ),
        PopupMenuItem<String>(
          value: 'calendar',
          child: _buildMenuItem(
            icon: Icons.calendar_month_outlined,
            iconColor: AppColors.chatIconBlue,
            title: 'Calendar Sync',
          ),
        ),
        PopupMenuItem<String>(
          value: 'private',
          child: _buildMenuItem(
            icon: Icons.lock_outline_rounded,
            iconColor: AppColors.darkGoldTextSecondary,
            title: isPrivateChatEnabled
                ? 'Disable Private Chat'
                : 'Enable Private Chat',
          ),
        ),
        PopupMenuItem<String>(
          value: 'chat_control',
          child: _buildMenuItem(
            icon: Icons.settings_rounded,
            iconColor: AppColors.darkGoldGold,
            title: 'Chat Control',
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
    } else if (selected == 'private') {
      setState(() {
        isPrivateChatEnabled = !isPrivateChatEnabled;
      });
    } else if (selected == 'chat_control') {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              SettingsPage(openChatSettings: true),
          transitionDuration: const Duration(milliseconds: 520),
          reverseTransitionDuration: const Duration(milliseconds: 380),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final fadeTween = Tween<double>(
              begin: 0.0,
              end: 1.0,
            ).chain(CurveTween(curve: Curves.easeOutCubic));
            final slideTween = Tween<Offset>(
              begin: const Offset(0.92, 0.0),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOutCubic));

            return FadeTransition(
              opacity: animation.drive(fadeTween),
              child: SlideTransition(
                position: animation.drive(slideTween),
                child: child,
              ),
            );
          },
        ),
      );
    }
  }

  Future<void> _showGroupOptions() async {
    await _refreshGroupData();
    if (!mounted) return;
    final members = _groupData['groupMembers'] is List
        ? (_groupData['groupMembers'] as List).whereType<Map>().toList()
        : <Map>[];
    var currentRole = 'member';
    for (final member in members) {
      final user = member['userId'];
      final id = user is Map ? user['_id']?.toString() : user?.toString();
      if (id == _currentUserId) {
        currentRole = member['role']?.toString() ?? 'member';
        break;
      }
    }
    final isMainAdmin = currentRole == 'main_admin';
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.darkGoldSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.78,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.darkGoldBorder,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'GROUP ACTIONS',
                      style: TextStyle(
                        color: AppColors.darkGoldGold,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ),
                _groupOptionTile(
                  sheetContext,
                  'search',
                  Icons.search,
                  'Search in Group',
                ),
                _groupOptionTile(
                  sheetContext,
                  'mute',
                  Icons.notifications_off_outlined,
                  'Mute Notifications · 8 hours',
                ),
                _groupOptionTile(
                  sheetContext,
                  'pinned',
                  Icons.push_pin_outlined,
                  'Pinned Messages',
                ),
                _groupOptionTile(
                  sheetContext,
                  'report',
                  Icons.flag_outlined,
                  'Report Group',
                ),
                _groupOptionTile(
                  sheetContext,
                  'block',
                  Icons.block_outlined,
                  'Block Group',
                  destructive: true,
                ),
                if (isMainAdmin)
                  _groupOptionTile(
                    sheetContext,
                    'transfer',
                    Icons.swap_horiz_rounded,
                    'Transfer Ownership',
                  ),
                _groupOptionTile(
                  sheetContext,
                  'leave',
                  Icons.logout_rounded,
                  'Leave Group',
                  destructive: true,
                ),
                if (isMainAdmin)
                  _groupOptionTile(
                    sheetContext,
                    'delete',
                    Icons.delete_outline_rounded,
                    'Delete Group',
                    destructive: true,
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == 'search') {
      _showChatSearchDialog();
    } else if (action == 'mute') {
      final result = await _messageService.muteGroup(widget.otherUserId, 8);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.success
                  ? 'Group notifications muted for 8 hours.'
                  : result.error ?? 'Unable to mute this group.',
            ),
          ),
        );
      }
    } else if (action == 'pinned') {
      await _showPinnedGroupMessages();
    } else if (action == 'report') {
      await _reportGroup();
    } else if (action == 'transfer') {
      await _transferGroupOwnership(members);
    } else if (action == 'leave' || action == 'block' || action == 'delete') {
      final labels = {
        'leave': ('Leave group?', 'You will no longer receive group messages.'),
        'block': (
          'Block group?',
          'You will leave this group and cannot be added or rejoin by link.',
        ),
        'delete': (
          'Delete group?',
          'This permanently deletes the group and its messages for everyone.',
        ),
      };
      final (title, message) = labels[action]!;
      final confirmed = await _confirmGroupAction(title, message);
      if (!mounted || !confirmed) return;
      final result = action == 'delete'
          ? await _messageService.deleteGroup(widget.otherUserId)
          : action == 'block'
          ? await _messageService.blockGroup(widget.otherUserId)
          : await _messageService.leaveGroup(widget.otherUserId);
      if (!mounted) return;
      if (!result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Unable to complete action.')),
        );
        return;
      }
      Navigator.pop(context, true);
    }
  }

  Widget _groupOptionTile(
    BuildContext sheetContext,
    String value,
    IconData icon,
    String title, {
    bool destructive = false,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: destructive ? AppColors.darkGoldDanger : AppColors.darkGoldGold,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: destructive
              ? AppColors.darkGoldDanger
              : AppColors.darkGoldTextPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      onTap: () => Navigator.pop(sheetContext, value),
    );
  }

  Future<bool> _confirmGroupAction(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.darkGoldSurfaceLight,
            title: Text(
              title,
              style: const TextStyle(color: AppColors.darkGoldTextPrimary),
            ),
            content: Text(
              message,
              style: const TextStyle(color: AppColors.darkGoldTextSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Continue'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _reportGroup() async {
    const reasons = [
      'Spam',
      'Harassment or hate',
      'Inappropriate content',
      'Other',
    ];
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: AppColors.darkGoldSurfaceLight,
        title: const Text(
          'Why are you reporting this group?',
          style: TextStyle(color: AppColors.darkGoldTextPrimary),
        ),
        children: reasons
            .map(
              (item) => SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, item),
                child: Text(
                  item,
                  style: const TextStyle(
                    color: AppColors.darkGoldTextSecondary,
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
    if (!mounted || reason == null) return;
    final result = await _messageService.reportGroup(
      widget.otherUserId,
      reason: reason,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? 'Report submitted for review.'
              : result.error ?? 'Unable to report this group.',
        ),
      ),
    );
  }

  Future<void> _transferGroupOwnership(List<Map> members) async {
    final selectedId = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: AppColors.darkGoldSurfaceLight,
        title: const Text(
          'Transfer group ownership',
          style: TextStyle(color: AppColors.darkGoldTextPrimary),
        ),
        children: members.where((member) => member['role'] != 'main_admin').map(
          (member) {
            final user = member['userId'];
            final id = user is Map
                ? user['_id']?.toString() ?? ''
                : user?.toString() ?? '';
            final username = user is Map
                ? user['username']?.toString() ?? 'Member'
                : 'Member';
            return SimpleDialogOption(
              onPressed: id.isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, id),
              child: Text(
                '@$username',
                style: const TextStyle(color: AppColors.darkGoldTextPrimary),
              ),
            );
          },
        ).toList(),
      ),
    );
    if (!mounted || selectedId == null) return;
    final result = await _messageService.transferGroupOwnership(
      widget.otherUserId,
      selectedId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? 'Group ownership transferred.'
              : result.error ?? 'Unable to transfer ownership.',
        ),
      ),
    );
    if (result.success) await _refreshGroupData();
  }

  Future<void> _showPinnedGroupMessages() async {
    final response = await _messageService.getGroupConversation(
      widget.otherUserId,
    );
    if (!mounted) return;
    if (!response.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response.error ?? 'Unable to load pinned messages.'),
        ),
      );
      return;
    }
    final rawPinned = response.data?['pinnedMessages'];
    final pinned = rawPinned is List
        ? rawPinned
              .whereType<Map>()
              .map((message) => Map<String, dynamic>.from(message))
              .toList()
        : <Map<String, dynamic>>[];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.darkGoldSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.62,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'Pinned messages',
                  style: TextStyle(
                    color: AppColors.darkGoldTextPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: pinned.isEmpty
                    ? const Center(
                        child: Text(
                          'There are no pinned messages yet.',
                          style: TextStyle(
                            color: AppColors.darkGoldTextSecondary,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: pinned.length,
                        itemBuilder: (context, index) {
                          final message = pinned[index];
                          final sender = message['senderId'];
                          final name = sender is Map
                              ? sender['username']?.toString() ?? 'Member'
                              : 'Member';
                          final content =
                              message['content']
                                      ?.toString()
                                      .trim()
                                      .isNotEmpty ==
                                  true
                              ? message['content'].toString()
                              : (message['messageType']?.toString() ??
                                    'Message');
                          return ListTile(
                            leading: const Icon(
                              Icons.push_pin_rounded,
                              color: AppColors.darkGoldGold,
                            ),
                            title: Text(
                              '@$name',
                              style: const TextStyle(
                                color: AppColors.darkGoldTextPrimary,
                              ),
                            ),
                            subtitle: Text(
                              content,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.darkGoldTextSecondary,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              final id = message['_id']?.toString() ?? '';
                              if (id.isNotEmpty)
                                unawaited(_scrollToMessage(id));
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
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
              color: AppColors.darkGoldTextPrimary,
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
              color: AppColors.darkGoldSurfaceLight,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: AppColors.darkGoldDanger.withValues(alpha: 0.18),
              ),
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
                    color: AppColors.darkGoldDanger.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.delete_sweep_outlined,
                    color: AppColors.darkGoldDanger,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Clear Chat?',
                  style: TextStyle(
                    color: AppColors.darkGoldTextPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'Are you sure you want to delete all messages in this chat?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.darkGoldTextSecondary,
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
                          foregroundColor: AppColors.darkGoldTextPrimary,
                          side: const BorderSide(
                            color: AppColors.darkGoldBorder,
                          ),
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
                          backgroundColor: AppColors.darkGoldDanger,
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
                  color: AppColors.darkGoldSurfaceLight,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: AppColors.darkGoldGold.withValues(alpha: 0.18),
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
                              color: AppColors.darkGoldTextPrimary,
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
                        fillColor: AppColors.darkGoldSurface.withValues(
                          alpha: 0.92,
                        ),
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
                            color: AppColors.darkGoldGold,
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
                              tileColor: AppColors.darkGoldSurface.withValues(
                                alpha: 0.88,
                              ),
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
              primary: AppColors.darkGoldGold,
              onPrimary: Colors.black,
              surface: AppColors.darkGoldSurfaceLight,
              onSurface: AppColors.darkGoldTextPrimary,
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.darkGoldGold,
              ),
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
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw)?.toLocal();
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
    return DateFormat('d MMM yyyy, h:mm a').format(parsed);
  }

  String _formatMessageTime(Map<String, dynamic> message) {
    final parsed = _parseMessageDate(message);
    return parsed == null ? '' : DateFormat('h:mm a').format(parsed);
  }

  Widget _buildDateSeparator(DateTime date) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.darkGoldSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.darkGoldBorder.withValues(alpha: 0.8),
            ),
          ),
          child: Text(
            DateFormat('EEEE, d MMMM yyyy').format(date),
            style: const TextStyle(
              color: AppColors.darkGoldTextSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  bool _isSameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  Widget _buildMediaBubble(
    Map<String, dynamic> mediaContent, {
    required VoidCallback onRetry,
    required bool isMine,
  }) {
    final type = mediaContent['type']?.toString().toLowerCase() ?? '';
    final url = getAbsoluteImageUrl(mediaContent['url']?.toString());
    final localPath = mediaContent['localPath']?.toString() ?? '';
    final localFile = localPath.isEmpty ? null : File(localPath);
    final status = mediaContent['localStatus']?.toString();
    final progress =
        ((mediaContent['uploadProgress'] as num?)?.toDouble() ?? 0.0)
            .clamp(0.0, 1.0)
            .toDouble();
    final error = mediaContent['localError']?.toString() ?? '';

    final isAudio = type == 'audio';
    final mediaHeight = isAudio ? 76.0 : 180.0;
    final Widget preview;
    if (isAudio) {
      preview = _ChatAudioMessagePlayer(
        file: localFile,
        url: url,
        durationMs: (mediaContent['durationMs'] as num?)?.toInt(),
        isMine: isMine,
      );
    } else if (type == 'image') {
      preview = localFile != null
          ? Image.file(
              localFile,
              width: 220,
              height: 180,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  _mediaErrorBox('Image unavailable'),
            )
          : url.isEmpty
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
            );
    } else if (type == 'video') {
      preview = Stack(
        alignment: Alignment.center,
        children: [
          if (localFile != null)
            _ChatVideoPreview(file: localFile)
          else if (url.isNotEmpty)
            _ChatVideoThumbnail(url: url)
          else
            _mediaErrorBox('Video unavailable'),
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
        ],
      );
    } else {
      preview = _mediaErrorBox('Unsupported media');
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 220,
        height: mediaHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            preview,
            if (status == 'uploading' ||
                status == 'sending' ||
                status == 'failed')
              ColoredBox(
                color: Colors.black.withValues(alpha: 0.68),
                child: status == 'failed'
                    ? isAudio
                          ? Row(
                              children: [
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.cloud_off_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    error.isEmpty ? 'Failed to send' : error,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: onRetry,
                                  tooltip: 'Retry',
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    color: AppColors.darkGoldGoldLight,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.cloud_off_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Failed to send',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (error.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      error,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                TextButton.icon(
                                  onPressed: onRetry,
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Retry'),
                                  style: TextButton.styleFrom(
                                    foregroundColor:
                                        AppColors.darkGoldGoldLight,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              ],
                            )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: CircularProgressIndicator(
                              value: status == 'uploading' ? progress : null,
                              strokeWidth: 3,
                              color: AppColors.darkGoldGoldLight,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            status == 'uploading'
                                ? 'Uploading ${(progress * 100).round()}%'
                                : 'Sending message...',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _mediaLoadingBox() {
    return Container(
      width: 220,
      height: 180,
      color: AppColors.darkGoldSurface,
      alignment: Alignment.center,
      child: const CircularProgressIndicator(color: AppColors.darkGoldGold),
    );
  }

  Widget _mediaErrorBox(String label) {
    return Container(
      width: 220,
      height: 180,
      color: AppColors.darkGoldSurface,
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

  Widget _buildOtherUserMessageAvatar() {
    final imageUrl = getAbsoluteImageUrl(widget.userImage);
    Widget fallback() => const ColoredBox(
      color: AppColors.darkGoldSurfaceLight,
      child: Icon(
        Icons.person_rounded,
        color: AppColors.darkGoldTextSecondary,
        size: 16,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(right: 7, bottom: 2),
      child: Container(
        width: 30,
        height: 30,
        padding: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.darkGoldBorder.withValues(alpha: 0.88),
          ),
        ),
        child: ClipOval(
          child: imageUrl.isEmpty
              ? fallback()
              : Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => fallback(),
                ),
        ),
      ),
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
          backgroundColor: AppColors.darkGoldSurfaceLight,
          title: Text(
            isImage ? 'Image preview' : 'Video preview',
            style: const TextStyle(color: AppColors.darkGoldTextPrimary),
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
              color: AppColors.darkGoldSurfaceLight,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.darkGoldGold.withValues(alpha: 0.16),
              ),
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
                              color: AppColors.darkGoldSurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.darkGoldBorder.withValues(
                                  alpha: 0.6,
                                ),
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
      backgroundColor: AppColors.darkGoldSurfaceLight,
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
      backgroundColor: AppColors.darkGoldSurfaceLight,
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
      _messageScrollController.animateTo(
        position.minScrollExtent,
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

  Widget _buildLoadingState() {
    return Center(
      child: Container(
        width: 86,
        height: 86,
        decoration: BoxDecoration(
          color: AppColors.darkGoldSurface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(27),
          border: Border.all(
            color: AppColors.darkGoldGold.withValues(alpha: 0.14),
          ),
        ),
        child: const Center(
          child: SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.darkGoldGold,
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
            color: AppColors.darkGoldSurface.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: AppColors.darkGoldBorder.withValues(alpha: 0.88),
            ),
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
                      AppColors.darkGoldGold.withValues(alpha: 0.20),
                      AppColors.darkGoldGold.withValues(alpha: 0.07),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: AppColors.darkGoldGold,
                  size: 32,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Start a conversation',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.darkGoldTextPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _otherAccountDeactivated
                    ? 'There are no messages in this conversation yet.'
                    : 'Send a message to ${widget.userName} and begin your conversation.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.darkGoldTextSecondary,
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
    final timeline = <_ChatTimelineEntry>[];
    final latestOutgoingMessageIndex = _latestOutgoingMessageIndex();
    DateTime? previousDay;
    for (var index = 0; index < messages.length; index++) {
      final messageDate = _parseMessageDate(messages[index]);
      if (messageDate != null) {
        final day = DateTime(
          messageDate.year,
          messageDate.month,
          messageDate.day,
        );
        if (previousDay == null || !_isSameDay(previousDay, day)) {
          timeline.add(_ChatTimelineEntry.dateSeparator(day));
        }
        previousDay = day;
      }
      timeline.add(_ChatTimelineEntry.message(index));
    }
    final newestFirstTimeline = timeline.reversed.toList(growable: false);

    return ScrollConfiguration(
      behavior: const _NoStretchScrollBehavior(),
      child: ListView.builder(
        controller: _messageScrollController,
        reverse: true,
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
        itemCount: newestFirstTimeline.length,
        itemBuilder: (context, index) {
          final entry = newestFirstTimeline[index];
          if (entry.date != null) {
            return _buildDateSeparator(entry.date!);
          }

          final messageIndex = entry.messageIndex!;
          final msg = messages[messageIndex];
          final messageId = msg['_id']?.toString() ?? '';

          if (deletedMessageIds.contains(messageId)) {
            return const SizedBox.shrink();
          }

          final sender = msg['senderId'];

          final String? senderId = sender is Map<String, dynamic>
              ? sender['_id'] as String?
              : sender?.toString();

          final bool isMine = senderId == _currentUserId;
          final bool isLocalPendingMedia = msg['_isLocalPendingMedia'] == true;

          final uniqueMessageKeyId = messageId.isNotEmpty
              ? messageId
              : 'local-$messageIndex-${msg['createdAt'] ?? DateTime.now().microsecondsSinceEpoch}';
          final messageKey = _messageKeys.putIfAbsent(
            uniqueMessageKeyId,
            () => GlobalKey(debugLabel: 'message-$uniqueMessageKeyId'),
          );

          return KeyedSubtree(
            key: messageKey,
            child: GestureDetector(
              onTap: isLocalPendingMedia ? null : () => _handleMessageTap(msg),
              onLongPress: isLocalPendingMedia
                  ? null
                  : widget.isGroupChat
                  ? () => _showGroupMessageActions(msg, isMine)
                  : isMine
                  ? () => _showDeleteMessageDialog(messageId)
                  : null,
              child: _buildMessageBubble(
                message: msg,
                isMine: isMine,
                showDeliveryStatus: messageIndex == latestOutgoingMessageIndex,
                isHighlighted: messageId == _highlightedMessageId,
              ),
            ),
          );
        },
      ),
    );
  }

  int? _latestOutgoingMessageIndex() {
    if (_currentUserId == null) return null;
    for (var index = messages.length - 1; index >= 0; index--) {
      final message = messages[index];
      if (message['_isLocalPendingMedia'] == true) continue;

      final sender = message['senderId'];
      final senderId = sender is Map
          ? sender['_id']?.toString()
          : sender?.toString();
      if (senderId == _currentUserId) return index;
    }
    return null;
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
    required bool isMine,
    required bool showDeliveryStatus,
    bool isHighlighted = false,
  }) {
    final rawSender = message['senderId'];
    final senderName = rawSender is Map
        ? rawSender['username']?.toString() ?? ''
        : '';
    final readBy = message['readBy'];
    final isMessageSeen = widget.isGroupChat
        ? readBy is List && readBy.length > 1
        : message['isRead'] == true;
    final pinnedIds = _groupData['groupPinnedMessageIds'];
    final isPinned =
        widget.isGroupChat &&
        pinnedIds is List &&
        pinnedIds.any((id) => id.toString() == message['_id']?.toString());
    final reply = message['replyTo'];
    final replySender = reply is Map ? reply['senderId'] : null;
    final replySenderName = replySender is Map
        ? replySender['username']?.toString() ?? 'Group member'
        : 'Group member';
    final replyText = reply is Map
        ? reply['content']?.toString() ??
              (reply['attachment'] is Map
                  ? reply['attachment']['name']?.toString()
                  : null) ??
              'Message'
        : '';
    final reactionCounts = <String, int>{};
    final rawReactions = message['reactions'];
    if (rawReactions is List) {
      for (final reaction in rawReactions.whereType<Map>()) {
        final emoji = reaction['emoji']?.toString() ?? '';
        if (emoji.isNotEmpty) {
          reactionCounts[emoji] = (reactionCounts[emoji] ?? 0) + 1;
        }
      }
    }
    final content = message['content'] ?? '';
    final messageText = content?.toString() ?? '';
    final attachment = message['attachment'];
    final persistedMedia = attachment is Map
        ? Map<String, dynamic>.from(attachment)
        : null;
    final mediaContent =
        persistedMedia != null &&
            (message['messageType'] == 'image' ||
                message['messageType'] == 'video' ||
                message['messageType'] == 'audio')
        ? persistedMedia
        : _parseMediaContent(messageText);
    final stickerText = _parseSticker(messageText);
    final shareLink = _parseShareLink(messageText);
    final profileShare = _parseProfileShare(messageText);
    final bool isSticker = stickerText != null;
    final bool isMediaMessage = mediaContent != null;
    final EdgeInsets contentPadding = isSticker
        ? const EdgeInsets.symmetric(vertical: 6)
        : isMediaMessage
        ? const EdgeInsets.all(4)
        : const EdgeInsets.fromLTRB(13, 10, 13, 9);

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
              if (!isMine) _buildOtherUserMessageAvatar(),
              Flexible(
                child: Container(
                  padding: contentPadding,
                  decoration: isSticker
                      ? null
                      : BoxDecoration(
                          gradient: isMine
                              ? const LinearGradient(
                                  colors: [
                                    AppColors.darkGoldGold,
                                    AppColors.darkGoldGoldLight,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : LinearGradient(
                                  colors: [
                                    AppColors.darkGoldSurfaceLight,
                                    AppColors.darkGoldSurface.withValues(
                                      alpha: 0.98,
                                    ),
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
                          border: isMine && !isMediaMessage
                              ? null
                              : Border.all(
                                  color: isMine
                                      ? AppColors.darkGoldGold.withValues(
                                          alpha: 0.38,
                                        )
                                      : AppColors.darkGoldBorder.withValues(
                                          alpha: 0.88,
                                        ),
                                ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 14,
                              offset: const Offset(0, 7),
                            ),
                          ],
                        ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (widget.isGroupChat &&
                          !isMine &&
                          senderName.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(9, 5, 9, 2),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              senderName,
                              style: const TextStyle(
                                color: AppColors.darkGoldGoldLight,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      if (isPinned)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(9, 2, 9, 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.push_pin,
                                size: 12,
                                color: isMine
                                    ? const Color(0xFF3B2A0A)
                                    : AppColors.darkGoldGoldLight,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Pinned',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isMine
                                      ? const Color(0xFF3B2A0A)
                                      : AppColors.darkGoldGoldLight,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.isGroupChat && reply is Map)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(9),
                            border: const Border(
                              left: BorderSide(
                                color: AppColors.darkGoldGoldLight,
                                width: 2,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                replySenderName,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGoldGoldLight,
                                ),
                              ),
                              Text(
                                replyText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isMine
                                      ? const Color(0xFF3B2A0A)
                                      : AppColors.darkGoldTextSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      mediaContent != null
                          ? _buildMediaBubble(
                              mediaContent,
                              onRetry: () => _retryPendingMedia(
                                message['_id']?.toString() ?? '',
                              ),
                              isMine: isMine,
                            )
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
                                                sharedData['title']
                                                    ?.toString() ??
                                                'Shared a post'
                                          : sharedData['caption']?.toString() ??
                                                sharedData['title']
                                                    ?.toString() ??
                                                'Shared a reel')
                                    : (isPost
                                          ? 'Shared a post'
                                          : 'Shared a reel');

                                final imageValue = sharedData != null
                                    ? (isPost
                                          ? _extractPostPreviewImage(sharedData)
                                          : _extractReelPreviewImage(
                                              sharedData,
                                            ))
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
                                              ? AppColors.chatAccentDeepCharcoal
                                              : AppColors.darkGoldGoldLight,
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
                                                  ? AppColors
                                                        .chatAccentDeepCharcoal
                                                  : AppColors.darkGoldGoldLight,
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
                                            : AppColors.chatAccentDarkBlue,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            child: Container(
                                              width: 56,
                                              height: 56,
                                              color: AppColors
                                                  .profileBackgroundDarkBlue,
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
                                                              color: Colors
                                                                  .white54,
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: isMine
                                                        ? const Color(
                                                            0xFF19140B,
                                                          )
                                                        : AppColors
                                                              .darkGoldTextPrimary,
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
                                                          ).withValues(
                                                            alpha: 0.8,
                                                          )
                                                        : AppColors
                                                              .darkGoldTextSecondary,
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
                                    ? profileData['profilePicture']
                                              ?.toString() ??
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
                                          color:
                                              AppColors.chatAccentDeepCharcoal,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Shared a profile',
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: isMine
                                                  ? AppColors
                                                        .chatAccentDeepCharcoal
                                                  : AppColors.darkGoldGoldLight,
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
                                            : AppColors.chatAccentDarkBlue,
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
                                                    ? AppColors
                                                          .chatAccentDeepCharcoal
                                                    : AppColors
                                                          .darkGoldTextPrimary,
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
                                            : AppColors.darkGoldTextSecondary,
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
                                    ? AppColors.chatAccentDeepCharcoal
                                    : AppColors.darkGoldTextPrimary,
                              ),
                            ),
                      if (widget.isGroupChat && reactionCounts.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 4,
                            children: reactionCounts.entries.map((entry) {
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _toggleGroupMessageReaction(
                                  message['_id']?.toString() ?? '',
                                  entry.key,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${entry.key} ${entry.value}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      Padding(
                        padding: EdgeInsets.only(
                          top: isMediaMessage ? 3 : 5,
                          right: isMediaMessage ? 5 : 0,
                          bottom: isMediaMessage ? 2 : 0,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatMessageTime(message),
                              style: TextStyle(
                                color: isMine
                                    ? AppColors.chatAccentDeepCharcoal
                                          .withValues(alpha: 0.68)
                                    : AppColors.darkGoldTextSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (isMine &&
                                showDeliveryStatus &&
                                _remoteSeenStatusEnabled &&
                                message['_isLocalPendingMedia'] != true) ...[
                              const SizedBox(width: 6),
                              Text(
                                isMessageSeen ? 'Seen' : 'Sent',
                                style: TextStyle(
                                  color: isMessageSeen
                                      ? AppColors.chatAccentGreen
                                      : AppColors.darkGoldBlue,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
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
              color: AppColors.darkGoldSurfaceLight,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.darkGoldBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  tileColor: AppColors.darkGoldDanger.withValues(alpha: 0.08),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.darkGoldDanger.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.darkGoldDanger,
                    ),
                  ),
                  title: const Text(
                    'Delete Message',
                    style: TextStyle(
                      color: AppColors.darkGoldTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Remove this message from chat',
                    style: TextStyle(
                      color: AppColors.darkGoldTextSecondary,
                      fontSize: 11,
                    ),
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

  Future<void> _showGroupMessageActions(
    Map<String, dynamic> message,
    bool isMine,
  ) async {
    final messageId = message['_id']?.toString() ?? '';
    if (messageId.isEmpty) return;
    final members = _groupData['groupMembers'];
    final currentMember = members is List
        ? members.cast<Map>().firstWhere((member) {
            final user = member['userId'];
            final memberId = user is Map
                ? user['_id']?.toString()
                : user?.toString();
            return memberId == _currentUserId;
          }, orElse: () => <String, dynamic>{})
        : null;
    final isAdmin =
        currentMember?['role'] == 'main_admin' ||
        currentMember?['role'] == 'acting_admin';
    final pinnedIds = _groupData['groupPinnedMessageIds'];
    final isPinned =
        pinnedIds is List && pinnedIds.any((id) => id.toString() == messageId);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.darkGoldSurfaceLight,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() => _replyToMessage = message);
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: ['👍', '❤️', '😂', '😮', '😢'].map((emoji) {
                  return TextButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _toggleGroupMessageReaction(messageId, emoji);
                    },
                    child: Text(emoji, style: const TextStyle(fontSize: 22)),
                  );
                }).toList(),
              ),
            ),
            if (isAdmin)
              ListTile(
                leading: Icon(
                  isPinned ? Icons.push_pin_outlined : Icons.push_pin,
                ),
                title: Text(isPinned ? 'Unpin message' : 'Pin message'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _toggleGroupMessagePin(messageId);
                },
              ),
            if (isMine)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Delete message'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showDeleteMessageDialog(messageId);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplyBanner() {
    final message = _replyToMessage!;
    final sender = message['senderId'];
    final senderName = sender is Map
        ? sender['username']?.toString() ?? 'Group member'
        : 'You';
    final replyContent = message['content']?.toString().trim();
    final attachment = message['attachment'];
    final preview = replyContent != null && replyContent.isNotEmpty
        ? replyContent
        : attachment is Map
        ? attachment['name']?.toString() ?? 'Media message'
        : 'Message';
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.darkGoldSurfaceLight,
        borderRadius: BorderRadius.circular(12),
        border: const Border(
          left: BorderSide(color: AppColors.darkGoldGoldLight, width: 3),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Replying to $senderName',
                  style: const TextStyle(
                    color: AppColors.darkGoldGoldLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.darkGoldTextSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cancel reply',
            onPressed: () => setState(() => _replyToMessage = null),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleGroupMessageReaction(
    String messageId,
    String emoji,
  ) async {
    if (messageId.isEmpty) return;
    final response = await _messageService.toggleGroupMessageReaction(
      widget.otherUserId,
      messageId,
      emoji,
    );
    if (!mounted) return;
    if (!response.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Unable to react to message')),
      );
      return;
    }
    await _refreshGroupData();
  }

  Future<void> _toggleGroupMessagePin(String messageId) async {
    final response = await _messageService.toggleGroupMessagePin(
      widget.otherUserId,
      messageId,
    );
    if (!mounted) return;
    if (!response.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Unable to update pin')),
      );
      return;
    }
    await _refreshGroupData();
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
          return Container(color: AppColors.darkGoldSurface);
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
              child: CircularProgressIndicator(color: AppColors.darkGoldGold),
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

class _ChatAudioMessagePlayer extends StatefulWidget {
  final File? file;
  final String url;
  final int? durationMs;
  final bool isMine;

  const _ChatAudioMessagePlayer({
    required this.file,
    required this.url,
    required this.durationMs,
    required this.isMine,
  });

  @override
  State<_ChatAudioMessagePlayer> createState() =>
      _ChatAudioMessagePlayerState();
}

class _ChatAudioMessagePlayerState extends State<_ChatAudioMessagePlayer> {
  late final AudioPlayer _player;
  late final StreamSubscription<Duration?> _durationSubscription;
  late final StreamSubscription<Duration> _positionSubscription;
  late final StreamSubscription<PlayerState> _playerStateSubscription;

  Duration? _duration;
  Duration _position = Duration.zero;
  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _sourceLoaded = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _duration = widget.durationMs == null
        ? null
        : Duration(milliseconds: widget.durationMs!);
    _durationSubscription = _player.durationStream.listen((duration) {
      if (!mounted || duration == null) return;
      setState(() {
        _duration = duration;
      });
    });
    _positionSubscription = _player.positionStream.listen((position) {
      if (!mounted) return;
      setState(() {
        _position = position;
      });
    });
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlaying = state.playing;
        _isBuffering =
            state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering;
        if (state.processingState == ProcessingState.completed) {
          _position = Duration.zero;
        }
      });
    });
  }

  @override
  void dispose() {
    unawaited(_durationSubscription.cancel());
    unawaited(_positionSubscription.cancel());
    unawaited(_playerStateSubscription.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    try {
      if (_isPlaying) {
        await _player.pause();
        return;
      }

      if (!_sourceLoaded) {
        final file = widget.file;
        if (file != null && await file.exists()) {
          await _player.setFilePath(file.path);
        } else if (widget.url.isNotEmpty) {
          await _player.setUrl(widget.url);
        } else {
          throw StateError('Voice message audio is unavailable.');
        }
        _sourceLoaded = true;
      }

      if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      _hasError = false;
      await _player.play();
    } catch (error) {
      debugPrint('[chat audio] playback failed: $error');
      _sourceLoaded = false;
      if (mounted) {
        setState(() {
          _hasError = true;
          _isPlaying = false;
        });
      }
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final duration = _duration ?? Duration.zero;
    final progress = duration.inMilliseconds == 0
        ? 0.0
        : (_position.inMilliseconds / duration.inMilliseconds)
              .clamp(0.0, 1.0)
              .toDouble();
    final foreground = widget.isMine
        ? AppColors.chatAccentDeepCharcoal
        : AppColors.darkGoldTextPrimary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: IconButton.filled(
              padding: EdgeInsets.zero,
              onPressed: () => unawaited(_togglePlayback()),
              style: IconButton.styleFrom(
                backgroundColor: widget.isMine
                    ? AppColors.chatAccentDeepCharcoal
                    : AppColors.darkGoldGold,
                foregroundColor: widget.isMine
                    ? Colors.white
                    : AppColors.darkGoldBackground,
              ),
              icon: _isBuffering
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      _isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _hasError ? 'Audio could not be played' : 'Voice message',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 3,
                  backgroundColor: foreground.withValues(alpha: 0.2),
                  valueColor: AlwaysStoppedAnimation<Color>(foreground),
                ),
                const SizedBox(height: 3),
                Text(
                  '${_formatDuration(_position)} / ${_formatDuration(duration)}',
                  style: TextStyle(
                    color: foreground.withValues(alpha: 0.76),
                    fontSize: 10,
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

class ChatInputArea extends StatefulWidget {
  final Function(String) onSend;
  final Future<void> Function()? onCameraTap;
  final Future<void> Function()? onGalleryTap;
  final Future<void> Function()? onStickerTap;
  final Future<void> Function()? onVoiceTap;
  final ValueChanged<bool>? onTypingChanged;
  final bool isVoiceRecording;
  final Duration voiceRecordingDuration;
  final bool isSending;

  const ChatInputArea({
    super.key,
    required this.onSend,
    this.onCameraTap,
    this.onGalleryTap,
    this.onStickerTap,
    this.onVoiceTap,
    this.onTypingChanged,
    this.isVoiceRecording = false,
    this.voiceRecordingDuration = Duration.zero,
    this.isSending = false,
  });

  @override
  State<ChatInputArea> createState() => _ChatInputAreaState();
}

class _ChatInputAreaState extends State<ChatInputArea> {
  final TextEditingController _controller = TextEditingController();

  bool _isTyping = false;

  void _handleSendMessage() {
    String message = _controller.text.trim();

    if (message.isNotEmpty && !widget.isSending) {
      widget.onSend(message);

      _controller.clear();

      setState(() {
        _isTyping = false;
      });
      widget.onTypingChanged?.call(false);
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
          color: AppColors.darkGoldBackground.withValues(alpha: 0.97),
          border: Border(
            top: BorderSide(
              color: AppColors.darkGoldBorder.withValues(alpha: 0.74),
            ),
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
                  color: AppColors.darkGoldSurfaceLight,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _isTyping
                        ? AppColors.darkGoldGold.withValues(alpha: 0.55)
                        : AppColors.darkGoldBorder,
                  ),
                ),
                child: TextField(
                  controller: _controller,
                  enabled: !widget.isSending && !widget.isVoiceRecording,
                  minLines: 1,
                  maxLines: 5,
                  cursorColor: AppColors.darkGoldGold,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(
                    color: AppColors.darkGoldTextPrimary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                  onChanged: (text) {
                    final isTyping = text.trim().isNotEmpty;
                    widget.onTypingChanged?.call(isTyping);
                    if (_isTyping != isTyping) {
                      setState(() => _isTyping = isTyping);
                    }
                  },
                  onSubmitted: (_) {
                    _handleSendMessage();
                  },
                  decoration: InputDecoration(
                    hintText: widget.isVoiceRecording
                        ? 'Recording voice message... ${_formatRecordingDuration(widget.voiceRecordingDuration)}'
                        : 'Type a message...',
                    hintStyle: const TextStyle(
                      color: AppColors.darkGoldTextSecondary,
                      fontSize: 13,
                    ),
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
                      key: ValueKey(
                        widget.isVoiceRecording ? 'recording' : 'mic',
                      ),
                      icon: widget.isVoiceRecording
                          ? Icons.stop_circle_rounded
                          : Icons.mic_none_rounded,
                      onTap: () {
                        if (widget.onVoiceTap != null) {
                          unawaited(widget.onVoiceTap!());
                        }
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

  String _formatRecordingDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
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
            color: AppColors.darkGoldSurface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.darkGoldBorder),
          ),
          child: Icon(icon, color: AppColors.darkGoldTextSecondary, size: 20),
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
              colors: [AppColors.darkGoldGold, AppColors.darkGoldGoldLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkGoldGold.withValues(alpha: 0.22),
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
                    color: AppColors.chatAccentDeepCharcoal,
                  ),
                )
              : const Icon(
                  Icons.send_rounded,
                  color: AppColors.chatAccentDeepCharcoal,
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

  @override
  Widget build(BuildContext context) {
    final List<String> sharedMedia = [
      'assets/sample1.jpg',
      'assets/sample2.jpg',
      'assets/sample3.jpg',
      'assets/sample4.jpg',
    ];

    return Scaffold(
      backgroundColor: AppColors.darkGoldBackground,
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
                      color: AppColors.darkGoldSurface,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: AppColors.darkGoldBorder),
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppColors.darkGoldTextPrimary,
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
                    color: AppColors.darkGoldTextPrimary,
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
                      colors: [
                        AppColors.darkGoldGold,
                        AppColors.darkGoldGoldLight,
                      ],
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
            AppColors.darkGoldSurfaceLight.withValues(alpha: 0.97),
            AppColors.darkGoldSurface.withValues(alpha: 0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.darkGoldGold.withValues(alpha: 0.17),
        ),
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
              gradient: const LinearGradient(
                colors: [AppColors.darkGoldGold, AppColors.darkGoldGoldLight],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.22),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: const CircleAvatar(
              radius: 52,
              backgroundColor: AppColors.darkGoldSurfaceLight,
              child: Icon(
                Icons.person_rounded,
                size: 52,
                color: AppColors.darkGoldTextSecondary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            userName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.darkGoldTextPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.darkGoldGold.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: AppColors.darkGoldGold.withValues(alpha: 0.16),
              ),
            ),
            child: Text(
              '@$userId',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.darkGoldGold,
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
        color: AppColors.darkGoldSurface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: AppColors.darkGoldBorder),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              Expanded(
                child: _actionButton(
                  Icons.person_add_alt_1_rounded,
                  'Follow',
                  AppColors.darkGoldGold,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionButton(
                  Icons.block_rounded,
                  'Block',
                  AppColors.darkGoldDanger,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionButton(
                  Icons.favorite_rounded,
                  'Couple Chat',
                  AppColors.darkGoldPink,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionButton(
                  Icons.delete_outline_rounded,
                  'Delete Media',
                  AppColors.darkGoldDanger,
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
        color: AppColors.darkGoldSurface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.darkGoldBorder),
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
                  color: AppColors.darkGoldGold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.darkGoldGold,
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
                        color: AppColors.darkGoldTextPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Photos shared in this conversation',
                      style: TextStyle(
                        color: AppColors.darkGoldTextSecondary,
                        fontSize: 10.5,
                      ),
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
                  color: AppColors.darkGoldSurfaceLight,
                  child: Image.asset(
                    sharedMedia[index],
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.darkGoldSurfaceLight,
                          border: Border.all(color: AppColors.darkGoldBorder),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.image_not_supported_outlined,
                            color: AppColors.darkGoldTextSecondary,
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
          color: AppColors.darkGoldBackground.withValues(alpha: 0.48),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.darkGoldBorder),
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
                color: AppColors.darkGoldTextSecondary,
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
          bottom: 40,
          left: -145,
          child: Container(
            width: 320,
            height: 320,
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

class _ChatTimelineEntry {
  const _ChatTimelineEntry.message(this.messageIndex) : date = null;
  const _ChatTimelineEntry.dateSeparator(this.date) : messageIndex = null;

  final int? messageIndex;
  final DateTime? date;
}
