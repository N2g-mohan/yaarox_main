import '../Api_services/api_config.dart';
import '../Api_services/feed_config.dart';
import '../Api_services/reel_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'feed_cache.dart';

class ReelRepository {
  ReelRepository({ReelService? service, FeedCache? cache})
    : _service = service ?? ReelService(),
      _cache = cache ?? FeedCache();

  final ReelService _service;
  final FeedCache _cache;
  Future<ApiResponse<List<Map<String, dynamic>>>> getReels({
    int limit = FEED_PAGE_SIZE,
    String? cursor,
    bool useCache = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final hasInterests =
        (prefs.getStringList('content_interests') ?? []).isNotEmpty;
    if (cursor == null && useCache && !hasInterests) {
      final cached = await _cache.readReels();
      if (cached != null) {
        return _cachedResponse(cached);
      }
    }

    final response = await _service.getAllReels(
      limit: limit,
      cursor: cursor,
      useCache: false,
    );
    if (response.success) {
      await _savePage(response, cursor: cursor);
    }
    return response;
  }

  Future<ApiResponse<List<Map<String, dynamic>>>> refreshReels({
    int limit = FEED_PAGE_SIZE,
  }) {
    return getReels(limit: limit, useCache: false);
  }

  Future<void> _savePage(
    ApiResponse<List<Map<String, dynamic>>> response, {
    String? cursor,
  }) async {
    var items = response.data ?? const <Map<String, dynamic>>[];
    if (cursor != null) {
      final cached = await _cache.readReels();
      if (cached != null) {
        items = [...cached.items, ...items];
      }
    }
    await _cache.writeReels(
      items: items,
      nextCursor: response.nextCursor,
      hasMore: response.hasMore == true,
    );
  }

  ApiResponse<List<Map<String, dynamic>>> _cachedResponse(
    FeedCacheEntry entry,
  ) {
    return ApiResponse(
      success: true,
      data: entry.items,
      nextCursor: entry.nextCursor,
      hasMore: entry.hasMore,
      statusCode: 200,
    );
  }
}
