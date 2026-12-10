import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'feed_config.dart';
import '../Repositories/user_cache.dart';
import '../Repositories/feed_cache.dart';
import '../Providers/upload_status_controller.dart';
import 'progress_multipart_request.dart';

/// 📝 Posts Service
class PostService {
  static final PostService _instance = PostService._internal();

  factory PostService() {
    return _instance;
  }

  PostService._internal();

  final String _baseUrl = '$baseUrl/posts';

  /// ✅ GET ALL POSTS
  Future<ApiResponse<List<Map<String, dynamic>>>> getAllPosts({
    int limit = POST_PAGE_SIZE,
    String? cursor,
    bool useCache = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = await AuthService.getValidToken();
      final interests =
          prefs.getStringList('content_interests') ?? const <String>[];
      final headers = {'Content-Type': 'application/json'};
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      if (cursor == null && useCache && interests.isEmpty) {
        final cached = await FeedCache().readPosts();
        if (cached != null) {
          return ApiResponse(
            success: true,
            data: cached.items,
            nextCursor: cached.nextCursor,
            hasMore: cached.hasMore,
            statusCode: 200,
          );
        }
      }

      final safeLimit = limit.clamp(1, FEED_MAX_PAGE_SIZE);
      final queryParameters = <String, String>{'limit': '$safeLimit'};
      if (interests.isNotEmpty) {
        queryParameters['interests'] = interests.join(',');
      }
      if (cursor != null && cursor.isNotEmpty) {
        queryParameters['cursor'] = cursor;
      }
      final response = await http
          .get(
            Uri.parse(_baseUrl).replace(queryParameters: queryParameters),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.getAllPosts',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
          statusCode: response.statusCode,
          errorType: ApiErrorType.unauthorized,
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final posts = List<Map<String, dynamic>>.from(data['posts'] ?? []);
        if (interests.isNotEmpty) {
          posts.shuffle();
        }
        if (cursor == null) {
          await FeedCache().writePosts(
            items: posts,
            nextCursor: data['nextCursor']?.toString(),
            hasMore: data['hasMore'] == true,
          );
        }
        return ApiResponse(
          success: true,
          data: posts,
          statusCode: response.statusCode,
          nextCursor: data['nextCursor']?.toString(),
          hasMore: data['hasMore'] == true,
        );
      } else {
        return ApiResponse(
          success: false,
          error: _feedErrorMessage(response.statusCode),
          statusCode: response.statusCode,
          errorType: _feedErrorType(response.statusCode),
        );
      }
    } on TimeoutException {
      return ApiResponse(
        success: false,
        error: 'Request timed out.',
        errorType: ApiErrorType.timeout,
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        error: 'Connection error: $e',
        errorType: ApiErrorType.network,
      );
    }
  }

  String _feedErrorMessage(int statusCode) {
    if (statusCode == 403) return 'Access denied.';
    if (statusCode == 429) return 'Too many requests.';
    if (statusCode >= 500) return 'Server error.';
    return 'Failed to fetch posts';
  }

  ApiErrorType _feedErrorType(int statusCode) {
    if (statusCode == 403) return ApiErrorType.forbidden;
    if (statusCode == 429) return ApiErrorType.rateLimited;
    if (statusCode >= 500) return ApiErrorType.server;
    return ApiErrorType.other;
  }

