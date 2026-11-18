import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'auth_service.dart';

/// 💬 Messages Service
class MessageService {
  static final MessageService _instance = MessageService._internal();

  factory MessageService() {
    return _instance;
  }

  MessageService._internal();

  final String _baseUrl = '$baseUrl/messages';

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
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/upload'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['type'] = resolvedType;
      request.files.add(await http.MultipartFile.fromPath('file', file.path));

      final response = await request.send();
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
        return ApiResponse(success: true, data: data);
      } else {
        return ApiResponse(success: false, error: 'Failed to mark as read');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }
}
