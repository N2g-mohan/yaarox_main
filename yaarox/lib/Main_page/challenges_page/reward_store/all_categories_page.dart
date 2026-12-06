import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'easy_rewards_page.dart';
import 'useful_vouchers_page.dart';
import 'premium_rewards_page.dart';
import 'limited_edition_page.dart';

class AllCategoriesPage extends StatefulWidget {
  final int userCoins;
  final int initialTab;
  const AllCategoriesPage(
      {super.key, this.userCoins = 2450, this.initialTab = 0});

  @override
  State<AllCategoriesPage> createState() => _AllCategoriesPageState();
}

class _AllCategoriesPageState extends State<AllCategoriesPage> {
  late int _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  final List<Map<String, dynamic>> _appItems = [
    {
      'title': 'Profile Customization',
      'subtitle': 'Frames, badges, themes & more',
      'icon': Icons.person_rounded,
      'gradient': [AppColors.challengeAccentPurple, AppColors.quizKnowledgeCategoryPrimaryPurple],
    },
    {
      'title': 'Creator Boost',
      'subtitle': 'Boost your content & reach more players',
      'icon': Icons.rocket_launch_rounded,
      'gradient': [AppColors.techCodingBuildAPortfolioPopularAccentBlue, AppColors.teamCategorySecondaryBlue],
    },
    {
      'title': 'Challenge Entry',
      'subtitle': 'Enter special challenges & win big',
      'icon': Icons.flag_rounded,
      'gradient': [AppColors.rewardCategoriesGradientPink, AppColors.rewardCategoriesGradientRedShade1],
    },
    {
      'title': 'Streak Freeze',
      'subtitle': 'Protect your streak and keep it going',
      'icon': Icons.ac_unit_rounded,
      'gradient': [AppColors.rewardCategoriesGradientTealShade2, AppColors.rewardCategoriesGradientTealShade1],
    },
    {
      'title': 'Exclusive Content',
      'subtitle': 'Unlock exclusive content, effects & more',
      'icon': Icons.stars_rounded,
      'gradient': [AppColors.socialCategoryPrimaryOrange, AppColors.rewardCategoriesGradientRedShade2],
    },
  ];

