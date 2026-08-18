import 'package:flutter/material.dart';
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
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (color ?? const Color(0xFFFFB547)).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon ?? Icons.insights_rounded,
              color: color ?? const Color(0xFFFFB547),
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
                    color: Color(0xFF94A3B8),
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
      backgroundColor: const Color(0xFF070A12),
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
                        color: const Color(0xFF4F8CFF),
                      ),
                      _metricCard(
                        'Unique Views',
                        '${summary['uniqueViewers'] ?? 0}',
                        icon: Icons.person_outline,
                        color: const Color(0xFF8B5CF6),
                      ),
                      _metricCard(
                        'Likes',
                        '${summary['likes'] ?? 0}',
                        icon: Icons.favorite_border,
                        color: const Color(0xFFFF5C8A),
                      ),
                      _metricCard(
                        'Comments',
                        '${summary['comments'] ?? 0}',
                        icon: Icons.chat_bubble_outline,
                        color: const Color(0xFF10B981),
                      ),
                      _metricCard(
                        'Shares',
                        '${summary['shares'] ?? 0}',
                        icon: Icons.share_outlined,
                        color: const Color(0xFFFFB547),
                      ),
                      _metricCard(
                        'Saves',
                        '${summary['saves'] ?? 0}',
                        icon: Icons.bookmark_border,
                        color: const Color(0xFF38BDF8),
                      ),
                      _metricCard(
                        'Watch Time',
                        '${summary['totalWatchTime'] ?? 0}s',
                        icon: Icons.timer_outlined,
                        color: const Color(0xFFFB923C),
                      ),
                      _metricCard(
                        'Avg Watch',
                        '${summary['averageWatchTime'] ?? 0}s',
                        icon: Icons.av_timer_outlined,
                        color: const Color(0xFF22C55E),
                      ),
                      _metricCard(
                        'Completion',
                        '${((summary['completionRate'] ?? 0) * 100).toStringAsFixed(0)}%',
                        icon: Icons.auto_graph,
                        color: const Color(0xFF818CF8),
                      ),
                      _metricCard(
                        'Replays',
                        '${summary['rewatchCount'] ?? summary['repeatViews'] ?? 0}',
                        icon: Icons.replay,
                        color: const Color(0xFFF59E0B),
                      ),
                      _metricCard(
                        'Engagement',
                        '${((summary['engagementRate'] ?? 0) * 100).toStringAsFixed(1)}%',
                        icon: Icons.trending_up,
                        color: const Color(0xFF34D399),
                      ),
                      _metricCard(
                        'Growth',
                        '${summary['dailyGrowth'] ?? 0}',
                        icon: Icons.show_chart,
                        color: const Color(0xFF60A5FA),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111827),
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
                          style: const TextStyle(color: Color(0xFF94A3B8)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Returning viewers: ${_analytics['audience']?['returningViewers'] ?? 0}',
                          style: const TextStyle(color: Color(0xFF94A3B8)),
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
