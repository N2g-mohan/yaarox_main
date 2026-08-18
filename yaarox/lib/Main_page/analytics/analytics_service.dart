import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../Api_services/api_config.dart';
import '../../Api_services/auth_service.dart';

class AnalyticsService {
  Future<Map<String, dynamic>> fetchOwnerAnalytics() async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return {};
      }
      final postResponse = await http.get(
        Uri.parse('$baseUrl/analytics/user/posts'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (postResponse.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          postResponse,
          context: 'AnalyticsService.fetchOwnerAnalytics',
        );
        return {};
      }
      final reelResponse = await http.get(
        Uri.parse('$baseUrl/analytics/user/reels'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (reelResponse.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          reelResponse,
          context: 'AnalyticsService.fetchOwnerAnalytics',
        );
        return {};
      }

      if (postResponse.statusCode == 200 && reelResponse.statusCode == 200) {
        final postBody = jsonDecode(postResponse.body);
        final reelBody = jsonDecode(reelResponse.body);
        final postAnalytics = postBody['analytics'] ?? {};
        final reelAnalytics = reelBody['analytics'] ?? {};
        final postSummary =
            (postAnalytics['summary'] as Map<String, dynamic>?) ?? {};
        final reelSummary =
            (reelAnalytics['summary'] as Map<String, dynamic>?) ?? {};

        final combined = {
          'summary': {
            'totalViews':
                (postSummary['totalViews'] ?? 0) +
                (reelSummary['totalViews'] ?? 0),
            'uniqueViewers':
                (postSummary['uniqueViewers'] ?? 0) +
                (reelSummary['uniqueViewers'] ?? 0),
            'likes': (postSummary['likes'] ?? 0) + (reelSummary['likes'] ?? 0),
            'comments':
                (postSummary['comments'] ?? 0) + (reelSummary['comments'] ?? 0),
            'shares':
                (postSummary['shares'] ?? 0) + (reelSummary['shares'] ?? 0),
            'saves': (postSummary['saves'] ?? 0) + (reelSummary['saves'] ?? 0),
            'totalWatchTime':
                (postSummary['totalWatchTime'] ?? 0) +
                (reelSummary['totalWatchTime'] ?? 0),
            'averageWatchTime':
                (((postSummary['averageWatchTime'] ?? 0) +
                            (reelSummary['averageWatchTime'] ?? 0)) /
                        2)
                    .toDouble(),
            'completionRate':
                (((postSummary['completionRate'] ?? 0) +
                            (reelSummary['completionRate'] ?? 0)) /
                        2)
                    .toDouble(),
            'rewatchCount':
                (postSummary['rewatchCount'] ?? 0) +
                (reelSummary['rewatchCount'] ?? 0),
            'engagementRate':
                (((postSummary['engagementRate'] ?? 0) +
                            (reelSummary['engagementRate'] ?? 0)) /
                        2)
                    .toDouble(),
            'dailyGrowth':
                (postSummary['dailyGrowth'] ?? 0) +
                (reelSummary['dailyGrowth'] ?? 0),
          },
          'audience': {
            'newViewers':
                (postAnalytics['audience']?['newViewers'] ?? 0) +
                (reelAnalytics['audience']?['newViewers'] ?? 0),
            'returningViewers':
                (postAnalytics['audience']?['returningViewers'] ?? 0) +
                (reelAnalytics['audience']?['returningViewers'] ?? 0),
          },
        };
        return combined;
      }
      return {};
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>> fetchReelAnalytics({String? reelId}) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return {};
      }
      final uri = reelId == null || reelId.isEmpty
          ? Uri.parse('$baseUrl/analytics/reel/')
          : Uri.parse('$baseUrl/analytics/reel/$reelId');
      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'AnalyticsService.fetchReelAnalytics',
        );
        return {};
      }
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['analytics'] ?? {};
      }
      return {};
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>> fetchPostAnalytics({String? postId}) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return {};
      }
      final uri = postId == null || postId.isEmpty
          ? Uri.parse('$baseUrl/analytics/post/')
          : Uri.parse('$baseUrl/analytics/post/$postId');
      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'AnalyticsService.fetchPostAnalytics',
        );
        return {};
      }
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['analytics'] ?? {};
      }
      return {};
    } catch (_) {
      return {};
    }
  }
}
