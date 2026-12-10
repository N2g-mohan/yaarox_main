import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() => _instance;

  NotificationService._internal();

  final String _baseUrl = '$baseUrl/notifications';

  Future<ApiResponse<List<Map<String, dynamic>>>> getNotifications({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
    String? before,
    String? beforeId,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.get(
        Uri.parse(_baseUrl).replace(
          queryParameters: {
            'page': '$page',
            'limit': '$limit',
            if (unreadOnly) 'unread': 'true',
            if (before != null) 'before': before,
            if (beforeId != null) 'beforeId': beforeId,
          },
        ),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'NotificationService.getNotifications',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }
      if (response.statusCode != 200) {
        return ApiResponse(
          success: false,
          error: _errorMessage(response, 'Failed to fetch notifications'),
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final notifications = List<Map<String, dynamic>>.from(
        data['notifications'] ?? const [],
      );
      final pagination = Map<String, dynamic>.from(
        data['pagination'] ?? const {},
      );
      return ApiResponse(
        success: true,
        data: notifications,
        hasMore: pagination['hasMore'] == true,
        metadata: pagination,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Connection error: $error');
    }
  }

  Future<ApiResponse<int>> getUnreadCount() async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.get(
        Uri.parse('$_baseUrl/unread-count'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'NotificationService.getUnreadCount',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }
      if (response.statusCode != 200) {
        return ApiResponse(
          success: false,
          error: _errorMessage(response, 'Failed to fetch unread count'),
        );
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return ApiResponse(
        success: true,
        data: (data['unreadCount'] as num?)?.toInt() ?? 0,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Connection error: $error');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> markAsRead(
    String notificationId, {
    bool isRead = true,
  }) async {
    return _requestMap(
      http.put(
        Uri.parse('$_baseUrl/$notificationId/read'),
        headers: await _authorizedJsonHeaders(),
        body: jsonEncode({'isRead': isRead}),
      ),
      context: 'NotificationService.markAsRead',
      fallback: 'Failed to update notification',
    );
  }

  Future<ApiResponse<Map<String, dynamic>>> markAllAsRead() async {
    return _requestMap(
      http.put(
        Uri.parse('$_baseUrl/read-all'),
        headers: await _authorizedJsonHeaders(),
      ),
      context: 'NotificationService.markAllAsRead',
      fallback: 'Failed to mark notifications as read',
    );
  }

  Future<ApiResponse<Map<String, dynamic>>> deleteNotification(
    String id,
  ) async {
    return _requestMap(
      http.delete(
        Uri.parse('$_baseUrl/$id'),
        headers: await _authorizedJsonHeaders(),
      ),
      context: 'NotificationService.deleteNotification',
      fallback: 'Failed to delete notification',
    );
  }

  Future<ApiResponse<Map<String, dynamic>>> getPreferences() async {
    return _requestMap(
      http.get(
        Uri.parse('$_baseUrl/preferences'),
        headers: await _authorizedJsonHeaders(),
      ),
      context: 'NotificationService.getPreferences',
      fallback: 'Failed to load notification preferences',
      dataKey: 'preferences',
    );
  }

  Future<ApiResponse<Map<String, dynamic>>> savePreferences(
    Map<String, dynamic> preferences,
  ) async {
    return _requestMap(
      http.put(
        Uri.parse('$_baseUrl/preferences'),
        headers: await _authorizedJsonHeaders(),
        body: jsonEncode(preferences),
      ),
      context: 'NotificationService.savePreferences',
      fallback: 'Failed to save notification preferences',
      dataKey: 'preferences',
    );
  }

  Future<ApiResponse<Map<String, dynamic>>> registerDevice({
    required String token,
    String? platform,
  }) async {
    return _requestMap(
      http.post(
        Uri.parse('$_baseUrl/devices'),
        headers: await _authorizedJsonHeaders(),
        body: jsonEncode({
          'token': token,
          'platform': platform ?? _currentPlatform,
        }),
      ),
      context: 'NotificationService.registerDevice',
      fallback: 'Failed to register push device',
    );
  }

  Future<ApiResponse<Map<String, dynamic>>> removeDevice(String token) async {
    return _requestMap(
      http.delete(
        Uri.parse('$_baseUrl/devices'),
        headers: await _authorizedJsonHeaders(),
        body: jsonEncode({'token': token}),
      ),
      context: 'NotificationService.removeDevice',
      fallback: 'Failed to remove push device',
    );
  }

  Stream<Map<String, dynamic>> watchEvents() async* {
    while (true) {
      final token = await AuthService.getValidToken();
      if (token == null) return;

      final client = http.Client();
      try {
        final request = http.Request('GET', Uri.parse('$_baseUrl/stream'))
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = 'text/event-stream';
        final response = await client
            .send(request)
            .timeout(const Duration(seconds: 30));
        if (response.statusCode == 401) {
          await AuthService.handleUnauthorizedResponse(
            http.Response('', 401),
            context: 'NotificationService.watchEvents',
          );
          return;
        }
        if (response.statusCode != 200) {
          throw HttpException(
            'Notification event stream returned ${response.statusCode}',
          );
        }

        await for (final line
            in response.stream
                .transform(utf8.decoder)
                .transform(const LineSplitter())) {
          if (!line.startsWith('data:')) continue;
          final value = jsonDecode(line.substring(5).trim());
          if (value is Map<String, dynamic>) yield value;
        }
      } catch (error) {
        debugPrint('Notification stream disconnected: $error');
      } finally {
        client.close();
      }
      await Future<void>.delayed(const Duration(seconds: 3));
    }
  }

  String get _currentPlatform {
    if (kIsWeb) return 'web';
    return Platform.isIOS ? 'ios' : 'android';
  }

  Future<Map<String, String>> _authorizedJsonHeaders() async {
    final token = await AuthService.getValidToken();
    if (token == null) throw StateError('Authentication required');
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<ApiResponse<Map<String, dynamic>>> _requestMap(
    Future<http.Response> request, {
    required String context,
    required String fallback,
    String? dataKey,
  }) async {
    try {
      final response = await request;
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: context,
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return ApiResponse(
          success: false,
          error: _errorMessage(response, fallback),
        );
      }
      final body = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      final value = dataKey == null ? body : body[dataKey];
      return ApiResponse(
        success: true,
        data: value is Map ? Map<String, dynamic>.from(value) : body,
        metadata: body,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Connection error: $error');
    }
  }

  String _errorMessage(http.Response response, String fallback) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return body['error']?.toString() ??
          body['message']?.toString() ??
          fallback;
    } catch (_) {
      return fallback;
    }
  }
}
