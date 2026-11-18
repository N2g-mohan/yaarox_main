import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class UserCache {
  UserCache({SharedPreferences? preferences}) : _preferences = preferences;

  static const Duration ttl = Duration(minutes: 15);
  static const String _profilePrefix = 'user_profile_';
  static const String _postsPrefix = 'user_posts_';
  static const String _reelsPrefix = 'user_reels_';

  SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<Map<String, dynamic>?> readProfile(String userId) =>
      _readMap('$_profilePrefix$userId');

  Future<void> writeProfile(String userId, Map<String, dynamic> value) =>
      _write('$_profilePrefix$userId', value);

  Future<List<Map<String, dynamic>>?> readPosts(String userId) =>
      _readList('$_postsPrefix${userId.isEmpty ? 'me' : userId}');

  Future<void> writePosts(String userId, List<Map<String, dynamic>> value) =>
      _write('$_postsPrefix${userId.isEmpty ? 'me' : userId}', value);

  Future<List<Map<String, dynamic>>?> readReels(String userId) =>
      _readList('$_reelsPrefix${userId.isEmpty ? 'me' : userId}');

  Future<void> writeReels(String userId, List<Map<String, dynamic>> value) =>
      _write('$_reelsPrefix${userId.isEmpty ? 'me' : userId}', value);

  Future<void> invalidate({String? userId}) async {
    final prefs = await _prefs;
    final prefixes = [_profilePrefix, _postsPrefix, _reelsPrefix];
    final suffix = userId == null ? null : (userId.isEmpty ? 'me' : userId);
    for (final key in prefs.getKeys()) {
      if (!prefixes.any(key.startsWith)) continue;
      if (suffix == null || key.endsWith(suffix)) await prefs.remove(key);
    }
  }

  Future<Map<String, dynamic>?> _readMap(String key) async {
    final value = await _read(key);
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  Future<List<Map<String, dynamic>>?> _readList(String key) async {
    final value = await _read(key);
    if (value is! List) return null;
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<dynamic> _read(String key) async {
    try {
      final prefs = await _prefs;
      final raw = prefs.getString(key);
      if (raw == null) return null;
      final envelope = jsonDecode(raw);
      if (envelope is! Map || envelope['timestamp'] is! String) {
        throw const FormatException();
      }
      final timestamp = DateTime.parse(envelope['timestamp'] as String);
      if (DateTime.now().difference(timestamp) > ttl) {
        await prefs.remove(key);
        return null;
      }
      return envelope['value'];
    } catch (_) {
      final prefs = await _prefs;
      await prefs.remove(key);
      return null;
    }
  }

  Future<void> _write(String key, dynamic value) async {
    try {
      final prefs = await _prefs;
      await prefs.setString(
        key,
        jsonEncode({
          'timestamp': DateTime.now().toIso8601String(),
          'value': value,
        }),
      );
    } catch (_) {}
  }
}
