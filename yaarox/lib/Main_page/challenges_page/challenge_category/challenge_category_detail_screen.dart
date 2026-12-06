import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../../Api_services/challenge_category_service.dart';
import '../../../Api_services/challenge_service.dart';
import '../widgets/user_header_widget.dart';
import '../reward_store/reward_store_page.dart';
import '../challenge_screen/challenge_detail_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 🚪 Entry-point Widget — loads data from backend before showing the screen
// ─────────────────────────────────────────────────────────────────────────────
class ChallengeCategoryDetailScreen extends StatefulWidget {
  /// The category id (e.g. 'tech_coding', 'reels_video', etc.)
  final String categoryId;

  /// Optionally pass pre-loaded meta to avoid double fetch on fast navigations
  final BackendCategoryMeta? preloadedMeta;

  const ChallengeCategoryDetailScreen({
    super.key,
    required this.categoryId,
    this.preloadedMeta,
  });

  @override
  State<ChallengeCategoryDetailScreen> createState() =>
      _ChallengeCategoryDetailScreenState();
}

class _ChallengeCategoryDetailScreenState
    extends State<ChallengeCategoryDetailScreen> {
  final ChallengeService _challengeService = ChallengeService();
  CategoryDetailResult? _result;
  bool _isLoading = true;
  String? _error;

  final Set<String> _joinedChallenges = {};
  final Set<String> _bookmarkedItems = {};

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final result = await ChallengeCategoryService.fetchCategoryDetail(
      widget.categoryId,
    );
    if (!mounted) return;
    setState(() {
      _result = result;
      _isLoading = false;
      if (result == null) {
        _error = 'Could not load category data. Please check your connection.';
      }
    });
  }

  Future<void> _handleJoin(BackendChallenge c) async {
    final res = await _challengeService.joinChallenge(c.id);
    if (!mounted) return;

    if (res.success) {
      setState(() {
        _joinedChallenges.add(c.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.data?['alreadyJoined'] == true
                ? 'Already participating in ${c.title}'
                : 'Joined: ${c.title} 🎉',
          ),
          backgroundColor: AppColors.challengeCategoryDetailBackgroundDarkCharcoal,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _fetchData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.error ?? 'Failed to join challenge'),
          backgroundColor: AppColors.loginTextRed,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.storyViewerAccentDeepBlack,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.challengeAccentPurple),
        ),
      );
    }

    if (_error != null || _result == null) {
      return Scaffold(
        backgroundColor: AppColors.storyViewerAccentDeepBlack,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                color: AppColors.challengeCategoriesAccentMutedBlue,
                size: 52,
              ),
              const SizedBox(height: 14),
              Text(
                _error ?? 'Something went wrong',
                style: const TextStyle(
                  color: AppColors.challengeCategoryDetailTextBlueShade2,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _fetchData,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.challengeAccentPurple,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final data = _result!.category;
    final popular = _result!.popularChallenges;
    final ongoing = _result!.ongoingChallenges;

    return Scaffold(
      backgroundColor: AppColors.storyViewerAccentDeepBlack,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 1. Top App Bar
            _buildTopAppBar(context, data),

            // Main Scrollable Content
            Expanded(
              child: RefreshIndicator(
                onRefresh: _fetchData,
                color: data.primaryColor,
                backgroundColor: AppColors.challengeCategoriesBackgroundDeepCharcoal,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),

                      // 2. Hero Section
                      _buildHeroSection(data),

                      const SizedBox(height: 22),

                      // 3. Popular Challenges
                      if (popular.isNotEmpty) ...[
                        _buildSectionHeader(
                          title: 'Popular Challenges',
                          actionText: 'See all',
                          onActionTap: () {},
                          color: data.primaryColor,
                        ),
                        const SizedBox(height: 12),
                        _buildPopularChallenges(popular, data),
                        const SizedBox(height: 24),
                      ],

                      // 4. Ongoing Challenges
                      if (ongoing.isNotEmpty) ...[
                        _buildSectionHeader(
                          title: 'Ongoing Challenges',
                          actionText: '',
                          onActionTap: () {},
                          color: data.primaryColor,
                        ),
                        const SizedBox(height: 12),
                        _buildOngoingChallenges(ongoing, data),
                      ],

                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ),

            // 5. Bottom Navigation Bar
            _buildBottomNavigationBar(context),
          ],
        ),
      ),
    );
  }

  // ==================== 1. TOP APP BAR ====================
  Widget _buildTopAppBar(BuildContext context, BackendCategoryMeta data) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 10.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.challengeCategoriesBackgroundDeepCharcoal,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.challengeCategoriesBorderDarkBlueShade3, width: 1),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),

          Row(
            children: [
              const LiveTokenChipWidget(showStoreSubtitle: false),
              const SizedBox(width: 10),
              const UserProfileHeaderAvatar(size: 36),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== 2. HERO SECTION ====================
  Widget _buildHeroSection(BackendCategoryMeta data) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18.0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              data.primaryColor.withValues(alpha: 0.25),
              data.secondaryColor.withValues(alpha: 0.08),
              Colors.transparent,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: data.primaryColor.withValues(alpha: 0.3),
            width: 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: data.badgeBgColor.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(data.categoryIcon, color: data.primaryColor, size: 12),
                  const SizedBox(width: 5),
                  Text(
                    data.tagline,
                    style: TextStyle(
                      color: data.primaryColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            Text(
              data.title.replaceAll('\\n', '\n'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 8),

            Text(
              data.subtitle.replaceAll('\\n', '\n'),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),

            Row(
              children: [
                _buildStatBadge(
                  Icons.people_alt_rounded,
                  data.participants,
                  'Active',
                ),
                const SizedBox(width: 10),
                _buildStatBadge(
                  Icons.assignment_rounded,
                  data.challengesCount,
                  'Tasks',
                ),
                const SizedBox(width: 10),
                _buildStatBadge(Icons.star_rounded, data.rating, 'Rating'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBadge(IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.challengeCategoriesBackgroundDeepCharcoal,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.challengeCategoriesBorderDarkBlueShade3, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.challengeAccentPurple, size: 13),
          const SizedBox(width: 5),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.challengeCategoryDetailTextBlueShade1,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String actionText,
    required VoidCallback onActionTap,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (actionText.isNotEmpty)
            GestureDetector(
              onTap: onActionTap,
              child: Text(
                actionText,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==================== 3. POPULAR CHALLENGES ====================
  Widget _buildPopularChallenges(
    List<BackendChallenge> list,
    BackendCategoryMeta data,
  ) {
    return SizedBox(
      height: 165,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: list.length,
        itemBuilder: (ctx, i) {
          final c = list[i];
          final isJoined = _joinedChallenges.contains(c.id);
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChallengeDetailScreen(
                    challengeId: c.id,
                    initialTitle: c.title,
                  ),
                ),
              ).then((_) => _fetchData());
            },
            child: Container(
              width: 136,
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.challengeCategoriesAccentDeepCharcoalShade1,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isJoined
                      ? data.primaryColor.withValues(alpha: 0.6)
                      : AppColors.challengeCategoriesBorderDarkBlueShade1,
                  width: 1.2,
                ),
                boxShadow: isJoined
                    ? [
                        BoxShadow(
                          color: data.primaryColor.withValues(alpha: 0.15),
                          blurRadius: 12,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: data.primaryColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      c.iconData,
                      color: data.secondaryColor,
                      size: 19,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    c.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        color: AppColors.challengeCategoriesIconLightGold,
                        size: 12,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${c.tokenReward} ROX',
                        style: const TextStyle(
                          color: AppColors.challengeCategoriesIconLightGold,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => _handleJoin(c),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        color: isJoined
                            ? data.primaryColor
                            : data.primaryColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Center(
                        child: Text(
                          isJoined ? '✓ Joined' : 'Join Now',
                          style: TextStyle(
                            color: isJoined ? Colors.white : data.primaryColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ==================== 4. ONGOING CHALLENGES ====================
  Widget _buildOngoingChallenges(
    List<BackendChallenge> list,
    BackendCategoryMeta data,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: list.map((c) {
          final isJoined = _joinedChallenges.contains(c.id);
          final isBookmarked = _bookmarkedItems.contains(c.id);
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChallengeDetailScreen(
                    challengeId: c.id,
                    initialTitle: c.title,
                  ),
                ),
              ).then((_) => _fetchData());
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.challengeCategoriesAccentDeepCharcoalShade1,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isJoined
                      ? data.primaryColor.withValues(alpha: 0.5)
                      : AppColors.challengeCategoriesBorderDarkBlueShade1,
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: data.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: data.primaryColor.withValues(alpha: 0.25),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      c.iconData,
                      color: data.secondaryColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        if (c.description.isNotEmpty)
                          Text(
                            c.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.challengeCategoryDetailTextBlueShade2,
                              fontSize: 11,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.stars_rounded,
                              color: AppColors.challengeCategoriesIconLightGold,
                              size: 12,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${c.tokenReward} ROX',
                              style: const TextStyle(
                                color: AppColors.challengeCategoriesIconLightGold,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.bolt_rounded,
                              color: AppColors.homeLuxuryPurpleLight,
                              size: 12,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '${c.xpReward} XP',
                              style: const TextStyle(
                                color: AppColors.homeLuxuryPurpleLight,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildDifficultyChip(c.difficulty),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Column(
                    children: [
                      GestureDetector(
                        onTap: () => setState(
                          () => isBookmarked
                              ? _bookmarkedItems.remove(c.id)
                              : _bookmarkedItems.add(c.id),
                        ),
                        child: Icon(
                          isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: isBookmarked
                              ? data.primaryColor
                              : AppColors.challengeCategoriesAccentMutedBlue,
                          size: 20,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => _handleJoin(c),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isJoined
                                ? data.primaryColor
                                : data.primaryColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isJoined ? 'Joined' : 'Join',
                            style: TextStyle(
                              color: isJoined
                                  ? Colors.white
                                  : data.primaryColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDifficultyChip(String difficulty) {
    final colors = {
      'easy': AppColors.challengeCategoryDetailAccentGreen,
      'medium': AppColors.socialCategoryPrimaryOrange,
      'hard': AppColors.socialSpreadPositivityPopularAccentRed,
      'expert': AppColors.homeLuxuryPink,
    };
    final c = colors[difficulty.toLowerCase()] ?? AppColors.challengeCategoryDetailTextBlueShade2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: c.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Text(
        difficulty.toUpperCase(),
        style: TextStyle(color: c, fontSize: 8.5, fontWeight: FontWeight.w700),
      ),
    );
  }

  // ==================== 5. BOTTOM NAV ====================
  Widget _buildBottomNavigationBar(BuildContext context) {
    const items = [
      {'icon': Icons.home_rounded, 'label': 'Home'},
      {'icon': Icons.emoji_events_rounded, 'label': 'Challenges'},
      {'icon': Icons.add_box_rounded, 'label': 'Create'},
      {'icon': Icons.storefront_rounded, 'label': 'Store'},
      {'icon': Icons.person_rounded, 'label': 'Profile'},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.challengeCategoriesAccentDeepCharcoalShade1,
        border: Border(
          top: BorderSide(color: AppColors.challengeCategoriesBorderDarkBlueShade1, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(items.length, (i) {
          final isActive = i == 1;
          return GestureDetector(
            onTap: () {
              if (i == 3) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RewardStorePage(userCoins: 0),
                  ),
                );
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  items[i]['icon'] as IconData,
                  color: isActive
                      ? AppColors.challengeAccentPurple
                      : AppColors.challengeCategoriesAccentMutedBlue,
                  size: 22,
                ),
                const SizedBox(height: 3),
                Text(
                  items[i]['label'] as String,
                  style: TextStyle(
                    color: isActive
                        ? AppColors.challengeAccentPurple
                        : AppColors.challengeCategoriesAccentMutedBlue,
                    fontSize: 9.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
