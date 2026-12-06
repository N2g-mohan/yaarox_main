import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'analytics_service.dart';

class AnalyticsPage extends StatefulWidget {
  final String? contentType;
  final String? contentId;

  const AnalyticsPage({super.key, this.contentType, this.contentId});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  final AnalyticsService _service = AnalyticsService();
  Map<String, dynamic> _analytics = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    setState(() => _loading = true);
    final result = widget.contentType == 'post'
        ? await _service.fetchPostAnalytics(postId: widget.contentId)
        : widget.contentType == 'reel'
        ? await _service.fetchReelAnalytics(reelId: widget.contentId)
        : await _service.fetchOwnerAnalytics();
    if (!mounted) return;
    setState(() {
      _analytics = result;
      _loading = false;
    });
  }

  Widget _metricCard(
    String label,
    String initialValue, {
    IconData? icon,
    Color? color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.luxurySurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (color ?? AppColors.luxuryPrimary).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon ?? Icons.insights_rounded,
              color: color ?? AppColors.luxuryPrimary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.luxuryTextSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  initialValue,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = (_analytics['summary'] as Map<String, dynamic>?) ?? {};
    return Scaffold(
      backgroundColor: AppColors.luxuryBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Analytics'),
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.contentType == 'post'
                        ? 'Post Analytics'
                        : widget.contentType == 'reel'
                        ? 'Reel Analytics'
                        : 'Creator Analytics',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.contentType == null || widget.contentType!.isEmpty
                        ? 'Combined overview across your posts and reels.'
                        : 'Creator-friendly overview of views, watch time, growth, and engagement.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 2.2,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _metricCard(
                        'Views',
                        '${summary['totalViews'] ?? 0}',
                        icon: Icons.remove_red_eye,
                        color: AppColors.luxuryBlue,
                      ),
                      _metricCard(
                        'Unique Views',
                        '${summary['uniqueViewers'] ?? 0}',
                        icon: Icons.person_outline,
                        color: AppColors.luxuryPurple,
                      ),
                      _metricCard(
                        'Likes',
                        '${summary['likes'] ?? 0}',
                        icon: Icons.favorite_border,
                        color: AppColors.analyticsBorderPink,
                      ),
                      _metricCard(
                        'Comments',
                        '${summary['comments'] ?? 0}',
                        icon: Icons.chat_bubble_outline,
                        color: AppColors.analyticsSuccessGreen,
                      ),
                      _metricCard(
                        'Shares',
                        '${summary['shares'] ?? 0}',
                        icon: Icons.share_outlined,
                        color: AppColors.luxuryPrimary,
                      ),
                      _metricCard(
                        'Saves',
                        '${summary['saves'] ?? 0}',
                        icon: Icons.bookmark_border,
                        color: AppColors.analyticsBorderBlue,
                      ),
                      _metricCard(
                        'Watch Time',
                        '${summary['totalWatchTime'] ?? 0}s',
                        icon: Icons.timer_outlined,
                        color: AppColors.analyticsIconOrangeShade2,
                      ),
                      _metricCard(
                        'Avg Watch',
                        '${summary['averageWatchTime'] ?? 0}s',
                        icon: Icons.av_timer_outlined,
                        color: AppColors.friendsAccentGreen,
                      ),
                      _metricCard(
                        'Completion',
                        '${((summary['completionRate'] ?? 0) * 100).toStringAsFixed(0)}%',
                        icon: Icons.auto_graph,
                        color: AppColors.analyticsIconBlueShade2,
                      ),
                      _metricCard(
                        'Replays',
                        '${summary['rewatchCount'] ?? summary['repeatViews'] ?? 0}',
                        icon: Icons.replay,
                        color: AppColors.analyticsIconOrangeShade1,
                      ),
                      _metricCard(
                        'Engagement',
                        '${((summary['engagementRate'] ?? 0) * 100).toStringAsFixed(1)}%',
                        icon: Icons.trending_up,
                        color: AppColors.analyticsIconGreenShade2,
                      ),
                      _metricCard(
                        'Growth',
                        '${summary['dailyGrowth'] ?? 0}',
                        icon: Icons.show_chart,
                        color: AppColors.analyticsIconBlueShade1,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.luxurySurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Audience',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'New viewers: ${_analytics['audience']?['newViewers'] ?? 0}',
                          style: const TextStyle(color: AppColors.luxuryTextSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Returning viewers: ${_analytics['audience']?['returningViewers'] ?? 0}',
                          style: const TextStyle(color: AppColors.luxuryTextSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
