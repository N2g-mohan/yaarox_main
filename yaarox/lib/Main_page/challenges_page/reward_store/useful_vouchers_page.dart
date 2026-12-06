import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class UsefulVouchersPage extends StatelessWidget {
  final int userCoins;
  const UsefulVouchersPage({super.key, this.userCoins = 2450});

  @override
  Widget build(BuildContext context) {
    final vouchers = [
      {
        'name': '₹100 Voucher',
        'brand': 'Amazon',
        'brandIcon': Icons.shopping_bag_rounded,
        'brandColor': AppColors.usefulVouchersAmazonBrandOrange,
        'coins': 3000,
      },
      {
        'name': '₹250 Voucher',
        'brand': 'Amazon',
        'brandIcon': Icons.shopping_bag_rounded,
        'brandColor': AppColors.usefulVouchersAmazonBrandOrange,
        'coins': 5000,
      },
      {
        'name': '₹500 Voucher',
        'brand': 'Flipkart',
        'brandIcon': Icons.store_rounded,
        'brandColor': AppColors.usefulVouchersFlipkartBrandBlue,
        'coins': 9000,
      },
      {
        'name': 'Zomato Voucher',
        'brand': 'Zomato',
        'brandIcon': Icons.delivery_dining_rounded,
        'brandColor': AppColors.usefulVouchersZomatoBrandRed,
        'coins': 5000,
      },
      {
        'name': 'Swiggy Voucher',
        'brand': 'Swiggy',
        'brandIcon': Icons.fastfood_rounded,
        'brandColor': AppColors.usefulVouchersSwiggyBrandOrange,
        'coins': 5000,
      },
      {
        'name': 'Spotify Premium\n1 Month',
        'brand': 'Spotify',
        'brandIcon': Icons.music_note_rounded,
        'brandColor': AppColors.usefulVouchersSpotifyBrandGreen,
        'coins': 6000,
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
                      ...List.generate(
                        (vouchers.length / 2).ceil(),
                        (rowIdx) {
                          final left = vouchers[rowIdx * 2];
                          final rightIdx = rowIdx * 2 + 1;
                          final right = rightIdx < vouchers.length
                              ? vouchers[rightIdx]
                              : null;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Expanded(
                                    child: _buildVoucherCard(context, left)),
                                const SizedBox(width: 12),
                                right != null
                                    ? Expanded(
                                        child:
                                            _buildVoucherCard(context, right))
                                    : const Expanded(child: SizedBox()),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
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
                    color: AppColors.challengeCategoriesBackgroundDeepCharcoal,
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: AppColors.challengeCategoriesBorderDarkBlueShade3, width: 1),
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
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.usefulVouchersAccentDeepBlueShade1,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.rewardCategoriesAccentBlue.withValues(alpha: 0.5),
                      width: 1),
                ),
                child: const Icon(Icons.confirmation_number_rounded,
                    color: AppColors.rewardCategoriesAccentBlue, size: 26),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Useful Vouchers',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    '2,500 – 10,000 Coins',
                    style: TextStyle(
                      color: AppColors.rewardCategoriesAccentBlue,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Vouchers you love,\nrewards you use.',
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

  Widget _buildVoucherCard(
      BuildContext context, Map<String, dynamic> voucher) {
    final brandColor = voucher['brandColor'] as Color;
    final coins = voucher['coins'] as int;
    final canAfford = userCoins >= coins;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.usefulVouchersAccentDeepBlueShade2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: brandColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Brand Logo area
          Container(
            height: 56,
            width: double.infinity,
            decoration: BoxDecoration(
              color: brandColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Icon(
                voucher['brandIcon'] as IconData,
                color: brandColor,
                size: 32,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            voucher['name'] as String,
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
                width: 13,
                height: 13,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [AppColors.challengeCategoriesIconLightGold, AppColors.rewardCategoriesGradientOrange],
                  ),
                ),
                child: const Center(
                  child: Icon(Icons.star_rounded,
                      color: AppColors.socialCategoryBadgeBackgroundMutedRed, size: 9),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '$coins',
                style: const TextStyle(
                  color: AppColors.challengeCategoriesIconLightGold,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: GestureDetector(
              onTap: canAfford ? () => _showRedeemDialog(context, voucher) : null,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  gradient: canAfford
                      ? const LinearGradient(
                          colors: [AppColors.challengeAccentPurple, AppColors.rewardCategoriesGradientIndigo],
                        )
                      : null,
                  color: canAfford ? null : AppColors.usefulVouchersAccentDarkBlueShade1,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    'Redeem',
                    style: TextStyle(
                      color:
                          canAfford ? Colors.white : AppColors.usefulVouchersAccentMutedBlue,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showRedeemDialog(BuildContext context, Map<String, dynamic> voucher) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.challengeCategoriesAccentDeepCharcoalShade2,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.usefulVouchersAccentDarkBlueShade2,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Icon(voucher['brandIcon'] as IconData,
                color: voucher['brandColor'] as Color, size: 48),
            const SizedBox(height: 12),
            Text(
              'Redeem ${voucher['name']}?',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'This will deduct ${voucher['coins']} coins from your balance.',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.usefulVouchersAccentDarkBlueShade1,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Center(
                        child: Text('Cancel',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.challengeAccentPurple, AppColors.rewardCategoriesGradientIndigo],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Center(
                      child: Text('Confirm',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ),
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
