import 'package:flutter/material.dart';

class PopularChallengeItem {
  final String title;
  final String prize;
  final IconData icon;
  final Color accentColor;
  final Color bgColor;

  const PopularChallengeItem({
    required this.title,
    required this.prize,
    required this.icon,
    required this.accentColor,
    required this.bgColor,
  });
}

class OngoingChallengeItem {
  final String title;
  final String timeRemaining;
  final String prize;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;

  const OngoingChallengeItem({
    required this.title,
    required this.timeRemaining,
    required this.prize,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
  });
}

enum CategoryHeroType {
  tech,
  reels,
  quiz,
  social,
  battle,
  team,
  learn,
  daily,
}

class ChallengeCategoryData {
  final String id;
  final String title;
  final String tagline;
  final String subtitle;
  final String participants;
  final String challengesCount;
  final String rating;
  final Color primaryColor;
  final Color secondaryColor;
  final Color badgeBgColor;
  final IconData categoryIcon;
  final CategoryHeroType heroType;
  final List<PopularChallengeItem> popularChallenges;
  final List<OngoingChallengeItem> ongoingChallenges;

  const ChallengeCategoryData({
    required this.id,
    required this.title,
    required this.tagline,
    required this.subtitle,
    required this.participants,
    required this.challengesCount,
    required this.rating,
    required this.primaryColor,
    required this.secondaryColor,
    required this.badgeBgColor,
    required this.categoryIcon,
    required this.heroType,
    required this.popularChallenges,
    required this.ongoingChallenges,
  });
}

