import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'auth_service.dart';

class FeedbackService {
  final String _baseUrl = '$baseUrl/feedback';

  Future<ApiResponse<void>> submit({
    required String type,
    required String message,
    File? screenshot,
  }) async {
    try {
      final token = await AuthService.getValidToken();
      if (token == null || token.isEmpty) {
        return ApiResponse(success: false, error: 'Authentication required');
      }
      final request = http.MultipartRequest('POST', Uri.parse(_baseUrl));
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['type'] = type;
      request.fields['message'] = message.trim();
      if (screenshot != null) {
        request.files.add(
          await http.MultipartFile.fromPath('image', screenshot.path),
        );
      }
      final response = await request.send();
      final body = await response.stream.bytesToString();
      final data = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
      return ApiResponse(
        success: response.statusCode == 201,
        error: response.statusCode == 201
            ? null
            : data['error']?.toString() ?? 'Unable to submit request',
        statusCode: response.statusCode,
      );
    } catch (error) {
      return ApiResponse(success: false, error: 'Submission error: $error');
    }
  }
}
