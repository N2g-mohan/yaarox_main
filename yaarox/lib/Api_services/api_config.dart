/// 🔌 API Configuration
// const String baseUrl = 'http://10.0.2.2:5000/api';
// const String serverBaseUrl = 'http://10.0.2.2:5000'; // For image URLs
const String baseUrl = 'http://10.195.223.107:5000/api';
const String serverBaseUrl = 'http://10.195.223.107:5000';

/// 🖼️ Helper function to convert relative URLs to absolute
String getAbsoluteImageUrl(String? imageUrl) {
  final trimmed = imageUrl?.trim() ?? '';
  if (trimmed.isEmpty ||
      trimmed.toLowerCase() == 'null' ||
      trimmed.toLowerCase() == 'undefined') {
    return '';
  }

  // If it's already a relative path, convert to absolute
  if (trimmed.startsWith('/uploads')) {
    return '$serverBaseUrl$trimmed';
  }

  // Replace emulator localhost URLs with the configured server base URL
  if (trimmed.startsWith('http://localhost:5000')) {
    return trimmed.replaceFirst('http://localhost:5000', serverBaseUrl);
  }
  if (trimmed.startsWith('https://localhost:5000')) {
    return trimmed.replaceFirst('https://localhost:5000', serverBaseUrl);
  }

  // If it is already absolute with http/https, keep as is
  if (trimmed.startsWith('http')) {
    return trimmed;
  }

  // Default: treat as relative path
  return '$serverBaseUrl$trimmed';
}

/// Generic API Response Wrapper
enum ApiErrorType {
  network,
  timeout,
  unauthorized,
  forbidden,
  rateLimited,
  server,
  other,
}

class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? error;
  final int? statusCode;
  final ApiErrorType? errorType;
  final String? nextCursor;
  final bool? hasMore;
  final Map<String, dynamic>? metadata;

  ApiResponse({
    required this.success,
    this.data,
    this.error,
    this.statusCode,
    this.errorType,
    this.nextCursor,
    this.hasMore,
    this.metadata,
  });
}
