import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../Models/challenge_models.dart';

/// ⚡ Challenge Cache Service
/// Caches 7-day and monthly challenge leaderboard, progress, rank, and winner data
/// to prevent direct redundant backend hits and serve fast cached data everywhere.
class ChallengeCacheService {
  static final ChallengeCacheService _instance = ChallengeCacheService._internal();
  factory ChallengeCacheService() => _instance;
  ChallengeCacheService._internal();

  static const String _sevenDayPrefix = 'cache_7day_';
  static const String _monthlyPrefix = 'cache_monthly_';
  static const Duration defaultTtl = Duration(minutes: 5);

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  // ---------------------------------------------------------------------------
  // 7-DAY CHALLENGE CACHING
  // ---------------------------------------------------------------------------

  /// Read 7-Day progress from cache if valid
  Future<SevenDayProgressResult?> getSevenDayProgress(String challengeId, {Duration ttl = defaultTtl}) async {
    final raw = await _readJson('${_sevenDayPrefix}progress_$challengeId', ttl);
    if (raw != null) {
      try {
        return SevenDayProgressResult.fromJson(raw);
      } catch (_) {}
    }
    return null;
  }

  /// Save 7-Day progress to cache
  Future<void> saveSevenDayProgress(String challengeId, Map<String, dynamic> data) async {
    await _writeJson('${_sevenDayPrefix}progress_$challengeId', data);
  }

  /// Read 7-Day leaderboard from cache if valid
  Future<List<SevenDayLeaderboardEntry>?> getSevenDayLeaderboard(
    String challengeId, {
    String currentUserId = '',
    Duration ttl = defaultTtl,
  }) async {
    final raw = await _readJson('${_sevenDayPrefix}lb_$challengeId', ttl);
    if (raw != null && raw['leaderboard'] is List) {
      try {
        final list = (raw['leaderboard'] as List)
            .map((e) => SevenDayLeaderboardEntry.fromJson(Map<String, dynamic>.from(e), currentUserId))
            .toList();
        return list;
      } catch (_) {}
    }
    return null;
  }

  /// Save 7-Day leaderboard to cache
  Future<void> saveSevenDayLeaderboard(String challengeId, Map<String, dynamic> data) async {
    await _writeJson('${_sevenDayPrefix}lb_$challengeId', data);
  }

  /// Read 7-Day my-rank from cache
  Future<SevenDayLeaderboardEntry?> getMySevenDayRank(String challengeId, {Duration ttl = defaultTtl}) async {
    final raw = await _readJson('${_sevenDayPrefix}myrank_$challengeId', ttl);
    if (raw != null) {
      try {
        return SevenDayLeaderboardEntry.fromJson(raw, '');
      } catch (_) {}
    }
    return null;
  }

  /// Save 7-Day my-rank
  Future<void> saveMySevenDayRank(String challengeId, Map<String, dynamic> data) async {
    await _writeJson('${_sevenDayPrefix}myrank_$challengeId', data);
  }

  /// Read 7-Day winner from cache
  Future<ChallengeWinnerResult?> getSevenDayWinner(String challengeId, {Duration ttl = defaultTtl}) async {
    final raw = await _readJson('${_sevenDayPrefix}winner_$challengeId', ttl);
    if (raw != null) {
      try {
        return ChallengeWinnerResult.fromJson(raw);
      } catch (_) {}
    }
    return null;
  }

  /// Save 7-Day winner to cache
  Future<void> saveSevenDayWinner(String challengeId, Map<String, dynamic> data) async {
    await _writeJson('${_sevenDayPrefix}winner_$challengeId', data);
  }

  // ---------------------------------------------------------------------------
  // MONTHLY CHALLENGE CACHING
  // ---------------------------------------------------------------------------

  /// Read Monthly progress from cache
  Future<MonthlyProgressResult?> getMonthlyProgress(String challengeId, {Duration ttl = defaultTtl}) async {
    final raw = await _readJson('${_monthlyPrefix}progress_$challengeId', ttl);
    if (raw != null) {
      try {
        return MonthlyProgressResult.fromJson(raw);
      } catch (_) {}
    }
    return null;
  }

