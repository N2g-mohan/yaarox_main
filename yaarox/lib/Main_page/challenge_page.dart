import 'package:flutter/material.dart';
import '../Api_services/challenge_service.dart';

class AdventureChallengePage extends StatefulWidget {
  const AdventureChallengePage({super.key});

  @override
  State<AdventureChallengePage> createState() => _AdventureChallengePageState();
}

class _AdventureChallengePageState extends State<AdventureChallengePage>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  MissionFilter _selectedFilter = MissionFilter.daily;
  int _selectedAreaIndex = 0;
  bool _isLoadingChallenges = false;
  String? _challengeError;
  int _userXp = 12;
  int _userCoins = 840;

  final ChallengeService _challengeService = ChallengeService();

  final List<AdventureArea> _areas = const [
    AdventureArea(
      id: 'village',
      name: 'Village',
      subtitle: 'The journey begins',
      icon: Icons.cottage_rounded,
      progress: 0.80,
      isUnlocked: true,
      theme: AdventureTheme.village,
      rewardText: 'Village Explorer Frame',
    ),
    AdventureArea(
      id: 'forest',
      name: 'Forest',
      subtitle: 'Grow your creator power',
      icon: Icons.forest_rounded,
      progress: 0.43,
      isUnlocked: true,
      theme: AdventureTheme.forest,
      rewardText: 'Forest Creator Badge',
    ),
    AdventureArea(
      id: 'mountain',
      name: 'Mountain',
      subtitle: 'Rise above the crowd',
      icon: Icons.landscape_rounded,
      progress: 0,
      isUnlocked: false,
      theme: AdventureTheme.mountain,
      rewardText: 'Mountain Profile Theme',
    ),
    AdventureArea(
      id: 'castle',
      name: 'Castle',
      subtitle: 'Build your creator kingdom',
      icon: Icons.castle_rounded,
      progress: 0,
      isUnlocked: false,
      theme: AdventureTheme.castle,
      rewardText: 'Royal Creator Frame',
    ),
    AdventureArea(
      id: 'galaxy',
      name: 'Galaxy',
      subtitle: 'Become a cosmic creator',
      icon: Icons.rocket_launch_rounded,
      progress: 0,
      isUnlocked: false,
      theme: AdventureTheme.galaxy,
      rewardText: 'Galaxy Profile Theme',
    ),
    AdventureArea(
      id: 'legend',
      name: 'Legend',
      subtitle: 'Enter creator immortality',
      icon: Icons.workspace_premium_rounded,
      progress: 0,
      isUnlocked: false,
      theme: AdventureTheme.legend,
      rewardText: 'Legend Animated Frame',
    ),
  ];

  final List<ChallengeMission> _dailyMissions = [
    ChallengeMission(
      id: 'daily_reel',
      title: 'Create today’s scene',
      description: 'Upload one original reel today.',
      icon: Icons.movie_creation_rounded,
      currentProgress: 0,
      targetProgress: 1,
      xpReward: 20,
      coinReward: 10,
      type: MissionType.upload,
    ),
    ChallengeMission(
      id: 'daily_watch',
      title: 'Explore new creators',
      description: 'Watch 10 reels from creators you do not follow.',
      icon: Icons.explore_rounded,
      currentProgress: 7,
      targetProgress: 10,
      xpReward: 10,
      coinReward: 5,
      type: MissionType.watch,
    ),
    ChallengeMission(
      id: 'daily_reply',
      title: 'Join the conversation',
      description: 'Reply to five comments on your posts.',
      icon: Icons.forum_rounded,
      currentProgress: 5,
      targetProgress: 5,
      xpReward: 15,
      coinReward: 8,
      type: MissionType.engagement,
      isCompleted: true,
      isClaimed: false,
    ),
    ChallengeMission(
      id: 'daily_follow',
      title: 'Build your tribe',
      description: 'Follow three relevant creators.',
      icon: Icons.group_add_rounded,
      currentProgress: 1,
      targetProgress: 3,
      xpReward: 15,
      coinReward: 5,
      type: MissionType.social,
    ),
  ];

  final List<ChallengeMission> _weeklyMissions = [
    ChallengeMission(
      id: 'weekly_upload',
      title: 'Weekly creator sprint',
      description: 'Upload five original reels this week.',
      icon: Icons.video_collection_rounded,
      currentProgress: 3,
      targetProgress: 5,
      xpReward: 100,
      coinReward: 50,
      type: MissionType.upload,
    ),
    ChallengeMission(
      id: 'weekly_challenge',
      title: 'Enter the arena',
      description: 'Participate in one community challenge.',
      icon: Icons.emoji_events_rounded,
      currentProgress: 1,
      targetProgress: 1,
      xpReward: 50,
      coinReward: 25,
      type: MissionType.challenge,
      isCompleted: true,
    ),
    ChallengeMission(
      id: 'weekly_likes',
      title: 'Earn creator appreciation',
      description: 'Receive 100 likes across your content.',
      icon: Icons.favorite_rounded,
      currentProgress: 68,
      targetProgress: 100,
      xpReward: 125,
      coinReward: 60,
      type: MissionType.engagement,
    ),
    ChallengeMission(
      id: 'weekly_original',
      title: 'Originality streak',
      description: 'Post on three different days this week.',
      icon: Icons.auto_awesome_rounded,
      currentProgress: 2,
      targetProgress: 3,
      xpReward: 80,
      coinReward: 40,
      type: MissionType.streak,
    ),
  ];

  final List<ChallengeMission> _monthlyMissions = [
    ChallengeMission(
      id: 'monthly_views',
      title: 'Reach 5,000 views',
      description: 'Earn 5,000 total views during this month.',
      icon: Icons.visibility_rounded,
      currentProgress: 3240,
      targetProgress: 5000,
      xpReward: 500,
      coinReward: 250,
      type: MissionType.growth,
    ),
    ChallengeMission(
      id: 'monthly_reels',
      title: 'Creator consistency',
      description: 'Publish 15 original reels this month.',
      icon: Icons.calendar_month_rounded,
      currentProgress: 9,
      targetProgress: 15,
      xpReward: 300,
      coinReward: 150,
      type: MissionType.upload,
    ),
    ChallengeMission(
      id: 'monthly_challenges',
      title: 'Challenge hunter',
      description: 'Complete five public challenges.',
      icon: Icons.military_tech_rounded,
      currentProgress: 2,
      targetProgress: 5,
      xpReward: 350,
      coinReward: 180,
      type: MissionType.challenge,
    ),
  ];

  final List<GamePassStage> _gamePassStages = [
    const GamePassStage(
      title: 'Create',
      description: 'Upload one original reel',
      icon: Icons.add_circle_rounded,
      isCompleted: true,
    ),
    const GamePassStage(
      title: 'Grow',
      description: 'Receive 20 likes',
      icon: Icons.favorite_rounded,
      isCompleted: true,
    ),
    const GamePassStage(
      title: 'Connect',
      description: 'Reply to five comments',
      icon: Icons.chat_bubble_rounded,
      isCompleted: true,
    ),
    const GamePassStage(
      title: 'Inspire',
      description: 'Share one useful tip',
      icon: Icons.lightbulb_rounded,
      isCompleted: false,
      isCurrent: true,
    ),
    const GamePassStage(
      title: 'Unlock',
      description: 'Win the Creator Spark badge',
      icon: Icons.workspace_premium_rounded,
      isCompleted: false,
    ),
  ];

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _loadChallengeData();
  }

  Future<void> _loadChallengeData() async {
    setState(() {
      _isLoadingChallenges = true;
      _challengeError = null;
    });

    final response = await _challengeService.getOverview();

    if (response.success && response.data != null) {
      final overview = Map<String, dynamic>.from(
        response.data!['overview'] ?? {},
      );
      final categories = response.data!['categories'] as Map<String, dynamic>?;

      setState(() {
        _userXp = (overview['xp'] as num?)?.toInt() ?? _userXp;
        _userCoins = (overview['coins'] as num?)?.toInt() ?? _userCoins;
      });

      if (categories != null) {
        _applyChallengeCategories(categories);
      }
    } else {
      setState(() {
        _challengeError = response.error ?? 'Unable to load challenges.';
      });
    }

    setState(() {
      _isLoadingChallenges = false;
    });
  }

  void _applyChallengeCategories(Map<String, dynamic> categories) {
    _updateMissionList(_dailyMissions, categories['daily']);
    _updateMissionList(_weeklyMissions, categories['weekly']);
    _updateMissionList(_monthlyMissions, categories['monthly']);
  }

  void _updateMissionList(List<ChallengeMission> list, dynamic apiItems) {
    if (apiItems is! List) return;

    for (var i = 0; i < list.length; i++) {
      final mission = list[i];
      final apiItem = apiItems.cast<Map<String, dynamic>>().firstWhere(
        (item) => item['challengeId'] == mission.id,
        orElse: () => {},
      );

      if (apiItem.isNotEmpty) {
        list[i] = _mergeMissionData(mission, apiItem);
      }
    }
  }

  ChallengeMission _mergeMissionData(
    ChallengeMission mission,
    Map<String, dynamic> apiData,
  ) {
    return ChallengeMission(
      id: mission.id,
      title: apiData['title'] ?? mission.title,
      description: apiData['description'] ?? mission.description,
      icon: mission.icon,
      currentProgress:
          (apiData['currentProgress'] as num?)?.toInt() ??
          mission.currentProgress,
      targetProgress:
          (apiData['targetProgress'] as num?)?.toInt() ??
          mission.targetProgress,
      xpReward: (apiData['xpReward'] as num?)?.toInt() ?? mission.xpReward,
      coinReward:
          (apiData['coinReward'] as num?)?.toInt() ?? mission.coinReward,
      type: mission.type,
      isCompleted: apiData['isCompleted'] ?? mission.isCompleted,
      isClaimed: apiData['isClaimed'] ?? mission.isClaimed,
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  List<ChallengeMission> get _visibleMissions {
    switch (_selectedFilter) {
      case MissionFilter.daily:
        return _dailyMissions;
      case MissionFilter.weekly:
        return _weeklyMissions;
      case MissionFilter.monthly:
        return _monthlyMissions;
    }
  }

  AdventureArea get _selectedArea => _areas[_selectedAreaIndex];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdventureColors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: _AdventureBackground()),
          SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const ClampingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _buildTopHeader()),
                if (_isLoadingChallenges)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Text(
                        'Loading challenges...',
                        style: TextStyle(
                          color: AdventureColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  )
                else if (_challengeError != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Text(
                        _challengeError!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(child: _buildHeroSection()),
                SliverToBoxAdapter(child: _buildAdventureJourney()),
                SliverToBoxAdapter(child: _buildSelectedAreaCard()),
                SliverToBoxAdapter(child: _buildContinueMission()),
                SliverToBoxAdapter(child: _buildGamePassChallenge()),
                SliverToBoxAdapter(child: _buildMissionSection()),
                SliverToBoxAdapter(child: _buildSecretMission()),
                SliverToBoxAdapter(child: _buildMonthlyMegaChallenge()),
                SliverToBoxAdapter(child: _buildSideQuests()),
                SliverToBoxAdapter(child: _buildRankProgress()),
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                Navigator.maybePop(context);
              },
              borderRadius: BorderRadius.circular(15),
              child: Ink(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              image: const DecorationImage(
                image: NetworkImage(
                  'https://images.unsplash.com/photo-1500648767791-00dcc994a43e'
                  '?auto=format&fit=crop&w=200&q=80',
                ),
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back, Mohan',
                  style: TextStyle(
                    color: AdventureColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Your adventure awaits',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
          _HeaderStat(
            icon: Icons.local_fire_department_rounded,
            value: '$_userXp',
            iconColor: AdventureColors.orange,
          ),
          const SizedBox(width: 8),
          _HeaderStat(
            icon: Icons.monetization_on_rounded,
            value: '$_userCoins',
            iconColor: AdventureColors.gold,
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF352162), Color(0xFF21183F), Color(0xFF16122A)],
          ),
          border: Border.all(
            color: AdventureColors.purple.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: AdventureColors.purple.withValues(alpha: 0.20),
              blurRadius: 35,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -34,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AdventureColors.purple.withValues(alpha: 0.18),
                ),
              ),
            ),
            Positioned(
              right: 20,
              bottom: -55,
              child: Icon(
                Icons.rocket_launch_rounded,
                size: 150,
                color: Colors.white.withValues(alpha: 0.035),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AdventureColors.gold.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: AdventureColors.gold.withValues(alpha: 0.28),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.workspace_premium_rounded,
                            color: AdventureColors.gold,
                            size: 15,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'CHAMPION RANK',
                            style: TextStyle(
                              color: AdventureColors.gold,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'LEVEL 18',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const Text(
                  'Creator Adventure',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Complete today’s missions and unlock\nyour next creator world.',
                  style: TextStyle(
                    color: AdventureColors.textSecondary,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    const Text(
                      '1,200 XP',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '300 XP to Level 19',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(100),
                  child: LinearProgressIndicator(
                    value: 0.80,
                    minHeight: 9,
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AdventureColors.purpleLight,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdventureJourney() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
          title: 'Your adventure',
          subtitle: 'Travel through creator worlds',
          actionText: 'View map',
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 142,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            itemCount: _areas.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final area = _areas[index];
              final isSelected = index == _selectedAreaIndex;

              return _AdventureAreaCard(
                area: area,
                isSelected: isSelected,
                onTap: () {
                  if (!area.isUnlocked) {
                    _showLockedAreaSheet(area);
                    return;
                  }

                  setState(() {
                    _selectedAreaIndex = index;
                  });
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedAreaCard() {
    final area = _selectedArea;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _areaGradient(area.theme),
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Row(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
              ),
              child: Icon(area.icon, size: 34, color: Colors.white),
            ),
            const SizedBox(width: 17),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        area.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${(area.progress * 100).round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    area.subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.66),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 13),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(50),
                    child: LinearProgressIndicator(
                      value: area.progress,
                      minHeight: 6,
                      backgroundColor: Colors.white.withValues(alpha: 0.10),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Reward: ${area.rewardText}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.80),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 17,
              color: Colors.white70,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinueMission() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: GestureDetector(
        onTap: () => _showMissionDetails(_weeklyMissions.first),
        child: Container(
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            color: AdventureColors.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AdventureColors.purple.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            children: [
              AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _pulseAnimation.value,
                    child: child,
                  );
                },
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [AdventureColors.purple, AdventureColors.pink],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AdventureColors.purple.withValues(alpha: 0.32),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(width: 15),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CONTINUE YOUR MISSION',
                      style: TextStyle(
                        color: AdventureColors.purpleLight,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Upload 2 more original reels',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '3 of 5 completed · +100 XP',
                      style: TextStyle(
                        color: AdventureColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGamePassChallenge() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: Container(
        decoration: BoxDecoration(
          color: AdventureColors.card,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: AdventureColors.cyan.withValues(alpha: 0.18),
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF156B80), Color(0xFF20B8D2)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.bolt_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Creator Spark Quest',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Complete every stage to unlock the reward',
                          style: TextStyle(
                            color: AdventureColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AdventureColors.cyan.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      '3 / 5',
                      style: TextStyle(
                        color: AdventureColors.cyan,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                children: List.generate(_gamePassStages.length, (index) {
                  final stage = _gamePassStages[index];

                  return _GamePassStageTile(
                    stage: stage,
                    index: index,
                    isLast: index == _gamePassStages.length - 1,
                  );
                }),
              ),
            ),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: AdventureColors.gold.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AdventureColors.gold.withValues(alpha: 0.16),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.card_giftcard_rounded,
                    color: AdventureColors.gold,
                    size: 23,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Final reward: Creator Spark Badge + 300 Coins',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.lock_rounded,
                    color: AdventureColors.textSecondary,
                    size: 17,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMissionSection() {
    final missions = _visibleMissions;

    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(
            title: 'Mission center',
            subtitle: 'Complete tasks and collect rewards',
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: MissionFilter.values.map((filter) {
                final isSelected = filter == _selectedFilter;

                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: filter != MissionFilter.monthly ? 8 : 0,
                    ),
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedFilter = filter;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AdventureColors.purple
                              : AdventureColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? AdventureColors.purple
                                : Colors.white.withValues(alpha: 0.06),
                          ),
                        ),
                        child: Text(
                          _filterTitle(filter),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : AdventureColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: ListView.separated(
              key: ValueKey(_selectedFilter),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: missions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 11),
              itemBuilder: (context, index) {
                final mission = missions[index];

                return _MissionCard(
                  mission: mission,
                  onTap: () => _showMissionDetails(mission),
                  onClaim: () => _claimMissionReward(mission),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecretMission() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
      child: GestureDetector(
        onTap: _showSecretMissionSheet,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF291C3C), Color(0xFF171223)],
            ),
            border: Border.all(
              color: AdventureColors.pink.withValues(alpha: 0.25),
            ),
            boxShadow: [
              BoxShadow(
                color: AdventureColors.pink.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -15,
                top: -18,
                child: Icon(
                  Icons.help_outline_rounded,
                  size: 110,
                  color: Colors.white.withValues(alpha: 0.025),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AdventureColors.pink, AdventureColors.purple],
                      ),
                      borderRadius: BorderRadius.circular(19),
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Text(
                              'Secret Mission',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            SizedBox(width: 8),
                            _NewBadge(),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Keep creating. The mission will reveal itself when you are close.',
                          style: TextStyle(
                            color: AdventureColors.textSecondary,
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _RewardChip(
                              icon: Icons.auto_awesome_rounded,
                              text: 'Mystery XP',
                              color: AdventureColors.pink,
                            ),
                            const SizedBox(width: 7),
                            const _RewardChip(
                              icon: Icons.card_giftcard_rounded,
                              text: 'Secret reward',
                              color: AdventureColors.gold,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.white54,
                    size: 16,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMonthlyMegaChallenge() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF503415), Color(0xFF281D16), Color(0xFF181317)],
          ),
          border: Border.all(
            color: AdventureColors.gold.withValues(alpha: 0.28),
          ),
          boxShadow: [
            BoxShadow(
              color: AdventureColors.gold.withValues(alpha: 0.08),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -22,
              top: -28,
              child: Icon(
                Icons.emoji_events_rounded,
                size: 180,
                color: AdventureColors.gold.withValues(alpha: 0.05),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AdventureColors.gold.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const Text(
                          'MONTHLY MEGA CHALLENGE',
                          style: TextStyle(
                            color: AdventureColors.gold,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.schedule_rounded,
                        color: AdventureColors.gold,
                        size: 15,
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        '8 days left',
                        style: TextStyle(
                          color: AdventureColors.gold,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Creator of the Month',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Create your most original reel and compete with the best emerging creators.',
                    style: TextStyle(
                      color: AdventureColors.textSecondary,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const _MegaStat(value: '#247', label: 'Your rank'),
                      Container(
                        width: 1,
                        height: 34,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                      const _MegaStat(value: '18.4K', label: 'Creators'),
                      Container(
                        width: 1,
                        height: 34,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                      const _MegaStat(value: 'Top 100', label: 'Boss target'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(50),
                    child: LinearProgressIndicator(
                      value: 0.62,
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AdventureColors.gold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Text(
                        '12,420 battle points',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '20,000 target',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.44),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Expanded(
                        child: _RewardChip(
                          icon: Icons.bolt_rounded,
                          text: '1,000 XP',
                          color: AdventureColors.orange,
                          expanded: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: _RewardChip(
                          icon: Icons.monetization_on_rounded,
                          text: '2,500 Coins',
                          color: AdventureColors.gold,
                          expanded: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: _showMegaChallengeSheet,
                          child: Container(
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AdventureColors.gold,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Text(
                              'Enter',
                              style: TextStyle(
                                color: Color(0xFF1E160C),
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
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
    );
  }

  Widget _buildSideQuests() {
    final sideQuests = [
      const SideQuest(
        title: 'Use trending audio',
        progressText: '0/1',
        icon: Icons.music_note_rounded,
        xp: 20,
        progress: 0,
      ),
      const SideQuest(
        title: 'Add a useful caption',
        progressText: '1/1',
        icon: Icons.closed_caption_rounded,
        xp: 10,
        progress: 1,
        isCompleted: true,
      ),
      const SideQuest(
        title: 'Use three hashtags',
        progressText: '2/3',
        icon: Icons.tag_rounded,
        xp: 15,
        progress: 0.66,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(
            title: 'Side quests',
            subtitle: 'Earn bonus XP while completing main missions',
          ),
          const SizedBox(height: 15),
          SizedBox(
            height: 148,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              itemCount: sideQuests.length,
              separatorBuilder: (_, __) => const SizedBox(width: 11),
              itemBuilder: (context, index) {
                return _SideQuestCard(quest: sideQuests[index]);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankProgress() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(21),
        decoration: BoxDecoration(
          color: AdventureColors.card,
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AdventureColors.gold, AdventureColors.orange],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.shield_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Champion Rank',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Next rank: Legend',
                        style: TextStyle(
                          color: AdventureColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const Text(
                  '72%',
                  style: TextStyle(
                    color: AdventureColors.gold,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(50),
              child: LinearProgressIndicator(
                value: 0.72,
                minHeight: 8,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AdventureColors.gold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Row(
              children: [
                Text(
                  '7,200 Rank Points',
                  style: TextStyle(
                    color: AdventureColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Spacer(),
                Text(
                  '10,000 required',
                  style: TextStyle(
                    color: AdventureColors.textMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _claimMissionReward(ChallengeMission mission) async {
    if (!mission.isCompleted || mission.isClaimed) return;

    final response = await _challengeService.claimChallengeReward(mission.id);

    if (response.success) {
      if (!mounted) return;

      setState(() {
        mission.isClaimed = true;
        final overview = response.data?['overview'] as Map<String, dynamic>?;
        if (overview != null) {
          _userXp = (overview['xp'] as num?)?.toInt() ?? _userXp;
          _userCoins = (overview['coins'] as num?)?.toInt() ?? _userCoins;
        }
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AdventureColors.cardLight,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: AdventureColors.gold,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '+${mission.xpReward} XP and '
                  '${mission.coinReward} coins collected!',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Text(
            response.error ?? 'Failed to claim mission reward',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }
  }

  void _showMissionDetails(ChallengeMission mission) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _MissionDetailSheet(
          mission: mission,
          onClaim: () {
            Navigator.pop(context);
            _claimMissionReward(mission);
          },
        );
      },
    );
  }

  void _showLockedAreaSheet(AdventureArea area) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _SimpleAdventureSheet(
          icon: Icons.lock_rounded,
          iconColor: AdventureColors.purpleLight,
          title: '${area.name} is locked',
          description:
              'Complete the previous adventure world to unlock '
              '${area.name} and access its exclusive missions.',
          buttonText: 'Continue current adventure',
        );
      },
    );
  }

  void _showSecretMissionSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return const _SimpleAdventureSheet(
          icon: Icons.lock_outline_rounded,
          iconColor: AdventureColors.pink,
          title: 'Mystery mission detected',
          description:
              'Your actions are being tracked privately. Continue posting '
              'original content to reveal this hidden mission.',
          buttonText: 'Keep exploring',
        );
      },
    );
  }

  void _showMegaChallengeSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return const _SimpleAdventureSheet(
          icon: Icons.emoji_events_rounded,
          iconColor: AdventureColors.gold,
          title: 'Creator of the Month',
          description:
              'Upload your strongest original reel. Performance will be '
              'measured using originality, engagement quality, completion '
              'rate and community votes.',
          buttonText: 'Upload challenge reel',
        );
      },
    );
  }

  String _filterTitle(MissionFilter filter) {
    switch (filter) {
      case MissionFilter.daily:
        return 'Daily';
      case MissionFilter.weekly:
        return 'Weekly';
      case MissionFilter.monthly:
        return 'Monthly';
    }
  }

  List<Color> _areaGradient(AdventureTheme theme) {
    switch (theme) {
      case AdventureTheme.village:
        return const [Color(0xFF65451E), Color(0xFF2D261B)];
      case AdventureTheme.forest:
        return const [Color(0xFF145443), Color(0xFF182A26)];
      case AdventureTheme.mountain:
        return const [Color(0xFF435B71), Color(0xFF242D37)];
      case AdventureTheme.castle:
        return const [Color(0xFF654372), Color(0xFF2D2131)];
      case AdventureTheme.galaxy:
        return const [Color(0xFF3A2D7A), Color(0xFF16162D)];
      case AdventureTheme.legend:
        return const [Color(0xFF75571A), Color(0xFF2C2518)];
    }
  }
}

class _AdventureBackground extends StatelessWidget {
  const _AdventureBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const ColoredBox(color: AdventureColors.background),
        Positioned(
          left: -130,
          top: 120,
          child: Container(
            width: 280,
            height: 280,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AdventureColors.purple.withValues(alpha: 0.08),
            ),
          ),
        ),
        Positioned(
          right: -140,
          top: 560,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AdventureColors.cyan.withValues(alpha: 0.04),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color iconColor;

  const _HeaderStat({
    required this.icon,
    required this.value,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: BoxDecoration(
        color: AdventureColors.card,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? actionText;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
    this.actionText,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AdventureColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (actionText != null)
            Text(
              actionText!,
              style: const TextStyle(
                color: AdventureColors.purpleLight,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      ),
    );
  }
}

class _AdventureAreaCard extends StatelessWidget {
  final AdventureArea area;
  final bool isSelected;
  final VoidCallback onTap;

  const _AdventureAreaCard({
    required this.area,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 116,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? AdventureColors.cardLight : AdventureColors.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected
                ? AdventureColors.purpleLight
                : Colors.white.withValues(alpha: 0.06),
            width: isSelected ? 1.4 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    color: area.isUnlocked
                        ? AdventureColors.purple.withValues(alpha: 0.14)
                        : Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    area.icon,
                    color: area.isUnlocked
                        ? AdventureColors.purpleLight
                        : AdventureColors.textMuted,
                    size: 22,
                  ),
                ),
                if (!area.isUnlocked)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: AdventureColors.cardLight,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lock_rounded,
                        color: AdventureColors.textSecondary,
                        size: 10,
                      ),
                    ),
                  ),
              ],
            ),
            const Spacer(),
            Text(
              area.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: area.isUnlocked
                    ? Colors.white
                    : AdventureColors.textMuted,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(40),
              child: LinearProgressIndicator(
                value: area.isUnlocked ? area.progress : 0,
                minHeight: 4,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation<Color>(
                  area.isUnlocked
                      ? AdventureColors.purpleLight
                      : AdventureColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GamePassStageTile extends StatelessWidget {
  final GamePassStage stage;
  final int index;
  final bool isLast;

  const _GamePassStageTile({
    required this.stage,
    required this.index,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = stage.isCompleted
        ? AdventureColors.green
        : stage.isCurrent
        ? AdventureColors.cyan
        : AdventureColors.textMuted;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 38,
            child: Column(
              children: [
                Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: activeColor.withValues(alpha: 0.13),
                    border: Border.all(
                      color: activeColor.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Icon(
                    stage.isCompleted ? Icons.check_rounded : stage.icon,
                    color: activeColor,
                    size: 16,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: stage.isCompleted
                          ? AdventureColors.green.withValues(alpha: 0.35)
                          : Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
                decoration: BoxDecoration(
                  color: stage.isCurrent
                      ? AdventureColors.cyan.withValues(alpha: 0.07)
                      : Colors.white.withValues(alpha: 0.025),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: stage.isCurrent
                        ? AdventureColors.cyan.withValues(alpha: 0.18)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      '${index + 1}',
                      style: TextStyle(
                        color: activeColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stage.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            stage.description,
                            style: const TextStyle(
                              color: AdventureColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (stage.isCurrent)
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: AdventureColors.cyan,
                        size: 18,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  final ChallengeMission mission;
  final VoidCallback onTap;
  final VoidCallback onClaim;

  const _MissionCard({
    required this.mission,
    required this.onTap,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final progress = mission.progress;
    final canClaim = mission.isCompleted && !mission.isClaimed;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AdventureColors.card,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(
            color: canClaim
                ? AdventureColors.gold.withValues(alpha: 0.28)
                : Colors.white.withValues(alpha: 0.055),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 49,
              height: 49,
              decoration: BoxDecoration(
                color: mission.color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(mission.icon, color: mission.color, size: 23),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mission.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    mission.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AdventureColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(40),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.06,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              mission.isCompleted
                                  ? AdventureColors.green
                                  : mission.color,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        '${mission.currentProgress}/'
                        '${mission.targetProgress}',
                        style: const TextStyle(
                          color: AdventureColors.textSecondary,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      _MiniReward(
                        icon: Icons.bolt_rounded,
                        text: '+${mission.xpReward} XP',
                        color: AdventureColors.orange,
                      ),
                      const SizedBox(width: 9),
                      _MiniReward(
                        icon: Icons.monetization_on_rounded,
                        text: '+${mission.coinReward}',
                        color: AdventureColors.gold,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 11),
            if (canClaim)
              GestureDetector(
                onTap: onClaim,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AdventureColors.gold,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Text(
                    'Claim',
                    style: TextStyle(
                      color: Color(0xFF21170B),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              )
            else
              Icon(
                mission.isClaimed
                    ? Icons.check_circle_rounded
                    : Icons.arrow_forward_ios_rounded,
                color: mission.isClaimed
                    ? AdventureColors.green
                    : AdventureColors.textMuted,
                size: 17,
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniReward extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _MiniReward({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 13),
        const SizedBox(width: 3),
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _RewardChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final bool expanded;

  const _RewardChip({
    required this.icon,
    required this.text,
    required this.color,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      height: 33,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );

    return child;
  }
}

class _NewBadge extends StatelessWidget {
  const _NewBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AdventureColors.pink.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'NEW',
        style: TextStyle(
          color: AdventureColors.pink,
          fontSize: 8,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _MegaStat extends StatelessWidget {
  final String value;
  final String label;

  const _MegaStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: AdventureColors.textSecondary,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

class _SideQuestCard extends StatelessWidget {
  final SideQuest quest;

  const _SideQuestCard({required this.quest});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 178,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AdventureColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: quest.isCompleted
              ? AdventureColors.green.withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.055),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AdventureColors.purple.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  quest.isCompleted ? Icons.check_rounded : quest.icon,
                  color: quest.isCompleted
                      ? AdventureColors.green
                      : AdventureColors.purpleLight,
                  size: 19,
                ),
              ),
              const Spacer(),
              Text(
                '+${quest.xp} XP',
                style: const TextStyle(
                  color: AdventureColors.orange,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            quest.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: LinearProgressIndicator(
                    value: quest.progress,
                    minHeight: 4,
                    backgroundColor: Colors.white.withValues(alpha: 0.06),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      quest.isCompleted
                          ? AdventureColors.green
                          : AdventureColors.purpleLight,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                quest.progressText,
                style: const TextStyle(
                  color: AdventureColors.textSecondary,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MissionDetailSheet extends StatelessWidget {
  final ChallengeMission mission;
  final VoidCallback onClaim;

  const _MissionDetailSheet({required this.mission, required this.onClaim});

  @override
  Widget build(BuildContext context) {
    final canClaim = mission.isCompleted && !mission.isClaimed;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
        decoration: const BoxDecoration(
          color: AdventureColors.sheet,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: mission.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(mission.icon, color: mission.color, size: 32),
            ),
            const SizedBox(height: 17),
            Text(
              mission.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              mission.description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AdventureColors.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(50),
              child: LinearProgressIndicator(
                value: mission.progress,
                minHeight: 9,
                backgroundColor: Colors.white.withValues(alpha: 0.07),
                valueColor: AlwaysStoppedAnimation<Color>(
                  mission.isCompleted ? AdventureColors.green : mission.color,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${mission.currentProgress} of '
              '${mission.targetProgress} completed',
              style: const TextStyle(
                color: AdventureColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 23),
            Row(
              children: [
                Expanded(
                  child: _SheetRewardCard(
                    icon: Icons.bolt_rounded,
                    value: '+${mission.xpReward}',
                    label: 'XP reward',
                    color: AdventureColors.orange,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SheetRewardCard(
                    icon: Icons.monetization_on_rounded,
                    value: '+${mission.coinReward}',
                    label: 'Coins',
                    color: AdventureColors.gold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 53,
              child: FilledButton(
                onPressed: canClaim
                    ? onClaim
                    : mission.isClaimed
                    ? null
                    : () => Navigator.pop(context),
                style: FilledButton.styleFrom(
                  backgroundColor: canClaim
                      ? AdventureColors.gold
                      : AdventureColors.purple,
                  disabledBackgroundColor: AdventureColors.green.withValues(
                    alpha: 0.25,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
                child: Text(
                  mission.isClaimed
                      ? 'Reward claimed'
                      : canClaim
                      ? 'Claim reward'
                      : 'Continue mission',
                  style: TextStyle(
                    color: canClaim ? const Color(0xFF21170B) : Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetRewardCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _SheetRewardCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 23),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  color: AdventureColors.textSecondary,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SimpleAdventureSheet extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final String buttonText;

  const _SimpleAdventureSheet({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.buttonText,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 25),
        decoration: const BoxDecoration(
          color: AdventureColors.sheet,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(height: 25),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(23),
              ),
              child: Icon(icon, color: iconColor, size: 34),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AdventureColors.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                style: FilledButton.styleFrom(
                  backgroundColor: iconColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
                child: Text(
                  buttonText,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdventureColors {
  static const Color background = Color(0xFF090A10);
  static const Color card = Color(0xFF12141E);
  static const Color cardLight = Color(0xFF1A1D2A);
  static const Color sheet = Color(0xFF10121B);

  static const Color purple = Color(0xFF7557F6);
  static const Color purpleLight = Color(0xFFA58DFF);
  static const Color pink = Color(0xFFF05AB9);
  static const Color cyan = Color(0xFF43D5ED);
  static const Color green = Color(0xFF57D9A3);
  static const Color gold = Color(0xFFFFC95C);
  static const Color orange = Color(0xFFFF8D4D);

  static const Color textSecondary = Color(0xFF9C9EAC);
  static const Color textMuted = Color(0xFF5C5F6F);
}

enum MissionFilter { daily, weekly, monthly }

enum MissionType {
  upload,
  watch,
  engagement,
  social,
  challenge,
  streak,
  growth,
}

enum AdventureTheme { village, forest, mountain, castle, galaxy, legend }

class AdventureArea {
  final String id;
  final String name;
  final String subtitle;
  final IconData icon;
  final double progress;
  final bool isUnlocked;
  final AdventureTheme theme;
  final String rewardText;

  const AdventureArea({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.progress,
    required this.isUnlocked,
    required this.theme,
    required this.rewardText,
  });
}

class ChallengeMission {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final int currentProgress;
  final int targetProgress;
  final int xpReward;
  final int coinReward;
  final MissionType type;

  bool isCompleted;
  bool isClaimed;

  ChallengeMission({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.currentProgress,
    required this.targetProgress,
    required this.xpReward,
    required this.coinReward,
    required this.type,
    this.isCompleted = false,
    this.isClaimed = false,
  });

  double get progress {
    if (targetProgress <= 0) return 0;

    return (currentProgress / targetProgress).clamp(0.0, 1.0);
  }

  Color get color {
    switch (type) {
      case MissionType.upload:
        return AdventureColors.purpleLight;
      case MissionType.watch:
        return AdventureColors.cyan;
      case MissionType.engagement:
        return AdventureColors.pink;
      case MissionType.social:
        return AdventureColors.green;
      case MissionType.challenge:
        return AdventureColors.gold;
      case MissionType.streak:
        return AdventureColors.orange;
      case MissionType.growth:
        return const Color(0xFF66A6FF);
    }
  }
}

class GamePassStage {
  final String title;
  final String description;
  final IconData icon;
  final bool isCompleted;
  final bool isCurrent;

  const GamePassStage({
    required this.title,
    required this.description,
    required this.icon,
    this.isCompleted = false,
    this.isCurrent = false,
  });
}

class SideQuest {
  final String title;
  final String progressText;
  final IconData icon;
  final int xp;
  final double progress;
  final bool isCompleted;

  const SideQuest({
    required this.title,
    required this.progressText,
    required this.icon,
    required this.xp,
    required this.progress,
    this.isCompleted = false,
  });
}
