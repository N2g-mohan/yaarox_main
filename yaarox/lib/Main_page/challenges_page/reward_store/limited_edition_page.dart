import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class LimitedEditionPage extends StatelessWidget {
  final int userCoins;
  const LimitedEditionPage({super.key, this.userCoins = 2450});

  @override
  Widget build(BuildContext context) {
    final items = [
      {
        'name': 'Yaarox Limited\nHoodie',
        'coins': 18000,
        'icon': Icons.checkroom_rounded,
        'isLimited': true,
        'color': AppColors.challengeCategoriesIconLightGold,
      },
      {
        'name': 'Yaarox Limited\nJacket',
        'coins': 25000,
        'icon': Icons.dry_cleaning_rounded,
        'isLimited': true,
        'color': AppColors.challengeCategoriesIconLightGold,
      },
      {
        'name': 'Yaarox Sneaker',
        'coins': 28000,
        'icon': Icons.directions_run_rounded,
        'isLimited': true,
        'color': AppColors.challengeCategoriesIconLightGold,
      },
      {
        'name': 'Yaarox Duffel Bag',
        'coins': 20000,
        'icon': Icons.luggage_rounded,
        'isLimited': true,
        'color': AppColors.challengeCategoriesIconLightGold,
      },
      {
        'name': 'Yaarox Limited Box',
        'coins': 35000,
        'icon': Icons.inventory_2_rounded,
        'isLimited': true,
        'color': AppColors.challengeCategoriesIconLightGold,
        'isWide': true,
      },
    ];

    return Scaffold(
      backgroundColor: AppColors.storyViewerAccentDeepBlack,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      // 2x2 grid first 4
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: 4,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.85,
                        ),
                        itemBuilder: (context, i) =>
                            _buildItemCard(context, items[i]),
                      ),
                      const SizedBox(height: 12),
                      // Wide card for Limited Box
                      _buildWideItemCard(context, items[4]),
                      const SizedBox(height: 30),
                    ],
                  ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.limitedRewardsGradientDarkGold, AppColors.storyViewerAccentDeepBlack],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_back_ios_rounded,
                      color: Colors.white, size: 16),
                ),
              ),
              const Spacer(),
              _buildCoinChip(),
              const SizedBox(width: 10),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border:
                      Border.all(color: AppColors.rewardCategoriesBorderMutedBlue, width: 1.5),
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
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Star icon with glow
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.limitedRewardsGradientDarkGold,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.challengeCategoriesIconLightGold.withValues(alpha: 0.5),
                      width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.challengeCategoriesIconLightGold.withValues(alpha: 0.25),
                      blurRadius: 14,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(Icons.stars_rounded,
                    color: AppColors.challengeCategoriesIconLightGold, size: 26),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Limited Edition',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    '10,000+ Coins',
                    style: TextStyle(
                      color: AppColors.challengeCategoriesIconLightGold,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Limited drops. Exclusive\nto champions only.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 11.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ],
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
              child: Icon(Icons.star_rounded,
                  color: AppColors.socialCategoryBadgeBackgroundMutedRed, size: 13),
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            '2,450',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemCard(BuildContext context, Map<String, dynamic> item) {
    final color = item['color'] as Color;
    final coins = item['coins'] as int;

    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.limitedRewardsAccentDeepBlack,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withValues(alpha: 0.2),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Product image area
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.06),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(18)),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Icon(item['icon'] as IconData,
                                color: color, size: 34),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'YAAROX',
                          style: TextStyle(
                            color: color.withValues(alpha: 0.4),
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Info
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name'] as String,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [AppColors.challengeCategoriesIconLightGold, AppColors.rewardCategoriesGradientOrange],
                            ),
                          ),
                          child: const Center(
                            child: Icon(Icons.star_rounded,
                                color: AppColors.socialCategoryBadgeBackgroundMutedRed, size: 10),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$coins',
                          style: const TextStyle(
                            color: AppColors.challengeCategoriesIconLightGold,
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
        // Limited Badge
        if (item['isLimited'] == true)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.challengeAccentPurple, AppColors.rewardCategoriesGradientIndigo],
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Limited',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWideItemCard(
      BuildContext context, Map<String, dynamic> item) {
    final color = item['color'] as Color;
    final coins = item['coins'] as int;

    return Stack(
      children: [
        Container(
          height: 140,
          decoration: BoxDecoration(
            color: AppColors.limitedRewardsAccentDeepBlack,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withValues(alpha: 0.2),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              // Product area
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.06),
                    borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(18)),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Icon(item['icon'] as IconData,
                                color: color, size: 42),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'YAAROX',
                          style: TextStyle(
                            color: color.withValues(alpha: 0.4),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Info
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item['name'] as String,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.challengeCategoriesIconLightGold,
                                  AppColors.rewardCategoriesGradientOrange
                                ],
                              ),
                            ),
                            child: const Center(
                              child: Icon(Icons.star_rounded,
                                  color: AppColors.socialCategoryBadgeBackgroundMutedRed, size: 11),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$coins',
                            style: const TextStyle(
                              color: AppColors.challengeCategoriesIconLightGold,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.challengeAccentPurple, AppColors.rewardCategoriesGradientIndigo],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Redeem Now',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Limited Badge
        Positioned(
          top: 10,
          right: 10,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.challengeAccentPurple, AppColors.rewardCategoriesGradientIndigo],
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'Limited',
              style: TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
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
              onTap: () {}),
          _buildCenterFab(),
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

  Widget _buildCenterFab() {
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
