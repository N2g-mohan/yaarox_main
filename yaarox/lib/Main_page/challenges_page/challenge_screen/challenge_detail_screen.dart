import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../../../Api_services/challenge_service.dart';
import '../../../../Models/challenge_models.dart';
import '../../service_page/edit_profile_page.dart';
import '../../post_screen/post_reel_upload.dart';
import '../widgets/user_header_widget.dart';
import '../widgets/challenge_leaderboard_widget.dart';

class ChallengeDetailScreen extends StatefulWidget {
  final String challengeId;
  final String? initialTitle;

  const ChallengeDetailScreen({
    super.key,
    required this.challengeId,
    this.initialTitle,
  });

  @override
  State<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<ChallengeDetailScreen> {
  final ChallengeService _challengeService = ChallengeService();

  bool _isLoading = true;
  bool _isJoining = false;
  String? _errorMessage;

  ChallengeTemplateModel? _challenge;
  UserParticipationModel? _participation;
  List<ChallengeTaskModel> _tasks = [];
  final Map<String, bool> _verifyingTasks = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final detailsRes = await _challengeService.getChallengeDetails(
      widget.challengeId,
    );
    final tasksRes = await _challengeService.getChallengeTasks(
      widget.challengeId,
    );

    if (!mounted) return;

    if (detailsRes.success && detailsRes.data != null) {
      setState(() {
        _challenge = detailsRes.data!.challenge;
        _participation = detailsRes.data!.participation;
        _tasks = tasksRes.data ?? [];
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage = detailsRes.error ?? 'Failed to load challenge details';
        _isLoading = false;
      });
    }
  }

