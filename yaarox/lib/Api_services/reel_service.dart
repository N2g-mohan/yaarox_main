import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'feed_config.dart';
import '../Repositories/user_cache.dart';
import '../Repositories/feed_cache.dart';
import '../Providers/upload_status_controller.dart';
import 'progress_multipart_request.dart';
// import '../Main_page/reels_feature/reel_settings_model.dart';
// import '../Main_page/reels_feature/reels_models/reel_edit_session.dart';

// import 'progress_multipart_request.dart';
// import 'reel_upload_cancel_token.dart';

/// 🎬 Reels Service
class ReelService {
  static final ReelService _instance = ReelService._internal();

  factory ReelService() {
    return _instance;
  }

  ReelService._internal();

  final String _baseUrl = '$baseUrl/reels';

  /// ✅ GET ALL REELS
  Future<ApiResponse<List<Map<String, dynamic>>>> getAllReels({
    int limit = FEED_PAGE_SIZE,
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
        final cached = await FeedCache().readReels();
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
          context: 'ReelService.getAllReels',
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
        final reels = List<Map<String, dynamic>>.from(data['reels'] ?? []);
        if (interests.isNotEmpty) {
          reels.shuffle();
        }
        if (cursor == null) {
          await FeedCache().writeReels(
            items: reels,
            nextCursor: data['nextCursor']?.toString(),
            hasMore: data['hasMore'] == true,
          );
        }
        return ApiResponse(
          success: true,
          data: reels,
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
    return 'Failed to fetch reels';
  }

  ApiErrorType _feedErrorType(int statusCode) {
    if (statusCode == 403) return ApiErrorType.forbidden;
    if (statusCode == 429) return ApiErrorType.rateLimited;
    if (statusCode >= 500) return ApiErrorType.server;
    return ApiErrorType.other;
  }

  /// ✅ CREATE REEL
  Future<ApiResponse<Map<String, dynamic>>> createReel({
    required String title,
    required String videoUrl,
    String? description,
    String? thumbnail,
    int? duration,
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
          'title': title,
          'videoUrl': videoUrl,
          'description': description ?? '',
          'thumbnail': thumbnail,
          'duration': duration ?? 0,
        }),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.createReel',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['reel']);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to create reel',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET USER'S REELS
  Future<ApiResponse<List<Map<String, dynamic>>>> getUserReels(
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
        final cached = await UserCache().readReels(userId);
        if (cached != null) return ApiResponse(success: true, data: cached);
      }

      final url = userId.isNotEmpty
          ? '$_baseUrl/user/$userId/reels'
          : '$_baseUrl/user/reels';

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
          context: 'ReelService.getUserReels',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final reels = List<Map<String, dynamic>>.from(data['reels'] ?? []);
        await UserCache().writeReels(userId, reels);
        return ApiResponse(success: true, data: reels);
      } else {
        return ApiResponse(success: false, error: 'Failed to fetch reels');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET SINGLE REEL
  Future<ApiResponse<Map<String, dynamic>>> getReel(String reelId) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/$reelId'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['reel']);
      } else {
        return ApiResponse(success: false, error: 'Reel not found');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ RECORD REEL VIEW
  Future<ApiResponse<Map<String, dynamic>>> recordReelView(
    String reelId, {
    int duration = 0,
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
        Uri.parse('$_baseUrl/$reelId/view'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'duration': duration}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.recordReelView',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['reel']);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to record reel view',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ LIKE REEL
  Future<ApiResponse<Map<String, dynamic>>> likeReel(String reelId) async {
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
        Uri.parse('$_baseUrl/$reelId/like'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.likeReel',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['reel']);
      } else {
        return ApiResponse(success: false, error: 'Failed to like reel');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ UPDATE REEL
  Future<ApiResponse<Map<String, dynamic>>> updateReel(
    String reelId, {
    String? title,
    String? description,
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
        Uri.parse('$_baseUrl/$reelId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          if (title != null) 'title': title,
          if (description != null) 'description': description,
          if (visibility != null) 'visibility': visibility,
          if (allowComments != null) 'allowComments': allowComments,
          if (allowLikes != null) 'allowLikes': allowLikes,
          if (allowShare != null) 'allowShare': allowShare,
        }),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.updateReel',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['reel']);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to update reel',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ SAVE REEL
  Future<ApiResponse<Map<String, dynamic>>> saveReel(String reelId) async {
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
        Uri.parse('$_baseUrl/$reelId/save'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.saveReel',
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
          error: error['error'] ?? 'Failed to save reel',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ SHARE REEL
  Future<ApiResponse<Map<String, dynamic>>> shareReel(String reelId) async {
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
        Uri.parse('$_baseUrl/$reelId/share'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.shareReel',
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
          error: error['error'] ?? 'Failed to share reel',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ GET SAVED REELS
  Future<ApiResponse<List<Map<String, dynamic>>>> getSavedReels({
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
          context: 'ReelService.getSavedReels',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is! Map) {
          return ApiResponse(
            success: false,
            error: 'Invalid response while fetching saved reels',
          );
        }

        final responseData = Map<String, dynamic>.from(decoded);
        final nestedData = responseData['data'];
        final rawReels = nestedData is Map
            ? nestedData['reels']
            : responseData['reels'];
        if (rawReels is! List) {
          return ApiResponse(
            success: false,
            error: 'Invalid response while fetching saved reels',
          );
        }

        final reels = <Map<String, dynamic>>[];
        for (final reel in rawReels) {
          if (reel is! Map) {
            return ApiResponse(
              success: false,
              error: 'Invalid saved reel in response',
            );
          }
          reels.add(Map<String, dynamic>.from(reel));
        }

        return ApiResponse(success: true, data: reels);
      } else {
        final error = jsonDecode(response.body);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to fetch saved reels',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ ADD COMMENT TO REEL
  Future<ApiResponse<Map<String, dynamic>>> addComment(
    String reelId,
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
        Uri.parse('$_baseUrl/$reelId/comment'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'comment': comment}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.addComment',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return ApiResponse(success: true, data: data['reel']);
      } else {
        return ApiResponse(success: false, error: 'Failed to add comment');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ TOGGLE REEL PREFERENCE
  Future<ApiResponse<Map<String, dynamic>>> toggleReelPreference({
    required String reelId,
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
        Uri.parse('$_baseUrl/$reelId/preference'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'action': action}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.toggleReelPreference',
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
          data: data['reel'] ?? data['data'] ?? data,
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

  /// ✅ REPORT REEL
  Future<ApiResponse<Map<String, dynamic>>> reportReel({
    required String reelId,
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
        Uri.parse('$_baseUrl/$reelId/report'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'reason': reason, 'details': details ?? ''}),
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.reportReel',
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
          error: error['error'] ?? error['message'] ?? 'Failed to report reel',
        );
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ DELETE REEL
  Future<ApiResponse<Map<String, dynamic>>> deleteReel(String reelId) async {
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
        Uri.parse('$_baseUrl/$reelId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.deleteReel',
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
        return ApiResponse(success: false, error: 'Failed to delete reel');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ UPLOAD REEL WITH VIDEO (Multipart)
  Future<ApiResponse<Map<String, dynamic>>> uploadReel({
    required File videoFile,
    required String caption,
    String? hashtags,
    String? location,
    String? visibility,
    String? category,
    List<String>? mentions,
    bool allowComments = true,
    bool allowLikes = true,
    bool allowShare = true,
    bool allowRemix = true,
    bool hideLikes = false,
    bool allowDownload = true,
    bool allowDuet = true,
    bool uploadHD = true,
    bool muteOriginalAudio = false,
    File? thumbnailFile,
    bool asDraft = false,
  }) async {
    try {
      if (!await videoFile.exists()) {
        return ApiResponse(
          success: false,
          error: 'Reel video file was not found',
        );
      }

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
      }

      final endpoint = asDraft ? '$_baseUrl/draft' : _baseUrl;
      final uploadStatus = UploadStatusController.instance;
      uploadStatus.start(
        kind: 'Reel',
        title: caption.trim().isEmpty ? 'Reel upload' : caption.trim(),
      );
      final request = ProgressMultipartRequest(
        'POST',
        Uri.parse(endpoint),
        onProgress: (sentBytes, totalBytes) {
          if (totalBytes > 0) uploadStatus.update(sentBytes / totalBytes);
        },
      );
      request.headers['Authorization'] = 'Bearer $token';

      request.fields['caption'] = caption;
      request.fields['description'] = caption;
      request.fields['hashtags'] = hashtags ?? '';
      request.fields['mentions'] = mentions?.join(',') ?? '';
      request.fields['category'] = category ?? '';
      request.fields['location'] = location ?? '';
      request.fields['visibility'] = visibility ?? 'public';
      request.fields['allowComments'] = allowComments.toString();
      request.fields['allowLikes'] = allowLikes.toString();
      request.fields['allowShare'] = allowShare.toString();
      request.fields['allowRemix'] = allowRemix.toString();
      request.fields['hideLikes'] = hideLikes.toString();
      request.fields['allowDownload'] = allowDownload.toString();
      request.fields['allowDuet'] = allowDuet.toString();
      request.fields['uploadHD'] = uploadHD.toString();
      request.fields['muteOriginalAudio'] = muteOriginalAudio.toString();
      request.fields['status'] = asDraft ? 'draft' : 'published';

      request.files.add(
        await http.MultipartFile.fromPath('video', videoFile.path),
      );

      if (thumbnailFile != null && await thumbnailFile.exists()) {
        request.files.add(
          await http.MultipartFile.fromPath('thumbnail', thumbnailFile.path),
        );
      }

      final response = await request.send().timeout(
        const Duration(seconds: 120),
        onTimeout: () {
          throw TimeoutException('Upload timed out after 120 seconds');
        },
      );
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(
          response,
          context: 'ReelService.uploadReel',
        );
        return ApiResponse(
          success: false,
          error: 'Session expired. Please login again.',
        );
      }

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(responseBody);
        await FeedCache.clearAllCaches();
        await UserCache().invalidate();
        uploadStatus.complete();
        return ApiResponse(
          success: true,
          data: data['reel'] ?? data['data'] ?? data,
        );
      }

      final error = jsonDecode(responseBody);
      uploadStatus.fail(error['error']?.toString() ?? 'Reel upload failed');
      return ApiResponse(
        success: false,
        error: error['error'] ?? 'Failed to create reel',
      );
    } catch (e) {
      UploadStatusController.instance.fail('Reel upload failed');
      return ApiResponse(success: false, error: 'Upload error: $e');
    }
  }
  //   try {
  //     // Validate video file exists
  //     if (!await videoFile.exists()) {
  //       return ApiResponse(
  //         success: false,
  //         error: 'Reel video file was not found',
  //       );
  //     }

  //     // Validate video file is not empty
  //     final fileSize = await videoFile.length();
  //     if (fileSize <= 0) {
  //       return ApiResponse(success: false, error: 'Reel video file is empty');
  //     }

  //     // Validate file size (max 250MB)
  //     const maxFileSize = 250 * 1024 * 1024; // 250MB in bytes
  //     if (fileSize > maxFileSize) {
  //       return ApiResponse(
  //         success: false,
  //         error: 'Video file is too large. Maximum size is 250MB.',
  //       );
  //     }

  //     // Validate video file format
  //     final extension = videoFile.path.split('.').last.toLowerCase();
  //     final allowedFormats = ['mp4', 'mov', 'm4v', 'webm'];
  //     if (!allowedFormats.contains(extension)) {
  //       return ApiResponse(
  //         success: false,
  //         error: 'Unsupported video format. Allowed: MP4, MOV, M4V, WebM',
  //       );
  //     }

  //     // Validate thumbnail if provided
  //     if (thumbnailFile != null) {
  //       if (!await thumbnailFile.exists()) {
  //         return ApiResponse(
  //           success: false,
  //           error: 'Thumbnail file was not found',
  //         );
  //       }

  //       final thumbExtension = thumbnailFile.path.split('.').last.toLowerCase();
  //       final allowedImageFormats = ['jpg', 'jpeg', 'png', 'webp'];
  //       if (!allowedImageFormats.contains(thumbExtension)) {
  //         return ApiResponse(
  //           success: false,
  //           error: 'Unsupported thumbnail format. Allowed: JPG, PNG, WebP',
  //         );
  //       }
  //     }

  //     // Get authentication token
  //     final prefs = await SharedPreferences.getInstance();
  //     final token = prefs.getString('token');

  //     if (token == null || token.isEmpty) {
  //       return ApiResponse(
  //         success: false,
  //         error: 'No authentication token found',
  //       );
  //     }

  //     // Determine endpoint
  //     final endpoint = asDraft ? '$_baseUrl/draft' : '$_baseUrl/publish';

  //     // Create multipart request
  //     final request = ProgressMultipartRequest(
  //       'POST',
  //       Uri.parse(endpoint),
  //       onProgress: (sentBytes, totalBytes) {
  //         if (cancelToken?.isCancelled == true) {
  //           return;
  //         }

  //         if (totalBytes <= 0) return;

  //         final progress = (sentBytes / totalBytes).clamp(0.0, 1.0);
  //         onProgress?.call(progress);
  //       },
  //     );

  //     request.headers['Authorization'] = 'Bearer $token';

  //     // Process hashtags and mentions from tags
  //     final hashtags = settings.tags
  //         .split(RegExp(r'[,\s]+'))
  //         .map((initialValue) => initialValue.trim())
  //         .where((initialValue) => initialValue.isNotEmpty)
  //         .map((initialValue) {
  //           return initialValue.startsWith('#') ? initialValue.substring(1) : initialValue;
  //         })
  //         .toList();

  //     final mentions = settings.tags
  //         .split(RegExp(r'[,\s]+'))
  //         .map((initialValue) => initialValue.trim())
  //         .where((initialValue) => initialValue.startsWith('@'))
  //         .map((initialValue) => initialValue.substring(1))
  //         .where((initialValue) => initialValue.isNotEmpty)
  //         .toList();

  //     // Add form fields
  //     request.fields.addAll({
  //       'title': settings.caption.trim().isEmpty
  //           ? 'YaaroX Reel'
  //           : settings.caption.trim(),
  //       'caption': settings.caption.trim(),
  //       'description': settings.caption.trim(),
  //       'location': settings.location.trim(),
  //       'hashtags': jsonEncode(hashtags),
  //       'mentions': jsonEncode(mentions),
  //       'selectedAudio': editSession.audio.name ?? '',
  //       'audioName': editSession.audio.name ?? '',
  //       'textLayers': jsonEncode(
  //         editSession.textLayers.map((layer) => layer.toJson()).toList(),
  //       ),
  //       'stickerLayers': jsonEncode(
  //         editSession.stickerLayers.map((layer) => layer.toJson()).toList(),
  //       ),
  //       'selectedFilter': editSession.filter.id,
  //       'coverFrame': editSession.coverPath ?? '',
  //       'audience': settings.privacy,
  //       'privacy': settings.privacy,
  //       'allowComments': settings.allowComments.toString(),
  //       'hideLikes': settings.hideLikes.toString(),
  //       'allowRemix': settings.allowRemix.toString(),
  //       'allowDownload': settings.allowDownload.toString(),
  //       'allowDuet': settings.allowDuet.toString(),
  //       'uploadHD': settings.uploadHD.toString(),
  //       'muteOriginalAudio': settings.muteOriginalAudio.toString(),
  //       'originalAudioVolume': settings.originalAudioVolume.toString(),
  //       'musicVolume': settings.musicVolume.toString(),
  //       'speed': editSession.speed.toString(),
  //       'fadeIn': settings.fadeIn.toString(),
  //       'fadeOut': settings.fadeOut.toString(),
  //       'status': asDraft
  //           ? 'draft'
  //           : settings.schedulePost
  //           ? 'scheduled'
  //           : 'published',
  //       'schedulePost': settings.schedulePost.toString(),
  //       'scheduledAt': settings.scheduledAt?.toIso8601String() ?? '',
  //       'editMetadata': jsonEncode(editSession.toJson()),
  //     });

  //     // Add video file
  //     request.files.add(
  //       await http.MultipartFile.fromPath('video', videoFile.path),
  //     );

  //     // Add thumbnail file if provided
  //     if (thumbnailFile != null && await thumbnailFile.exists()) {
  //       request.files.add(
  //         await http.MultipartFile.fromPath('thumbnail', thumbnailFile.path),
  //       );
  //     }

  //     // Check if upload was cancelled
  //     if (cancelToken?.isCancelled == true) {
  //       return ApiResponse(success: false, error: 'Upload cancelled');
  //     }

  //     // Send request
  //     final streamedResponse = await request.send();

  //     // Check if upload was cancelled after sending
  //     if (cancelToken?.isCancelled == true) {
  //       return ApiResponse(success: false, error: 'Upload cancelled');
  //     }

  //     // Parse response
  //     final responseBody = await streamedResponse.stream.bytesToString();

  //     Map<String, dynamic> decoded = {};

  //     if (responseBody.trim().isNotEmpty) {
  //       try {
  //         final parsed = jsonDecode(responseBody);
  //         if (parsed is Map) {
  //           decoded = Map<String, dynamic>.from(parsed);
  //         }
  //       } catch (e) {
  //         print('Error parsing response: $e');
  //         print('Response body: $responseBody');
  //       }
  //     }

  //     // Handle success response
  //     if (streamedResponse.statusCode == 200 ||
  //         streamedResponse.statusCode == 201) {
  //       final reelData =
  //           decoded['reel'] ??
  //           (decoded['data'] is Map
  //               ? decoded['data']['reel'] ?? decoded['data']
  //               : null);

  //       return ApiResponse(
  //         success: true,
  //         data: reelData is Map ? Map<String, dynamic>.from(reelData) : decoded,
  //       );
  //     }

  //     // Handle error response
  //     final errorMessage =
  //         decoded['error']?.toString() ??
  //         decoded['message']?.toString() ??
  //         'Failed to upload reel';

  //     return ApiResponse(success: false, error: errorMessage);
  //   } catch (error) {
  //     // Handle cancellation
  //     if (cancelToken?.isCancelled == true) {
  //       return ApiResponse(success: false, error: 'Upload cancelled');
  //     }

  //     // Handle network and other errors
  //     print('Reel upload error: $error');
  //     return ApiResponse(
  //       success: false,
  //       error: 'Upload error: ${error.toString()}',
  //     );
  //   }
  // }

  /// ✅ SEARCH REELS
  Future<ApiResponse<List<Map<String, dynamic>>>> searchReels(
    String query,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/search?query=$query'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final reels = List<Map<String, dynamic>>.from(data['reels'] ?? []);
        return ApiResponse(success: true, data: reels);
      } else {
        return ApiResponse(success: false, error: 'Failed to search reels');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }
}
