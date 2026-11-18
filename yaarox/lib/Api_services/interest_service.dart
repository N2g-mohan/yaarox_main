import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_config.dart';
import 'auth_service.dart';
import '../Models/interest_categories.dart';
import '../Repositories/feed_cache.dart';

class InterestPreferences {
  const InterestPreferences({
    required this.interests,
    required this.setupCompleted,
  });

  final List<String> interests;
  final bool setupCompleted;
}

class InterestService {
  final String _baseUrl = '$baseUrl/auth';

  Future<InterestPreferences?> getPreferences() async {
    final response = await AuthService().getProfile(forceRefresh: true);
    if (!response.success || response.data == null) return null;
    final data = response.data!;
    final preferences = InterestPreferences(
      interests: normalizeInterestNames(
        (data['interests'] as List?) ?? const [],
      ),
      setupCompleted: data['interestsSetupCompleted'] == true,
    );
    await _cache(preferences);
    return preferences;
  }

  Future<ApiResponse<InterestPreferences>> savePreferences(
    Iterable<String> interests,
  ) async {
    final token = await AuthService.getValidToken();
    if (token == null) {
      return ApiResponse(success: false, error: 'Authentication required');
    }

    final selected = normalizeInterestNames(interests);
    try {
      final response = await http.put(
        Uri.parse('$_baseUrl/interests'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'interests': selected}),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final preferences = InterestPreferences(
          interests: normalizeInterestNames(
            (body['interests'] as List?) ?? selected,
          ),
          setupCompleted: body['interestsSetupCompleted'] == true,
        );
        await _cache(preferences);
        return ApiResponse(success: true, data: preferences);
      }
      return ApiResponse(
        success: false,
        error: body['error']?.toString() ?? 'Unable to save interests',
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Connection error: $error');
    }
  }

  Future<void> _cache(InterestPreferences preferences) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('content_interests', preferences.interests);
    await prefs.setBool(
      'content_interests_setup_completed',
      preferences.setupCompleted,
    );
    await FeedCache.clearAllCaches();
  }
}
