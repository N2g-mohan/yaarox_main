import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'auth_service.dart';

/// 💬 Messages Service
class MessageService with WidgetsBindingObserver {
  static final MessageService _instance = MessageService._internal();
  static final ValueNotifier<int> unreadMessageCount = ValueNotifier<int>(0);
  static final ValueNotifier<int> conversationUpdateRevision =
      ValueNotifier<int>(0);
  static final ValueNotifier<Map<String, dynamic>?> groupTypingEvent =
      ValueNotifier<Map<String, dynamic>?>(null);
  static final ValueNotifier<Map<String, dynamic>?> conversationTypingEvent =
      ValueNotifier<Map<String, dynamic>?>(null);
  bool _unreadEventStreamStarted = false;
  bool _presenceLifecycleRegistered = false;
  Timer? _presenceHeartbeatTimer;
  int _unreadCountRevision = 0;
  DateTime? _lastInboxAcknowledgedAt;

  factory MessageService() {
    return _instance;
  }

  MessageService._internal();

  final String _baseUrl = '$baseUrl/messages';

  Future<void> refreshUnreadMessageCount() async {
    try {
      final revision = _unreadCountRevision;
      final token = await AuthService.getValidToken();
      if (token == null) return;
      final response = await http.get(
        Uri.parse('$_baseUrl/unread/count'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.refreshUnreadMessageCount',
        );
        return;
      }
      if (response.statusCode != 200) {
        debugPrint(
          'Failed to refresh unread message count: ${response.statusCode}',
        );
        return;
      }
      final data = jsonDecode(response.body);
      if (revision == _unreadCountRevision) {
        _applyUnreadMessageStatus(data);
      }
    } catch (e) {
      debugPrint('Failed to refresh unread message count: $e');
    }
  }

