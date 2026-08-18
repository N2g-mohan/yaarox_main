import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'auth_service.dart';

/// 🏆 Challenge Service
class ChallengeService {
  static final ChallengeService _instance = ChallengeService._internal();

  factory ChallengeService() {
    return _instance;
  }

  ChallengeService._internal();

  final String _baseUrl = '$baseUrl/challenges';

  Future<ApiResponse<Map<String, dynamic>>> getOverview() async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/overview'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ChallengeService.getOverview',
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
          data: Map<String, dynamic>.from(data['data'] ?? {}),
        );
      }

      final error = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: error['error'] ?? 'Failed to fetch challenge overview',
      );
    } catch (e) {
      if (e is SocketException) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> getProgress() async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/progress'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ChallengeService.getProgress',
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
          data: Map<String, dynamic>.from(data['data'] ?? {}),
        );
      }

      final error = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: error['error'] ?? 'Failed to fetch challenge progress',
      );
    } catch (e) {
      if (e is SocketException) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> claimChallengeReward(
    String challengeId,
  ) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.post(
        Uri.parse('$_baseUrl/$challengeId/claim'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ChallengeService.claimChallengeReward',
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
          data: Map<String, dynamic>.from(data['data'] ?? {}),
        );
      }

      final error = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: error['error'] ?? 'Failed to claim reward',
      );
    } catch (e) {
      if (e is SocketException) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> updateChallengeProgress(
    String challengeId, {
    int? delta,
    int? currentProgress,
    bool markCompleted = false,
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
        Uri.parse('$_baseUrl/$challengeId/progress'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          if (delta != null) 'delta': delta,
          if (currentProgress != null) 'currentProgress': currentProgress,
          if (markCompleted) 'markCompleted': markCompleted,
        }),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ChallengeService.updateChallengeProgress',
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
          data: Map<String, dynamic>.from(data['data'] ?? {}),
        );
      }

      final error = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: error['error'] ?? 'Failed to update challenge progress',
      );
    } catch (e) {
      if (e is SocketException) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> resetChallenges() async {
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
        Uri.parse('$_baseUrl/reset'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ChallengeService.resetChallenges',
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
          data: Map<String, dynamic>.from(data['data'] ?? {}),
        );
      }

      final error = jsonDecode(response.body);
      return ApiResponse(
        success: false,
        error: error['error'] ?? 'Failed to reset challenges',
      );
    } catch (e) {
      if (e is SocketException) {
        return ApiResponse(
          success: false,
          error: 'Internet connection not available.',
        );
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }
}
