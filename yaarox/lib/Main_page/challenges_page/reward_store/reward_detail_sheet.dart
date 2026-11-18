import 'package:flutter/material.dart';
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
  static const Color _bg = Color(0xFF10121B);
  static const Color _card = Color(0xFF12141E);
  static const Color _cardLight = Color(0xFF1A1D2A);
  static const Color _purple = Color(0xFF7557F6);
  static const Color _purpleLight = Color(0xFFA58DFF);
  static const Color _gold = Color(0xFFFFC95C);
  static const Color _green = Color(0xFF57D9A3);
  static const Color _textSec = Color(0xFF9C9EAC);
  static const Color _textMuted = Color(0xFF5C5F6F);
  static const Color _border = Color(0xFF1E2133);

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
        backgroundColor: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Confirm Purchase', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.reward.title, style: const TextStyle(color: Colors.white70, fontSize: 15)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _cardLight, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Cost', style: TextStyle(color: Color(0xFF9C9EAC), fontSize: 14)),
              Text('🪙 ${_formatNumber(widget.reward.roxCost)} ROX', style: const TextStyle(color: _gold, fontWeight: FontWeight.w800, fontSize: 15)),
            ]),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _cardLight, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Your balance', style: TextStyle(color: Color(0xFF9C9EAC), fontSize: 14)),
              Text('🪙 ${_formatNumber(_currentBalance)} ROX', style: TextStyle(color: _canAfford ? _green : Colors.red, fontWeight: FontWeight.w700, fontSize: 14)),
            ]),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _cardLight, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('After purchase', style: TextStyle(color: Color(0xFF9C9EAC), fontSize: 14)),
              Text('🪙 ${_formatNumber(_currentBalance - widget.reward.roxCost)} ROX', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
            ]),
          ),
          if (widget.reward.isRealWorld) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFF1A2512), borderRadius: BorderRadius.circular(10), border: Border.all(color: _green.withValues(alpha: 0.3))),
              child: const Row(children: [
                Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF57D9A3)),
                SizedBox(width: 6),
                Expanded(child: Text('Delivery details will be collected separately after purchase.', style: TextStyle(color: Color(0xFF57D9A3), fontSize: 11))),
              ]),
            ),
          ],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel', style: TextStyle(color: Color(0xFF9C9EAC)))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _purple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Confirm', style: TextStyle(fontWeight: FontWeight.w700)),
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
      final newBalance = result.newRoxBalance ?? (_currentBalance - widget.reward.roxCost);
      setState(() => _currentBalance = newBalance);

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Purchase Successful!', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            if (result.purchase?.purchaseReference != null)
              Text('Ref: ${result.purchase!.purchaseReference}', style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ])),
        ]),
        backgroundColor: const Color(0xFF1A4A2A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 5),
      ));

      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        Navigator.pop(context);
        widget.onPurchaseSuccess(newBalance);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(result.message, style: const TextStyle(fontSize: 14))),
        ]),
        backgroundColor: const Color(0xFF4A1A1A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ));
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
            color: _bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(children: [
            const SizedBox(height: 12),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: _textMuted, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Icon + badges row
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 72, height: 72,
                      decoration: BoxDecoration(
                        color: _getCategoryColor(reward.category).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _getCategoryColor(reward.category).withValues(alpha: 0.4)),
                      ),
                      child: Icon(_getCategoryIcon(reward.category), color: _getCategoryColor(reward.category), size: 36),
                    ),
                    const SizedBox(width: 16),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(reward.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)),
                      const SizedBox(height: 4),
                      Text(reward.categoryDisplayName, style: TextStyle(color: _textSec, fontSize: 13)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        _badge(reward.typeDisplayName, reward.isInApp ? _purple : const Color(0xFF00BCD4)),
                        if (reward.isFeatured) _badge('⭐ Featured', _purple),
                        if (reward.isLimited) _badge('Limited', const Color(0xFFFF5252)),
                        if (reward.purchaseMode == 'REPEATABLE') _badge('Repeatable', const Color(0xFF4CAF50)),
                      ]),
                    ])),
                  ]),

                  const SizedBox(height: 20),

                  // ROX cost big display
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF1E1A0A), Color(0xFF12141E)]),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _gold.withValues(alpha: 0.3)),
                    ),
                    child: Row(children: [
                      const Text('🪙', style: TextStyle(fontSize: 28)),
                      const SizedBox(width: 12),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_formatNumber(reward.roxCost)} ROX', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 26)),
                        Text('Your balance: ${_formatNumber(_currentBalance)} ROX', style: TextStyle(color: _canAfford ? _textSec : Colors.red.shade300, fontSize: 12)),
                      ]),
                      const Spacer(),
                      if (!_canAfford)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: const Color(0xFF4A1A1A), borderRadius: BorderRadius.circular(10)),
                          child: const Text('Need more\nROX', textAlign: TextAlign.center, style: TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                    ]),
                  ),

                  const SizedBox(height: 16),

                  // Stock info
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(12), border: Border.all(color: _border)),
                    child: Row(children: [
                      Icon(
                        reward.isSoldOut ? Icons.cancel_outlined : (reward.unlimitedStock ? Icons.all_inclusive_rounded : Icons.inventory_2_rounded),
                        size: 18,
                        color: reward.isSoldOut ? Colors.red : (reward.unlimitedStock ? _green : const Color(0xFFFF8D4D)),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        reward.isSoldOut ? 'Sold Out' : (reward.unlimitedStock ? 'Unlimited Stock' : '${reward.stock} remaining'),
                        style: TextStyle(
                          color: reward.isSoldOut ? Colors.red : (reward.unlimitedStock ? _green : const Color(0xFFFF8D4D)),
                          fontWeight: FontWeight.w600, fontSize: 14,
                        ),
                      ),
                      if (reward.maxPerUser != null) ...[
                        const Spacer(),
                        Text('Max ${reward.maxPerUser}/user', style: TextStyle(color: _textMuted, fontSize: 12)),
                      ],
                    ]),
                  ),

                  // Description
                  if (reward.description.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('About this reward', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 8),
                    Text(reward.description, style: const TextStyle(color: Color(0xFF9C9EAC), fontSize: 14, height: 1.5)),
                  ],

                  // Info notice
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: reward.isInApp ? const Color(0xFF1A1530) : const Color(0xFF0D1B1A),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: reward.isInApp ? _purple.withValues(alpha: 0.25) : _green.withValues(alpha: 0.25)),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.info_outline_rounded, size: 16, color: reward.isInApp ? _purpleLight : _green),
                      const SizedBox(width: 8),
                      Expanded(child: Text(
                        reward.isInApp
                            ? 'In-app perk activation details will be provided after purchase.'
                            : 'This is a real-world reward. After purchase, delivery coordination will be handled separately.',
                        style: TextStyle(color: reward.isInApp ? _purpleLight : _green, fontSize: 12, height: 1.4),
                      )),
                    ]),
                  ),

                  const SizedBox(height: 24),

                  // Purchase CTA
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: _purchasing
                        ? Container(
                            decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
                            child: const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: _purple, strokeWidth: 2.5))),
                          )
                        : ElevatedButton(
                            onPressed: _canPurchase ? _confirmAndPurchase : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _canPurchase ? null : _card,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: _card,
                              disabledForegroundColor: _textMuted,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              padding: EdgeInsets.zero,
                            ).copyWith(
                              backgroundColor: _canPurchase
                                  ? WidgetStateProperty.all(null)
                                  : null,
                            ),
                            child: Ink(
                              decoration: _canPurchase ? BoxDecoration(
                                gradient: const LinearGradient(colors: [_purple, _purpleLight]),
                                borderRadius: BorderRadius.circular(16),
                              ) : null,
                              child: Container(
                                alignment: Alignment.center,
                                child: Text(
                                  reward.isSoldOut ? 'Sold Out' : (!_canAfford ? 'Insufficient ROX' : (reward.isInApp ? '✨ Get This Perk' : '🎁 Redeem Reward')),
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _canPurchase ? Colors.white : _textMuted),
                                ),
                              ),
                            ),
                          ),
                  ),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withValues(alpha: 0.4))),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'PROFILE_CUSTOMIZATION': return const Color(0xFF7C4DFF);
      case 'CREATOR_BOOST': return const Color(0xFF2979FF);
      case 'CHALLENGE_ENTRY': return const Color(0xFFE91E63);
      case 'STREAK_FREEZE': return const Color(0xFF00BCD4);
      case 'EXCLUSIVE_CONTENT': return const Color(0xFFFF9800);
      case 'EASY_REWARD': return const Color(0xFF4CAF50);
      case 'VOUCHER': return const Color(0xFF2196F3);
      case 'PREMIUM_REWARD': return const Color(0xFF9C27B0);
      case 'LIMITED_EDITION': return const Color(0xFFFF5252);
      case 'MERCHANDISE': return const Color(0xFF795548);
      default: return const Color(0xFF7557F6);
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'PROFILE_CUSTOMIZATION': return Icons.person_rounded;
      case 'CREATOR_BOOST': return Icons.rocket_launch_rounded;
      case 'CHALLENGE_ENTRY': return Icons.flag_rounded;
      case 'STREAK_FREEZE': return Icons.ac_unit_rounded;
      case 'EXCLUSIVE_CONTENT': return Icons.star_rounded;
      case 'EASY_REWARD': return Icons.card_giftcard_rounded;
      case 'VOUCHER': return Icons.confirmation_number_rounded;
      case 'PREMIUM_REWARD': return Icons.workspace_premium_rounded;
      case 'LIMITED_EDITION': return Icons.bolt_rounded;
      case 'MERCHANDISE': return Icons.shopping_bag_rounded;
      default: return Icons.redeem_rounded;
    }
  }

  String _formatNumber(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}K';
    return n.toString();
  }
}
