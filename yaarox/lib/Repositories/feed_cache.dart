import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../Api_services/feed_config.dart';

class FeedCacheEntry {
  const FeedCacheEntry({
    required this.items,
    required this.nextCursor,
    required this.hasMore,
    required this.timestamp,
  });

  final List<Map<String, dynamic>> items;
  final String? nextCursor;
  final bool hasMore;
  final DateTime timestamp;
}

class FeedCache {
  FeedCache({SharedPreferences? preferences}) : _preferences = preferences;

  static const String _postsPrefix = 'posts_feed_v2_';
  static const String _reelsPrefix = 'reels_feed_';

  SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<FeedCacheEntry?> readPosts() {
    return _read(
      prefix: _postsPrefix,
      ttl: const Duration(minutes: FEED_CACHE_TTL_MINUTES),
    );
  }

  Future<FeedCacheEntry?> readReels() {
    return _read(
      prefix: _reelsPrefix,
      ttl: const Duration(minutes: REEL_METADATA_CACHE_TTL_MINUTES),
    );
  }

  Future<void> writePosts({
    required List<Map<String, dynamic>> items,
    required String? nextCursor,
    required bool hasMore,
  }) {
    return _write(
      prefix: _postsPrefix,
      items: items,
      nextCursor: nextCursor,
      hasMore: hasMore,
    );
  }

  Future<void> writeReels({
    required List<Map<String, dynamic>> items,
    required String? nextCursor,
    required bool hasMore,
  }) {
    return _write(
      prefix: _reelsPrefix,
      items: items,
      nextCursor: nextCursor,
      hasMore: hasMore,
    );
  }

  Future<void> clearAll() async {
    try {
      final prefs = await _prefs;
      final keys = prefs.getKeys().where(
        (key) => key.startsWith(_postsPrefix) || key.startsWith(_reelsPrefix),
      );
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (_) {}
  }

  static Future<void> clearAllCaches() {
    return FeedCache().clearAll();
  }

  Future<FeedCacheEntry?> _read({
    required String prefix,
    required Duration ttl,
  }) async {
    try {
      final prefs = await _prefs;
      final scope = prefs.getString('userId') ?? 'anonymous';
      final raw = prefs.getString('$prefix$scope');
      if (raw == null) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      final timestamp = DateTime.parse(decoded['timestamp'] as String);
      final rawItems = decoded['items'];
      if (rawItems is! List) throw const FormatException();

      final items = rawItems
          .map((item) {
            if (item is! Map) throw const FormatException();
            return Map<String, dynamic>.from(item);
          })
          .toList(growable: false);
      final entry = FeedCacheEntry(
        items: items,
        nextCursor: decoded['nextCursor']?.toString(),
        hasMore: decoded['hasMore'] == true,
        timestamp: timestamp,
      );

      if (DateTime.now().difference(timestamp) > ttl) {
        await prefs.remove('$prefix$scope');
        return null;
      }
      return entry;
    } catch (_) {
      await _removeCurrentScope(prefix);
      return null;
    }
  }

  Future<void> _write({
    required String prefix,
    required List<Map<String, dynamic>> items,
    required String? nextCursor,
    required bool hasMore,
  }) async {
    try {
      final prefs = await _prefs;
      final scope = prefs.getString('userId') ?? 'anonymous';
      final boundedItems = items.take(FEED_CACHE_MAX_ITEMS).toList();
      final payload = {
        'items': boundedItems,
        'nextCursor': nextCursor,
        'hasMore': hasMore,
        'timestamp': DateTime.now().toIso8601String(),
      };
      await prefs.setString('$prefix$scope', jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> _removeCurrentScope(String prefix) async {
    try {
      final prefs = await _prefs;
      final scope = prefs.getString('userId') ?? 'anonymous';
      await prefs.remove('$prefix$scope');
    } catch (_) {}
  }
}
