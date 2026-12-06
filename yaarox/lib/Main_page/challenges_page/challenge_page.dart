import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../Api_services/challenge_service.dart';
import '../../Api_services/challenge_category_service.dart';
import '../../Models/challenge_models.dart';
import 'challenge_screen/seven_days_challenge_screen.dart';
import 'challenge_screen/monthly_challenge_screen.dart';
import 'challenge_screen/challenge_detail_screen.dart';
import 'reward_store/reward_store_page.dart';
import 'challenge_category/all_challenge_categories_page.dart';
import 'challenge_category/challenge_category_detail_screen.dart';
import 'widgets/user_header_widget.dart';
import '../../Widgets/animated_skeleton.dart';
import '../../Widgets/main_tab_route.dart';
import '../home_page.dart';
import '../post_screen/post_reel_upload.dart';
import '../profile_page.dart';

class AdventureChallengePage extends StatefulWidget {
  const AdventureChallengePage({super.key});

  @override
  State<AdventureChallengePage> createState() => _AdventureChallengePageState();
}

class _AdventureChallengePageState extends State<AdventureChallengePage> {
  final ChallengeService _challengeService = ChallengeService();

  int _currentCarouselIndex = 0;
  final PageController _pageController = PageController(viewportFraction: 0.92);

  bool _isLoading = true;
  String? _errorMessage;

  ChallengeOverviewResult? _overview;
  List<BackendCategoryMeta> _categories = [];
  List<PersonalizedMissionModel> _personalizedMissions = [];

