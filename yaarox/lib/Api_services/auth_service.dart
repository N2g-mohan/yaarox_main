import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';

/// 📌 Authentication Service (Singleton)
class AuthService {
  static final AuthService _instance = AuthService._internal();

  factory AuthService() {
    return _instance;
  }

  AuthService._internal();

  final String _baseUrl = '$baseUrl/auth';

  String _mapAuthError(String? error) {
    final message = (error ?? '').trim();
    final normalized = message.toLowerCase();

    if (normalized.contains('user does not exist') ||
        normalized.contains('user not found') ||
        normalized.contains('no user')) {
      return 'User does not exist.';
    }

    if (normalized.contains('wrong username') ||
        normalized.contains('invalid credentials') ||
        normalized.contains('incorrect') ||
        normalized.contains('password')) {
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
  Future<ApiResponse<Map<String, dynamic>>> getProfile() async {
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
        Uri.parse('$_baseUrl/profile'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['user']);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to fetch profile',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ LOGOUT
  Future<ApiResponse<Map<String, dynamic>>> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('token');
      await prefs.remove('userId');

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
}
