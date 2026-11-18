import '../Api_services/api_config.dart';
import '../Api_services/feed_config.dart';
import '../Api_services/post_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'feed_cache.dart';

class PostRepository {
  PostRepository({PostService? service, FeedCache? cache})
    : _service = service ?? PostService(),
      _cache = cache ?? FeedCache();

  final PostService _service;
  final FeedCache _cache;
  Future<ApiResponse<List<Map<String, dynamic>>>> getPosts({
    int limit = POST_PAGE_SIZE,
    String? cursor,
    bool useCache = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final hasInterests =
        (prefs.getStringList('content_interests') ?? []).isNotEmpty;
    if (cursor == null && useCache && !hasInterests) {
      final cached = await _cache.readPosts();
      if (cached != null) {
        return _cachedResponse(cached);
      }
    }

    final response = await _service.getAllPosts(
      limit: limit,
      cursor: cursor,
      useCache: false,
    );
    if (response.success) {
      await _savePage(response, cursor: cursor);
    }
    return response;
  }

  Future<ApiResponse<List<Map<String, dynamic>>>> refreshPosts({
    int limit = POST_PAGE_SIZE,
  }) {
    return getPosts(limit: limit, useCache: false);
  }

  Future<void> _savePage(
    ApiResponse<List<Map<String, dynamic>>> response, {
    String? cursor,
  }) async {
    var items = response.data ?? const <Map<String, dynamic>>[];
    if (cursor != null) {
      return;
    }
    await _cache.writePosts(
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