  /// Save Monthly progress to cache
  Future<void> saveMonthlyProgress(String challengeId, Map<String, dynamic> data) async {
    await _writeJson('${_monthlyPrefix}progress_$challengeId', data);
  }

  /// Read Monthly leaderboard from cache
  Future<List<LeaderboardEntryModel>?> getMonthlyLeaderboard(
    String challengeId, {
    String currentUserId = '',
    Duration ttl = defaultTtl,
  }) async {
    final raw = await _readJson('${_monthlyPrefix}lb_$challengeId', ttl);
    if (raw != null && raw['leaderboard'] is List) {
      try {
        final list = (raw['leaderboard'] as List)
            .map((e) => LeaderboardEntryModel.fromJson(Map<String, dynamic>.from(e), currentUserId))
            .toList();
        return list;
      } catch (_) {}
    }
    return null;
  }

  /// Save Monthly leaderboard to cache
  Future<void> saveMonthlyLeaderboard(String challengeId, Map<String, dynamic> data) async {
    await _writeJson('${_monthlyPrefix}lb_$challengeId', data);
  }

  /// Read Monthly user rank from cache
  Future<UserRankModel?> getMyMonthlyRank(String challengeId, {Duration ttl = defaultTtl}) async {
    final raw = await _readJson('${_monthlyPrefix}myrank_$challengeId', ttl);
    if (raw != null) {
      try {
        return UserRankModel.fromJson(raw);
      } catch (_) {}
    }
    return null;
  }

  /// Save Monthly user rank to cache
  Future<void> saveMyMonthlyRank(String challengeId, Map<String, dynamic> data) async {
    await _writeJson('${_monthlyPrefix}myrank_$challengeId', data);
  }

  /// Read Monthly winner from cache
  Future<ChallengeWinnerResult?> getMonthlyWinner(String challengeId, {Duration ttl = defaultTtl}) async {
    final raw = await _readJson('${_monthlyPrefix}winner_$challengeId', ttl);
    if (raw != null) {
      try {
        return ChallengeWinnerResult.fromJson(raw);
      } catch (_) {}
    }
    return null;
  }

  /// Save Monthly winner to cache
  Future<void> saveMonthlyWinner(String challengeId, Map<String, dynamic> data) async {
    await _writeJson('${_monthlyPrefix}winner_$challengeId', data);
  }

  // ---------------------------------------------------------------------------
  // CACHE INVALIDATION
  // ---------------------------------------------------------------------------

  /// Invalidate cache for a 7-day challenge (e.g. after day completion or join)
  Future<void> invalidateSevenDay(String challengeId) async {
    try {
      final prefs = await _prefs;
      final keys = prefs.getKeys().where((k) => k.startsWith(_sevenDayPrefix) && k.contains(challengeId));
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }

  /// Invalidate cache for a monthly challenge
  Future<void> invalidateMonthly(String challengeId) async {
    try {
      final prefs = await _prefs;
      final keys = prefs.getKeys().where((k) => k.startsWith(_monthlyPrefix) && k.contains(challengeId));
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // INTERNAL HELPERS
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>?> _readJson(String key, Duration ttl) async {
    try {
      final prefs = await _prefs;
      final raw = prefs.getString(key);
      if (raw == null) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final tsStr = decoded['_cached_at'] as String?;
      if (tsStr == null) return null;

      final cachedAt = DateTime.tryParse(tsStr);
      if (cachedAt == null || DateTime.now().difference(cachedAt) > ttl) {
        await prefs.remove(key);
        return null;
      }

      return decoded;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeJson(String key, Map<String, dynamic> data) async {
    try {
      final prefs = await _prefs;
      final mapToSave = Map<String, dynamic>.from(data);
      mapToSave['_cached_at'] = DateTime.now().toIso8601String();
      await prefs.setString(key, jsonEncode(mapToSave));
    } catch (_) {}
  }
}
