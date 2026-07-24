import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';

/// 📝 Posts Service
class PostService {
  static final PostService _instance = PostService._internal();

  factory PostService() {
    return _instance;
  }

  PostService._internal();

  final String _baseUrl = '$baseUrl/posts';

  /// ✅ GET ALL POSTS
  Future<ApiResponse<List<Map<String, dynamic>>>> getAllPosts() async {
    try {
      final response = await http.get(
        Uri.parse(_baseUrl),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final posts = List<Map<String, dynamic>>.from(data['posts'] ?? []);
        return ApiResponse(success: true, data: posts);
      } else {
        return ApiResponse(success: false, error: 'Failed to fetch posts');
      }
    } catch (e) {
      return ApiResponse(success: false, error: 'Connection error: $e');
    }
  }

  /// ✅ CREATE POST
  Future<ApiResponse<Map<String, dynamic>>> createPost({
    required String title,
    String? description,
    String? image,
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
          'description': description ?? '',
          'image': image,
        }),
      );

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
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
          ? '$_baseUrl/user/$userId/posts'
          : '$_baseUrl/user/posts';

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final posts = List<Map<String, dynamic>>.from(data['posts'] ?? []);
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
        }),
      );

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
    required String title,
    String? description,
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

      // Create multipart request
      var request = http.MultipartRequest('POST', Uri.parse(_baseUrl));

      // Add headers
      request.headers['Authorization'] = 'Bearer $token';

      // Add fields
      request.fields['title'] = title;
      request.fields['description'] = description ?? '';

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

      if (response.statusCode == 201) {
        final data = jsonDecode(responseBody);
        return ApiResponse(success: true, data: data['post']);
      } else {
        final error = jsonDecode(responseBody);
        return ApiResponse(
          success: false,
          error: error['error'] ?? 'Failed to create post',
        );
      }
    } catch (e) {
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

  /// ✅ GET SAVED POSTS
  Future<ApiResponse<List<Map<String, dynamic>>>> getSavedPosts() async {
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
        Uri.parse('$_baseUrl/saved'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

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
