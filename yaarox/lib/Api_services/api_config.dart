/// 🔌 API Configuration
const String baseUrl = 'http://10.0.2.2:5000/api';
const String serverBaseUrl = 'http://10.0.2.2:5000'; // For image URLs

/// 🖼️ Helper function to convert relative URLs to absolute
String getAbsoluteImageUrl(String? imageUrl) {
  if (imageUrl == null || imageUrl.isEmpty) return '';

  // If it's already a relative path, convert to absolute
  if (imageUrl.startsWith('/uploads')) {
    return '$serverBaseUrl$imageUrl';
  }

  // If it has localhost:5000, replace with SERVER_BASE_URL
  if (imageUrl.contains('localhost:5000')) {
    return imageUrl.replaceAll('http://localhost:5000', serverBaseUrl);
  }

  // If it's already absolute with http/https, keep as is
  if (imageUrl.startsWith('http')) {
    return imageUrl;
  }

  // Default: treat as relative path
  return '$serverBaseUrl$imageUrl';
}

/// Generic API Response Wrapper
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? error;

  ApiResponse({required this.success, this.data, this.error});
}