class CategoryRepository {
  static const List<ChallengeCategoryData> categories = [
    // 1. Tech & Coding
    ChallengeCategoryData(
      id: 'tech_coding',
      title: 'Tech &\nCoding',
      tagline: 'Code. Build. Innovate.',
      subtitle: 'Solve problems and build\nsolutions for the future.',
      participants: '24.3K',
      challengesCount: '128',
      rating: '4.8',
      primaryColor: Color(0xFF7C4DFF),
      secondaryColor: Color(0xFF00E5FF),
      badgeBgColor: Color(0xFF332069),
      categoryIcon: Icons.code_rounded,
      heroType: CategoryHeroType.tech,
      popularChallenges: [
        PopularChallengeItem(
          title: 'AI Chatbot\nBuilder',
          prize: '₹500',
          icon: Icons.smart_toy_rounded,
          accentColor: Color(0xFF00E5FF),
          bgColor: Color(0xFF0B1E2E),
        ),
        PopularChallengeItem(
          title: 'Code. Debug.\nWin!',
          prize: '₹300',
          icon: Icons.terminal_rounded,
          accentColor: Color(0xFFB388FF),
          bgColor: Color(0xFF1E1338),
        ),
        PopularChallengeItem(
          title: 'Build a\nPortfolio',
          prize: '₹700',
          icon: Icons.web_rounded,
          accentColor: Color(0xFF2979FF),
          bgColor: Color(0xFF0D1B36),
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Build a Weather App',
          timeRemaining: 'Ends in 2d 14h',
          prize: '₹400',
          icon: Icons.cloud_rounded,
          iconColor: Color(0xFF00E5FF),
          iconBgColor: Color(0xFF0A2233),
        ),
        OngoingChallengeItem(
          title: 'Solve DSA Problems',
          timeRemaining: 'Ends in 1d 8h',
          prize: '₹250',
          icon: Icons.account_tree_rounded,
          iconColor: Color(0xFFB388FF),
          iconBgColor: Color(0xFF20133A),
        ),
      ],
    ),

    // 2. Reels & Video & Profile
    ChallengeCategoryData(
      id: 'reels_video',
      title: 'Reels &\nVideo & Profile',
      tagline: 'Create. Edit. Inspire.',
      subtitle: 'Show your creativity and\nmake people smile.',
      participants: '18.7K',
      challengesCount: '92',
      rating: '4.6',
      primaryColor: Color(0xFFFF4081),
      secondaryColor: Color(0xFFE040FB),
      badgeBgColor: Color(0xFF531738),
      categoryIcon: Icons.play_arrow_rounded,
      heroType: CategoryHeroType.reels,
      popularChallenges: [
        PopularChallengeItem(
          title: '30 Sec Reel\nChallenge',
          prize: '₹300',
          icon: Icons.slow_motion_video_rounded,
          accentColor: Color(0xFFFF4081),
          bgColor: Color(0xFF2A0F1D),
        ),
        PopularChallengeItem(
          title: 'Cinematic\nEdit',
          prize: '₹500',
          icon: Icons.movie_filter_rounded,
          accentColor: Color(0xFFE040FB),
          bgColor: Color(0xFF220C29),
        ),
        PopularChallengeItem(
          title: 'Profile Glow\nUp',
          prize: '₹250',
          icon: Icons.auto_awesome_rounded,
          accentColor: Color(0xFFFF80AB),
          bgColor: Color(0xFF28111E),
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Transition Reel Challenge',
          timeRemaining: 'Ends in 2d 13h',
          prize: '₹300',
          icon: Icons.video_library_rounded,
          iconColor: Color(0xFFFF4081),
          iconBgColor: Color(0xFF2D1020),
        ),
        OngoingChallengeItem(
          title: 'Before After Edit',
          timeRemaining: 'Ends in 1d 6h',
          prize: '₹200',
          icon: Icons.compare_rounded,
          iconColor: Color(0xFFE040FB),
          iconBgColor: Color(0xFF260D2E),
        ),
      ],
    ),

    // 3. Quiz & Knowledge
    ChallengeCategoryData(
      id: 'quiz_knowledge',
      title: 'Quiz &\nKnowledge',
      tagline: 'Think. Answer. Grow.',
      subtitle: 'Test your knowledge and\nbecome unstoppable.',
      participants: '31.2K',
      challengesCount: '156',
      rating: '4.7',
      primaryColor: Color(0xFF9C27B0),
      secondaryColor: Color(0xFFCE93D8),
      badgeBgColor: Color(0xFF4A148C),
      categoryIcon: Icons.psychology_rounded,
      heroType: CategoryHeroType.quiz,
      popularChallenges: [
        PopularChallengeItem(
          title: 'GK Master\nChallenge',
          prize: '₹200',
          icon: Icons.public_rounded,
          accentColor: Color(0xFF00E5FF),
          bgColor: Color(0xFF0C1F2E),
        ),
        PopularChallengeItem(
          title: 'Science Quiz\nBattle',
          prize: '₹300',
          icon: Icons.science_rounded,
          accentColor: Color(0xFFCE93D8),
          bgColor: Color(0xFF22112C),
        ),
        PopularChallengeItem(
          title: 'History\nLegends',
          prize: '₹250',
          icon: Icons.account_balance_rounded,
          accentColor: Color(0xFFFFB74D),
          bgColor: Color(0xFF291B0B),
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: '100 Questions Challenge',
          timeRemaining: 'Ends in 2d 5h',
          prize: '₹200',
          icon: Icons.military_tech_rounded,
          iconColor: Color(0xFFFFB74D),
          iconBgColor: Color(0xFF2E1C0A),
        ),
        OngoingChallengeItem(
          title: 'Daily GK Quiz',
          timeRemaining: 'Ends in 12h 30m',
          prize: '₹150',
          icon: Icons.lightbulb_rounded,
          iconColor: Color(0xFF00E5FF),
          iconBgColor: Color(0xFF0B212F),
        ),
      ],
    ),

    // 4. Social
    ChallengeCategoryData(
      id: 'social',
      title: 'Social',
      tagline: 'Connect. Share. Impact.',
      subtitle: 'Participate in challenges that\nbring the community together.',
      participants: '16.8K',
      challengesCount: '76',
      rating: '4.5',
      primaryColor: Color(0xFFFF9800),
      secondaryColor: Color(0xFFFFD54F),
      badgeBgColor: Color(0xFF5D4037),
      categoryIcon: Icons.groups_rounded,
      heroType: CategoryHeroType.social,
      popularChallenges: [
        PopularChallengeItem(
          title: 'Spread\nPositivity',
          prize: '₹200',
          icon: Icons.favorite_rounded,
          accentColor: Color(0xFFFF5252),
          bgColor: Color(0xFF291010),
        ),
        PopularChallengeItem(
          title: 'Help &\nSupport',
          prize: '₹300',
          icon: Icons.volunteer_activism_rounded,
          accentColor: Color(0xFFFFB74D),
          bgColor: Color(0xFF2A1C0A),
        ),
        PopularChallengeItem(
          title: 'Community\nImpact',
          prize: '₹400',
          icon: Icons.diversity_3_rounded,
          accentColor: Color(0xFFFFD54F),
          bgColor: Color(0xFF282008),
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Random Act of Kindness',
          timeRemaining: 'Ends in 3d 2h',
          prize: '₹250',
          icon: Icons.handshake_rounded,
          iconColor: Color(0xFFFF9800),
          iconBgColor: Color(0xFF2E1B09),
        ),
        OngoingChallengeItem(
          title: 'Social Awareness Post',
          timeRemaining: 'Ends in 1d 11h',
          prize: '₹200',
          icon: Icons.campaign_rounded,
          iconColor: Color(0xFFFFB74D),
          iconBgColor: Color(0xFF2D1E0B),
        ),
      ],
    ),

    // 5. Battle
    ChallengeCategoryData(
      id: 'battle',
      title: 'Battle',
      tagline: '1 vs 1. Prove Yourself.',
      subtitle: 'Compete head-to-head and\nshow who\'s the real one.',
      participants: '12.6K',
      challengesCount: '64',
      rating: '4.8',
      primaryColor: Color(0xFFFF5252),
      secondaryColor: Color(0xFFFF1744),
      badgeBgColor: Color(0xFF4A121A),
      categoryIcon: Icons.sports_kabaddi_rounded,
      heroType: CategoryHeroType.battle,
      popularChallenges: [
        PopularChallengeItem(
          title: 'Coding 1v1\nBattle',
          prize: '₹300',
          icon: Icons.code_rounded,
          accentColor: Color(0xFFFF5252),
          bgColor: Color(0xFF2B0F12),
        ),
        PopularChallengeItem(
          title: 'Mind Duel\nQuiz',
          prize: '₹300',
          icon: Icons.psychology_rounded,
          accentColor: Color(0xFFCE93D8),
          bgColor: Color(0xFF200F29),
        ),
        PopularChallengeItem(
          title: 'Edit King\nBattle',
          prize: '₹400',
          icon: Icons.workspace_premium_rounded,
          accentColor: Color(0xFFFFD54F),
          bgColor: Color(0xFF291E09),
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: '1v1 Coding Arena',
          timeRemaining: 'Ends in 2d 11h',
          prize: '₹450',
          icon: Icons.sports_esports_rounded,
          iconColor: Color(0xFFFF5252),
          iconBgColor: Color(0xFF2E0E12),
        ),
        OngoingChallengeItem(
          title: 'Quiz Face-off',
          timeRemaining: 'Ends in 10h 45m',
          prize: '₹250',
          icon: Icons.bolt_rounded,
          iconColor: Color(0xFF00E5FF),
          iconBgColor: Color(0xFF0A202E),
        ),
      ],
    ),

    // 6. Team
    ChallengeCategoryData(
      id: 'team',
      title: 'Team',
      tagline: 'Together. Stronger.',
      subtitle: 'Team up and achieve\ngreat things together.',
      participants: '10.9K',
      challengesCount: '58',
      rating: '4.6',
      primaryColor: Color(0xFF26C6DA),
      secondaryColor: Color(0xFF00B0FF),
      badgeBgColor: Color(0xFF004D40),
      categoryIcon: Icons.group_add_rounded,
      heroType: CategoryHeroType.team,
      popularChallenges: [
        PopularChallengeItem(
          title: 'Build & Win\nTogether',
          prize: '₹600',
          icon: Icons.extension_rounded,
          accentColor: Color(0xFF26C6DA),
          bgColor: Color(0xFF0C2426),
        ),
        PopularChallengeItem(
          title: 'Idea Pitch\nChallenge',
          prize: '₹500',
          icon: Icons.lightbulb_rounded,
          accentColor: Color(0xFFFFD54F),
          bgColor: Color(0xFF28200A),
        ),
        PopularChallengeItem(
          title: 'Project\nCollab',
          prize: '₹400',
          icon: Icons.hub_rounded,
          accentColor: Color(0xFF00B0FF),
          bgColor: Color(0xFF0D1E31),
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Hackathon Challenge',
          timeRemaining: 'Ends in 4d 6h',
          prize: '₹700',
          icon: Icons.groups_rounded,
          iconColor: Color(0xFF26C6DA),
          iconBgColor: Color(0xFF0B2628),
        ),
        OngoingChallengeItem(
          title: 'Group Presentation',
          timeRemaining: 'Ends in 3d 1h',
          prize: '₹400',
          icon: Icons.co_present_rounded,
          iconColor: Color(0xFF00B0FF),
          iconBgColor: Color(0xFF0B1F33),
        ),
      ],
    ),

    // 7. Learn
    ChallengeCategoryData(
      id: 'learn',
      title: 'Learn',
      tagline: 'Learn. Apply. Grow.',
      subtitle: 'Learn new skills and\nlevel up every day.',
      participants: '32.1K',
      challengesCount: '110',
      rating: '4.9',
      primaryColor: Color(0xFF69F0AE),
      secondaryColor: Color(0xFF00E676),
      badgeBgColor: Color(0xFF1B5E20),
      categoryIcon: Icons.menu_book_rounded,
      heroType: CategoryHeroType.learn,
      popularChallenges: [
        PopularChallengeItem(
          title: '7 Days New\nSkill',
          prize: '₹300',
          icon: Icons.calendar_month_rounded,
          accentColor: Color(0xFF69F0AE),
          bgColor: Color(0xFF0E2718),
        ),
        PopularChallengeItem(
          title: 'Book Summary\nChallenge',
          prize: '₹250',
          icon: Icons.auto_stories_rounded,
          accentColor: Color(0xFF00E676),
          bgColor: Color(0xFF0C2415),
        ),
        PopularChallengeItem(
          title: 'Learning\nStreak',
          prize: '₹200',
          icon: Icons.local_fire_department_rounded,
          accentColor: Color(0xFFFF9100),
          bgColor: Color(0xFF2B1A0A),
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Learn Something New',
          timeRemaining: 'Ends in 1d 20h',
          prize: '₹300',
          icon: Icons.school_rounded,
          iconColor: Color(0xFF69F0AE),
          iconBgColor: Color(0xFF0E2818),
        ),
        OngoingChallengeItem(
          title: 'Daily Learning Streak',
          timeRemaining: 'Ends in 1d 23h',
          prize: '₹200',
          icon: Icons.whatshot_rounded,
          iconColor: Color(0xFFFF9100),
          iconBgColor: Color(0xFF2C1909),
        ),
      ],
    ),

    // 8. Daily
    ChallengeCategoryData(
      id: 'daily',
      title: 'Daily',
      tagline: 'Everyday Counts.',
      subtitle: 'Small steps daily lead to\nbig achievements.',
      participants: '28.4K',
      challengesCount: '365',
      rating: '4.8',
      primaryColor: Color(0xFFFF9100),
      secondaryColor: Color(0xFFFF6D00),
      badgeBgColor: Color(0xFFE65100),
      categoryIcon: Icons.local_fire_department_rounded,
      heroType: CategoryHeroType.daily,
      popularChallenges: [
        PopularChallengeItem(
          title: 'Daily Check-in',
          prize: '₹50',
          icon: Icons.calendar_today_rounded,
          accentColor: Color(0xFFFF9100),
          bgColor: Color(0xFF2A1909),
        ),
        PopularChallengeItem(
          title: 'Daily Quiz',
          prize: '₹100',
          icon: Icons.help_outline_rounded,
          accentColor: Color(0xFFFF6D00),
          bgColor: Color(0xFF281507),
        ),
        PopularChallengeItem(
          title: 'Daily Task\nComplete',
          prize: '₹80',
          icon: Icons.task_alt_rounded,
          accentColor: Color(0xFFFFAB00),
          bgColor: Color(0xFF2A1F08),
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Daily Streak',
          timeRemaining: 'Ends in 5h 20m',
          prize: '₹50',
          icon: Icons.event_available_rounded,
          iconColor: Color(0xFFFF9100),
          iconBgColor: Color(0xFF2D1808),
        ),
        OngoingChallengeItem(
          title: 'Today\'s Mini Challenge',
          timeRemaining: 'Ends in 5h 15m',
          prize: '₹60',
          icon: Icons.bolt_rounded,
          iconColor: Color(0xFFFFAB00),
          iconBgColor: Color(0xFF291B08),
        ),
      ],
    ),
  ];

  static ChallengeCategoryData getById(String id) {
    return categories.firstWhere(
      (c) => c.id == id,
      orElse: () => categories[0],
    );
  }
}
