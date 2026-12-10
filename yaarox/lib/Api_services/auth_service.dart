import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import '../Repositories/user_cache.dart';
import '../Repositories/feed_cache.dart';

/// 📌 Authentication Service (Singleton)
class AuthService {
  static final AuthService _instance = AuthService._internal();
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static VoidCallback? onSessionExpired;
  static Future<void> Function()? onBeforeLogout;

  factory AuthService() {
    return _instance;
  }

  AuthService._internal();

  final String _baseUrl = '$baseUrl/auth';
  final String _accountLifecycleUrl = '$baseUrl/account';

  String _mapAuthError(String? error) {
    final message = (error ?? '').trim();
    final normalized = message.toLowerCase();

    if (normalized.contains('google sign-in') ||
        normalized.contains('allowed') ||
        normalized.contains('at least') ||
        normalized.contains('must contain') ||
        normalized.contains('sequential') ||
        normalized.contains('repeated') ||
        normalized.contains('common')) {
      return message;
    }

    if (normalized.contains('user does not exist') ||
        normalized.contains('user not found') ||
        normalized.contains('no user')) {
      return 'User does not exist.';
    }

    if (normalized.contains('wrong username') ||
        normalized.contains('invalid credentials') ||
        normalized.contains('incorrect')) {
      return 'Wrong username or password.';
    }

    if (normalized.contains('already exists')) {
      return 'User already exists.';
    }

    if (normalized.contains('server error') ||
        normalized.contains('internal server error') ||
        normalized.contains('failed to fetch') ||
        normalized.contains('formatexception')) {
      return 'Server error.';
    }

    if (normalized.contains('socketexception') ||
        normalized.contains('failed host lookup') ||
        normalized.contains('timed out') ||
        normalized.contains('connection refused') ||
        normalized.contains('network') ||
        normalized.contains('handshake')) {
      return 'Internet connection not available.';
    }

    return message.isNotEmpty ? message : 'Server error.';
  }

  bool _isNoInternetException(Object error) {
    return error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException ||
        error is HttpException;
  }

  static Future<String?> getValidToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    if (token == null || token.isEmpty) {
      await AuthService().logout();
      return null;
    }

