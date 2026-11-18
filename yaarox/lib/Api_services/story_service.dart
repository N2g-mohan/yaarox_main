import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_service.dart';
import 'progress_multipart_request.dart';
import '../Providers/upload_status_controller.dart';

class StoryService {
  final String _baseUrl = '$baseUrl/stories';

  Future<ApiResponse<String>> uploadStory(
    File mediaFile, {
    int expiresInHours = 24,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final uploadStatus = UploadStatusController.instance;
      uploadStatus.start(kind: 'Story', title: 'Story upload');
      final progressRequest = ProgressMultipartRequest(
        'POST',
        Uri.parse(_baseUrl),
        onProgress: (sentBytes, totalBytes) {
          if (totalBytes > 0) uploadStatus.update(sentBytes / totalBytes);
        },
      );
      progressRequest.fields['expiresInHours'] = expiresInHours.toString();
      progressRequest.headers['Authorization'] = 'Bearer $token';
      progressRequest.files.add(
        await http.MultipartFile.fromPath('media', mediaFile.path),
      );
      final response = await progressRequest.send().timeout(
        const Duration(seconds: 120),
      );
      final body = await response.stream.bytesToString();
      final data = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);

      if (response.statusCode == 201) {
        uploadStatus.complete();
        final story = Map<String, dynamic>.from(data['story'] ?? {});
        return ApiResponse(
          success: true,
          data: story['mediaUrl']?.toString(),
          statusCode: response.statusCode,
        );
      }

      uploadStatus.fail(data['error']?.toString() ?? 'Failed to upload story');
      return ApiResponse(
        success: false,
        error: data['error']?.toString() ?? 'Failed to upload story',
        statusCode: response.statusCode,
      );
    } catch (error) {
      UploadStatusController.instance.fail('Story upload failed');
      return ApiResponse(success: false, error: 'Story upload error: $error');
    }
  }

  Future<ApiResponse<void>> replyToStory({
    required String storyId,
    required String text,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.post(
        Uri.parse('$_baseUrl/$storyId/replies'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'text': text.trim()}),
      );
      final data = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      return ApiResponse(
        success: response.statusCode == 201,
        error: response.statusCode == 201
            ? null
            : data['error']?.toString() ?? 'Failed to send reply',
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Reply error: $error');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> reactToStory({
    required String storyId,
    required String action,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.post(
        Uri.parse('$_baseUrl/$storyId/react'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'action': action}),
      );
      final data = response.body.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(response.body));
      return ApiResponse(
        success: response.statusCode == 200,
        data: response.statusCode == 200 ? data : null,
        error: response.statusCode == 200
            ? null
            : data['error']?.toString() ?? 'Failed to update reaction',
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Reaction error: $error');
    }
  }

  Future<ApiResponse<int>> shareStory(String storyId) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final response = await http.post(
        Uri.parse('$_baseUrl/$storyId/share'),
        headers: {'Authorization': 'Bearer $token'},
      );
      final data = response.body.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(response.body));
      return ApiResponse(
        success: response.statusCode == 200,
        data: response.statusCode == 200 ? data['shares'] as int? : null,
        error: response.statusCode == 200
            ? null
            : data['error']?.toString() ?? 'Failed to share story',
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Share error: $error');
    }
  }

  Future<ApiResponse<List<Map<String, dynamic>>>> getStories() async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.get(
        Uri.parse(_baseUrl),
        headers: {'Authorization': 'Bearer $token'},
      );
      final data = jsonDecode(response.body);
      if (response.statusCode != 200) {
        return ApiResponse(
          success: false,
          error: data['error']?.toString() ?? 'Failed to load stories',
          statusCode: response.statusCode,
        );
      }

      return ApiResponse(
        success: true,
        data: List<Map<String, dynamic>>.from(data['stories'] ?? const []),
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Story loading error: $error');
    }
  }

  Future<ApiResponse<void>> deleteStory(String storyId) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required');
      }

      final response = await http.delete(
        Uri.parse('$_baseUrl/$storyId'),
        headers: {'Authorization': 'Bearer $token'},
      );
      final data = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      return ApiResponse(
        success: response.statusCode == 200,
        error: response.statusCode == 200
            ? null
            : data['error']?.toString() ?? 'Failed to delete story',
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Story delete error: $error');
    }
  }
}
