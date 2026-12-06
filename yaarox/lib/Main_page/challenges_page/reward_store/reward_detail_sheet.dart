import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../../Api_services/reward_store_service.dart';
import '../../../Models/reward_store_models.dart';

class RewardDetailSheet extends StatefulWidget {
  final RewardItemModel reward;
  final int roxBalance;
  final void Function(int newBalance) onPurchaseSuccess;

  const RewardDetailSheet({
    super.key,
    required this.reward,
    required this.roxBalance,
    required this.onPurchaseSuccess,
  });

  @override
  State<RewardDetailSheet> createState() => _RewardDetailSheetState();
}

class _RewardDetailSheetState extends State<RewardDetailSheet> {

  final RewardStoreService _service = RewardStoreService();
  bool _purchasing = false;
  int _currentBalance = 0;

  @override
  void initState() {
    super.initState();
    _currentBalance = widget.roxBalance;
  }

  bool get _canAfford => _currentBalance >= widget.reward.roxCost;
  bool get _canPurchase => !widget.reward.isSoldOut && _canAfford;

  Future<void> _confirmAndPurchase() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.homeLuxuryCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Confirm Purchase',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.reward.title,
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.homeLuxuryCardLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Cost',
                    style: TextStyle(
                      color: AppColors.homeLuxuryTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    '🪙 ${_formatNumber(widget.reward.roxCost)} ROX',
                    style: const TextStyle(
                      color: AppColors.homeLuxuryGold,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.homeLuxuryCardLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Your balance',
                    style: TextStyle(
                      color: AppColors.homeLuxuryTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    '🪙 ${_formatNumber(_currentBalance)} ROX',
                    style: TextStyle(
                      color: _canAfford
                          ? AppColors.homeLuxuryGreen
                          : Colors.red,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.homeLuxuryCardLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'After purchase',
                    style: TextStyle(
                      color: AppColors.homeLuxuryTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    '🪙 ${_formatNumber(_currentBalance - widget.reward.roxCost)} ROX',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.reward.isRealWorld) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.rewardDetailAccentDarkGreen,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.homeLuxuryGreen.withValues(alpha: 0.3),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: AppColors.homeLuxuryGreen,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Delivery details will be collected separately after purchase.',
                        style: TextStyle(
                          color: AppColors.homeLuxuryGreen,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.homeLuxuryTextSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.homeLuxuryPurple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Confirm',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _doPurchase();
  }

  Future<void> _doPurchase() async {
    setState(() => _purchasing = true);
    final result = await _service.purchaseReward(widget.reward.id);
    if (!mounted) return;
    setState(() => _purchasing = false);

    if (result.success) {
      final newBalance =
          result.newRoxBalance ?? (_currentBalance - widget.reward.roxCost);
      setState(() => _currentBalance = newBalance);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Purchase Successful!',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    if (result.purchase?.purchaseReference != null)
                      Text(
                        'Ref: ${result.purchase!.purchaseReference}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.rewardDetailBackgroundMutedGreen,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 5),
        ),
      );

      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        Navigator.pop(context);
        widget.onPurchaseSuccess(newBalance);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.message,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.rewardDetailBackgroundDarkRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reward = widget.reward;
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (ctx, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.homeLuxuryBackgroundAlt,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.homeLuxuryTextMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Icon + badges row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: _getCategoryColor(
                                reward.category,
                              ).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: _getCategoryColor(
                                  reward.category,
                                ).withValues(alpha: 0.4),
                              ),
                            ),
                            child: Icon(
                              _getCategoryIcon(reward.category),
                              color: _getCategoryColor(reward.category),
                              size: 36,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  reward.title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 20,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  reward.categoryDisplayName,
                                  style: TextStyle(
                                    color: AppColors.homeLuxuryTextSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _badge(
                                      reward.typeDisplayName,
                                      reward.isInApp
                                          ? AppColors.homeLuxuryPurple
                                          : AppColors.rewardCategoriesGradientTealShade2,
                                    ),
                                    if (reward.isFeatured)
                                      _badge(
                                        '⭐ Featured',
                                        AppColors.homeLuxuryPurple,
                                      ),
                                    if (reward.isLimited)
                                      _badge(
                                        'Limited',
                                        AppColors.socialSpreadPositivityPopularAccentRed,
                                      ),
                                    if (reward.purchaseMode == 'REPEATABLE')
                                      _badge(
                                        'Repeatable',
                                        AppColors.challengeCategoryDetailAccentGreen,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // ROX cost big display
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              AppColors.rewardDetailAccentDarkGold,
                              AppColors.homeLuxuryCard,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.homeLuxuryGold.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Text('🪙', style: TextStyle(fontSize: 28)),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_formatNumber(reward.roxCost)} ROX',
                                  style: const TextStyle(
                                    color: AppColors.homeLuxuryGold,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 26,
                                  ),
                                ),
                                Text(
                                  'Your balance: ${_formatNumber(_currentBalance)} ROX',
                                  style: TextStyle(
                                    color: _canAfford
                                        ? AppColors.homeLuxuryTextSecondary
                                        : Colors.red.shade300,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            if (!_canAfford)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.rewardDetailBackgroundDarkRed,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'Need more\nROX',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Stock info
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.homeLuxuryCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.homeLuxuryBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              reward.isSoldOut
                                  ? Icons.cancel_outlined
                                  : (reward.unlimitedStock
                                        ? Icons.all_inclusive_rounded
                                        : Icons.inventory_2_rounded),
                              size: 18,
                              color: reward.isSoldOut
                                  ? Colors.red
                                  : (reward.unlimitedStock
                                        ? AppColors.homeLuxuryGreen
                                        : AppColors.homeLuxuryOrange),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              reward.isSoldOut
                                  ? 'Sold Out'
                                  : (reward.unlimitedStock
                                        ? 'Unlimited Stock'
                                        : '${reward.stock} remaining'),
                              style: TextStyle(
                                color: reward.isSoldOut
                                    ? Colors.red
                                    : (reward.unlimitedStock
                                          ? AppColors.homeLuxuryGreen
                                          : AppColors.homeLuxuryOrange),
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            if (reward.maxPerUser != null) ...[
                              const Spacer(),
                              Text(
                                'Max ${reward.maxPerUser}/user',
                                style: TextStyle(
                                  color: AppColors.homeLuxuryTextMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Description
                      if (reward.description.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'About this reward',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          reward.description,
                          style: const TextStyle(
                            color: AppColors.homeLuxuryTextSecondary,
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                      ],

                      // Info notice
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: reward.isInApp
                              ? AppColors.myRewardsAccentDarkIndigo
                              : AppColors.rewardDetailAccentDeepCharcoal,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: reward.isInApp
                                ? AppColors.homeLuxuryPurple.withValues(
                                    alpha: 0.25,
                                  )
                                : AppColors.homeLuxuryGreen.withValues(
                                    alpha: 0.25,
                                  ),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: reward.isInApp
                                  ? AppColors.homeLuxuryPurpleLight
                                  : AppColors.homeLuxuryGreen,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                reward.isInApp
                                    ? 'In-app perk activation details will be provided after purchase.'
                                    : 'This is a real-world reward. After purchase, delivery coordination will be handled separately.',
                                style: TextStyle(
                                  color: reward.isInApp
                                      ? AppColors.homeLuxuryPurpleLight
                                      : AppColors.homeLuxuryGreen,
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Purchase CTA
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: _purchasing
                            ? Container(
                                decoration: BoxDecoration(
                                  color: AppColors.homeLuxuryCard,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: AppColors.homeLuxuryPurple,
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                ),
                              )
                            : ElevatedButton(
                                onPressed: _canPurchase
                                    ? _confirmAndPurchase
                                    : null,
                                style:
                                    ElevatedButton.styleFrom(
                                      backgroundColor: _canPurchase
                                          ? null
                                          : AppColors.homeLuxuryCard,
                                      foregroundColor: Colors.white,
                                      disabledBackgroundColor:
                                          AppColors.homeLuxuryCard,
                                      disabledForegroundColor:
                                          AppColors.homeLuxuryTextMuted,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      padding: EdgeInsets.zero,
                                    ).copyWith(
                                      backgroundColor: _canPurchase
                                          ? WidgetStateProperty.all(null)
                                          : null,
                                    ),
                                child: Ink(
                                  decoration: _canPurchase
                                      ? BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              AppColors.homeLuxuryPurple,
                                              AppColors.homeLuxuryPurpleLight,
                                            ],
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        )
                                      : null,
                                  child: Container(
                                    alignment: Alignment.center,
                                    child: Text(
                                      reward.isSoldOut
                                          ? 'Sold Out'
                                          : (!_canAfford
                                                ? 'Insufficient ROX'
                                                : (reward.isInApp
                                                      ? '✨ Get This Perk'
                                                      : '🎁 Redeem Reward')),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        color: _canPurchase
                                            ? Colors.white
                                            : AppColors.homeLuxuryTextMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'PROFILE_CUSTOMIZATION':
        return AppColors.challengeAccentPurple;
      case 'CREATOR_BOOST':
        return AppColors.techCodingBuildAPortfolioPopularAccentBlue;
      case 'CHALLENGE_ENTRY':
        return AppColors.rewardCategoriesGradientPink;
      case 'STREAK_FREEZE':
        return AppColors.rewardCategoriesGradientTealShade2;
      case 'EXCLUSIVE_CONTENT':
        return AppColors.socialCategoryPrimaryOrange;
      case 'EASY_REWARD':
        return AppColors.challengeCategoryDetailAccentGreen;
      case 'VOUCHER':
        return AppColors.rewardCategoriesAccentBlue;
      case 'PREMIUM_REWARD':
        return AppColors.quizKnowledgeCategoryPrimaryPurple;
      case 'LIMITED_EDITION':
        return AppColors.socialSpreadPositivityPopularAccentRed;
      case 'MERCHANDISE':
        return AppColors.myRewardsAccentOrange;
      default:
        return AppColors.homeLuxuryPurple;
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'PROFILE_CUSTOMIZATION':
        return Icons.person_rounded;
      case 'CREATOR_BOOST':
        return Icons.rocket_launch_rounded;
      case 'CHALLENGE_ENTRY':
        return Icons.flag_rounded;
      case 'STREAK_FREEZE':
        return Icons.ac_unit_rounded;
      case 'EXCLUSIVE_CONTENT':
        return Icons.star_rounded;
      case 'EASY_REWARD':
        return Icons.card_giftcard_rounded;
      case 'VOUCHER':
        return Icons.confirmation_number_rounded;
      case 'PREMIUM_REWARD':
        return Icons.workspace_premium_rounded;
      case 'LIMITED_EDITION':
        return Icons.bolt_rounded;
      case 'MERCHANDISE':
        return Icons.shopping_bag_rounded;
      default:
        return Icons.redeem_rounded;
    }
  }

  String _formatNumber(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)
      return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}K';
    return n.toString();
  }
}