  final List<Map<String, dynamic>> _realWorldItems = [
    {
      'title': 'Easy Rewards',
      'subtitle': '2K – 5K Coins',
      'icon': Icons.card_giftcard_rounded,
      'color': AppColors.challengeCategoryDetailAccentGreen,
      'page': null, // will be set dynamically
    },
    {
      'title': 'Useful Vouchers',
      'subtitle': '2.5K – 10K Coins',
      'icon': Icons.confirmation_number_rounded,
      'color': AppColors.rewardCategoriesAccentBlue,
    },
    {
      'title': 'Premium Rewards',
      'subtitle': '5K – 30K Coins',
      'icon': Icons.workspace_premium_rounded,
      'color': AppColors.quizKnowledgeCategoryPrimaryPurple,
    },
    {
      'title': 'Limited Edition',
      'subtitle': '10K+ Coins',
      'icon': Icons.stars_rounded,
      'color': AppColors.challengeCategoriesIconLightGold,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.storyViewerAccentDeepBlack,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context),
            const SizedBox(height: 14),
            _buildTabBar(),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),
                    _buildSectionLabel(
                        _selectedTab == 0
                            ? 'Use Coins in App'
                            : 'Real-world Rewards'),
                    const SizedBox(height: 12),
                    _selectedTab == 0
                        ? _buildAppList()
                        : _buildRealWorldList(context),
                    if (_selectedTab == 1) ...[
                      const SizedBox(height: 24),
                      _buildSectionLabel('Real-world Rewards'),
                      const SizedBox(height: 12),
                      _buildRealWorldList(context),
                    ],
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
            _buildBottomNav(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.challengeCategoriesBackgroundDeepCharcoal,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.challengeCategoriesBorderDarkBlueShade3, width: 1),
              ),
              child: const Icon(Icons.arrow_back_ios_rounded,
                  color: Colors.white, size: 16),
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'All Categories',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          _buildCoinChip(),
          const SizedBox(width: 10),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.rewardCategoriesBorderMutedBlue, width: 1.5),
              image: const DecorationImage(
                image: NetworkImage(
                  'https://images.unsplash.com/photo-1534528741775-53994a69daeb?q=80&w=200&auto=format&fit=crop',
                ),
                fit: BoxFit.cover,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoinChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.challengeCategoriesBackgroundDeepCharcoal,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.challengeCategoriesBorderDarkBlueShade3, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppColors.challengeCategoriesIconLightGold, AppColors.rewardCategoriesGradientOrange],
              ),
            ),
            child: const Center(
              child: Icon(Icons.star_rounded, color: AppColors.socialCategoryBadgeBackgroundMutedRed, size: 13),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${(widget.userCoins / 1000).toStringAsFixed(1).replaceAll('.0', '')},${(widget.userCoins % 1000).toString().padLeft(3, '0')}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _buildTab('Use Coins in App', 0),
          const SizedBox(width: 10),
          _buildTab('Real-world Rewards', 1),
        ],
      ),
    );
  }

  Widget _buildTab(String label, int index) {
    final isActive = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: isActive
              ? const LinearGradient(
                  colors: [AppColors.challengeAccentPurple, AppColors.rewardCategoriesGradientIndigo],
                )
              : null,
          color: isActive ? null : AppColors.challengeCategoriesAccentDeepCharcoalShade2,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? Colors.transparent : AppColors.challengeCategoriesBorderDarkBlueShade3,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : AppColors.challengeCategoriesIconBlue,
            fontSize: 12.5,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildAppList() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _appItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final item = _appItems[i];
        final gradient = item['gradient'] as List<Color>;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.challengeCategoriesAccentDeepCharcoalShade2,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.rewardCategoriesBorderDarkCharcoalShade2, width: 1),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: gradient),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item['icon'] as IconData,
                    color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['title'] as String,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item['subtitle'] as String,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.challengeCategoriesIconBlue, size: 22),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRealWorldList(BuildContext context) {
    final pages = [
      () => EasyRewardsPage(userCoins: widget.userCoins),
      () => UsefulVouchersPage(userCoins: widget.userCoins),
      () => PremiumRewardsPage(userCoins: widget.userCoins),
      () => LimitedEditionPage(userCoins: widget.userCoins),
    ];

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _realWorldItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final item = _realWorldItems[i];
        final color = item['color'] as Color;
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => pages[i]()),
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.challengeCategoriesAccentDeepCharcoalShade2,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.rewardCategoriesBorderDarkCharcoalShade2, width: 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: color.withValues(alpha: 0.3), width: 1),
                  ),
                  child: Icon(item['icon'] as IconData, color: color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title'] as String,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item['subtitle'] as String,
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.challengeCategoriesIconBlue, size: 22),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.storyViewerAccentDeepBlack,
        border: Border(top: BorderSide(color: AppColors.rewardCategoriesBorderDarkCharcoalShade1, width: 1)),
      ),
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavItem(Icons.home_outlined, 'Home', false,
              onTap: () => Navigator.popUntil(context, (r) => r.isFirst)),
          _buildNavItem(Icons.emoji_events_rounded, 'Challenges', false,
              onTap: () => Navigator.pop(context)),
          _buildCenterFabSmall(),
          _buildNavItem(Icons.shield_rounded, 'Rewards', true, onTap: () {}),
          _buildNavItem(Icons.person_outline_rounded, 'Profile', false,
              onTap: () {}),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool isActive,
      {VoidCallback? onTap}) {
    final color =
        isActive ? AppColors.luxuryPurple : AppColors.challengeCategoriesIconBlue;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 3),
          Text(label,
              style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight:
                      isActive ? FontWeight.w700 : FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildCenterFabSmall() {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
            colors: [AppColors.sevenDayChallengeAccentIndigo, AppColors.rewardCategoriesGradientIndigo]),
        boxShadow: [
          BoxShadow(
            color: AppColors.challengeAccentPurple.withValues(alpha: 0.4),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Center(
        child: Icon(Icons.add_rounded, color: Colors.white, size: 28),
      ),
    );
  }
}