  /// ✅ CREATE POST
  Future<ApiResponse<Map<String, dynamic>>> createPost({
    required String caption,
    String? hashtags,
    String? location,
    String? visibility,
    bool allowComments = true,
    bool allowLikes = true,
    bool allowShare = true,
    String? image,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'caption': caption,
          'hashtags': hashtags ?? '',
          'location': location ?? '',
          'visibility': visibility ?? 'public',
          'allowComments': allowComments,
          'allowLikes': allowLikes,
          'allowShare': allowShare,
          'image': image,
        }),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.createPost',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        await FeedCache.clearAllCaches();
        await UserCache().invalidate();
        return ApiResponse(success: true, data: data['post']);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to create post',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET USER'S POSTS
  Future<ApiResponse<List<Map<String, dynamic>>>> getUserPosts(
    String userId, {
    bool forceRefresh = false,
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

      if (!forceRefresh) {
        final cached = await UserCache().readPosts(userId);
        if (cached != null) return ApiResponse(success: true, data: cached);
      }

      final url = userId.isNotEmpty
          ? '$_baseUrl/user/$userId/posts'
          : '$_baseUrl/user/posts';

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.getUserPosts',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final posts = List<Map<String, dynamic>>.from(data['posts'] ?? []);
        await UserCache().writePosts(userId, posts);
        return ApiResponse(success: true, data: posts);
      } else {
        return ApiResponse(success: false, error: 'Failed to fetch posts');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET SINGLE POST
  Future<ApiResponse<Map<String, dynamic>>> getPost(String postId) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/$postId'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['post']);
      } else {
        return ApiResponse(success: false, error: 'Post not found');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ LIKE POST
  Future<ApiResponse<Map<String, dynamic>>> likePost(String postId) async {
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
        Uri.parse('$_baseUrl/$postId/like'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.likePost',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['post']);
      } else {
        return ApiResponse(success: false, error: 'Failed to like post');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ ADD COMMENT TO POST
  Future<ApiResponse<Map<String, dynamic>>> addComment(
    String postId,
    String comment,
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

      final response = await http.post(
        Uri.parse('$_baseUrl/$postId/comment'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'comment': comment}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.addComment',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['post']);
      } else {
        return ApiResponse(success: false, error: 'Failed to add comment');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ RECORD POST VIEW
  Future<ApiResponse<Map<String, dynamic>>> recordPostView(
    String postId, {
    int duration = 2,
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
        Uri.parse('$_baseUrl/$postId/view'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'duration': duration, 'source': 'detail'}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.recordPostView',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['post']);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to record post view',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ DELETE POST
  Future<ApiResponse<Map<String, dynamic>>> deletePost(String postId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final response = await http.delete(
        Uri.parse('$_baseUrl/$postId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.deletePost',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data);
      } else {
        return ApiResponse(success: false, error: 'Failed to delete post');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ UPDATE POST
  Future<ApiResponse<Map<String, dynamic>>> updatePost(
    String postId, {
    String? title,
    String? description,
    String? image,
    String? visibility,
    bool? allowComments,
    bool? allowLikes,
    bool? allowShare,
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

      final response = await http.put(
        Uri.parse('$_baseUrl/$postId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          if (title != null) 'title': title,
          if (description != null) 'description': description,
          if (image != null) 'image': image,
          if (visibility != null) 'visibility': visibility,
          if (allowComments != null) 'allowComments': allowComments,
          if (allowLikes != null) 'allowLikes': allowLikes,
          if (allowShare != null) 'allowShare': allowShare,
        }),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.updatePost',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['post']);
      } else {
        return ApiResponse(success: false, error: 'Failed to update post');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ UPLOAD POST WITH IMAGE (Multipart)
  Future<ApiResponse<Map<String, dynamic>>> uploadPost({
    List<File>? imageFiles,
    required String caption,
    String? hashtags,
    String? location,
    String? visibility,
    String? category,
    List<String>? mentions,
    bool allowComments = true,
    bool allowLikes = true,
    bool allowShare = true,
    bool uploadHD = true,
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

      final uploadStatus = UploadStatusController.instance;
      uploadStatus.start(
        kind: 'Post',
        title: caption.trim().isEmpty ? 'Post upload' : caption.trim(),
      );
      final request = ProgressMultipartRequest(
        'POST',
        Uri.parse(_baseUrl),
        onProgress: (sentBytes, totalBytes) {
          if (totalBytes > 0) uploadStatus.update(sentBytes / totalBytes);
        },
      );

      // Add headers
      request.headers['Authorization'] = 'Bearer $token';

      // Add fields
      request.fields['caption'] = caption;
      request.fields['hashtags'] = hashtags ?? '';
      request.fields['mentions'] = mentions?.join(',') ?? '';
      request.fields['category'] = category ?? '';
      request.fields['location'] = location ?? '';
      request.fields['visibility'] = visibility ?? 'public';
      request.fields['allowComments'] = allowComments.toString();
      request.fields['allowLikes'] = allowLikes.toString();
      request.fields['allowShare'] = allowShare.toString();
      request.fields['uploadHD'] = uploadHD.toString();

      // Add files - allow multiple images under 'images' field
      if (imageFiles != null && imageFiles.isNotEmpty) {
        for (final f in imageFiles) {
          request.files.add(
            await http.MultipartFile.fromPath('images', f.path),
          );
        }
      }

      // Send request with extended timeout for large files
      final response = await request.send().timeout(
        const Duration(seconds: 120), // 2 minutes timeout
        onTimeout: () {
          throw TimeoutException('Upload timed out after 120 seconds');
        },
      );
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.uploadPost',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 201) {
        final data = jsonDecode(responseBody);
        uploadStatus.complete();
        return ApiResponse(success: true, data: data['post']);
      } else {
        String errorMessage = 'Failed to create post';
        try {
          final error = jsonDecode(responseBody);
          if (error is Map<String, dynamic> && error['error'] != null) {
            errorMessage = error['error'].toString();
          } else if (error is String && error.isNotEmpty) {
            errorMessage = error;
          }
        } catch (_) {
          if (responseBody.trim().isNotEmpty) {
            errorMessage = responseBody.trim();
          }
        }
        uploadStatus.fail(errorMessage);
        return ApiResponse(
          success: false,
          error: errorMessage.isNotEmpty
              ? errorMessage
              : 'Failed to create post (${response.statusCode})',
        );
      }
    } catch (e) {
      UploadStatusController.instance.fail('Post upload failed');
      return ApiResponse(success: false, error: 'Upload error: $e');
    }
  }

  /// ✅ SAVE POST
  Future<ApiResponse<Map<String, dynamic>>> savePost(String postId) async {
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
        Uri.parse('$_baseUrl/$postId/save'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.savePost',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data);
      } else {
        return ApiResponse(success: false, error: 'Failed to save post');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ SHARE POST
  Future<ApiResponse<Map<String, dynamic>>> sharePost(String postId) async {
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
        Uri.parse('$_baseUrl/$postId/share'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.sharePost',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to share post',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET SAVED POSTS
  Future<ApiResponse<List<Map<String, dynamic>>>> getSavedPosts({
    String? userId,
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

      final response = await http.get(
        Uri.parse(
          userId == null ? '$_baseUrl/saved' : '$_baseUrl/user/$userId/saved',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.getSavedPosts',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final posts = List<Map<String, dynamic>>.from(data['posts'] ?? []);
        return ApiResponse(success: true, data: posts);
      } else {
        return ApiResponse(
          success: false,
          error: 'Failed to fetch saved posts',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ TOGGLE POST PREFERENCE
  Future<ApiResponse<Map<String, dynamic>>> togglePostPreference({
    required String postId,
    required String action,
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
        Uri.parse('$_baseUrl/$postId/preference'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'action': action}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.togglePostPreference',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return ApiResponse(
          success: true,
          data: data['post'] ?? data['data'] ?? data,
        );
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error:
              error['error'] ??
              error['message'] ??
              'Failed to update preference',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ REPORT POST
  Future<ApiResponse<Map<String, dynamic>>> reportPost({
    required String postId,
    required String reason,
    String? details,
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
        Uri.parse('$_baseUrl/$postId/report'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'reason': reason, 'details': details ?? ''}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'PostService.reportPost',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return ApiResponse(
          success: true,
          data: data['report'] ?? data['data'] ?? data,
        );
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? error['message'] ?? 'Failed to report post',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ SEARCH POSTS
  Future<ApiResponse<List<Map<String, dynamic>>>> searchPosts(
    String query,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/search?query=$query'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final posts = List<Map<String, dynamic>>.from(data['posts'] ?? []);
        return ApiResponse(success: true, data: posts);
      } else {
        return ApiResponse(success: false, error: 'Failed to search posts');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }
}