  Future<void> _handleJoin() async {
    if (_isJoining || _challenge == null) return;

    setState(() => _isJoining = true);

    final res = await _challengeService.joinChallenge(widget.challengeId);

    if (!mounted) return;
    setState(() => _isJoining = false);

    if (res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.data?['alreadyJoined'] == true
                ? 'Already participating in this challenge!'
                : 'Challenge joined successfully! 🎉',
          ),
          backgroundColor: AppColors.challengeCategoryDetailBackgroundDarkCharcoal,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.error ?? 'Failed to join challenge'),
          backgroundColor: AppColors.loginTextRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleVerify(ChallengeTaskModel task) async {
    if (_verifyingTasks[task.taskId] == true) return;

    setState(() => _verifyingTasks[task.taskId] = true);

    final res = await _challengeService.verifyTask(task.taskId);

    if (!mounted) return;
    setState(() => _verifyingTasks[task.taskId] = false);

    if (res.success && res.data != null) {
      final data = res.data!;
      if (data.taskCompleted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Task completed! +${data.roxEarned} ROX, +${data.xpEarned} XP ⚡',
            ),
            backgroundColor: AppColors.challengeDetailBackgroundGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (data.verified) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Progress verified: ${data.currentProgress}/${data.targetProgress} 🎯',
            ),
            backgroundColor: AppColors.challengeCategoryDetailBackgroundDarkCharcoal,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              data.message.isNotEmpty
                  ? data.message
                  : 'Task requirements not yet satisfied. Complete the action and retry!',
            ),
            backgroundColor: AppColors.challengeDetailBackgroundOrange,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.error ?? 'Verification failed'),
          backgroundColor: AppColors.loginTextRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleTaskAction(ChallengeTaskModel task) {
    switch (task.type) {
      case 'PROFILE_NAME':
      case 'PROFILE_BIO':
      case 'PROFILE_PHOTO':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const EditProfilePage(userProfile: {}),
          ),
        ).then((_) => _loadData());
        break;

      case 'CREATE_POST':
      case 'CREATE_REEL':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PostPage()),
        ).then((_) => _loadData());
        break;

      case 'DAILY_CHECKIN':
        _performDailyCheckin();
        break;

      case 'QUIZ_COMPLETE':
      case 'QUIZ_SCORE':
        _startQuizDialog();
        break;

      case 'LIKE_CONTENT':
      case 'COMMENT_CONTENT':
      case 'SAVE_CONTENT':
      case 'SHARE_CONTENT':
      case 'FOLLOW_USERS':
      case 'GAIN_FOLLOWERS':
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Perform "${task.title}" in Yaarox, then click Verify!',
            ),
            backgroundColor: AppColors.challengeCategoryDetailBackgroundDarkCharcoal,
            behavior: SnackBarBehavior.floating,
          ),
        );
        break;
    }
  }

  Future<void> _performDailyCheckin() async {
    final res = await _challengeService.dailyCheckin();
    if (!mounted) return;
    if (res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Daily check-in successful! 📅'),
          backgroundColor: AppColors.challengeDetailBackgroundGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.error ?? 'Check-in failed'),
          backgroundColor: AppColors.loginTextRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _startQuizDialog() async {
    final res = await _challengeService.startQuiz(widget.challengeId);
    if (!mounted) return;

    if (!res.success || res.data == null || res.data!.questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.error ?? 'No quiz questions available for this challenge.',
          ),
          backgroundColor: AppColors.loginTextRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final quiz = res.data!;

    // Show quiz bottom sheet dialog
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.homeLuxuryCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return _QuizRunnerSheet(
          quiz: quiz,
          onSubmit: (submittedAnswers) async {
            Navigator.pop(ctx);
            final submitRes = await _challengeService.submitQuiz(
              widget.challengeId,
              submittedAnswers,
            );
            if (!mounted) return;
            if (submitRes.success && submitRes.data != null) {
              final s = submitRes.data!;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Quiz submitted! Score: ${s.score}/${s.totalQuestions} ${s.passed ? "Passed! 🎉" : "Keep trying!"}',
                  ),
                  backgroundColor: s.passed
                      ? AppColors.challengeDetailBackgroundGreen
                      : AppColors.challengeDetailBackgroundOrange,
                  behavior: SnackBarBehavior.floating,
                ),
              );
              _loadData();
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeLuxuryBackground,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.homeLuxuryPurple,
                ),
              )
            : _errorMessage != null
            ? _buildErrorView()
            : _buildContent(),
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AppColors.loginTextRed,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'An error occurred',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.homeLuxuryTextSecondary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadData,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.homeLuxuryPurple,
              ),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final c = _challenge!;
    final p = _participation;
    final isJoined = p?.isJoined ?? false;
    final isCompleted = p?.isCompleted ?? false;

    return Column(
      children: [
        // App bar
        _buildAppBar(c),

        // Scrollable content
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadData,
            color: AppColors.homeLuxuryPurple,
            backgroundColor: AppColors.homeLuxuryCard,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Hero Challenge Header Card
                  _buildChallengeHeaderCard(c, p),

                  const SizedBox(height: 16),

                  // Leaderboard & Winner Action Bar
                  _buildQuickActionRow(c),

                  const SizedBox(height: 20),

                  // Tasks Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Challenge Tasks',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isJoined)
                        Text(
                          '${p?.completedTaskCount ?? 0}/${_tasks.length} Completed',
                          style: const TextStyle(
                            color: AppColors.homeLuxuryPurpleLight,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  if (_tasks.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.homeLuxuryCard,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Text(
                          'No active tasks found for this challenge.',
                          style: TextStyle(
                            color: AppColors.homeLuxuryTextSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  else
                    ..._tasks.map((task) => _buildTaskCard(task, isJoined)),

                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ),

        // Bottom Join / Action Button
        if (!isJoined)
          _buildBottomJoinButton()
        else if (isCompleted)
          _buildCompletedBanner(),
      ],
    );
  }

  Widget _buildAppBar(ChallengeTemplateModel c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.homeLuxuryCard,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.homeLuxuryCardLight),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
          Text(
            c.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const UserProfileHeaderAvatar(size: 34),
        ],
      ),
    );
  }

  Widget _buildChallengeHeaderCard(
    ChallengeTemplateModel c,
    UserParticipationModel? p,
  ) {
    final isJoined = p?.isJoined ?? false;
    final progress = p?.progressPercentage ?? 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.homeLuxuryCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.homeLuxuryCardLight, width: 1.2),
        gradient: LinearGradient(
          colors: [
            AppColors.homeLuxuryPurple.withValues(alpha: 0.15),
            AppColors.homeLuxuryCard,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category & Status Chips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.homeLuxuryPurple.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.homeLuxuryPurple.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  c.category.replaceAll('_', ' ').toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.homeLuxuryPurpleLight,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              _buildDifficultyBadge(c.difficulty),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            c.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),

          if (c.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              c.description,
              style: const TextStyle(
                color: AppColors.homeLuxuryTextSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Rewards Banner & Duration
          Row(
            children: [
              // Total ROX
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.homeLuxuryGold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.homeLuxuryGold.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.stars_rounded,
                      color: AppColors.homeLuxuryGold,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${c.totalRoxReward} ROX',
                      style: const TextStyle(
                        color: AppColors.homeLuxuryGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Total XP
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.homeLuxuryPurple.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.homeLuxuryPurple.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      color: AppColors.homeLuxuryPurpleLight,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${c.totalXpReward} XP',
                      style: const TextStyle(
                        color: AppColors.homeLuxuryPurpleLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Duration
              Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    color: AppColors.homeLuxuryTextSecondary,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${c.duration} ${c.durationUnit}',
                    style: const TextStyle(
                      color: AppColors.homeLuxuryTextSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Progress bar if joined
          if (isJoined) ...[
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Your Progress',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${(progress * 100).toInt()}%',
                      style: const TextStyle(
                        color: AppColors.homeLuxuryGreen,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: AppColors.homeLuxuryCardLight,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.homeLuxuryGreen,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDifficultyBadge(String difficulty) {
    Color c = AppColors.homeLuxuryGreen;
    if (difficulty == 'medium') c = AppColors.homeLuxuryGold;
    if (difficulty == 'hard' || difficulty == 'expert')
      c = AppColors.homeLuxuryPink;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Text(
        difficulty.toUpperCase(),
        style: TextStyle(color: c, fontSize: 9.5, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _buildQuickActionRow(ChallengeTemplateModel c) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: AppColors.homeLuxuryCard,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (_) =>
                    ChallengeLeaderboardSheet(challengeId: widget.challengeId),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.homeLuxuryCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.homeLuxuryCardLight),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.leaderboard_rounded,
                    color: AppColors.homeLuxuryCyan,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Leaderboard',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: AppColors.homeLuxuryCard,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (_) =>
                    ChallengeWinnerSheet(challengeId: widget.challengeId),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.homeLuxuryCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.homeLuxuryCardLight),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.emoji_events_rounded,
                    color: AppColors.homeLuxuryGold,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Winners',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTaskCard(ChallengeTaskModel task, bool isJoined) {
    final p = task.userProgress;
    final isCompleted = p.isCompleted;
    final isVerifying = _verifyingTasks[task.taskId] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.homeLuxuryCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCompleted
              ? AppColors.homeLuxuryGreen.withValues(alpha: 0.4)
              : AppColors.homeLuxuryCardLight,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Order / Check icon
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isCompleted
                      ? AppColors.homeLuxuryGreen.withValues(alpha: 0.2)
                      : AppColors.homeLuxuryCardLight,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: isCompleted
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.homeLuxuryGreen,
                          size: 18,
                        )
                      : Text(
                          '${task.order > 0 ? task.order : 1}',
                          style: const TextStyle(
                            color: AppColors.homeLuxuryPurpleLight,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),

              const SizedBox(width: 12),

              // Title & Description
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        decoration: isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (task.description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        task.description,
                        style: const TextStyle(
                          color: AppColors.homeLuxuryTextSecondary,
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Task Rewards
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (task.roxReward > 0)
                    Text(
                      '+${task.roxReward} ROX',
                      style: const TextStyle(
                        color: AppColors.homeLuxuryGold,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (task.xpReward > 0)
                    Text(
                      '+${task.xpReward} XP',
                      style: const TextStyle(
                        color: AppColors.homeLuxuryPurpleLight,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ],
          ),

          // Progress indicator & Actions if joined
          if (isJoined) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Progress: ${p.current}/${p.target} ${task.unit}',
                            style: const TextStyle(
                              color: AppColors.homeLuxuryTextSecondary,
                              fontSize: 10.5,
                            ),
                          ),
                          if (isCompleted)
                            const Text(
                              'Completed ✓',
                              style: TextStyle(
                                color: AppColors.homeLuxuryGreen,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (p.current / p.target).clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor: AppColors.homeLuxuryCardLight,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            isCompleted
                                ? AppColors.homeLuxuryGreen
                                : AppColors.homeLuxuryPurple,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (!isCompleted) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // Action button
                  OutlinedButton(
                    onPressed: () => _handleTaskAction(task),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.homeLuxuryPurpleLight,
                      side: const BorderSide(color: AppColors.homeLuxuryPurple),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Do Action',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Verify button
                  ElevatedButton(
                    onPressed: isVerifying ? null : () => _handleVerify(task),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.homeLuxuryPurple,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: isVerifying
                        ? const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Verify',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildBottomJoinButton() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: const BoxDecoration(
        color: AppColors.homeLuxuryBackgroundAlt,
        border: Border(top: BorderSide(color: AppColors.homeLuxuryCardLight)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: _isJoining ? null : _handleJoin,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.homeLuxuryPurple,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: _isJoining
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text(
                  'Join Challenge',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildCompletedBanner() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: const BoxDecoration(
        color: AppColors.homeLuxuryBackgroundAlt,
        border: Border(top: BorderSide(color: AppColors.homeLuxuryCardLight)),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.homeLuxuryGreen.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.homeLuxuryGreen.withValues(alpha: 0.4),
          ),
        ),
        child: const Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: AppColors.homeLuxuryGreen,
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Challenge Completed! Great Job! 🎉',
                style: TextStyle(
                  color: AppColors.homeLuxuryGreen,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Quiz Runner Bottom Sheet
/// ---------------------------------------------------------------------------

class _QuizRunnerSheet extends StatefulWidget {
  final QuizStartResult quiz;
  final Function(List<Map<String, dynamic>> answers) onSubmit;

  const _QuizRunnerSheet({required this.quiz, required this.onSubmit});

  @override
  State<_QuizRunnerSheet> createState() => _QuizRunnerSheetState();
}

class _QuizRunnerSheetState extends State<_QuizRunnerSheet> {
  final Map<String, String> _selectedAnswers = {};

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Challenge Quiz',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white60),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: widget.quiz.questions.length,
              itemBuilder: (ctx, i) {
                final q = widget.quiz.questions[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.homeLuxuryCardLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Q${i + 1}. ${q.question}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...q.options.map((opt) {
                        final isSelected =
                            _selectedAnswers[q.questionId] == opt;
                        return GestureDetector(
                          onTap: () => setState(
                            () => _selectedAnswers[q.questionId] = opt,
                          ),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.homeLuxuryPurple
                                  : AppColors.homeLuxuryCard,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.homeLuxuryPurpleLight
                                    : AppColors.challengeDetailAccentDarkBlue,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.radio_button_off_rounded,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.homeLuxuryTextSecondary,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    opt,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.challengeDetailAccentLightBlue,
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                final list = widget.quiz.questions
                    .map(
                      (q) => {
                        'questionId': q.questionId,
                        'answer': _selectedAnswers[q.questionId] ?? '',
                      },
                    )
                    .toList();
                widget.onSubmit(list);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.homeLuxuryPurple,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Submit Quiz',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
