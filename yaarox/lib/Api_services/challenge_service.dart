import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'challenge_cache_service.dart';
import '../Models/challenge_models.dart';

/// 🏆 Challenge Service — Connected Directly to the Authoritative Backend
class ChallengeService {
  static final ChallengeService _instance = ChallengeService._internal();

  factory ChallengeService() {
    return _instance;
  }

  ChallengeService._internal();

  final String _baseUrl = '$baseUrl/challenges';
  static const Duration _timeout = Duration(seconds: 15);
  final ChallengeCacheService _cache = ChallengeCacheService();

  Future<String> _getCurrentUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('userId') ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService.getValidToken();
    return {
      'Authorization': 'Bearer ${token ?? ''}',
      'Content-Type': 'application/json',
    };
  }

  // ---------------------------------------------------------------------------
  // 1. DISCOVERY & OVERVIEW
  // ---------------------------------------------------------------------------

  /// GET /api/challenges/overview (Protected)
  Future<ApiResponse<ChallengeOverviewResult>> getOverview() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/overview'), headers: headers).timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(response, context: 'ChallengeService.getOverview');
        return ApiResponse(success: false, error: 'Session expired. Please login again.', statusCode: 401);
      }

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: ChallengeOverviewResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch overview', statusCode: response.statusCode);
    } catch (e) {
      if (e is SocketException) {
        return ApiResponse(success: false, error: 'Internet connection not available.');
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/personalized (Protected)
  Future<ApiResponse<List<PersonalizedMissionModel>>> getPersonalizedMissions() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/personalized'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final list = (body['data']?['missions'] as List<dynamic>?)
                ?.map((e) => PersonalizedMissionModel.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            [];
        return ApiResponse(success: true, data: list, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch personalized missions', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/admin-controlled (Protected)
  Future<ApiResponse<List<ChallengeTemplateModel>>> getAdminControlledMissions() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/admin-controlled'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final list = (body['data']?['missions'] as List<dynamic>?)
                ?.map((e) => ChallengeTemplateModel.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            [];
        return ApiResponse(success: true, data: list, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch admin missions', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/my (Protected)
  Future<ApiResponse<List<ChallengeTemplateModel>>> getMyChallenges() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/my'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final list = (body['data'] as List<dynamic>?)?.map((e) {
              final map = Map<String, dynamic>.from(e);
              final challengeData = map['challenge'] is Map<String, dynamic>
                  ? Map<String, dynamic>.from(map['challenge'])
                  : <String, dynamic>{};
              challengeData['isJoined'] = true;
              challengeData['userStatus'] = map['status'];
              challengeData['completedTaskCount'] = map['completedTaskCount'];
              challengeData['totalTaskCount'] = map['totalTaskCount'];
              challengeData['totalRoxReward'] = map['totalRoxEarned'] ?? challengeData['totalRoxReward'];
              challengeData['totalXpReward'] = map['totalXpEarned'] ?? challengeData['totalXpReward'];
              return ChallengeTemplateModel.fromJson(challengeData);
            }).toList() ??
            [];
        return ApiResponse(success: true, data: list, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch user challenges', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId (Protected)
  Future<ApiResponse<ChallengeDetailResult>> getChallengeDetails(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: ChallengeDetailResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch challenge details', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/tasks (Protected)
  Future<ApiResponse<List<ChallengeTaskModel>>> getChallengeTasks(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/tasks'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final list = (body['data']?['tasks'] as List<dynamic>?)
                ?.map((e) => ChallengeTaskModel.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            [];
        return ApiResponse(success: true, data: list, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch tasks', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 2. PARTICIPATION & VERIFICATION
  // ---------------------------------------------------------------------------

  /// POST /api/challenges/:challengeId/join (Protected)
  Future<ApiResponse<Map<String, dynamic>>> joinChallenge(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$_baseUrl/$challengeId/join'),
        headers: headers,
      ).timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(response, context: 'ChallengeService.joinChallenge');
        return ApiResponse(success: false, error: 'Session expired. Please login again.', statusCode: 401);
      }

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to join challenge', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// POST /api/challenges/tasks/:taskId/verify (Protected)
  Future<ApiResponse<TaskVerificationResult>> verifyTask(String taskId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$_baseUrl/tasks/$taskId/verify'),
        headers: headers,
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: TaskVerificationResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Task verification failed', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 3. 7-DAY CHALLENGE
  // ---------------------------------------------------------------------------

  /// GET /api/challenges/:challengeId/7-day/current
  Future<ApiResponse<SevenDayProgressResult>> getSevenDayCurrent(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/7-day/current'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: SevenDayProgressResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to get 7-day current status', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// POST /api/challenges/:challengeId/7-day/complete
  Future<ApiResponse<Map<String, dynamic>>> completeSevenDayCurrent(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(Uri.parse('$_baseUrl/$challengeId/7-day/complete'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to complete day', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/7-day/progress
  Future<ApiResponse<SevenDayProgressResult>> getSevenDayProgress(String challengeId, {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await _cache.getSevenDayProgress(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
    }

    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/7-day/progress'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        await _cache.saveSevenDayProgress(challengeId, data);
        return ApiResponse(success: true, data: SevenDayProgressResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to get 7-day progress', statusCode: response.statusCode);
    } catch (e) {
      final cached = await _cache.getSevenDayProgress(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/7-day/completion-status
  Future<ApiResponse<Map<String, dynamic>>> getSevenDayCompletionStatus(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/7-day/completion-status'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to get 7-day completion status', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// POST /api/challenges/:challengeId/7-day/finalize
  Future<ApiResponse<Map<String, dynamic>>> finalizeSevenDay(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(Uri.parse('$_baseUrl/$challengeId/7-day/finalize'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        await _cache.invalidateSevenDay(challengeId);
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to finalize 7-day challenge', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/7-day/leaderboard
  Future<ApiResponse<List<SevenDayLeaderboardEntry>>> getSevenDayLeaderboard(
    String challengeId, {
    int limit = 20,
    String currentUserId = '',
    bool forceRefresh = false,
  }) async {
    final effectiveUserId = currentUserId.isNotEmpty ? currentUserId : await _getCurrentUserId();

    if (!forceRefresh) {
      final cached = await _cache.getSevenDayLeaderboard(challengeId, currentUserId: effectiveUserId);
      if (cached != null && cached.isNotEmpty) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
    }

    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/7-day/leaderboard?limit=$limit'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final rawData = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        await _cache.saveSevenDayLeaderboard(challengeId, rawData);

        final list = (rawData['leaderboard'] as List<dynamic>?)
                ?.map((e) => SevenDayLeaderboardEntry.fromJson(Map<String, dynamic>.from(e), effectiveUserId))
                .toList() ??
            [];
        return ApiResponse(success: true, data: list, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch 7-day leaderboard', statusCode: response.statusCode);
    } catch (e) {
      final cached = await _cache.getSevenDayLeaderboard(challengeId, currentUserId: effectiveUserId);
      if (cached != null && cached.isNotEmpty) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/7-day/my-rank
  Future<ApiResponse<SevenDayLeaderboardEntry>> getMySevenDayRank(String challengeId, {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await _cache.getMySevenDayRank(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
    }

    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/7-day/my-rank'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        await _cache.saveMySevenDayRank(challengeId, data);
        return ApiResponse(success: true, data: SevenDayLeaderboardEntry.fromJson(data, ''), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch rank', statusCode: response.statusCode);
    } catch (e) {
      final cached = await _cache.getMySevenDayRank(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/7-day/winner
  Future<ApiResponse<ChallengeWinnerResult>> getSevenDayWinner(String challengeId, {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await _cache.getSevenDayWinner(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
    }

    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/7-day/winner'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        await _cache.saveSevenDayWinner(challengeId, data);
        return ApiResponse(success: true, data: ChallengeWinnerResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch 7-day winner', statusCode: response.statusCode);
    } catch (e) {
      final cached = await _cache.getSevenDayWinner(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 4. MONTHLY CHALLENGE (30 Days)
  // ---------------------------------------------------------------------------

  /// GET /api/challenges/:challengeId/monthly/current
  Future<ApiResponse<Map<String, dynamic>>> getMonthlyCurrent(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/monthly/current'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch monthly current', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/monthly/progress
  Future<ApiResponse<MonthlyProgressResult>> getMonthlyProgress(String challengeId, {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await _cache.getMonthlyProgress(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
    }

    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/monthly/progress'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        await _cache.saveMonthlyProgress(challengeId, data);
        return ApiResponse(success: true, data: MonthlyProgressResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch monthly progress', statusCode: response.statusCode);
    } catch (e) {
      final cached = await _cache.getMonthlyProgress(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/monthly/completion-status
  Future<ApiResponse<Map<String, dynamic>>> getMonthlyCompletionStatus(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/monthly/completion-status'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch monthly completion status', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// POST /api/challenges/:challengeId/monthly/complete-day
  Future<ApiResponse<Map<String, dynamic>>> completeMonthlyDay(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(Uri.parse('$_baseUrl/$challengeId/monthly/complete-day'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to complete monthly day', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// POST /api/challenges/:challengeId/monthly/finalize
  Future<ApiResponse<Map<String, dynamic>>> finalizeMonthly(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(Uri.parse('$_baseUrl/$challengeId/monthly/finalize'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        await _cache.invalidateMonthly(challengeId);
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to finalize monthly challenge', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 5. GENERIC LEADERBOARD & RANK
  // ---------------------------------------------------------------------------

  /// GET /api/challenges/:challengeId/leaderboard
  Future<ApiResponse<List<LeaderboardEntryModel>>> getLeaderboard(
    String challengeId, {
    int limit = 20,
    String currentUserId = '',
    bool forceRefresh = false,
  }) async {
    final effectiveUserId = currentUserId.isNotEmpty ? currentUserId : await _getCurrentUserId();

    if (!forceRefresh) {
      final cached = await _cache.getMonthlyLeaderboard(challengeId, currentUserId: effectiveUserId);
      if (cached != null && cached.isNotEmpty) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
    }

    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/leaderboard?limit=$limit'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final rawData = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        await _cache.saveMonthlyLeaderboard(challengeId, rawData);

        final list = (rawData['leaderboard'] as List<dynamic>?)
                ?.map((e) => LeaderboardEntryModel.fromJson(Map<String, dynamic>.from(e), effectiveUserId))
                .toList() ??
            [];
        return ApiResponse(success: true, data: list, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch leaderboard', statusCode: response.statusCode);
    } catch (e) {
      final cached = await _cache.getMonthlyLeaderboard(challengeId, currentUserId: effectiveUserId);
      if (cached != null && cached.isNotEmpty) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/:challengeId/leaderboard/my-rank
  Future<ApiResponse<UserRankModel>> getMyRank(String challengeId, {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await _cache.getMyMonthlyRank(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
    }

    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/$challengeId/leaderboard/my-rank'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        await _cache.saveMyMonthlyRank(challengeId, data);
        return ApiResponse(success: true, data: UserRankModel.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch rank', statusCode: response.statusCode);
    } catch (e) {
      final cached = await _cache.getMyMonthlyRank(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 6. WINNERS
  // ---------------------------------------------------------------------------

  /// GET /api/challenges/:challengeId/winner (or /weekly/winner, /monthly/winner, etc.)
  Future<ApiResponse<ChallengeWinnerResult>> getWinner(String challengeId, {String type = 'challenge', bool forceRefresh = false}) async {
    if (type == 'monthly' && !forceRefresh) {
      final cached = await _cache.getMonthlyWinner(challengeId);
      if (cached != null) {
        return ApiResponse(success: true, data: cached, statusCode: 200);
      }
    }

    try {
      final headers = await _getHeaders();
      String endpoint = '$_baseUrl/$challengeId/winner';
      if (type == 'weekly') endpoint = '$_baseUrl/$challengeId/weekly/winner';
      if (type == 'monthly') endpoint = '$_baseUrl/$challengeId/monthly/winner';
      if (type == 'highest-streak') endpoint = '$_baseUrl/$challengeId/highest-streak/winner';
      if (type == 'luckiest') endpoint = '$_baseUrl/$challengeId/luckiest/winner';
      if (type == 'top-creator') endpoint = '$_baseUrl/$challengeId/top-creator/winner';

      final response = await http.get(Uri.parse(endpoint), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        if (type == 'monthly') {
          await _cache.saveMonthlyWinner(challengeId, data);
        }
        return ApiResponse(success: true, data: ChallengeWinnerResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch winner', statusCode: response.statusCode);
    } catch (e) {
      if (type == 'monthly') {
        final cached = await _cache.getMonthlyWinner(challengeId);
        if (cached != null) {
          return ApiResponse(success: true, data: cached, statusCode: 200);
        }
      }
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 7. QUIZ CHALLENGE FLOW
  // ---------------------------------------------------------------------------

  /// POST /api/challenges/:challengeId/quiz/start
  Future<ApiResponse<QuizStartResult>> startQuiz(String challengeId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(Uri.parse('$_baseUrl/$challengeId/quiz/start'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: QuizStartResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to start quiz', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// POST /api/challenges/:challengeId/quiz/submit
  Future<ApiResponse<QuizSubmitResult>> submitQuiz(String challengeId, List<Map<String, dynamic>> answers) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$_baseUrl/$challengeId/quiz/submit'),
        headers: headers,
        body: jsonEncode({'answers': answers}),
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: QuizSubmitResult.fromJson(data), statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to submit quiz', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 8. ADVANCED CHALLENGE ACTIONS
  // ---------------------------------------------------------------------------

  /// POST /api/challenges/daily/checkin
  Future<ApiResponse<Map<String, dynamic>>> dailyCheckin() async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(Uri.parse('$_baseUrl/daily/checkin'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Daily check-in failed', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// GET /api/challenges/daily/streak
  Future<ApiResponse<Map<String, dynamic>>> getDailyStreak() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/daily/streak'), headers: headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to fetch streak', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// POST /api/challenges/learning/complete
  Future<ApiResponse<Map<String, dynamic>>> completeLearning({
    required String contentId,
    required String contentType,
    int durationMinutes = 1,
  }) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$_baseUrl/learning/complete'),
        headers: headers,
        body: jsonEncode({
          'contentId': contentId,
          'contentType': contentType,
          'durationMinutes': durationMinutes,
        }),
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] is Map<String, dynamic> ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
        return ApiResponse(success: true, data: data, statusCode: 200);
      }

      final error = jsonDecode(response.body);
      return ApiResponse(success: false, error: error['message'] ?? error['error'] ?? 'Failed to record learning progress', statusCode: response.statusCode);
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }
}
