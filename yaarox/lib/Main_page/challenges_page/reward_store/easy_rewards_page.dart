import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class EasyRewardsPage extends StatelessWidget {
  final int userCoins;
  EasyRewardsPage({super.key, this.userCoins = 2450});

  final List<Map<String, dynamic>> _items = [
    {
      'name': 'Yaarox Sticker\nPack',
      'coins': 2000,
      'icon': Icons.sticky_note_2_rounded,
      'color': AppColors.challengeCategoryDetailAccentGreen,
    },
    {
      'name': 'Yaarox Keychain',
      'coins': 2500,
      'icon': Icons.vpn_key_rounded,
      'color': AppColors.easyRewardsYaaroxKeychainAccentGreen,
    },
    {
      'name': 'Yaarox Wristband',
      'coins': 2000,
      'icon': Icons.watch_rounded,
      'color': AppColors.easyRewardsYaaroxWristbandAccentGreen,
    },
    {
      'name': 'Yaarox Notebook',
      'coins': 3000,
      'icon': Icons.menu_book_rounded,
      'color': AppColors.challengeCategoryDetailAccentGreen,
    },
    {
      'name': 'Yaarox Badge',
      'coins': 2200,
      'icon': Icons.military_tech_rounded,
      'color': AppColors.easyRewardsYaaroxKeychainAccentGreen,
    },
    {
      'name': 'Yaarox Pen',
      'coins': 1800,
      'icon': Icons.edit_rounded,
      'color': AppColors.easyRewardsYaaroxWristbandAccentGreen,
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
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    _buildGrid(context),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.easyRewardsGradientDarkGreen, AppColors.storyViewerAccentDeepBlack],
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
                    color: Colors.white.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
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
                  border: Border.all(
                    color: AppColors.rewardCategoriesBorderMutedBlue,
                    width: 1.5,
                  ),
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
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.easyRewardsAccentDarkGreen,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.challengeCategoryDetailAccentGreen.withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                child: const Icon(
                  Icons.card_giftcard_rounded,
                  color: AppColors.challengeCategoryDetailAccentGreen,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Easy Rewards',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    '2,000 – 5,000 Coins',
                    style: TextStyle(
                      color: AppColors.challengeCategoryDetailAccentGreen,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Small things, big smiles.\nRedeem easy & fun rewards.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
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
              child: Icon(
                Icons.star_rounded,
                color: AppColors.socialCategoryBadgeBackgroundMutedRed,
                size: 13,
              ),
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

  Widget _buildGrid(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.88,
        ),
        itemBuilder: (context, i) {
          return _buildItemCard(context, _items[i]);
        },
      ),
    );
  }

  Widget _buildItemCard(BuildContext context, Map<String, dynamic> item) {
    final color = item['color'] as Color;
    final coins = item['coins'] as int;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.easyRewardsAccentDeepBlack,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Product image area
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(item['icon'] as IconData, color: color, size: 48),
                    const SizedBox(height: 6),
                    Text(
                      'YAAROX',
                      style: TextStyle(
                        color: color.withValues(alpha: 0.5),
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
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['name'] as String,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 5),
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
                        child: Icon(
                          Icons.star_rounded,
                          color: AppColors.socialCategoryBadgeBackgroundMutedRed,
                          size: 10,
                        ),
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
          _buildNavItem(
            Icons.home_outlined,
            'Home',
            false,
            onTap: () => Navigator.popUntil(context, (r) => r.isFirst),
          ),
          _buildNavItem(
            Icons.emoji_events_rounded,
            'Challenges',
            false,
            onTap: () {},
          ),
          _buildCenterFab(),
          _buildNavItem(Icons.shield_rounded, 'Rewards', true, onTap: () {}),
          _buildNavItem(
            Icons.person_outline_rounded,
            'Profile',
            false,
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    IconData icon,
    String label,
    bool isActive, {
    VoidCallback? onTap,
  }) {
    final color = isActive ? AppColors.luxuryPurple : AppColors.challengeCategoriesIconBlue;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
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
          colors: [AppColors.sevenDayChallengeAccentIndigo, AppColors.rewardCategoriesGradientIndigo],
        ),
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
