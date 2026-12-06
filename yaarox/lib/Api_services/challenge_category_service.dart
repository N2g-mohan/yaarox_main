import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 🗃️  Backend Models
// ─────────────────────────────────────────────────────────────────────────────

/// Maps color hex string from backend → Flutter Color
Color _hexToColor(String? hex, {Color fallback = AppColors.challengeAccentPurple}) {
  if (hex == null || hex.isEmpty) return fallback;
  final cleaned = hex.replaceFirst('#', '').padLeft(6, '0');
  return Color(int.parse('FF$cleaned', radix: 16));
}

/// Maps category heroType string → Flutter IconData
IconData _iconFromName(String? name) {
  const map = {
    'code_rounded': Icons.code_rounded,
    'play_arrow_rounded': Icons.play_arrow_rounded,
    'psychology_rounded': Icons.psychology_rounded,
    'groups_rounded': Icons.groups_rounded,
    'sports_kabaddi_rounded': Icons.sports_kabaddi_rounded,
    'group_add_rounded': Icons.group_add_rounded,
    'menu_book_rounded': Icons.menu_book_rounded,
    'local_fire_department_rounded': Icons.local_fire_department_rounded,
    'smart_toy_rounded': Icons.smart_toy_rounded,
    'terminal_rounded': Icons.terminal_rounded,
    'web_rounded': Icons.web_rounded,
    'cloud_rounded': Icons.cloud_rounded,
    'account_tree_rounded': Icons.account_tree_rounded,
    'slow_motion_video_rounded': Icons.slow_motion_video_rounded,
    'movie_filter_rounded': Icons.movie_filter_rounded,
    'auto_awesome_rounded': Icons.auto_awesome_rounded,
    'video_library_rounded': Icons.video_library_rounded,
    'compare_rounded': Icons.compare_rounded,
    'public_rounded': Icons.public_rounded,
    'science_rounded': Icons.science_rounded,
    'account_balance_rounded': Icons.account_balance_rounded,
    'military_tech_rounded': Icons.military_tech_rounded,
    'lightbulb_rounded': Icons.lightbulb_rounded,
    'favorite_rounded': Icons.favorite_rounded,
    'volunteer_activism_rounded': Icons.volunteer_activism_rounded,
    'diversity_3_rounded': Icons.diversity_3_rounded,
    'handshake_rounded': Icons.handshake_rounded,
    'campaign_rounded': Icons.campaign_rounded,
    'sports_esports_rounded': Icons.sports_esports_rounded,
    'bolt_rounded': Icons.bolt_rounded,
    'workspace_premium_rounded': Icons.workspace_premium_rounded,
    'extension_rounded': Icons.extension_rounded,
    'hub_rounded': Icons.hub_rounded,
    'co_present_rounded': Icons.co_present_rounded,
    'calendar_month_rounded': Icons.calendar_month_rounded,
    'auto_stories_rounded': Icons.auto_stories_rounded,
    'whatshot_rounded': Icons.whatshot_rounded,
    'school_rounded': Icons.school_rounded,
    'calendar_today_rounded': Icons.calendar_today_rounded,
    'help_outline_rounded': Icons.help_outline_rounded,
    'task_alt_rounded': Icons.task_alt_rounded,
    'event_available_rounded': Icons.event_available_rounded,
  };
  return map[name] ?? Icons.auto_awesome_rounded;
}

// ─────────────────────────────────────────────────────────────────────────────
// 🏷️  Category Model (replaces ChallengeCategoryData from category_data.dart)
// ─────────────────────────────────────────────────────────────────────────────

class BackendCategoryMeta {
  final String id;
  final String title;
  final String tagline;
  final String subtitle;
  final String participants;
  final String challengesCount;
  final String rating;
  final Color primaryColor;
  final Color secondaryColor;
  final Color badgeBgColor;
  final IconData categoryIcon;
  final String heroType;

  const BackendCategoryMeta({
    required this.id,
    required this.title,
    required this.tagline,
    required this.subtitle,
    required this.participants,
    required this.challengesCount,
    required this.rating,
    required this.primaryColor,
    required this.secondaryColor,
    required this.badgeBgColor,
    required this.categoryIcon,
    required this.heroType,
  });

