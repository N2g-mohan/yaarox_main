import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'auth_service.dart';
import '../Models/reward_store_models.dart';

class RewardStoreService {
  static final RewardStoreService _instance = RewardStoreService._internal();
  factory RewardStoreService() => _instance;
  RewardStoreService._internal();

  final String _baseUrl = baseUrl;
  static const Duration _timeout = Duration(seconds: 15);

  Future<Map<String, String>> _getHeaders({String? idempotencyKey}) async {
    final token = await AuthService.getValidToken();
    final headers = <String, String>{
      'Authorization': 'Bearer ${token ?? ""}',
      'Content-Type': 'application/json',
    };
    if (idempotencyKey != null) {
      headers['Idempotency-Key'] = idempotencyKey;
    }
    return headers;
  }

  ApiResponse<T> _handleError<T>(dynamic e) {
    if (e is SocketException) {
      return ApiResponse(success: false, error: 'Internet connection not available.', errorType: ApiErrorType.network);
    }
    return ApiResponse(success: false, error: 'Unexpected error: $e');
  }

  Future<ApiResponse<RewardCatalogResult>> getCatalog({
    int page = 1,
    int limit = 20,
    String? type,
    String? category,
    bool? featured,
    bool? limited,
    String? search,
  }) async {
    try {
      final headers = await _getHeaders();
      final params = <String, String>{'page': page.toString(), 'limit': limit.toString()};
      if (type != null) params['type'] = type;
      if (category != null) params['category'] = category;
      if (featured != null) params['featured'] = featured.toString();
      if (limited != null) params['limited'] = limited.toString();
      if (search != null && search.isNotEmpty) params['search'] = search;

      final uri = Uri.parse('$_baseUrl/rewards').replace(queryParameters: params);
      final response = await http.get(uri, headers: headers).timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(response, context: 'RewardStoreService.getCatalog');
        return ApiResponse(success: false, error: 'Session expired.', statusCode: 401);
      }
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = (body['data'] as Map<String, dynamic>?) ?? {};
        return ApiResponse(success: true, data: RewardCatalogResult.fromJson(data), statusCode: 200);
      }
      final err = jsonDecode(response.body) as Map<String, dynamic>;
      return ApiResponse(success: false, error: err['message']?.toString() ?? 'Failed to fetch rewards', statusCode: response.statusCode);
    } catch (e) {
      return _handleError(e);
    }
  }

  Future<ApiResponse<RewardItemModel>> getRewardById(String rewardId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(Uri.parse('$_baseUrl/rewards/$rewardId'), headers: headers).timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(response, context: 'RewardStoreService.getRewardById');
        return ApiResponse(success: false, error: 'Session expired.', statusCode: 401);
      }
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = (body['data'] as Map<String, dynamic>?) ?? {};
        final rewardMap = (data['reward'] as Map<String, dynamic>?) ?? data;
        return ApiResponse(success: true, data: RewardItemModel.fromJson(rewardMap), statusCode: 200);
      }
      if (response.statusCode == 404) {
        return ApiResponse(success: false, error: 'Reward not found or unavailable.', statusCode: 404);
      }
      final err = jsonDecode(response.body) as Map<String, dynamic>;
      return ApiResponse(success: false, error: err['message']?.toString() ?? 'Failed to fetch reward', statusCode: response.statusCode);
    } catch (e) {
      return _handleError(e);
    }
  }

  Future<PurchaseResult> purchaseReward(String rewardId, {int quantity = 1, String? idempotencyKey}) async {
    final key = idempotencyKey ?? '${DateTime.now().millisecondsSinceEpoch}_$rewardId';
    try {
      final headers = await _getHeaders(idempotencyKey: key);
      final body = jsonEncode({'quantity': quantity});
      final response = await http.post(
        Uri.parse('$_baseUrl/rewards/$rewardId/purchase'),
        headers: headers,
        body: body,
      ).timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(response, context: 'RewardStoreService.purchaseReward');
        return PurchaseResult(success: false, message: 'Session expired.', errorCode: 'UNAUTHORIZED');
      }

      final resBody = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = (resBody['data'] as Map<String, dynamic>?) ?? {};
        final purchaseData = data['purchase'] as Map<String, dynamic>?;
        return PurchaseResult(
          success: true,
          message: resBody['message']?.toString() ?? 'Purchase successful!',
          purchase: purchaseData != null ? RewardPurchaseModel.fromJson(purchaseData) : null,
          newRoxBalance: data['newRoxBalance'] as int?,
          alreadyProcessed: data['alreadyProcessed'] == true,
        );
      }

      final errorCode = resBody['code']?.toString() ?? '';
      final errorMsg = _mapPurchaseError(errorCode, resBody['message']?.toString());
      return PurchaseResult(success: false, message: errorMsg, errorCode: errorCode);
    } catch (e) {
      if (e is SocketException) {
        return PurchaseResult(success: false, message: 'No internet connection.', errorCode: 'NETWORK');
      }
      return PurchaseResult(success: false, message: 'Purchase failed. Please try again.', errorCode: 'UNKNOWN');
    }
  }

  String _mapPurchaseError(String code, String? serverMessage) {
    switch (code) {
      case 'INSUFFICIENT_ROX': return 'Not enough ROX to complete this purchase.';
      case 'REWARD_SOLD_OUT': return 'This reward is sold out.';
      case 'REWARD_INACTIVE':
      case 'REWARD_UNAVAILABLE': return 'This reward is currently unavailable.';
      case 'PURCHASE_LIMIT_REACHED': return 'You have reached the purchase limit for this reward.';
      case 'ALREADY_OWNED': return 'You already own this reward.';
      case 'REWARD_FULFILLMENT_NOT_CONFIGURED': return 'Fulfillment is pending setup. Check back soon.';
      case 'REWARD_NOT_FOUND': return 'Reward not found.';
      default: return serverMessage ?? 'Purchase failed. Please try again.';
    }
  }

  Future<ApiResponse<MyPurchasesResult>> getMyPurchases({int page = 1, int limit = 20, String? status}) async {
    try {
      final headers = await _getHeaders();
      final params = <String, String>{'page': page.toString(), 'limit': limit.toString()};
      if (status != null && status.isNotEmpty) params['status'] = status;

      final uri = Uri.parse('$_baseUrl/my-purchases').replace(queryParameters: params);
      final response = await http.get(uri, headers: headers).timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(response, context: 'RewardStoreService.getMyPurchases');
        return ApiResponse(success: false, error: 'Session expired.', statusCode: 401);
      }
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = (body['data'] as Map<String, dynamic>?) ?? {};
        return ApiResponse(success: true, data: MyPurchasesResult.fromJson(data), statusCode: 200);
      }
      final err = jsonDecode(response.body) as Map<String, dynamic>;
      return ApiResponse(success: false, error: err['message']?.toString() ?? 'Failed to fetch purchases', statusCode: response.statusCode);
    } catch (e) {
      return _handleError(e);
    }
  }

  Future<ApiResponse<MyRewardsResult>> getMyRewards({int page = 1, int limit = 20}) async {
    try {
      final headers = await _getHeaders();
      final params = <String, String>{'page': page.toString(), 'limit': limit.toString()};

      final uri = Uri.parse('$_baseUrl/my-rewards').replace(queryParameters: params);
      final response = await http.get(uri, headers: headers).timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthService.handleUnauthorizedResponse(response, context: 'RewardStoreService.getMyRewards');
        return ApiResponse(success: false, error: 'Session expired.', statusCode: 401);
      }
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = (body['data'] as Map<String, dynamic>?) ?? {};
        return ApiResponse(success: true, data: MyRewardsResult.fromJson(data), statusCode: 200);
      }
      final err = jsonDecode(response.body) as Map<String, dynamic>;
      return ApiResponse(success: false, error: err['message']?.toString() ?? 'Failed to fetch rewards', statusCode: response.statusCode);
    } catch (e) {
      return _handleError(e);
    }
  }
}