  Future<bool> acknowledgeMessageInbox() async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) return false;
      final response = await http.post(
        Uri.parse('$_baseUrl/unread/acknowledge'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.acknowledgeMessageInbox',
        );
        return false;
      }
      if (response.statusCode != 200) {
        debugPrint(
          'Failed to acknowledge message inbox: ${response.statusCode}',
        );
        return false;
      }
      final data = jsonDecode(response.body);
      _applyUnreadMessageStatus(data);
      return true;
    } catch (e) {
      debugPrint('Failed to acknowledge message inbox: $e');
      return false;
    }
  }

  static void clearUnreadMessageCount() {
    MessageService()._unreadCountRevision++;
    unreadMessageCount.value = 0;
  }

  void _applyUnreadMessageStatus(dynamic data) {
    if (data is! Map) return;
    final rawViewedAt = data['viewedAt'];
    final viewedAt = rawViewedAt is String
        ? DateTime.tryParse(rawViewedAt)
        : null;
    if (_lastInboxAcknowledgedAt != null &&
        viewedAt != null &&
        viewedAt.isBefore(_lastInboxAcknowledgedAt!)) {
      return;
    }

    if (viewedAt != null &&
        (_lastInboxAcknowledgedAt == null ||
            viewedAt.isAfter(_lastInboxAcknowledgedAt!))) {
      _lastInboxAcknowledgedAt = viewedAt;
    }
    final count = data['unreadCount'];
    if (count is num) {
      _unreadCountRevision++;
      unreadMessageCount.value = count.toInt();
    }
  }

  void startUnreadMessageEventStream() {
    if (!_presenceLifecycleRegistered) {
      _presenceLifecycleRegistered = true;
      WidgetsBinding.instance.addObserver(this);
    }
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    if (lifecycleState != null) didChangeAppLifecycleState(lifecycleState);
    if (_unreadEventStreamStarted) return;
    _unreadEventStreamStarted = true;
    unawaited(_listenForUnreadMessageEvents());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _presenceHeartbeatTimer?.cancel();
    _presenceHeartbeatTimer = null;
    final isActive = state == AppLifecycleState.resumed;
    unawaited(_updatePresence(isActive));
    if (isActive) {
      _presenceHeartbeatTimer = Timer.periodic(
        const Duration(seconds: 20),
        (_) => unawaited(_updatePresence(true)),
      );
    }
  }

  Future<void> _updatePresence(bool isActive) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final token = preferences.getString('token');
      if (token == null || token.isEmpty) {
        _presenceHeartbeatTimer?.cancel();
        _presenceHeartbeatTimer = null;
        return;
      }
      final response = await http.put(
        Uri.parse('$baseUrl/auth/presence'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'isActive': isActive}),
      );
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.updatePresence',
        );
      } else if (response.statusCode != 200) {
        debugPrint('Unable to update user presence: ${response.statusCode}');
      }
    } catch (error) {
      debugPrint('Unable to update user presence: $error');
    }
  }

  Future<void> _listenForUnreadMessageEvents() async {
    var retryDelaySeconds = 1;
    while (true) {
      http.Client? client;
      try {
        final preferences = await SharedPreferences.getInstance();
        final token = preferences.getString('token');
        if (token == null || token.isEmpty) {
          await Future<void>.delayed(Duration(seconds: retryDelaySeconds));
          retryDelaySeconds = (retryDelaySeconds * 2).clamp(1, 30).toInt();
          continue;
        }

        client = http.Client();
        final request = http.Request(
          'GET',
          Uri.parse('$_baseUrl/unread/events'),
        )..headers['Authorization'] = 'Bearer $token';
        final response = await client.send(request);
        if (response.statusCode == 401) {
          await AuthService.handleUnauthorizedResponse(
            response,
            context: 'MessageService.unreadMessageEvents',
          );
          throw StateError('Unread message event stream is unauthorized');
        }
        if (response.statusCode != 200) {
          throw StateError(
            'Unread message event stream returned ${response.statusCode}',
          );
        }

        retryDelaySeconds = 1;
        var eventName = '';
        await for (final line
            in response.stream
                .transform(utf8.decoder)
                .transform(const LineSplitter())) {
          if (line.isEmpty) {
            eventName = '';
          } else if (line.startsWith('event:')) {
            eventName = line.substring(6).trim();
          } else if (line.startsWith('data:')) {
            final payload = jsonDecode(line.substring(5).trim());
            if (eventName == 'unread-count') {
              _applyUnreadMessageStatus(payload);
            } else if (eventName == 'conversation-updated' &&
                payload is Map &&
                payload['conversationId'] is String) {
              conversationUpdateRevision.value++;
            } else if (eventName == 'group-typing' && payload is Map) {
              groupTypingEvent.value = Map<String, dynamic>.from(payload);
            } else if (eventName == 'conversation-typing' && payload is Map) {
              conversationTypingEvent.value = Map<String, dynamic>.from(
                payload,
              );
            }
          }
        }
      } catch (e) {
        debugPrint('Unread message event stream disconnected: $e');
      } finally {
        client?.close();
      }

      await Future<void>.delayed(Duration(seconds: retryDelaySeconds));
      retryDelaySeconds = (retryDelaySeconds * 2).clamp(1, 30).toInt();
    }
  }

  /// ✅ GET ALL CONVERSATIONS
  Future<ApiResponse<List<Map<String, dynamic>>>> getAllConversations() async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/conversations'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.getAllConversations',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final conversations = List<Map<String, dynamic>>.from(
          data['conversations'] ?? [],
        );
        return ApiResponse(success: true, data: conversations);
      } else {
        return ApiResponse(
          success: false,
          error: 'Failed to fetch conversations',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> updateConversationPrivacy(
    String otherUserId,
    String action,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.post(
        Uri.parse('$_baseUrl/$otherUserId/privacy'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'action': action}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.updateConversationPrivacy',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      final payload = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(
          success: true,
          data: payload['conversationPrivacy'] is Map
              ? Map<String, dynamic>.from(payload['conversationPrivacy'])
              : <String, dynamic>{},
        );
      }

      return ApiResponse(
        success: false,
        error:
            payload['error']?.toString() ??
            'Failed to update conversation privacy',
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> muteConversation(
    String otherUserId,
    int durationHours,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.put(
        Uri.parse('$_baseUrl/$otherUserId/mute'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'durationHours': durationHours}),
      );
      final payload = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(
          success: true,
          data: payload is Map
              ? Map<String, dynamic>.from(payload)
              : <String, dynamic>{},
        );
      }
      return ApiResponse(
        success: false,
        error: payload is Map
            ? payload['error']?.toString()
            : 'Unable to update mute settings',
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> reportChatUser({
    required String userId,
    required String reason,
    String details = '',
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.post(
        Uri.parse('$_baseUrl/users/$userId/report'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'reason': reason, 'details': details}),
      );
      final payload = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(
          success: true,
          data: payload is Map
              ? Map<String, dynamic>.from(payload)
              : <String, dynamic>{},
        );
      }
      return ApiResponse(
        success: false,
        error: payload is Map
            ? payload['error']?.toString()
            : 'Unable to submit report',
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET CONVERSATION WITH USER
  Future<ApiResponse<List<Map<String, dynamic>>>> getConversation(
    String otherUserId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/$otherUserId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.getConversation',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final messages = List<Map<String, dynamic>>.from(
          data['messages'] ?? [],
        );
        final securityMap = data['chatSecurity'] is Map
            ? Map<String, dynamic>.from(data['chatSecurity'])
            : <String, dynamic>{};
        securityMap['conversationPrivacy'] = data['conversationPrivacy'] is Map
            ? Map<String, dynamic>.from(data['conversationPrivacy'])
            : <String, dynamic>{};
        return ApiResponse(
          success: true,
          data: messages,
          metadata: securityMap,
        );
      } else {
        return ApiResponse(success: false, error: 'Failed to fetch messages');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ MESSAGE ERROR MAPPING
  String _mapMessageError(int statusCode, Map<String, dynamic>? payload) {
    final rawMessage = payload?['error'] ?? payload?['message'] ?? '';
    final message = rawMessage.toString().trim();
    final normalized = message.toLowerCase();

    if (payload?['code'] == 'ACCOUNT_DEACTIVATED') {
      return 'This account is currently deactivated. New messages are unavailable.';
    }
    if (statusCode == 401 ||
        normalized.contains('token') ||
        normalized.contains('not authorized')) {
      return 'Your session has expired. Please log in again.';
    }
    if (statusCode == 403 || normalized.contains('forbidden')) {
      return 'You do not have permission to send this message.';
    }
    if (statusCode == 404 || normalized.contains('not found')) {
      return 'The recipient was not found. Please try again.';
    }
    if (statusCode == 400 ||
        normalized.contains('invalid') ||
        normalized.contains('required') ||
        normalized.contains('unsupported')) {
      if (normalized.contains('attachment') || normalized.contains('media')) {
        return 'Media upload failed. Please try again.';
      }
      if (normalized.contains('post') || normalized.contains('reel')) {
        return 'This shared post or reel could not be attached.';
      }
      return 'Message details are invalid. Please try again.';
    }
    if (statusCode == 429 || normalized.contains('rate limit')) {
      return 'You are sending messages too quickly. Please wait a moment.';
    }
    if (normalized.contains('network') ||
        normalized.contains('socket') ||
        normalized.contains('failed host')) {
      return 'Internet connection is unavailable.';
    }
    if (message.isNotEmpty) return message;
    return 'Failed to send message';
  }

  /// ✅ UPLOAD CHAT MEDIA
  Future<ApiResponse<Map<String, dynamic>>> uploadChatMedia({
    required String type,
    required dynamic file,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      if (file == null) {
        return ApiResponse(success: false, error: 'No media file selected');
      }

      final resolvedType = type.toLowerCase();
      final uploadUri = Uri.parse(
        '$_baseUrl/upload',
      ).replace(queryParameters: {'type': resolvedType});
      final request = http.MultipartRequest('POST', uploadUri);
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['type'] = resolvedType;
      request.files.add(await http.MultipartFile.fromPath('file', file.path));

      final requestBody = request.finalize();
      final totalBytes = request.contentLength;
      var uploadedBytes = 0;
      final progressBody = requestBody.transform(
        StreamTransformer<List<int>, List<int>>.fromHandlers(
          handleData: (chunk, sink) {
            uploadedBytes += chunk.length;
            if (totalBytes > 0) {
              onProgress?.call(
                (uploadedBytes / totalBytes).clamp(0.0, 1.0).toDouble(),
              );
            }
            sink.add(chunk);
          },
        ),
      );
      final streamedRequest = http.StreamedRequest(request.method, request.url)
        ..headers.addAll(request.headers)
        ..contentLength = totalBytes;
      final client = http.Client();
      final responseFuture = client.send(streamedRequest);
      try {
        await streamedRequest.sink.addStream(progressBody);
        await streamedRequest.sink.close();
        final response = await responseFuture;
        onProgress?.call(1);
        final responseBody = await response.stream.bytesToString();
        final payload = responseBody.isNotEmpty
            ? jsonDecode(responseBody)
            : <String, dynamic>{};

        if (response.statusCode == 401) {
          await AuthService.handleUnauthorizedResponse(
            response,
            context: 'MessageService.uploadChatMedia',
          );
          return ApiResponse(
            success: false,
            error: 'Session expired. Please login again.',
          );
        }

        if (response.statusCode == 201 || response.statusCode == 200) {
          final data = payload['data'] ?? payload;
          return ApiResponse(
            success: true,
            data: data is Map<String, dynamic>
                ? data
                : Map<String, dynamic>.from(data ?? {}),
          );
        }

        return ApiResponse(
          success: false,
          error: _mapMessageError(
            response.statusCode,
            payload is Map ? Map<String, dynamic>.from(payload) : null,
          ),
        );
      } finally {
        client.close();
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ SEND MESSAGE
  Future<ApiResponse<Map<String, dynamic>>> sendMessage({
    required String receiverId,
    required String content,
    String messageType = 'text',
    Map<String, dynamic>? attachment,
    String? postId,
    String? reelId,
    String? clientMessageId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final payload = <String, dynamic>{
        'receiverId': receiverId,
        'content': content,
        if (messageType.isNotEmpty) 'messageType': messageType,
        if (attachment != null && attachment.isNotEmpty)
          'attachment': attachment,
        if (postId != null && postId.isNotEmpty) 'postId': postId,
        if (reelId != null && reelId.isNotEmpty) 'reelId': reelId,
        if (clientMessageId != null && clientMessageId.isNotEmpty)
          'clientMessageId': clientMessageId,
      };

      debugPrint(
        '[chat send] stage 2: payload/messageType ${jsonEncode(payload)}',
      );
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(payload),
      );
      debugPrint('[chat send] stage 4: http status ${response.statusCode}');

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.sendMessage',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 201 || response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] ?? body;
        debugPrint('[chat send] stage 6: backend response ${jsonEncode(data)}');
        return ApiResponse(
          success: true,
          data: data is Map<String, dynamic>
              ? data
              : Map<String, dynamic>.from(data ?? {}),
        );
      }

      try {
        final body = jsonDecode(response.body);
        final errorMap = body is Map ? Map<String, dynamic>.from(body) : null;
        return ApiResponse(
          success: false,
          error: _mapMessageError(response.statusCode, errorMap),
        );
      } catch (_) {
        return ApiResponse(
          success: false,
          error: _mapMessageError(response.statusCode, null),
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> _groupRequest(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final request = http.Request(method, Uri.parse('$_baseUrl$path'))
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        });
      if (body != null) request.body = jsonEncode(body);
      final response = await http.Response.fromStream(await request.send());
      final payload = response.body.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(response.body) as Map);
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.groupChat',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(
          success: true,
          data: payload,
          statusCode: response.statusCode,
          metadata: payload,
        );
      }
      return ApiResponse(
        success: false,
        error: payload['error']?.toString() ?? 'Group chat request failed',
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Connection error: $error');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> createGroup({
    required String groupName,
    required List<String> memberIds,
    String? groupImage,
  }) => _groupRequest(
    '/groups',
    method: 'POST',
    body: {
      'groupName': groupName,
      'memberIds': memberIds,
      if (groupImage != null && groupImage.isNotEmpty) 'groupImage': groupImage,
    },
  );

  Future<ApiResponse<Map<String, dynamic>>> getGroupConversation(
    String groupId,
  ) => _groupRequest('/groups/$groupId');

  Future<ApiResponse<Map<String, dynamic>>> sendGroupMessage({
    required String groupId,
    required String content,
    String messageType = 'text',
    Map<String, dynamic>? attachment,
    String? postId,
    String? reelId,
    String? clientMessageId,
    String? replyTo,
  }) => _groupRequest(
    '/groups/$groupId/messages',
    method: 'POST',
    body: {
      'content': content,
      'messageType': messageType,
      if (attachment != null) 'attachment': attachment,
      if (postId != null) 'postId': postId,
      if (reelId != null) 'reelId': reelId,
      if (clientMessageId != null) 'clientMessageId': clientMessageId,
      if (replyTo != null) 'replyTo': replyTo,
    },
  );

  Future<ApiResponse<Map<String, dynamic>>> sendGroupTyping(
    String groupId,
    bool isTyping,
  ) => _groupRequest(
    '/groups/$groupId/typing',
    method: 'PUT',
    body: {'isTyping': isTyping},
  );

  Future<ApiResponse<Map<String, dynamic>>> sendConversationTyping(
    String otherUserId,
    bool isTyping,
  ) => _groupRequest(
    '/$otherUserId/typing',
    method: 'PUT',
    body: {'isTyping': isTyping},
  );

  Future<ApiResponse<Map<String, dynamic>>> updateGroup({
    required String groupId,
    String? groupName,
    String? groupDescription,
    String? groupImage,
    Map<String, dynamic>? settings,
  }) => _groupRequest(
    '/groups/$groupId',
    method: 'PATCH',
    body: {
      if (groupName != null) 'groupName': groupName,
      if (groupDescription != null) 'groupDescription': groupDescription,
      if (groupImage != null) 'groupImage': groupImage,
      if (settings != null) 'settings': settings,
    },
  );

  Future<ApiResponse<Map<String, dynamic>>> addGroupMember(
    String groupId,
    String userId,
  ) => _groupRequest(
    '/groups/$groupId/members',
    method: 'POST',
    body: {'userId': userId},
  );

  Future<ApiResponse<Map<String, dynamic>>> inviteGroupMember(
    String groupId,
    String userId,
  ) => _groupRequest(
    '/groups/$groupId/invitations',
    method: 'POST',
    body: {'userId': userId},
  );

  Future<ApiResponse<Map<String, dynamic>>> reviewGroupJoinRequest(
    String groupId,
    String userId,
    String action,
  ) => _groupRequest(
    '/groups/$groupId/join-requests/$userId',
    method: 'POST',
    body: {'action': action},
  );

  Future<ApiResponse<Map<String, dynamic>>> removeGroupMember(
    String groupId,
    String userId,
  ) => _groupRequest('/groups/$groupId/members/$userId', method: 'DELETE');

  Future<ApiResponse<Map<String, dynamic>>> setGroupMemberRole(
    String groupId,
    String userId,
    String role,
  ) => _groupRequest(
    '/groups/$groupId/members/$userId/role',
    method: 'PATCH',
    body: {'role': role},
  );

  Future<ApiResponse<Map<String, dynamic>>> muteGroup(
    String groupId,
    int durationHours,
  ) => _groupRequest(
    '/groups/$groupId/mute',
    method: 'PUT',
    body: {'durationHours': durationHours},
  );

  Future<ApiResponse<Map<String, dynamic>>> reportGroup(
    String groupId, {
    required String reason,
    String? details,
  }) => _groupRequest(
    '/groups/$groupId/report',
    method: 'POST',
    body: {'reason': reason, if (details != null) 'details': details},
  );

  Future<ApiResponse<Map<String, dynamic>>> blockGroup(String groupId) =>
      _groupRequest('/groups/$groupId/block', method: 'POST');

  Future<ApiResponse<Map<String, dynamic>>> toggleGroupMessagePin(
    String groupId,
    String messageId,
  ) => _groupRequest('/groups/$groupId/messages/$messageId/pin', method: 'PUT');

  Future<ApiResponse<Map<String, dynamic>>> deleteGroupMessage(
    String groupId,
    String messageId,
  ) => _groupRequest('/groups/$groupId/messages/$messageId', method: 'DELETE');

  Future<ApiResponse<Map<String, dynamic>>> createGroupInviteLink(
    String groupId,
  ) => _groupRequest('/groups/$groupId/invite-link', method: 'POST');

  Future<ApiResponse<Map<String, dynamic>>> transferGroupOwnership(
    String groupId,
    String userId,
  ) => _groupRequest(
    '/groups/$groupId/ownership',
    method: 'POST',
    body: {'userId': userId},
  );

  Future<ApiResponse<Map<String, dynamic>>> toggleGroupMessageReaction(
    String groupId,
    String messageId,
    String emoji,
  ) => _groupRequest(
    '/groups/$groupId/messages/$messageId/reactions',
    method: 'POST',
    body: {'emoji': emoji},
  );

  Future<ApiResponse<Map<String, dynamic>>> leaveGroup(String groupId) =>
      _groupRequest('/groups/$groupId/leave', method: 'POST');

  Future<ApiResponse<Map<String, dynamic>>> deleteGroup(String groupId) =>
      _groupRequest('/groups/$groupId', method: 'DELETE');

  Future<ApiResponse<Map<String, dynamic>>> updateGroupPrivacy(
    String canBeAddedBy,
  ) => _groupRequest(
    '/groups/privacy',
    method: 'PUT',
    body: {'canBeAddedBy': canBeAddedBy},
  );

  Future<ApiResponse<Map<String, dynamic>>> getGroupPrivacy() =>
      _groupRequest('/groups/privacy');

  Future<ApiResponse<Map<String, dynamic>>> getGroupInvitations() =>
      _groupRequest('/groups/invitations');

  Future<ApiResponse<Map<String, dynamic>>> respondToGroupInvitation(
    String groupId,
    String action,
  ) => _groupRequest(
    '/groups/$groupId/invitations/respond',
    method: 'POST',
    body: {'action': action},
  );

  Future<ApiResponse<Map<String, dynamic>>> joinGroupByInviteLink(
    String token,
  ) => _groupRequest('/groups/join/$token', method: 'POST');

  /// ✅ DELETE MESSAGE
  Future<ApiResponse<Map<String, dynamic>>> deleteMessage(
    String messageId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final response = await http.delete(
        Uri.parse('$_baseUrl/$messageId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.deleteMessage',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data);
      } else {
        return ApiResponse(success: false, error: 'Failed to delete message');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> hideChatMedia(
    String messageId,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.post(
        Uri.parse('$_baseUrl/$messageId/hide-media'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      final payload = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(
          success: true,
          data: payload is Map
              ? Map<String, dynamic>.from(payload)
              : <String, dynamic>{},
        );
      }
      return ApiResponse(
        success: false,
        error: payload is Map
            ? payload['error']?.toString()
            : 'Unable to hide media',
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ DELETE CONVERSATION
  Future<ApiResponse<Map<String, dynamic>>> deleteConversation(
    String otherUserId, {
    bool clearMessages = false,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final uri = Uri.parse(
        '$_baseUrl/conversation/$otherUserId?clearMessages=${clearMessages ? 'true' : 'false'}',
      );

      final response = await http.delete(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.deleteConversation',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to delete conversation',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ MARK MESSAGE AS READ
  Future<ApiResponse<Map<String, dynamic>>> markAsRead(String messageId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final response = await http.put(
        Uri.parse('$_baseUrl/$messageId/read'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'MessageService.markAsRead',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        unawaited(refreshUnreadMessageCount());
        return ApiResponse(success: true, data: data);
      } else {
        return ApiResponse(success: false, error: 'Failed to mark as read');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }
}
