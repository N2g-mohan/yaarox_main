import 'dart:convert';
// import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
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
  Future<ApiResponse<List<Map<String, dynamic>>>> getAllReels() async {
    try {
      final response = await http.get(
        Uri.parse(_baseUrl),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // Debug: print server response for troubleshooting username fields
        try {
          print('DEBUG getAllReels response: ${response.body}');
        } catch (_) {}
        final reels = List<Map<String, dynamic>>.from(data['reels'] ?? []);
        return ApiResponse(success: true, data: reels);
      } else {
        return ApiResponse(success: false, error: 'Failed to fetch reels');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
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
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      if (token == null || token.isEmpty) {
        return ApiResponse(
          success: false,
          error: 'No authentication token found',
        );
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
    String userId,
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

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final reels = List<Map<String, dynamic>>.from(data['reels'] ?? []);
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
  // Future<ApiResponse<Map<String, dynamic>>> uploadReel({
  //   required File videoFile,
  //   required ReelSettingsModel settings,
  //   required ReelEditSession editSession,
  //   File? thumbnailFile,
  //   void Function(double progress)? onProgress,
  //   ReelUploadCancelToken? cancelToken,
  //   bool asDraft = false,
  // }) async {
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
  //         .map((value) => value.trim())
  //         .where((value) => value.isNotEmpty)
  //         .map((value) {
  //           return value.startsWith('#') ? value.substring(1) : value;
  //         })
  //         .toList();

  //     final mentions = settings.tags
  //         .split(RegExp(r'[,\s]+'))
  //         .map((value) => value.trim())
  //         .where((value) => value.startsWith('@'))
  //         .map((value) => value.substring(1))
  //         .where((value) => value.isNotEmpty)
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