  // Carousel slides using local assets
  final List<Map<String, dynamic>> _heroSlides = [
    {
      'asset': 'assets/cursole_image/shout out.png',
      'type': 'shoutout',
      'tag': '',
      'tagEmoji': '📢',
      'title': 'SHOUT OUT',
      'title2': 'TO ALL CHALLENGERS!',
      'subtitle': 'Keep participating and keep winning amazing rewards! ⚡',
      'accentColor': 0xFF7C4DFF,
    },
    {
      'asset': 'assets/cursole_image/champion of the week.png',
      'type': 'winner',
      'tag': 'WEEKLY WINNER',
      'tagEmoji': '🏆',
      'title': 'Champion of',
      'title2': 'This Week',
      'name': 'Top Contender',
      'prize': 'Win ROX & XP ⚡',
      'accentColor': 0xFFFFD54F,
    },
    {
      'asset': 'assets/cursole_image/king of the week.png',
      'type': 'winner',
      'tag': 'MONTHLY WINNER',
      'tagEmoji': '👑',
      'title': 'King of',
      'title2': 'This Month',
      'name': 'Monthly Master',
      'prize': '30-Day Crown 👑',
      'accentColor': 0xFFD4A853,
    },
    {
      'asset': 'assets/cursole_image/highest strik of the month.png',
      'type': 'streak',
      'tag': 'HIGH STREAK OF THE MONTH',
      'tagEmoji': '🔥',
      'title': 'HIGH STREAK',
      'title2': 'OF THE MONTH',
      'name': 'Streak Masters',
      'streak': '7 & 30 Days in a row! 🔥',
      'accentColor': 0xFFFF6B35,
    },
    {
      'asset': 'assets/cursole_image/new challenge alert.png',
      'type': 'alert',
      'tag': 'NEW CHALLENGE ALERT',
      'tagEmoji': '🚀',
      'title': 'NEW CHALLENGES',
      'title2': 'ARE LIVE!',
      'subtitle':
          'Exciting challenges across 8 categories are waiting for you.',
      'buttonText': 'Explore Now',
      'accentColor': 0xFF7C4DFF,
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final overviewRes = await _challengeService.getOverview();
    final catList = await ChallengeCategoryService.fetchAllCategories();
    final personalizedRes = await _challengeService.getPersonalizedMissions();

    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (overviewRes.success) {
        _overview = overviewRes.data;
      } else {
        _errorMessage = overviewRes.error;
      }
      _categories = catList;
      _personalizedMissions = personalizedRes.data ?? [];
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeLuxuryBackground,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) < -250) {
                    Navigator.push(
                      context,
                      buildMainTabRoute(
                        RewardStorePage(
                          userCoins: _overview?.user.roxBalance ?? 0,
                        ),
                      ),
                    );
                  }
                },
                child: _isLoading
                    ? _buildChallengeLoadingState()
                    : RefreshIndicator(
                        onRefresh: _loadAllData,
                        color: AppColors.homeLuxuryPurple,
                        backgroundColor: AppColors.homeLuxuryCard,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),

                              // 1. TOP APP BAR / HEADER
                              _buildHeader(),

                              if (_errorMessage != null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent.withValues(
                                        alpha: 0.15,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.redAccent.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.error_outline,
                                          color: Colors.redAccent,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _errorMessage!,
                                            style: const TextStyle(
                                              color: Colors.redAccent,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _loadAllData,
                                          child: const Text(
                                            'Retry',
                                            style: TextStyle(
                                              color: AppColors
                                                  .homeLuxuryPurpleLight,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                              const SizedBox(height: 16),

                              // 2. HERO CAROUSEL CARD
                              _buildHeroCarousel(),

                              const SizedBox(height: 12),

                              // 3. CAROUSEL INDICATOR DOTS
                              _buildCarouselIndicators(),

                              const SizedBox(height: 20),

                              // 4. CATEGORIES SECTION HEADER
                              _buildSectionHeader(
                                title: 'Challenge Categories',
                                actionText: 'See all',
                                onActionTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const AllChallengeCategoriesPage(),
                                    ),
                                  );
                                },
                              ),

                              const SizedBox(height: 14),

                              // 5. CATEGORIES GRID
                              _buildCategoriesGrid(),

                              const SizedBox(height: 18),

                              // 6. 7 DAYS & MONTHLY FEATURE BANNERS
                              _buildFeatureBanners(),

                              const SizedBox(height: 22),

                              // 7. PERSONALIZED MISSIONS (if available)
                              if (_personalizedMissions.isNotEmpty) ...[
                                _buildPersonalizedMissionsSection(),
                                const SizedBox(height: 22),
                              ],

                              // 8. ACTIVE & FEATURED CHALLENGES
                              _buildFeaturedChallengesSection(),

                              const SizedBox(height: 30),
                            ],
                          ),
                        ),
                      ),
              ),
            ),

            // Bottom Navigation Bar
            _buildBottomNavigationBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildChallengeLoadingState() {
    return AnimatedSkeleton(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              SkeletonBox(width: 145, height: 26),
              SkeletonBox(width: 110, height: 38, radius: 14),
            ],
          ),
          const SizedBox(height: 18),
          const SkeletonBox(width: double.infinity, height: 195, radius: 22),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              SkeletonBox(width: 22, height: 6, radius: 4),
              SizedBox(width: 7),
              SkeletonBox(width: 6, height: 6, radius: 4),
              SizedBox(width: 7),
              SkeletonBox(width: 6, height: 6, radius: 4),
            ],
          ),
          const SizedBox(height: 24),
          const SkeletonBox(width: 190, height: 18),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 8,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 10,
              mainAxisSpacing: 12,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (_, __) => const Column(
              children: [
                SkeletonBox(width: 54, height: 54, radius: 16),
                SizedBox(height: 7),
                SkeletonBox(width: 48, height: 9),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: const [
              Expanded(child: SkeletonBox(height: 125, radius: 18)),
              SizedBox(width: 12),
              Expanded(child: SkeletonBox(height: 125, radius: 18)),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== 1. TOP APP BAR ====================
  Widget _buildHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 18.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Challenges',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          Row(
            children: [
              LiveTokenChipWidget(showStoreSubtitle: true),
              SizedBox(width: 10),
              UserProfileHeaderAvatar(size: 36),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== 2. HERO CAROUSEL ====================
  Widget _buildHeroCarousel() {
    return SizedBox(
      height: 195,
      child: PageView.builder(
        controller: _pageController,
        itemCount: _heroSlides.length,
        onPageChanged: (index) {
          setState(() {
            _currentCarouselIndex = index;
          });
        },
        itemBuilder: (context, index) {
          final item = _heroSlides[index];
          return _buildHeroCard(item);
        },
      ),
    );
  }

  Widget _buildHeroCard(Map<String, dynamic> item) {
    final accentColor = Color(item['accentColor'] as int);
    final type = item['type'] as String;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                item['asset'] as String,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: AppColors.challengeTextDarkCharcoal,
                  child: const Center(
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      color: Colors.white30,
                      size: 40,
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.7),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ((item['tag'] as String).isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.55),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '${item['tagEmoji']}  ${item['tag']}',
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (type == 'shoutout')
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item['title'] as String,
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          item['title2'] as String,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item['subtitle'] as String,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item['title'] as String,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          item['title2'] as String,
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (item['subtitle'] != null)
                          Text(
                            item['subtitle'] as String,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11.5,
                            ),
                          )
                        else if (item['prize'] != null)
                          Text(
                            item['prize'] as String,
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCarouselIndicators() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_heroSlides.length, (index) {
        final isActive = _currentCarouselIndex == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isActive ? 22 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.homeLuxuryPurple
                : AppColors.challengeAccentDarkBlue,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String actionText,
    required VoidCallback onActionTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (actionText.isNotEmpty)
            GestureDetector(
              onTap: onActionTap,
              child: Text(
                actionText,
                style: const TextStyle(
                  color: AppColors.homeLuxuryPurpleLight,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==================== CATEGORIES GRID ====================
  Widget _buildCategoriesGrid() {
    if (_categories.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _categories.length > 8 ? 8 : _categories.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          crossAxisSpacing: 10,
          mainAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemBuilder: (context, index) {
          final cat = _categories[index];
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChallengeCategoryDetailScreen(
                    categoryId: cat.id,
                    preloadedMeta: cat,
                  ),
                ),
              );
            },
            child: Column(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: cat.badgeBgColor.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: cat.primaryColor.withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      cat.categoryIcon,
                      color: cat.secondaryColor,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  cat.title.replaceAll('\n', ' '),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==================== FEATURE BANNERS ====================
  Widget _buildFeatureBanners() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          // 7 Days Challenge Banner
          Expanded(
            child: GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SevenDaysChallengeScreen(),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.challengeGradientDarkIndigo, AppColors.challengeGradientMutedIndigo],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.challengeBorderMutedIndigo,
                    width: 1.2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.challengeAccentMutedIndigo,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '7 DAYS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Streak Challenge',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Win 7-Day ROX & XP ⚡',
                      style: TextStyle(
                        color: AppColors.challengeTextIndigo,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Monthly Challenge Banner
          Expanded(
            child: GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MonthlyChallengeScreen(),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.challengeGradientDarkOrange, AppColors.challengeGradientMutedOrange],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.challengeBorderOrange,
                    width: 1.2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.challengeAccentMutedOrange,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '30 DAYS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Monthly Champion',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Earn Champion Crown 👑',
                      style: TextStyle(
                        color: AppColors.challengeTextOrange,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== PERSONALIZED MISSIONS ====================
  Widget _buildPersonalizedMissionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Your Personalized Missions',
          actionText: '',
          onActionTap: () {},
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 135,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _personalizedMissions.length,
            itemBuilder: (ctx, i) {
              final m = _personalizedMissions[i];
              return Container(
                width: 220,
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.homeLuxuryCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.homeLuxuryCardLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            m.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (m.isCompleted)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.homeLuxuryGreen,
                            size: 18,
                          ),
                      ],
                    ),
                    Text(
                      m.description.isNotEmpty
                          ? m.description
                          : 'Target: ${m.target}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.homeLuxuryTextSecondary,
                        fontSize: 11,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.stars_rounded,
                              color: AppColors.homeLuxuryGold,
                              size: 14,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '+${m.roxReward} ROX',
                              style: const TextStyle(
                                color: AppColors.homeLuxuryGold,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${m.currentProgress}/${m.target}',
                          style: TextStyle(
                            color: m.isCompleted
                                ? AppColors.homeLuxuryGreen
                                : AppColors.homeLuxuryPurpleLight,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ==================== FEATURED CHALLENGES ====================
  Widget _buildFeaturedChallengesSection() {
    final list = _overview?.challenges ?? [];
    if (list.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Featured Challenges',
          actionText: '',
          onActionTap: () {},
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: list.take(10).map((c) => _buildChallengeCard(c)).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildChallengeCard(ChallengeTemplateModel c) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                ChallengeDetailScreen(challengeId: c.id, initialTitle: c.title),
          ),
        ).then((_) => _loadAllData());
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.homeLuxuryCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.homeLuxuryCardLight),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.homeLuxuryPurple.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.homeLuxuryPurple.withValues(alpha: 0.3),
                ),
              ),
              child: const Icon(
                Icons.bolt_rounded,
                color: AppColors.homeLuxuryPurpleLight,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (c.isJoined)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF57D9A3,
                            ).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'JOINED',
                            style: TextStyle(
                              color: AppColors.homeLuxuryGreen,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (c.description.isNotEmpty)
                    Text(
                      c.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.homeLuxuryTextSecondary,
                        fontSize: 11,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        color: AppColors.homeLuxuryGold,
                        size: 14,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${c.totalRoxReward} ROX',
                        style: const TextStyle(
                          color: AppColors.homeLuxuryGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.bolt_rounded,
                        color: AppColors.homeLuxuryPurpleLight,
                        size: 14,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${c.totalXpReward} XP',
                        style: const TextStyle(
                          color: AppColors.homeLuxuryPurpleLight,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${c.duration} ${c.durationUnit}',
                        style: const TextStyle(
                          color: AppColors.homeLuxuryTextSecondary,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== BOTTOM NAV BAR ====================
  Widget _buildBottomNavigationBar() {
    const items = [
      {'icon': Icons.home_rounded, 'label': 'Home'},
      {'icon': Icons.emoji_events_rounded, 'label': 'Challenges'},
      {'icon': Icons.add_box_rounded, 'label': 'Create'},
      {'icon': Icons.storefront_rounded, 'label': 'Store'},
      {'icon': Icons.person_rounded, 'label': 'Profile'},
    ];

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: const BoxDecoration(
          color: AppColors.homeLuxuryBackgroundAlt,
          border: Border(
            top: BorderSide(color: AppColors.homeLuxuryCardLight, width: 1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(items.length, (i) {
            final isActive = i == 1;
            return GestureDetector(
              onTap: () {
                Widget? destination;
                switch (i) {
                  case 0:
                    destination = const HomePage();
                    break;
                  case 1:
                    return;
                  case 2:
                    destination = const PostPage();
                    break;
                  case 3:
                    destination = RewardStorePage(
                      userCoins: _overview?.user.roxBalance ?? 0,
                    );
                    break;
                  case 4:
                    destination = const ProfilePage();
                    break;
                }
                if (destination != null) {
                  if (i == 3) {
                    Navigator.push(context, buildMainTabRoute(destination));
                  } else {
                    replaceWithMainTab(context, destination);
                  }
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    items[i]['icon'] as IconData,
                    color: isActive
                        ? AppColors.homeLuxuryPurple
                        : AppColors.homeLuxuryTextMuted,
                    size: 22,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    items[i]['label'] as String,
                    style: TextStyle(
                      color: isActive
                          ? AppColors.homeLuxuryPurple
                          : AppColors.homeLuxuryTextMuted,
                      fontSize: 9.5,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}
