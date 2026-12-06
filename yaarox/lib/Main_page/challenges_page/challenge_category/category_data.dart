import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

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
      primaryColor: AppColors.challengeAccentPurple,
      secondaryColor: AppColors.challengeAccentCyan,
      badgeBgColor: AppColors.techCodingCategoryBadgeBackgroundDarkIndigo,
      categoryIcon: Icons.code_rounded,
      heroType: CategoryHeroType.tech,
      popularChallenges: [
        PopularChallengeItem(
          title: 'AI Chatbot\nBuilder',
          prize: '₹500',
          icon: Icons.smart_toy_rounded,
          accentColor: AppColors.challengeAccentCyan,
          bgColor: AppColors.techCodingAIChatbotBuilderPopularBackgroundDarkBlue,
        ),
        PopularChallengeItem(
          title: 'Code. Debug.\nWin!',
          prize: '₹300',
          icon: Icons.terminal_rounded,
          accentColor: AppColors.techCodingCodeDebugPopularAccentIndigo,
          bgColor: AppColors.techCodingCodeDebugPopularBackgroundDarkIndigo,
        ),
        PopularChallengeItem(
          title: 'Build a\nPortfolio',
          prize: '₹700',
          icon: Icons.web_rounded,
          accentColor: AppColors.techCodingBuildAPortfolioPopularAccentBlue,
          bgColor: AppColors.techCodingBuildAPortfolioPopularBackgroundDarkBlue,
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Build a Weather App',
          timeRemaining: 'Ends in 2d 14h',
          prize: '₹400',
          icon: Icons.cloud_rounded,
          iconColor: AppColors.challengeAccentCyan,
          iconBgColor: AppColors.techCodingBuildAWeatherAppOngoingIconBackgroundDarkBlue,
        ),
        OngoingChallengeItem(
          title: 'Solve DSA Problems',
          timeRemaining: 'Ends in 1d 8h',
          prize: '₹250',
          icon: Icons.account_tree_rounded,
          iconColor: AppColors.techCodingCodeDebugPopularAccentIndigo,
          iconBgColor: AppColors.techCodingSolveDSAProblemsOngoingIconBackgroundDarkIndigo,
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
      primaryColor: AppColors.reelsVideoCategoryPrimaryPink,
      secondaryColor: AppColors.reelsVideoCategorySecondaryPurple,
      badgeBgColor: AppColors.reelsVideoCategoryBadgeBackgroundDarkPink,
      categoryIcon: Icons.play_arrow_rounded,
      heroType: CategoryHeroType.reels,
      popularChallenges: [
        PopularChallengeItem(
          title: '30 Sec Reel\nChallenge',
          prize: '₹300',
          icon: Icons.slow_motion_video_rounded,
          accentColor: AppColors.reelsVideoCategoryPrimaryPink,
          bgColor: AppColors.reelsVideo30SecReelPopularBackgroundDarkPink,
        ),
        PopularChallengeItem(
          title: 'Cinematic\nEdit',
          prize: '₹500',
          icon: Icons.movie_filter_rounded,
          accentColor: AppColors.reelsVideoCategorySecondaryPurple,
          bgColor: AppColors.reelsVideoCinematicEditPopularBackgroundDeepPurple,
        ),
        PopularChallengeItem(
          title: 'Profile Glow\nUp',
          prize: '₹250',
          icon: Icons.auto_awesome_rounded,
          accentColor: AppColors.reelsVideoProfileGlowUpPopularAccentPink,
          bgColor: AppColors.reelsVideoProfileGlowUpPopularBackgroundDarkPink,
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Transition Reel Challenge',
          timeRemaining: 'Ends in 2d 13h',
          prize: '₹300',
          icon: Icons.video_library_rounded,
          iconColor: AppColors.reelsVideoCategoryPrimaryPink,
          iconBgColor: AppColors.reelsVideoTransitionReelOngoingIconBackgroundDarkPink,
        ),
        OngoingChallengeItem(
          title: 'Before After Edit',
          timeRemaining: 'Ends in 1d 6h',
          prize: '₹200',
          icon: Icons.compare_rounded,
          iconColor: AppColors.reelsVideoCategorySecondaryPurple,
          iconBgColor: AppColors.reelsVideoBeforeAfterEditOngoingIconBackgroundDarkPurple,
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
      primaryColor: AppColors.quizKnowledgeCategoryPrimaryPurple,
      secondaryColor: AppColors.quizKnowledgeCategorySecondaryPurple,
      badgeBgColor: AppColors.quizKnowledgeCategoryBadgeBackgroundMutedIndigo,
      categoryIcon: Icons.psychology_rounded,
      heroType: CategoryHeroType.quiz,
      popularChallenges: [
        PopularChallengeItem(
          title: 'GK Master\nChallenge',
          prize: '₹200',
          icon: Icons.public_rounded,
          accentColor: AppColors.challengeAccentCyan,
          bgColor: AppColors.quizKnowledgeGKMasterPopularBackgroundDarkBlue,
        ),
        PopularChallengeItem(
          title: 'Science Quiz\nBattle',
          prize: '₹300',
          icon: Icons.science_rounded,
          accentColor: AppColors.quizKnowledgeCategorySecondaryPurple,
          bgColor: AppColors.quizKnowledgeScienceQuizBattlePopularBackgroundDarkPurple,
        ),
        PopularChallengeItem(
          title: 'History\nLegends',
          prize: '₹250',
          icon: Icons.account_balance_rounded,
          accentColor: AppColors.quizKnowledgeHistoryLegendsPopularAccentLightOrange,
          bgColor: AppColors.quizKnowledgeHistoryLegendsPopularBackgroundDarkOrange,
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: '100 Questions Challenge',
          timeRemaining: 'Ends in 2d 5h',
          prize: '₹200',
          icon: Icons.military_tech_rounded,
          iconColor: AppColors.quizKnowledgeHistoryLegendsPopularAccentLightOrange,
          iconBgColor: AppColors.quizKnowledge100QuestionsOngoingIconBackgroundDarkOrange,
        ),
        OngoingChallengeItem(
          title: 'Daily GK Quiz',
          timeRemaining: 'Ends in 12h 30m',
          prize: '₹150',
          icon: Icons.lightbulb_rounded,
          iconColor: AppColors.challengeAccentCyan,
          iconBgColor: AppColors.quizKnowledgeDailyGKQuizOngoingIconBackgroundDarkBlue,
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
      primaryColor: AppColors.socialCategoryPrimaryOrange,
      secondaryColor: AppColors.challengeCategoriesIconLightGold,
      badgeBgColor: AppColors.socialCategoryBadgeBackgroundMutedRed,
      categoryIcon: Icons.groups_rounded,
      heroType: CategoryHeroType.social,
      popularChallenges: [
        PopularChallengeItem(
          title: 'Spread\nPositivity',
          prize: '₹200',
          icon: Icons.favorite_rounded,
          accentColor: AppColors.socialSpreadPositivityPopularAccentRed,
          bgColor: AppColors.socialSpreadPositivityPopularBackgroundDeepRed,
        ),
        PopularChallengeItem(
          title: 'Help &\nSupport',
          prize: '₹300',
          icon: Icons.volunteer_activism_rounded,
          accentColor: AppColors.quizKnowledgeHistoryLegendsPopularAccentLightOrange,
          bgColor: AppColors.socialHelpSupportPopularBackgroundDarkOrange,
        ),
        PopularChallengeItem(
          title: 'Community\nImpact',
          prize: '₹400',
          icon: Icons.diversity_3_rounded,
          accentColor: AppColors.challengeCategoriesIconLightGold,
          bgColor: AppColors.socialCommunityImpactPopularBackgroundDarkGold,
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Random Act of Kindness',
          timeRemaining: 'Ends in 3d 2h',
          prize: '₹250',
          icon: Icons.handshake_rounded,
          iconColor: AppColors.socialCategoryPrimaryOrange,
          iconBgColor: AppColors.socialRandomActOfKindnessOngoingIconBackgroundDarkOrange,
        ),
        OngoingChallengeItem(
          title: 'Social Awareness Post',
          timeRemaining: 'Ends in 1d 11h',
          prize: '₹200',
          icon: Icons.campaign_rounded,
          iconColor: AppColors.quizKnowledgeHistoryLegendsPopularAccentLightOrange,
          iconBgColor: AppColors.socialSocialAwarenessPostOngoingIconBackgroundDarkOrange,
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
      primaryColor: AppColors.socialSpreadPositivityPopularAccentRed,
      secondaryColor: AppColors.battleCategorySecondaryRed,
      badgeBgColor: AppColors.battleCategoryBadgeBackgroundDarkRed,
      categoryIcon: Icons.sports_kabaddi_rounded,
      heroType: CategoryHeroType.battle,
      popularChallenges: [
        PopularChallengeItem(
          title: 'Coding 1v1\nBattle',
          prize: '₹300',
          icon: Icons.code_rounded,
          accentColor: AppColors.socialSpreadPositivityPopularAccentRed,
          bgColor: AppColors.battleCoding1v1BattlePopularBackgroundDeepRed,
        ),
        PopularChallengeItem(
          title: 'Mind Duel\nQuiz',
          prize: '₹300',
          icon: Icons.psychology_rounded,
          accentColor: AppColors.quizKnowledgeCategorySecondaryPurple,
          bgColor: AppColors.battleMindDuelQuizPopularBackgroundDeepPurple,
        ),
        PopularChallengeItem(
          title: 'Edit King\nBattle',
          prize: '₹400',
          icon: Icons.workspace_premium_rounded,
          accentColor: AppColors.challengeCategoriesIconLightGold,
          bgColor: AppColors.battleEditKingBattlePopularBackgroundDarkOrange,
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: '1v1 Coding Arena',
          timeRemaining: 'Ends in 2d 11h',
          prize: '₹450',
          icon: Icons.sports_esports_rounded,
          iconColor: AppColors.socialSpreadPositivityPopularAccentRed,
          iconBgColor: AppColors.battle1v1CodingArenaOngoingIconBackgroundDarkRed,
        ),
        OngoingChallengeItem(
          title: 'Quiz Face-off',
          timeRemaining: 'Ends in 10h 45m',
          prize: '₹250',
          icon: Icons.bolt_rounded,
          iconColor: AppColors.challengeAccentCyan,
          iconBgColor: AppColors.battleQuizFaceOffOngoingIconBackgroundDarkBlue,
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
      primaryColor: AppColors.teamCategoryPrimaryTeal,
      secondaryColor: AppColors.teamCategorySecondaryBlue,
      badgeBgColor: AppColors.teamCategoryBadgeBackgroundMutedTeal,
      categoryIcon: Icons.group_add_rounded,
      heroType: CategoryHeroType.team,
      popularChallenges: [
        PopularChallengeItem(
          title: 'Build & Win\nTogether',
          prize: '₹600',
          icon: Icons.extension_rounded,
          accentColor: AppColors.teamCategoryPrimaryTeal,
          bgColor: AppColors.teamBuildTogetherPopularBackgroundDarkTeal,
        ),
        PopularChallengeItem(
          title: 'Idea Pitch\nChallenge',
          prize: '₹500',
          icon: Icons.lightbulb_rounded,
          accentColor: AppColors.challengeCategoriesIconLightGold,
          bgColor: AppColors.teamIdeaPitchPopularBackgroundDarkGold,
        ),
        PopularChallengeItem(
          title: 'Project\nCollab',
          prize: '₹400',
          icon: Icons.hub_rounded,
          accentColor: AppColors.teamCategorySecondaryBlue,
          bgColor: AppColors.teamProjectCollabPopularBackgroundDarkBlue,
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Hackathon Challenge',
          timeRemaining: 'Ends in 4d 6h',
          prize: '₹700',
          icon: Icons.groups_rounded,
          iconColor: AppColors.teamCategoryPrimaryTeal,
          iconBgColor: AppColors.teamHackathonOngoingIconBackgroundDarkTeal,
        ),
        OngoingChallengeItem(
          title: 'Group Presentation',
          timeRemaining: 'Ends in 3d 1h',
          prize: '₹400',
          icon: Icons.co_present_rounded,
          iconColor: AppColors.teamCategorySecondaryBlue,
          iconBgColor: AppColors.teamGroupPresentationOngoingIconBackgroundDarkBlue,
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
      primaryColor: AppColors.learnCategoryPrimaryLightGreen,
      secondaryColor: AppColors.learnCategorySecondaryGreen,
      badgeBgColor: AppColors.learnCategoryBadgeBackgroundMutedGreen,
      categoryIcon: Icons.menu_book_rounded,
      heroType: CategoryHeroType.learn,
      popularChallenges: [
        PopularChallengeItem(
          title: '7 Days New\nSkill',
          prize: '₹300',
          icon: Icons.calendar_month_rounded,
          accentColor: AppColors.learnCategoryPrimaryLightGreen,
          bgColor: AppColors.learn7DaysNewSkillPopularBackgroundDarkGreen,
        ),
        PopularChallengeItem(
          title: 'Book Summary\nChallenge',
          prize: '₹250',
          icon: Icons.auto_stories_rounded,
          accentColor: AppColors.learnCategorySecondaryGreen,
          bgColor: AppColors.learnBookSummaryPopularBackgroundDarkGreen,
        ),
        PopularChallengeItem(
          title: 'Learning\nStreak',
          prize: '₹200',
          icon: Icons.local_fire_department_rounded,
          accentColor: AppColors.learnLearningStreakPopularAccentOrange,
          bgColor: AppColors.learnLearningStreakPopularBackgroundDarkOrange,
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Learn Something New',
          timeRemaining: 'Ends in 1d 20h',
          prize: '₹300',
          icon: Icons.school_rounded,
          iconColor: AppColors.learnCategoryPrimaryLightGreen,
          iconBgColor: AppColors.learnLearnSomethingNewOngoingIconBackgroundDarkGreen,
        ),
        OngoingChallengeItem(
          title: 'Daily Learning Streak',
          timeRemaining: 'Ends in 1d 23h',
          prize: '₹200',
          icon: Icons.whatshot_rounded,
          iconColor: AppColors.learnLearningStreakPopularAccentOrange,
          iconBgColor: AppColors.learnDailyLearningStreakOngoingIconBackgroundDarkOrange,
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
      primaryColor: AppColors.learnLearningStreakPopularAccentOrange,
      secondaryColor: AppColors.dailyCategorySecondaryOrange,
      badgeBgColor: AppColors.dailyCategoryBadgeBackgroundOrange,
      categoryIcon: Icons.local_fire_department_rounded,
      heroType: CategoryHeroType.daily,
      popularChallenges: [
        PopularChallengeItem(
          title: 'Daily Check-in',
          prize: '₹50',
          icon: Icons.calendar_today_rounded,
          accentColor: AppColors.learnLearningStreakPopularAccentOrange,
          bgColor: AppColors.dailyDailyCheckInPopularBackgroundDarkOrange,
        ),
        PopularChallengeItem(
          title: 'Daily Quiz',
          prize: '₹100',
          icon: Icons.help_outline_rounded,
          accentColor: AppColors.dailyCategorySecondaryOrange,
          bgColor: AppColors.dailyDailyQuizPopularBackgroundDarkOrange,
        ),
        PopularChallengeItem(
          title: 'Daily Task\nComplete',
          prize: '₹80',
          icon: Icons.task_alt_rounded,
          accentColor: AppColors.dailyDailyTaskPopularAccentLightGold,
          bgColor: AppColors.dailyDailyTaskPopularBackgroundDarkGold,
        ),
      ],
      ongoingChallenges: [
        OngoingChallengeItem(
          title: 'Daily Streak',
          timeRemaining: 'Ends in 5h 20m',
          prize: '₹50',
          icon: Icons.event_available_rounded,
          iconColor: AppColors.learnLearningStreakPopularAccentOrange,
          iconBgColor: AppColors.dailyDailyStreakOngoingIconBackgroundDarkOrange,
        ),
        OngoingChallengeItem(
          title: 'Today\'s Mini Challenge',
          timeRemaining: 'Ends in 5h 15m',
          prize: '₹60',
          icon: Icons.bolt_rounded,
          iconColor: AppColors.dailyDailyTaskPopularAccentLightGold,
          iconBgColor: AppColors.dailyTodayOngoingIconBackgroundDarkOrange,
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