  factory BackendCategoryMeta.fromJson(Map<String, dynamic> j) {
    return BackendCategoryMeta(
      id: j['id']?.toString() ?? j['_id']?.toString() ?? '',
      title: j['title']?.toString() ?? '',
      tagline: j['tagline']?.toString() ?? '',
      subtitle: j['subtitle']?.toString() ?? '',
      participants: j['participants']?.toString() ?? '0',
      challengesCount: j['challengesCount']?.toString() ?? '0',
      rating: j['rating']?.toString() ?? '4.5',
      primaryColor: _hexToColor(j['primaryColorHex']?.toString()),
      secondaryColor: _hexToColor(
        j['secondaryColorHex']?.toString(),
        fallback: AppColors.challengeAccentCyan,
      ),
      badgeBgColor: _hexToColor(
        j['badgeBgColorHex']?.toString(),
        fallback: AppColors.challengeCategoryServiceAccentDarkBlue,
      ),
      categoryIcon: _iconFromName(j['categoryIconName']?.toString()),
      heroType: j['heroType']?.toString() ?? 'tech',
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 🏆  Challenge Model (individual challenge within a category)
// ─────────────────────────────────────────────────────────────────────────────

class BackendChallenge {
  final String id;
  final String title;
  final String tagline;
  final String description;
  final String icon;
  final String difficulty;
  final String durationText;
  final int tokenReward;
  final int xpReward;
  final String rewardText;
  final bool isPopular;
  final int participantsCount;
  final String category;

  const BackendChallenge({
    required this.id,
    required this.title,
    required this.tagline,
    required this.description,
    required this.icon,
    required this.difficulty,
    required this.durationText,
    required this.tokenReward,
    required this.xpReward,
    required this.rewardText,
    required this.isPopular,
    required this.participantsCount,
    required this.category,
  });

  IconData get iconData => _iconFromName(icon);

  factory BackendChallenge.fromJson(Map<String, dynamic> j) {
    final rawId = j['_id'] ?? j['id'] ?? j['challengeId'];
    return BackendChallenge(
      id: rawId?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: j['title']?.toString() ?? '',
      tagline: j['tagline']?.toString() ?? '',
      description: j['description']?.toString() ?? '',
      icon: j['icon']?.toString() ?? 'auto_awesome_rounded',
      difficulty: j['difficulty']?.toString() ?? 'Medium',
      durationText: j['durationText']?.toString() ?? '',
      tokenReward: _parseInt(j['tokenReward'] ?? j['coinReward'] ?? 100),
      xpReward: _parseInt(j['xpReward'] ?? 50),
      rewardText: j['rewardText']?.toString() ?? '',
      isPopular: j['isPopular'] == true,
      participantsCount: _parseInt(j['participantsCount'] ?? 120),
      category: j['category']?.toString() ?? '',
    );
  }

  static int _parseInt(dynamic v) {
    if (v is int) return v;
    return int.tryParse(v?.toString() ?? '0') ?? 0;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 🌐  API Service
// ─────────────────────────────────────────────────────────────────────────────

class ChallengeCategoryService {
  static const Duration _timeout = Duration(seconds: 12);

  /// Fetch all category metadata list
  static Future<List<BackendCategoryMeta>> fetchAllCategories() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/challenges/categories'))
          .timeout(_timeout);

      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        final data = body['data'];
        if (data is List) {
          return data
              .map(
                (e) =>
                    BackendCategoryMeta.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
        }
      }
    } catch (e) {
      debugPrint('ChallengeCategoryService.fetchAllCategories error: $e');
    }
    return [];
  }

  /// Fetch one category + its challenges from backend
  static Future<CategoryDetailResult?> fetchCategoryDetail(
    String categoryId,
  ) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/challenges/categories/$categoryId'))
          .timeout(_timeout);

      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        final d = body['data'];
        if (d != null) {
          final meta = BackendCategoryMeta.fromJson(
            Map<String, dynamic>.from(d['category'] ?? {}),
          );
          final rawList = d['challenges'] as List? ?? [];
          final challenges = rawList
              .map(
                (e) => BackendChallenge.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
          return CategoryDetailResult(category: meta, challenges: challenges);
        }
      }
    } catch (e) {
      debugPrint('ChallengeCategoryService.fetchCategoryDetail error: $e');
    }
    return null;
  }
}

class CategoryDetailResult {
  final BackendCategoryMeta category;
  final List<BackendChallenge> challenges;

  const CategoryDetailResult({
    required this.category,
    required this.challenges,
  });

  /// All popular challenges
  List<BackendChallenge> get popularChallenges =>
      challenges.where((c) => c.isPopular).toList();

  /// All ongoing (non-popular) challenges — or if all are popular, return all
  List<BackendChallenge> get ongoingChallenges {
    final nonPopular = challenges.where((c) => !c.isPopular).toList();
    return nonPopular.isNotEmpty ? nonPopular : challenges;
  }
}