    return token;
  }

  static Future<void> handleUnauthorizedResponse(
    http.BaseResponse response, {
    String? context,
  }) async {
    if (response.statusCode != 401) {
      return;
    }

    debugPrint('🚫 401 Unauthorized${context != null ? ' [$context]' : ''}');
    await AuthService().logout();
  }

  /// ✅ SIGNUP
  Future<ApiResponse<Map<String, dynamic>>> signup({
    required String username,
    required String email,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/signup'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'email': email,
          'password': password,
        }),
      );

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);

        // Save token
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', data['token']);
        await prefs.setString('userId', data['user']['id']);

        return ApiResponse(success: true, data: data['user']);
      } else {
        String errorMessage = 'Server error.';
        try {
          final error = jsonDecode(response.body);
          errorMessage = error['error'] ?? 'Server error.';
        } catch (_) {}

        return ApiResponse(success: false, error: _mapAuthError(errorMessage));
      }
    } catch (e) {
      if (_isNoInternetException(e)) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Server error.');
    }
  }

  /// ✅ LOGIN
  Future<ApiResponse<Map<String, dynamic>>> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // Save token and userId
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', data['token']);
        await prefs.setString('userId', data['user']['id']);

        return ApiResponse(success: true, data: data['user']);
      } else {
        String errorMessage = 'Server error.';
        try {
          final error = jsonDecode(response.body);
          errorMessage = error['error'] ?? 'Server error.';
        } catch (_) {}

        return ApiResponse(success: false, error: _mapAuthError(errorMessage));
      }
    } catch (e) {
      if (_isNoInternetException(e)) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Server error.');
    }
  }

  /// ✅ GET PROFILE (Protected)
  Future<ApiResponse<Map<String, dynamic>>> getProfile({
    bool forceRefresh = false,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final userId = prefs.getString('userId');

      debugPrint(
        '🔑 getProfile token: ${token != null ? '${token.substring(0, token.length > 20 ? 20 : token.length)}...' : 'NULL'}',
      );

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      if (!forceRefresh && userId != null && userId.isNotEmpty) {
        final cached = await UserCache().readProfile(userId);
        if (cached != null) return ApiResponse(success: true, data: cached);
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/profile'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      debugPrint('📡 getProfile status: ${response.statusCode}');

      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.getProfile',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final user = Map<String, dynamic>.from(data['user'] ?? {});
        if (userId != null && userId.isNotEmpty) {
          await UserCache().writeProfile(userId, user);
        }
        return ApiResponse(success: true, data: user);
      } else {
        String errorMsg = 'Failed to fetch profile (${response.statusCode})';
        try {
          final errBody = jsonDecode(response.body);
          errorMsg = errBody['error'] ?? errBody['message'] ?? errorMsg;
        } catch (_) {}
        debugPrint('❌ getProfile error body: ${response.body}');
        return ApiResponse(success: false, error: errorMsg);
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ LOGOUT
  Future<ApiResponse<Map<String, dynamic>>> logout() async {
    try {
      try {
        await onBeforeLogout?.call();
      } catch (error) {
        debugPrint('Push token logout cleanup failed: $error');
      }
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      if (token != null && token.isNotEmpty) {
        try {
          await http.put(
            Uri.parse('$_baseUrl/presence'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'isActive': false}),
          );
        } catch (error) {
          debugPrint('Presence logout update failed: $error');
        }
      }
      const authKeys = [
        'token',
        'refreshToken',
        'accessToken',
        'userId',
        'session',
        'auth',
        'rememberMe',
      ];

      for (final key in authKeys) {
        await prefs.remove(key);
      }

      await UserCache().invalidate();
      await FeedCache.clearAllCaches();
      await prefs.setBool('isLoggedIn', false);
      onSessionExpired?.call();

      return ApiResponse(
        success: true,
        data: {'message': 'Logged out successfully'},
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Logout error: $e');
    }
  }

  /// ✅ Check if user is logged in
  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    return token != null && token.isNotEmpty;
  }

  /// ✅ Get stored token
  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  /// ✅ Get stored userId
  Future<String?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('userId');
  }

  Future<ApiResponse<Map<String, dynamic>>> getAccountLifecycleStatus() async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required.');
      }

      final response = await http.get(
        Uri.parse('$_accountLifecycleUrl/status'),
        headers: {'Authorization': 'Bearer $token'},
      );
      final body = Map<String, dynamic>.from(jsonDecode(response.body));
      if (response.statusCode == 200) {
        return ApiResponse(success: true, data: body);
      }
      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.getAccountLifecycleStatus',
        );
      }
      return ApiResponse(
        success: false,
        error: body['message']?.toString() ?? 'Unable to load account status.',
      );
    } catch (error) {
      return ApiResponse(
        success: false,
        error: 'Unable to load account status: $error',
      );
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> deactivateAccount({
    required String reason,
    String? customReason,
    String? password,
    String? googleIdToken,
  }) async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required.');
      }

      final response = await http.post(
        Uri.parse('$_accountLifecycleUrl/deactivate'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'reason': reason,
          if (customReason != null) 'customReason': customReason,
          if (password != null) 'password': password,
          if (googleIdToken != null) 'googleIdToken': googleIdToken,
        }),
      );
      final body = Map<String, dynamic>.from(jsonDecode(response.body));
      if (response.statusCode == 200) {
        return ApiResponse(success: true, data: body);
      }
      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.deactivateAccount',
        );
      }
      return ApiResponse(
        success: false,
        error: body['message']?.toString() ?? 'Unable to deactivate account.',
        data: body,
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(
        success: false,
        error: 'Unable to deactivate account: $error',
      );
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> reactivateAccount() async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required.');
      }

      final response = await http.post(
        Uri.parse('$_accountLifecycleUrl/reactivate'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      final body = Map<String, dynamic>.from(jsonDecode(response.body));
      if (response.statusCode == 200) {
        final replacementToken = body['token']?.toString();
        if (replacementToken == null || replacementToken.isEmpty) {
          return ApiResponse(
            success: false,
            error:
                'Account was reactivated but the session could not be renewed.',
          );
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', replacementToken);
        await UserCache().invalidate();
        await FeedCache.clearAllCaches();
        return ApiResponse(success: true, data: body);
      }
      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.reactivateAccount',
        );
      }
      return ApiResponse(
        success: false,
        error: body['message']?.toString() ?? 'Unable to reactivate account.',
        data: body,
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(
        success: false,
        error: 'Unable to reactivate account: $error',
      );
    }
  }

  /// ✅ UPDATE CHAT SECURITY SETTINGS (Protected)
  Future<ApiResponse<Map<String, dynamic>>> updateChatSecurity({
    bool? chatScreenshotProtection,
    bool? chatSeenStatus,
    bool? showActiveStatus,
    bool? chatAutoDelete,
    int? chatAutoDeleteMinutes,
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

      final payload = <String, dynamic>{};
      if (chatScreenshotProtection != null) {
        payload['chatScreenshotProtection'] = chatScreenshotProtection;
      }
      if (chatSeenStatus != null) {
        payload['chatSeenStatus'] = chatSeenStatus;
      }
      if (showActiveStatus != null) {
        payload['showActiveStatus'] = showActiveStatus;
      }
      if (chatAutoDelete != null) {
        payload['chatAutoDelete'] = chatAutoDelete;
      }
      if (chatAutoDeleteMinutes != null) {
        payload['chatAutoDeleteMinutes'] = chatAutoDeleteMinutes;
      }

      if (payload.isEmpty) {
        return ApiResponse(success: false, error: 'No chat setting provided');
      }

      final response = await http.put(
        Uri.parse('$_baseUrl/chat-security'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.updateChatSecurity',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['chatSecurity'] ?? data);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: error['error'] ?? 'Failed to update chat security settings',
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> getChatSecuritySettings() async {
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
        Uri.parse('$_baseUrl/chat-security'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.getChatSecuritySettings',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }
      final body = Map<String, dynamic>.from(jsonDecode(response.body));
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(body['chatSecurity'] as Map? ?? {}),
        );
      }
      return ApiResponse(
        success: false,
        error: body['error']?.toString() ?? 'Unable to load chat settings',
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(
        success: false,
        error: 'Unable to load chat settings: $error',
      );
    }
  }

  /// ✅ UPDATE PROFILE (Protected)
  Future<ApiResponse<Map<String, dynamic>>> updateProfile({
    String? username,
    String? fullName,
    String? bio,
    String? gender,
    String? dateOfBirth,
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

      final response = await http.put(
        Uri.parse('$_baseUrl/profile'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          if (username != null) 'username': username,
          if (fullName != null) 'fullName': fullName,
          if (bio != null) 'bio': bio,
          if (gender != null) 'gender': gender,
          if (dateOfBirth != null) 'dateOfBirth': dateOfBirth,
        }),
      );

      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.updateProfile',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['user']);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to update profile',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> updateProfileVisibility(
    bool isPrivate,
  ) async {
    try {
      final token = await getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.put(
        Uri.parse('$_baseUrl/profile-visibility'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'isPrivate': isPrivate}),
      );
      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.updateProfileVisibility',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(jsonDecode(response.body)),
        );
      }
      final errorBody = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: errorBody is Map && errorBody['error'] != null
            ? errorBody['error'].toString()
            : 'Unable to update profile visibility (${response.statusCode})',
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> requestVerification() async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final response = await http.post(
        Uri.parse('$_baseUrl/request-verification'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'verificationType': 'identity'}),
      );

      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.requestVerification',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['data'] ?? {});
      }

      final error = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error:
            error['message'] ??
            error['error'] ??
            'Failed to request verification',
      );
    } catch (e) {
      if (_isNoInternetException(e)) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> cancelVerificationRequest({
    required String reason,
  }) async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final response = await http.post(
        Uri.parse('$_baseUrl/cancel-verification-request'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'reason': reason}),
      );

      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.cancelVerificationRequest',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(body['data'] ?? {}),
        );
      }

      return ApiResponse(
        success: false,
        error:
            body['message'] ??
            body['error'] ??
            'Failed to cancel verification request',
      );
    } catch (e) {
      if (_isNoInternetException(e)) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ CHANGE PASSWORD (Protected)
  Future<ApiResponse<Map<String, dynamic>>> changePassword({
    required String currentPassword,
    required String newPassword,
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

      final response = await http.post(
        Uri.parse('$_baseUrl/change-password'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        }),
      );

      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.changePassword',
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
          error: error['error'] ?? 'Failed to change password',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ FORGOT PASSWORD
  Future<ApiResponse<Map<String, dynamic>>> forgotPassword({
    required String usernameOrEmail,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/forgot-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'usernameOrEmail': usernameOrEmail}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to request password reset',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ RESET PASSWORD
  Future<ApiResponse<Map<String, dynamic>>> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/reset-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'resetToken': resetToken,
          'newPassword': newPassword,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to reset password',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ UPLOAD PROFILE PICTURE (Multipart)
  Future<ApiResponse<Map<String, dynamic>>> uploadProfilePicture(
    File imageFile,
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

      // Create multipart request
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/profile/picture'),
      );

      // Add headers
      request.headers['Authorization'] = 'Bearer $token';

      // Add file - let backend handle MIME type detection
      request.files.add(
        await http.MultipartFile.fromPath('profilePicture', imageFile.path),
      );

      // Send request with extended timeout for large files
      final response = await request.send().timeout(
        const Duration(seconds: 120), // 2 minutes timeout
        onTimeout: () {
          throw TimeoutException('Upload timed out after 120 seconds');
        },
      );
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 401) {
        await handleUnauthorizedResponse(
          response,
          context: 'AuthService.uploadProfilePicture',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(responseBody);
        return ApiResponse(success: true, data: data['user']);
      } else {
        final error = jsonDecode(responseBody);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to upload profile picture',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Upload error: $e');
    }
  }

  /// ✅ GOOGLE AUTH (Login / Signup)
  Future<ApiResponse<Map<String, dynamic>>> googleAuth({
    required String idToken,
    String? username,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/google'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'idToken': idToken,
          if (username != null && username.isNotEmpty) 'username': username,
        }),
      );

      final bodyData = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (bodyData['success'] == true) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('token', bodyData['token']);
          await prefs.setString('userId', bodyData['user']['id']);

          return ApiResponse(
            success: true,
            data: Map<String, dynamic>.from(bodyData),
          );
        } else if (bodyData['requiresLinking'] == true) {
          return ApiResponse(
            success: false,
            data: Map<String, dynamic>.from(bodyData),
            error: bodyData['message'] ?? 'Account linking required.',
          );
        }
      }

      String errorMessage =
          bodyData['error'] ?? bodyData['message'] ?? 'Server error.';
      return ApiResponse(success: false, error: _mapAuthError(errorMessage));
    } catch (e) {
      if (_isNoInternetException(e)) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Server error.');
    }
  }

  /// ✅ LINK GOOGLE ACCOUNT
  Future<ApiResponse<Map<String, dynamic>>> linkGoogleAccount({
    required String idToken,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/google/link'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'idToken': idToken}),
      );

      final bodyData = jsonDecode(response.body);

      if (response.statusCode == 200 && bodyData['success'] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', bodyData['token']);
        await prefs.setString('userId', bodyData['user']['id']);

        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(bodyData['user']),
        );
      }

      String errorMessage =
          bodyData['error'] ??
          bodyData['message'] ??
          'Failed to link Google account.';
      return ApiResponse(success: false, error: _mapAuthError(errorMessage));
    } catch (e) {
      if (_isNoInternetException(e)) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Server error.');
    }
  }

  /// ✅ SETUP PASSWORD (Optional password creation for Google users)
  Future<ApiResponse<Map<String, dynamic>>> setupPassword({
    required String password,
  }) async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final response = await http.post(
        Uri.parse('$_baseUrl/setup-password'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'password': password}),
      );

      final bodyData = jsonDecode(response.body);

      if (response.statusCode == 200 && bodyData['success'] == true) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(bodyData['user']),
        );
      }

      String errorMessage =
          bodyData['error'] ?? bodyData['message'] ?? 'Failed to set password.';
      return ApiResponse(success: false, error: _mapAuthError(errorMessage));
    } catch (e) {
      if (_isNoInternetException(e)) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Server error.');
    }
  }
}
