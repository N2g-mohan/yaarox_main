import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:flutter/services.dart';
import '../../../Api_services/reward_store_service.dart';
import '../../../Models/reward_store_models.dart';

class MyPurchasesPage extends StatefulWidget {
  const MyPurchasesPage({super.key});

  @override
  State<MyPurchasesPage> createState() => _MyPurchasesPageState();
}

class _MyPurchasesPageState extends State<MyPurchasesPage> {

  final RewardStoreService _service = RewardStoreService();
  final List<RewardPurchaseModel> _purchases = [];
  bool _loading = true;
  String? _error;
  int _page = 1;
  bool _hasMore = false;
  String? _statusFilter;
  final ScrollController _scrollCtrl = ScrollController();

  static const List<Map<String, dynamic>> _statusFilters = [
    {'value': null, 'label': 'All'},
    {'value': 'COMPLETED', 'label': 'Completed'},
    {'value': 'FULFILLED', 'label': 'Fulfilled'},
    {'value': 'PENDING', 'label': 'Pending'},
    {'value': 'PROCESSING', 'label': 'Processing'},
    {'value': 'FAILED', 'label': 'Failed'},
    {'value': 'CANCELLED', 'label': 'Cancelled'},
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels >=
              _scrollCtrl.position.maxScrollExtent - 200 &&
          _hasMore &&
          !_loading) {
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
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
        _purchases.clear();
      });
    } else {
      setState(() => _loading = true);
    }

    final res = await _service.getMyPurchases(
      page: refresh ? 1 : _page,
      limit: 20,
      status: _statusFilter,
    );
    if (!mounted) return;
    if (res.success && res.data != null) {
      setState(() {
        _purchases.addAll(res.data!.purchases);
        _hasMore = res.data!.page < res.data!.totalPages;
        _page = res.data!.page + 1;
        _loading = false;
      });
    } else {
      setState(() {
        _error = res.error ?? 'Failed to load purchases';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeLuxuryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.homeLuxuryBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Purchase History',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: Column(
        children: [
          // Status filter chips
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _statusFilters.length,
              itemBuilder: (ctx, i) {
                final f = _statusFilters[i];
                final isSelected = _statusFilter == f['value'];
                return GestureDetector(
                  onTap: () {
                    setState(() => _statusFilter = f['value'] as String?);
                    _load(refresh: true);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 8, top: 8, bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.homeLuxuryPurple
                          : AppColors.homeLuxuryCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.homeLuxuryPurple
                            : AppColors.homeLuxuryBorder,
                      ),
                    ),
                    child: Text(
                      f['label'] as String,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : AppColors.homeLuxuryTextSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _load(refresh: true),
              color: AppColors.homeLuxuryPurple,
              backgroundColor: AppColors.homeLuxuryCard,
              child: _loading && _purchases.isEmpty
                  ? _buildSkeleton()
                  : _error != null && _purchases.isEmpty
                  ? _buildError()
                  : _purchases.isEmpty
                  ? _buildEmpty()
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount:
                          _purchases.length +
                          (_hasMore || (_loading && _purchases.isNotEmpty)
                              ? 1
                              : 0),
                      itemBuilder: (ctx, i) {
                        if (i == _purchases.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.homeLuxuryPurple,
                                strokeWidth: 2,
                              ),
                            ),
                          );
                        }
                        return _buildPurchaseCard(_purchases[i]);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPurchaseCard(RewardPurchaseModel p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.homeLuxuryCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.homeLuxuryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  p.rewardTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(p.status),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                '🪙 ${_formatNumber(p.roxPaid)} ROX',
                style: const TextStyle(
                  color: AppColors.homeLuxuryGold,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '×${p.quantity}',
                style: const TextStyle(
                  color: AppColors.homeLuxuryTextSecondary,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              if (p.createdAt != null)
                Text(
                  _formatDate(p.createdAt!),
                  style: const TextStyle(
                    color: AppColors.homeLuxuryTextMuted,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.homeLuxuryCardLight,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  p.rewardCategory.replaceAll('_', ' '),
                  style: const TextStyle(
                    color: AppColors.homeLuxuryTextSecondary,
                    fontSize: 10,
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: p.purchaseReference));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Reference copied!'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      p.purchaseReference.length > 16
                          ? '${p.purchaseReference.substring(0, 14)}…'
                          : p.purchaseReference,
                      style: const TextStyle(
                        color: AppColors.homeLuxuryTextMuted,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.copy_rounded,
                      size: 12,
                      color: AppColors.homeLuxuryTextMuted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String status) {
    Color color;
    String label;
    switch (status) {
      case 'COMPLETED':
      case 'FULFILLED':
        color = AppColors.homeLuxuryGreen;
        label = status;
      case 'PENDING':
      case 'PROCESSING':
        color = AppColors.homeLuxuryOrange;
        label = status;
      case 'FAILED':
      case 'CANCELLED':
        color = AppColors.socialSpreadPositivityPopularAccentRed;
        label = status;
      default:
        color = AppColors.homeLuxuryTextSecondary;
        label = status;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildEmpty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.receipt_long_rounded,
            size: 64,
            color: AppColors.homeLuxuryTextMuted,
          ),
          const SizedBox(height: 16),
          const Text(
            'No purchases yet',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Visit the Reward Store to spend your ROX!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.homeLuxuryTextSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: 56,
            color: AppColors.homeLuxuryTextMuted,
          ),
          const SizedBox(height: 16),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.homeLuxuryTextSecondary,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => _load(refresh: true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.homeLuxuryPurple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  Widget _buildSkeleton() => ListView.builder(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    itemCount: 6,
    itemBuilder: (ctx, i) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      height: 88,
      decoration: BoxDecoration(
        color: AppColors.homeLuxuryCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.homeLuxuryBorder),
      ),
    ),
  );

  String _formatNumber(int n) {
    if (n >= 1000)
      return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}K';
    return n.toString();
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}
