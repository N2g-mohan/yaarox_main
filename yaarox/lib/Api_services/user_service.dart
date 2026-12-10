import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'auth_service.dart';
import '../Repositories/user_cache.dart';

/// 👥 User Service
class UserService {
  static final UserService _instance = UserService._internal();

  factory UserService() {
    return _instance;
  }

  UserService._internal();

  final String _baseUrl = '$baseUrl/auth';

  String _responseError(http.Response response, String fallback) {
    try {
      final data = jsonDecode(response.body);
      if (data is Map && data['error'] != null) {
        return data['error'].toString();
      }
    } on FormatException {
      // Use the status-aware fallback when the server does not return JSON.
    }
    return '$fallback (${response.statusCode})';
  }

  /// ✅ GET USER BY ID
  Future<ApiResponse<Map<String, dynamic>>> getUserById(
    String userId, {
    bool forceRefresh = false,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      if (!forceRefresh) {
        final cached = await UserCache().readProfile(userId);
        if (cached != null) return ApiResponse(success: true, data: cached);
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
        final user = Map<String, dynamic>.from(data['user'] ?? {});
        await UserCache().writeProfile(userId, user);
        return ApiResponse(success: true, data: user);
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
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(data),
        );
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
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(data),
        );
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

  Future<ApiResponse<List<Map<String, dynamic>>>> getFollowRequests() async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.get(
        Uri.parse('$_baseUrl/follow-requests'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(
          success: true,
          data: List<Map<String, dynamic>>.from(data['requests'] ?? []),
        );
      }
      return ApiResponse(
        success: false,
        error: _responseError(response, 'Unable to load follow requests'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> approveFollowRequest(
    String requesterId,
    List<String> permissions,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.post(
        Uri.parse('$_baseUrl/follow-requests/$requesterId/approve'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'permissions': permissions}),
      );
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(jsonDecode(response.body)),
        );
      }
      return ApiResponse(
        success: false,
        error: _responseError(response, 'Unable to approve follow request'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> rejectFollowRequest(
    String requesterId,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.delete(
        Uri.parse('$_baseUrl/follow-requests/$requesterId'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(jsonDecode(response.body)),
        );
      }
      return ApiResponse(
        success: false,
        error: _responseError(response, 'Unable to reject follow request'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> hideAccountFromUser(
    String userId,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.post(
        Uri.parse('$_baseUrl/user/$userId/hide-account'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(jsonDecode(response.body)),
        );
      }
      return ApiResponse(
        success: false,
        error: _responseError(response, 'Unable to hide account'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> blockUser(String userId) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.post(
        Uri.parse('$_baseUrl/user/$userId/block'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(jsonDecode(response.body)),
        );
      }
      return ApiResponse(
        success: false,
        error: _responseError(response, 'Unable to block user'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> unhideAccountFromUser(
    String userId,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.delete(
        Uri.parse('$_baseUrl/user/$userId/hide-account'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(jsonDecode(response.body)),
        );
      }
      return ApiResponse(
        success: false,
        error: _responseError(response, 'Unable to unhide account'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> removeFollowConnection(
    String userId,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.delete(
        Uri.parse('$_baseUrl/user/$userId/remove-follow'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(jsonDecode(response.body)),
        );
      }
      return ApiResponse(
        success: false,
        error: _responseError(response, 'Unable to remove follow connection'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> updateFollowerPermissions(
    String followerId,
    List<String> permissions,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.put(
        Uri.parse('$_baseUrl/user/$followerId/profile-permissions'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'permissions': permissions}),
      );
      if (response.statusCode == 200) {
        return ApiResponse(
          success: true,
          data: Map<String, dynamic>.from(jsonDecode(response.body)),
        );
      }
      return ApiResponse(
        success: false,
        error: _responseError(response, 'Unable to update profile permissions'),
        statusCode: response.statusCode,
      );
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
        Uri.parse(
          '$_baseUrl/search/users',
        ).replace(queryParameters: {'query': query.trim()}),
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
        return ApiResponse(
          success: false,
          error: _responseError(response, 'Search failed'),
          statusCode: response.statusCode,
        );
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
      final token = await AuthService.getValidToken();
      final response = await http.get(
        Uri.parse('$_baseUrl/user/$userId/followers'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final followers = List<Map<String, dynamic>>.from(
          data['followers'] ?? [],
        );
        return ApiResponse(success: true, data: followers);
      } else {
        return ApiResponse(
          success: false,
          error: _responseError(response, 'Failed to fetch followers'),
          statusCode: response.statusCode,
        );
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
      final token = await AuthService.getValidToken();
      final response = await http.get(
        Uri.parse('$_baseUrl/user/$userId/following'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final following = List<Map<String, dynamic>>.from(
          data['following'] ?? [],
        );
        return ApiResponse(success: true, data: following);
      } else {
        return ApiResponse(
          success: false,
          error: _responseError(response, 'Failed to fetch following'),
          statusCode: response.statusCode,
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<List<Map<String, dynamic>>>> getNearbyUsers({
    double radiusKm = 10,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/nearby-users?radiusKm=$radiusKm'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(
          success: true,
          data: List<Map<String, dynamic>>.from(data['users'] ?? []),
        );
      }
      final data = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: data['error']?.toString() ?? 'Unable to load nearby users',
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<void>> updateLocation({
    required double latitude,
    required double longitude,
  }) async {
    return _sendLocationRequest(
      http.put(
        Uri.parse('$_baseUrl/location'),
        headers: await _authHeaders(),
        body: jsonEncode({'latitude': latitude, 'longitude': longitude}),
      ),
    );
  }

  Future<ApiResponse<void>> resetLocation() async {
    return _sendLocationRequest(
      http.delete(
        Uri.parse('$_baseUrl/location'),
        headers: await _authHeaders(),
      ),
    );
  }

  Future<Map<String, String>> _authHeaders() async {
    final token = await AuthService.getValidToken();
    return {
      'Authorization': 'Bearer ${token ?? ''}',
      'Content-Type': 'application/json',
    };
  }

  Future<ApiResponse<void>> _sendLocationRequest(
    Future<http.Response> request,
  ) async {
    try {
      final response = await request;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(success: true);
      }
      final data = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: data['error']?.toString() ?? 'Unable to update location',
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }
}
