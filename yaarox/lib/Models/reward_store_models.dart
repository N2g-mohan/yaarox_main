// ===========================================================================
// 🛍️ YAAROX REWARD STORE MODELS — AUTHORITATIVE BACKEND DRIVEN SCHEMA
// ===========================================================================

int _parseInt(dynamic value, [int defaultValue = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? defaultValue;
  return defaultValue;
}

bool _parseBool(dynamic value, [bool defaultValue = false]) {
  if (value is bool) return value;
  if (value is String) return value.toLowerCase() == 'true';
  if (value is num) return value != 0;
  return defaultValue;
}

String _parseString(dynamic value, [String defaultValue = '']) {
  if (value == null) return defaultValue;
  return value.toString();
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  try {
    return DateTime.parse(value.toString());
  } catch (_) {
    return null;
  }
}

/// 🎁 Single Reward Item Model in Catalog
class RewardItemModel {
  final String id;
  final String title;
  final String slug;
  final String description;
  final String image;
  final String type; // IN_APP | REAL_WORLD
  final String category; // PROFILE_CUSTOMIZATION, CREATOR_BOOST, CHALLENGE_ENTRY, STREAK_FREEZE, EXCLUSIVE_CONTENT, EASY_REWARD, VOUCHER, PREMIUM_REWARD, LIMITED_EDITION, MERCHANDISE
  final int roxCost;
  final bool isActive;
  final bool isFeatured;
  final bool isLimited;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int stock;
  final bool unlimitedStock;
  final String purchaseMode; // ONE_TIME | REPEATABLE
  final int? maxPerUser;
  final DateTime? createdAt;

  const RewardItemModel({
    required this.id,
    required this.title,
    required this.slug,
    this.description = '',
    this.image = '',
    required this.type,
    required this.category,
    required this.roxCost,
    this.isActive = false,
    this.isFeatured = false,
    this.isLimited = false,
    this.startsAt,
    this.endsAt,
    this.stock = 0,
    this.unlimitedStock = false,
    this.purchaseMode = 'ONE_TIME',
    this.maxPerUser,
    this.createdAt,
  });

  factory RewardItemModel.fromJson(Map<String, dynamic> json) {
    return RewardItemModel(
      id: _parseString(json['_id'] ?? json['id']),
      title: _parseString(json['title']),
      slug: _parseString(json['slug']),
      description: _parseString(json['description']),
      image: _parseString(json['image']),
      type: _parseString(json['type'], 'IN_APP'),
      category: _parseString(json['category'], 'EASY_REWARD'),
      roxCost: _parseInt(json['roxCost']),
      isActive: _parseBool(json['isActive']),
      isFeatured: _parseBool(json['isFeatured']),
      isLimited: _parseBool(json['isLimited']),
      startsAt: _parseDateTime(json['startsAt']),
      endsAt: _parseDateTime(json['endsAt']),
      stock: _parseInt(json['stock']),
      unlimitedStock: _parseBool(json['unlimitedStock']),
      purchaseMode: _parseString(json['purchaseMode'], 'ONE_TIME'),
      maxPerUser: json['maxPerUser'] != null ? _parseInt(json['maxPerUser']) : null,
      createdAt: _parseDateTime(json['createdAt']),
    );
  }

  bool get isSoldOut => !unlimitedStock && stock <= 0;
  bool get isInApp => type == 'IN_APP';
  bool get isRealWorld => type == 'REAL_WORLD';
  bool get isOneTime => purchaseMode == 'ONE_TIME';

  String get categoryDisplayName {
    switch (category) {
      case 'PROFILE_CUSTOMIZATION':
        return 'Profile Customization';
      case 'CREATOR_BOOST':
        return 'Creator Boost';
      case 'CHALLENGE_ENTRY':
        return 'Challenge Entry';
      case 'STREAK_FREEZE':
        return 'Streak Freeze';
      case 'EXCLUSIVE_CONTENT':
        return 'Exclusive Content';
      case 'EASY_REWARD':
        return 'Easy Rewards';
      case 'VOUCHER':
        return 'Useful Vouchers';
      case 'PREMIUM_REWARD':
        return 'Premium Rewards';
      case 'LIMITED_EDITION':
        return 'Limited Edition';
      case 'MERCHANDISE':
        return 'Merchandise';
      default:
        return category.replaceAll('_', ' ');
    }
  }

  String get typeDisplayName => isInApp ? 'In-App Perk' : 'Real-World Reward';
}

/// 📚 Catalog Query Result
class RewardCatalogResult {
  final List<RewardItemModel> rewards;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const RewardCatalogResult({
    required this.rewards,
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  factory RewardCatalogResult.fromJson(Map<String, dynamic> json) {
    final rawList = json['rewards'] ?? json['data'] ?? [];
    final list = (rawList as List)
        .whereType<Map<String, dynamic>>()
        .map((e) => RewardItemModel.fromJson(e))
        .toList();

    final pagination = json['pagination'] as Map<String, dynamic>?;

    return RewardCatalogResult(
      rewards: list,
      total: _parseInt(pagination?['total'] ?? json['total'] ?? list.length),
      page: _parseInt(pagination?['page'] ?? json['page'] ?? 1),
      limit: _parseInt(pagination?['limit'] ?? json['limit'] ?? 20),
      totalPages: _parseInt(pagination?['totalPages'] ?? json['totalPages'] ?? 1),
    );
  }
}

/// 🧾 Historical Purchase Record
class RewardPurchaseModel {
  final String id;
  final String userId;
  final String rewardId;
  final String rewardTitle;
  final String rewardSlug;
  final String rewardType;
  final String rewardCategory;
  final String purchaseType;
  final String purchaseMode;
  final int quantity;
  final int roxPaid;
  final String status; // PENDING, PROCESSING, FULFILLED, COMPLETED, FAILED, CANCELLED, REFUNDED
  final String fulfillmentStatus; // NOT_REQUIRED, PENDING, PROCESSING, FULFILLED, FAILED
  final String purchaseReference;
  final String idempotencyKey;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const RewardPurchaseModel({
    required this.id,
    required this.userId,
    required this.rewardId,
    required this.rewardTitle,
    required this.rewardSlug,
    required this.rewardType,
    required this.rewardCategory,
    required this.purchaseType,
    required this.purchaseMode,
    required this.quantity,
    required this.roxPaid,
    required this.status,
    required this.fulfillmentStatus,
    required this.purchaseReference,
    this.idempotencyKey = '',
    this.createdAt,
    this.updatedAt,
  });

  factory RewardPurchaseModel.fromJson(Map<String, dynamic> json) {
    return RewardPurchaseModel(
      id: _parseString(json['_id'] ?? json['id']),
      userId: _parseString(json['userId']),
      rewardId: _parseString(json['rewardId']),
      rewardTitle: _parseString(json['rewardTitle']),
      rewardSlug: _parseString(json['rewardSlug']),
      rewardType: _parseString(json['rewardType'], 'IN_APP'),
      rewardCategory: _parseString(json['rewardCategory']),
      purchaseType: _parseString(json['purchaseType'], 'IN_APP'),
      purchaseMode: _parseString(json['purchaseMode'], 'ONE_TIME'),
      quantity: _parseInt(json['quantity'], 1),
      roxPaid: _parseInt(json['roxPaid']),
      status: _parseString(json['status'], 'COMPLETED'),
      fulfillmentStatus: _parseString(json['fulfillmentStatus'], 'NOT_REQUIRED'),
      purchaseReference: _parseString(json['purchaseReference']),
      idempotencyKey: _parseString(json['idempotencyKey']),
      createdAt: _parseDateTime(json['createdAt']),
      updatedAt: _parseDateTime(json['updatedAt']),
    );
  }

  bool get isCompleted => status == 'COMPLETED' || status == 'FULFILLED';
  bool get isPending => status == 'PENDING' || status == 'PROCESSING';
  bool get isFailed => status == 'FAILED' || status == 'CANCELLED';
}

/// 📦 My Purchases Result
class MyPurchasesResult {
  final List<RewardPurchaseModel> purchases;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const MyPurchasesResult({
    required this.purchases,
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  factory MyPurchasesResult.fromJson(Map<String, dynamic> json) {
    final rawList = json['purchases'] ?? json['data'] ?? [];
    final list = (rawList as List)
        .whereType<Map<String, dynamic>>()
        .map((e) => RewardPurchaseModel.fromJson(e))
        .toList();

    final pagination = json['pagination'] as Map<String, dynamic>?;

    return MyPurchasesResult(
      purchases: list,
      total: _parseInt(pagination?['total'] ?? json['total'] ?? list.length),
      page: _parseInt(pagination?['page'] ?? json['page'] ?? 1),
      limit: _parseInt(pagination?['limit'] ?? json['limit'] ?? 20),
      totalPages: _parseInt(pagination?['totalPages'] ?? json['totalPages'] ?? 1),
    );
  }
}

/// 👑 Owned / Acquired Reward Model
class MyRewardItemModel {
  final String rewardId;
  final String title;
  final String slug;
  final String type;
  final String category;
  final int totalQuantity;
  final int totalRoxPaid;
  final int purchaseCount;
  final DateTime? lastPurchasedAt;

  const MyRewardItemModel({
    required this.rewardId,
    required this.title,
    required this.slug,
    required this.type,
    required this.category,
    required this.totalQuantity,
    required this.totalRoxPaid,
    required this.purchaseCount,
    this.lastPurchasedAt,
  });

  factory MyRewardItemModel.fromJson(Map<String, dynamic> json) {
    return MyRewardItemModel(
      rewardId: _parseString(json['rewardId'] ?? json['_id']),
      title: _parseString(json['title'] ?? json['rewardTitle']),
      slug: _parseString(json['slug'] ?? json['rewardSlug']),
      type: _parseString(json['type'] ?? json['rewardType'], 'IN_APP'),
      category: _parseString(json['category'] ?? json['rewardCategory']),
      totalQuantity: _parseInt(json['totalQuantity'] ?? json['quantity'], 1),
      totalRoxPaid: _parseInt(json['totalRoxPaid'] ?? json['roxPaid']),
      purchaseCount: _parseInt(json['purchaseCount'], 1),
      lastPurchasedAt: _parseDateTime(json['lastPurchasedAt'] ?? json['createdAt']),
    );
  }
}

/// 🎒 My Rewards Result
class MyRewardsResult {
  final List<MyRewardItemModel> rewards;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const MyRewardsResult({
    required this.rewards,
    this.total = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
  });

  factory MyRewardsResult.fromJson(Map<String, dynamic> json) {
    final rawList = json['rewards'] ?? json['data'] ?? [];
    final list = (rawList as List)
        .whereType<Map<String, dynamic>>()
        .map((e) => MyRewardItemModel.fromJson(e))
        .toList();

    final pagination = json['pagination'] as Map<String, dynamic>?;

    return MyRewardsResult(
      rewards: list,
      total: _parseInt(pagination?['total'] ?? json['total'] ?? list.length),
      page: _parseInt(pagination?['page'] ?? json['page'] ?? 1),
      limit: _parseInt(pagination?['limit'] ?? json['limit'] ?? 20),
      totalPages: _parseInt(pagination?['totalPages'] ?? json['totalPages'] ?? 1),
    );
  }
}

/// ⚡ Purchase Execution API Result
class PurchaseResult {
  final bool success;
  final String message;
  final RewardPurchaseModel? purchase;
  final int? newRoxBalance;
  final bool alreadyProcessed;
  final String? errorCode;
  final String? error;

  const PurchaseResult({
    required this.success,
    required this.message,
    this.purchase,
    this.newRoxBalance,
    this.alreadyProcessed = false,
    this.errorCode,
    this.error,
  });
}
