import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'auth_service.dart';

/// 👥 User Service
class UserService {
  static final UserService _instance = UserService._internal();

  factory UserService() {
    return _instance;
  }

  UserService._internal();

  final String _baseUrl = '$baseUrl/auth';

  /// ✅ GET USER BY ID
  Future<ApiResponse<Map<String, dynamic>>> getUserById(String userId) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/user/$userId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'UserService.getUserById',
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
        String errorMsg = 'Failed to fetch user (${response.statusCode})';
        try {
          final errData = jsonDecode(response.body);
          if (errData['error'] != null) {
            errorMsg = errData['error'].toString();
          }
        } catch (_) {}
        return ApiResponse(success: false, error: errorMsg);
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ FOLLOW USER
  Future<ApiResponse<Map<String, dynamic>>> followUser(String userId) async {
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
        Uri.parse('$_baseUrl/user/$userId/follow'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'UserService.followUser',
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
          error: error['error'] ?? 'Failed to follow user',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ UNFOLLOW USER
  Future<ApiResponse<Map<String, dynamic>>> unfollowUser(String userId) async {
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
        Uri.parse('$_baseUrl/user/$userId/unfollow'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'UserService.unfollowUser',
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
          error: error['error'] ?? 'Failed to unfollow user',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ SEARCH USERS
  Future<ApiResponse<List<Map<String, dynamic>>>> searchUsers(
    String query,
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
        Uri.parse('$_baseUrl/search/users?query=$query'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'UserService.searchUsers',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final users = List<Map<String, dynamic>>.from(data['users'] ?? []);
        return ApiResponse(success: true, data: users);
      } else {
        return ApiResponse(success: false, error: 'Search failed');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET FOLLOWERS
  Future<ApiResponse<List<Map<String, dynamic>>>> getFollowers(
    String userId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/user/$userId/followers'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final followers = List<Map<String, dynamic>>.from(
          data['followers'] ?? [],
        );
        return ApiResponse(success: true, data: followers);
      } else {
        return ApiResponse(success: false, error: 'Failed to fetch followers');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET FOLLOWING
  Future<ApiResponse<List<Map<String, dynamic>>>> getFollowing(
    String userId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/user/$userId/following'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final following = List<Map<String, dynamic>>.from(
          data['following'] ?? [],
        );
        return ApiResponse(success: true, data: following);
      } else {
        return ApiResponse(success: false, error: 'Failed to fetch following');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }
}
