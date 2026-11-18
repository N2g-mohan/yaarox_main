import 'package:flutter/material.dart';
import '../../../Api_services/reward_store_service.dart';
import '../../../Models/reward_store_models.dart';

class MyRewardsPage extends StatefulWidget {
  const MyRewardsPage({super.key});

  @override
  State<MyRewardsPage> createState() => _MyRewardsPageState();
}

class _MyRewardsPageState extends State<MyRewardsPage> {
  static const Color _bg = Color(0xFF090A10);
  static const Color _card = Color(0xFF12141E);
  static const Color _purple = Color(0xFF7557F6);
  static const Color _gold = Color(0xFFFFC95C);
  static const Color _border = Color(0xFF1E2133);

  final RewardStoreService _service = RewardStoreService();
  final List<MyRewardItemModel> _rewards = [];
  bool _loading = true;
  String? _error;
  int _page = 1;
  bool _hasMore = false;
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 200 && _hasMore && !_loading) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    if (refresh) {
      setState(() { _loading = true; _error = null; _page = 1; _rewards.clear(); });
    } else {
      setState(() => _loading = true);
    }

    final res = await _service.getMyRewards(page: refresh ? 1 : _page, limit: 20);
    if (!mounted) return;
    if (res.success && res.data != null) {
      setState(() {
        _rewards.addAll(res.data!.rewards);
        _hasMore = res.data!.page < res.data!.totalPages;
        _page = res.data!.page + 1;
        _loading = false;
      });
    } else {
      setState(() { _error = res.error ?? 'Failed to load rewards'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        title: const Text('My Rewards', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
      ),
      body: Column(children: [
        // Info banner
        Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1530),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _purple.withValues(alpha: 0.25)),
          ),
          child: const Row(children: [
            Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFA58DFF)),
            SizedBox(width: 8),
            Expanded(child: Text('In-app perk activation and real-world reward fulfillment are processed separately.', style: TextStyle(color: Color(0xFFA58DFF), fontSize: 12))),
          ]),
        ),
        Expanded(child: RefreshIndicator(
          onRefresh: () => _load(refresh: true),
          color: _purple,
          backgroundColor: _card,
          child: _loading && _rewards.isEmpty
              ? _buildSkeleton()
              : _error != null && _rewards.isEmpty
                  ? _buildError()
                  : _rewards.isEmpty
                      ? _buildEmpty()
                      : GridView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.85),
                          itemCount: _rewards.length + (_hasMore ? 1 : 0),
                          itemBuilder: (ctx, i) {
                            if (i == _rewards.length) {
                              return const Center(child: CircularProgressIndicator(color: _purple, strokeWidth: 2));
                            }
                            return _buildRewardCard(_rewards[i]);
                          },
                        ),
        )),
      ]),
    );
  }

  Widget _buildRewardCard(MyRewardItemModel r) {
    final catColor = _getCategoryColor(r.category);
    return Container(
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16), border: Border.all(color: _border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          height: 70,
          decoration: BoxDecoration(color: catColor.withValues(alpha: 0.12), borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
          child: Stack(children: [
            Center(child: Icon(_getCategoryIcon(r.category), color: catColor, size: 30)),
            if (r.totalQuantity > 1) Positioned(top: 8, right: 8, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(color: _purple, borderRadius: BorderRadius.circular(10)),
              child: Text('×${r.totalQuantity}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            )),
          ]),
        ),
        Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(r.category.replaceAll('_', ' '), style: const TextStyle(color: Color(0xFF5C5F6F), fontSize: 10), maxLines: 1),
          const Spacer(),
          Text('🪙 ${_formatNumber(r.totalRoxPaid)} ROX spent', style: const TextStyle(color: _gold, fontWeight: FontWeight.w600, fontSize: 11)),
          if (r.lastPurchasedAt != null) Text('Last: ${_formatDate(r.lastPurchasedAt!)}', style: const TextStyle(color: Color(0xFF5C5F6F), fontSize: 10)),
        ]))),
      ]),
    );
  }

  Widget _buildEmpty() => Center(child: Padding(padding: const EdgeInsets.all(40), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.emoji_events_rounded, size: 64, color: Color(0xFF5C5F6F)),
    const SizedBox(height: 16),
    const Text('Your collection is empty', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
    const SizedBox(height: 8),
    const Text('Start earning ROX to unlock rewards!', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF9C9EAC), fontSize: 14)),
  ])));

  Widget _buildError() => Center(child: Padding(padding: const EdgeInsets.all(40), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.wifi_off_rounded, size: 56, color: Color(0xFF5C5F6F)),
    const SizedBox(height: 16),
    Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9C9EAC), fontSize: 15)),
    const SizedBox(height: 16),
    ElevatedButton.icon(onPressed: () => _load(refresh: true), style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('Retry')),
  ])));

  Widget _buildSkeleton() => GridView.builder(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.85),
    itemCount: 6,
    itemBuilder: (ctx, i) => Container(decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16), border: Border.all(color: _border))),
  );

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
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}K';
    return n.toString();
  }

  String _formatDate(DateTime dt) => '${dt.day}/${dt.month}/${dt.year}';
}
