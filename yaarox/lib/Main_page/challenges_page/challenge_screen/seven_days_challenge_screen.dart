import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../../Api_services/challenge_service.dart';
import '../../../Models/challenge_models.dart';
import '../widgets/user_header_widget.dart';

class SevenDaysChallengeScreen extends StatefulWidget {
  final String? initialChallengeId;

  const SevenDaysChallengeScreen({super.key, this.initialChallengeId});

  @override
  State<SevenDaysChallengeScreen> createState() =>
      _SevenDaysChallengeScreenState();
}

class _SevenDaysChallengeScreenState extends State<SevenDaysChallengeScreen> {
  final ChallengeService _challengeService = ChallengeService();

  bool _isLoading = true;
  bool _isActionLoading = false;
  String? _errorMessage;

  List<ChallengeTemplateModel> _sevenDayChallenges = [];
  int _selectedChallengeIndex = 0;

  SevenDayProgressResult? _progressResult;
  List<SevenDayLeaderboardEntry> _participants = [];
  SevenDayLeaderboardEntry? _myRank;
  ChallengeWinnerResult? _winner;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  ChallengeTemplateModel? get _currentChallenge {
    if (_sevenDayChallenges.isEmpty) return null;
    if (_selectedChallengeIndex >= _sevenDayChallenges.length)
      return _sevenDayChallenges[0];
    return _sevenDayChallenges[_selectedChallengeIndex];
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final overviewRes = await _challengeService.getOverview();

    if (!mounted) return;

    if (overviewRes.success && overviewRes.data != null) {
      final all = overviewRes.data!.challenges;
      // Filter 7-day challenges
      final sevenDays = all
          .where(
            (c) =>
                (c.durationUnit == 'days' && c.duration == 7) ||
                c.category == '7_days' ||
                c.taskMode == 'daily',
          )
          .toList();

      setState(() {
        _sevenDayChallenges = sevenDays.isNotEmpty ? sevenDays : all;
        if (widget.initialChallengeId != null) {
          final idx = _sevenDayChallenges.indexWhere(
            (c) => c.id == widget.initialChallengeId,
          );
          if (idx != -1) _selectedChallengeIndex = idx;
        }
      });

      if (_currentChallenge != null) {
        await _loadChallengeProgress(_currentChallenge!.id);
      } else {
        setState(() => _isLoading = false);
      }
    } else {
      setState(() {
        _errorMessage = overviewRes.error ?? 'Failed to load 7-day challenge';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadChallengeProgress(
    String challengeId, {
    bool forceRefresh = false,
  }) async {
    final progRes = await _challengeService.getSevenDayProgress(
      challengeId,
      forceRefresh: forceRefresh,
    );
    final lbRes = await _challengeService.getSevenDayLeaderboard(
      challengeId,
      limit: 20,
      forceRefresh: forceRefresh,
    );
    final rankRes = await _challengeService.getMySevenDayRank(
      challengeId,
      forceRefresh: forceRefresh,
    );
    final winnerRes = await _challengeService.getSevenDayWinner(
      challengeId,
      forceRefresh: forceRefresh,
    );

    if (!mounted) return;

    setState(() {
      _progressResult = progRes.data ?? SevenDayProgressResult();
      _participants = lbRes.data ?? [];
      _myRank = rankRes.data;
      _winner = winnerRes.data;
      _isLoading = false;
    });
  }

  Future<void> _handleCompleteDay() async {
    if (_currentChallenge == null || _isActionLoading) return;

    setState(() => _isActionLoading = true);

    final res = await _challengeService.completeSevenDayCurrent(
      _currentChallenge!.id,
    );

    if (!mounted) return;
    setState(() => _isActionLoading = false);

    if (res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.data?['alreadyCompleted'] == true
                ? 'Today is already completed!'
                : 'Great job! Day completed successfully! 🎉',
          ),
          backgroundColor: AppColors.challengeDetailBackgroundGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadChallengeProgress(_currentChallenge!.id);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.error ?? 'Failed to complete day'),
          backgroundColor: AppColors.loginTextRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleFinalize() async {
    if (_currentChallenge == null || _isActionLoading) return;

    setState(() => _isActionLoading = true);

    final res = await _challengeService.finalizeSevenDay(_currentChallenge!.id);

    if (!mounted) return;
    setState(() => _isActionLoading = false);

    if (res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Congratulations! 7-Day Challenge finalized and rewards issued! 🏆',
          ),
          backgroundColor: AppColors.challengeDetailBackgroundGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadChallengeProgress(_currentChallenge!.id);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.error ?? 'Failed to finalize challenge'),
          backgroundColor: AppColors.loginTextRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleJoin() async {
    if (_currentChallenge == null || _isActionLoading) return;

    setState(() => _isActionLoading = true);

    final res = await _challengeService.joinChallenge(_currentChallenge!.id);

    if (!mounted) return;
    setState(() => _isActionLoading = false);

    if (res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Joined 7-Day Challenge! Let\'s go! 🚀'),
          backgroundColor: AppColors.challengeCategoryDetailBackgroundDarkCharcoal,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadChallengeProgress(_currentChallenge!.id);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sevenDayChallengeBackgroundDeepBlack,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.sevenDayChallengeBackgroundIndigo,
                ),
              )
            : _errorMessage != null
            ? _buildError()
            : _buildContent(),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              color: AppColors.challengeCategoryDetailTextBlueShade2,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.challengeCategoryDetailTextBlueShade2),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadInitialData,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.sevenDayChallengeBackgroundIndigo,
              ),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final c = _currentChallenge;
    final prog = _progressResult ?? SevenDayProgressResult();

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              if (c != null)
                await _loadChallengeProgress(c.id, forceRefresh: true);
            },
            color: AppColors.sevenDayChallengeBackgroundIndigo,
            backgroundColor: AppColors.sevenDayChallengeBackgroundDarkBlue,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAppBar(context),
                  const SizedBox(height: 16),
                  _buildHeroBanner(c),
                  const SizedBox(height: 20),

                  // 7-Day Day progression visual
                  _build7DayTracker(prog),

                  const SizedBox(height: 22),
                  _buildChooseChallengeHeader(),
                  const SizedBox(height: 12),
                  _buildChallengeCards(),
                  const SizedBox(height: 18),
                  _buildStatsRow(prog),
                  const SizedBox(height: 22),

                  // Official Winner if available
                  if (_winner != null &&
                      _winner!.hasWinner &&
                      _winner!.winner != null) ...[
                    _buildWinnerSection(_winner!.winner!),
                    const SizedBox(height: 22),
                  ],

                  _buildParticipantsSection(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),

        // Action Button
        _buildBottomButton(prog),
      ],
    );
  }

  // ─── APP BAR ────────────────────────────────────────────────
  Widget _buildAppBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
          const Text(
            '7 Days Challenge',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Row(
            children: [
              LiveTokenChipWidget(showStoreSubtitle: false),
              SizedBox(width: 10),
              UserProfileHeaderAvatar(size: 32),
            ],
          ),
        ],
      ),
    );
  }

  // ─── HERO BANNER ─────────────────────────────────────────────
  Widget _buildHeroBanner(ChallengeTemplateModel? c) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.challengeGradientDarkIndigo, AppColors.challengeGradientMutedIndigo],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.challengeBorderMutedIndigo, width: 1.2),
      ),
      child: Row(
        children: [
          // Days Badge
          Container(
            width: 58,
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.challengeAccentMutedIndigo,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.sevenDayChallengeBackgroundIndigo, width: 1),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '7',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'DAYS',
                  style: TextStyle(
                    color: AppColors.challengeTextIndigo,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 14),

          // Title & Description
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c?.title ?? '7 Days Streak Challenge',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  c?.description.isNotEmpty == true
                      ? c!.description
                      : 'Complete the challenge for 7 consecutive days and earn ROX & XP!',
                  style: const TextStyle(
                    color: AppColors.challengeTextIndigo,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          // Trophy/Calendar Icon
          const Icon(
            Icons.calendar_month_rounded,
            color: AppColors.sevenDayChallengeBackgroundIndigo,
            size: 52,
          ),
        ],
      ),
    );
  }

  // ─── 7-DAY TRACKER ──────────────────────────────────────────
  Widget _build7DayTracker(SevenDayProgressResult prog) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.sevenDayChallengeAccentDeepCharcoal,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.sevenDayChallengeBorderDarkCharcoal),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '7-Day Progression',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Day ${prog.currentDay} of 7',
                style: const TextStyle(
                  color: AppColors.sevenDayChallengeTextIndigo,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (index) {
              final dayNum = index + 1;
              final isCurrent = dayNum == prog.currentDay;
              final isPast = dayNum < prog.currentDay;
              final isCompleted = index < prog.completedDays;

              Color bg = AppColors.sevenDayChallengeBackgroundDarkBlue;
              Color border = AppColors.sevenDayChallengeBorderDarkBlue;
              Color text = AppColors.challengeCategoryDetailTextBlueShade2;
              Widget icon = Text(
                '$dayNum',
                style: TextStyle(
                  color: text,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              );

              if (isCompleted) {
                bg = AppColors.homeLuxuryGreen.withValues(alpha: 0.2);
                border = AppColors.homeLuxuryGreen;
                icon = const Icon(
                  Icons.check_rounded,
                  color: AppColors.homeLuxuryGreen,
                  size: 16,
                );
              } else if (isCurrent) {
                bg = AppColors.sevenDayChallengeBackgroundIndigo.withValues(alpha: 0.25);
                border = AppColors.sevenDayChallengeBackgroundIndigo;
                text = Colors.white;
                icon = Text(
                  '$dayNum',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                );
              } else if (isPast) {
                bg = AppColors.homeLuxuryPink.withValues(alpha: 0.15);
                border = AppColors.homeLuxuryPink.withValues(alpha: 0.4);
                icon = const Icon(
                  Icons.close_rounded,
                  color: AppColors.homeLuxuryPink,
                  size: 14,
                );
              }

              return Column(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: bg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: border,
                        width: isCurrent ? 1.8 : 1,
                      ),
                    ),
                    child: Center(child: icon),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'D$dayNum',
                    style: TextStyle(color: text, fontSize: 9.5),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  // ─── CHOOSE CHALLENGE HEADER ────────────────────────────────
  Widget _buildChooseChallengeHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        'Available 7-Day Challenges',
        style: TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ─── CHALLENGE CARDS ─────────────────────────────────────────
  Widget _buildChallengeCards() {
    return SizedBox(
      height: 165,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _sevenDayChallenges.length,
        itemBuilder: (context, index) {
          final c = _sevenDayChallenges[index];
          final isSelected = _selectedChallengeIndex == index;

          return GestureDetector(
            onTap: () {
              setState(() => _selectedChallengeIndex = index);
              _loadChallengeProgress(c.id);
            },
            child: Container(
              width: 140,
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.challengeGradientDarkIndigo
                    : AppColors.sevenDayChallengeAccentDeepCharcoal,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? AppColors.sevenDayChallengeBackgroundIndigo
                      : AppColors.sevenDayChallengeBorderDarkCharcoal,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.challengeAccentMutedIndigo
                          : AppColors.sevenDayChallengeBackgroundDarkBlue,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: AppColors.challengeTextIndigo,
                      size: 18,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    c.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.sevenDayChallengeTextBlueShade2,
                      fontSize: 10,
                      height: 1.3,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        color: AppColors.homeLuxuryGold,
                        size: 12,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${c.totalRoxReward}',
                        style: const TextStyle(
                          color: AppColors.homeLuxuryGold,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.bolt_rounded,
                        color: AppColors.sevenDayChallengeTextIndigo,
                        size: 12,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${c.totalXpReward}',
                        style: const TextStyle(
                          color: AppColors.sevenDayChallengeTextIndigo,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ─── STATS ROW ───────────────────────────────────────────────
  Widget _buildStatsRow(SevenDayProgressResult prog) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.sevenDayChallengeAccentDeepNavy,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.sevenDayChallengeBorderDarkCharcoal, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildStatItem(
            Icons.calendar_today_rounded,
            '${prog.completedDays}/7',
            'Days Done',
            AppColors.sevenDayChallengeTextIndigo,
          ),
          _buildStatDivider(),
          _buildStatItem(
            Icons.pending_actions_rounded,
            '${prog.pendingDays}',
            'Pending',
            AppColors.sevenDayChallengeTextIndigo,
          ),
          _buildStatDivider(),
          _buildStatItem(
            Icons.cancel_outlined,
            '${prog.missedDays}',
            'Missed',
            AppColors.homeLuxuryPink,
          ),
          _buildStatDivider(),
          _buildStatItem(
            Icons.card_giftcard_rounded,
            '🎁',
            'Final\nReward',
            AppColors.challengeCategoriesIconLightGold,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    IconData icon,
    String value,
    String label,
    Color color,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.sevenDayChallengeTextBlueShade1,
            fontSize: 9,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _buildStatDivider() {
    return Container(width: 1, height: 32, color: AppColors.sevenDayChallengeBorderDarkCharcoal);
  }

  // ─── WINNER SECTION ──────────────────────────────────────────
  Widget _buildWinnerSection(WinnerDataModel winner) {
    final initial =
        (winner.fullName.isNotEmpty
                ? winner.fullName[0]
                : (winner.username.isNotEmpty ? winner.username[0] : 'W'))
            .toUpperCase();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.techCodingCodeDebugPopularBackgroundDarkIndigo,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.challengeCategoriesIconLightGold.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.monthlyChallengeBackgroundDarkOrange,
            backgroundImage:
                (winner.profilePicture != null &&
                    winner.profilePicture!.isNotEmpty)
                ? NetworkImage(winner.profilePicture!)
                : null,
            child:
                (winner.profilePicture == null ||
                    winner.profilePicture!.isEmpty)
                ? Text(
                    initial,
                    style: const TextStyle(
                      color: AppColors.challengeCategoriesIconLightGold,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '7-Day Winner 🏆',
                  style: TextStyle(
                    color: AppColors.challengeCategoriesIconLightGold,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  winner.fullName.isNotEmpty
                      ? winner.fullName
                      : winner.username,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '@${winner.username}',
                  style: const TextStyle(
                    color: AppColors.challengeCategoryDetailTextBlueShade2,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (winner.roxReward > 0)
            Text(
              '+${winner.roxReward} ROX',
              style: const TextStyle(
                color: AppColors.challengeCategoriesIconLightGold,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      ),
    );
  }

  // ─── PARTICIPANTS SECTION ─────────────────────────────────────
  Widget _buildParticipantsSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Participants (${_participants.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_myRank != null)
                Text(
                  'Your Rank: #${_myRank!.rank}',
                  style: const TextStyle(
                    color: AppColors.sevenDayChallengeTextIndigo,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_participants.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(
                child: Text(
                  'No participants on leaderboard yet.',
                  style: TextStyle(
                    color: AppColors.challengeCategoryDetailTextBlueShade2,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            ..._participants.map((p) => _buildParticipantRow(p)),
        ],
      ),
    );
  }

  Widget _buildParticipantRow(SevenDayLeaderboardEntry p) {
    final initial =
        (p.fullName.isNotEmpty
                ? p.fullName[0]
                : (p.username.isNotEmpty ? p.username[0] : 'U'))
            .toUpperCase();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.isYou
            ? AppColors.challengeGradientDarkIndigo.withValues(alpha: 0.5)
            : AppColors.sevenDayChallengeAccentDeepCharcoal,
        borderRadius: BorderRadius.circular(10),
        border: p.isYou
            ? Border.all(color: AppColors.sevenDayChallengeBackgroundIndigo, width: 1)
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              '${p.rank}',
              style: TextStyle(
                color: p.isYou
                    ? AppColors.challengeTextIndigo
                    : AppColors.challengeCategoryDetailTextBlueShade2,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 4),
          CircleAvatar(
            radius: 14,
            backgroundColor: p.isYou
                ? AppColors.sevenDayChallengeAccentIndigo
                : AppColors.sevenDayChallengeBorderDarkBlue,
            backgroundImage:
                (p.profilePicture != null && p.profilePicture!.isNotEmpty)
                ? NetworkImage(p.profilePicture!)
                : null,
            child: (p.profilePicture == null || p.profilePicture!.isEmpty)
                ? Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              p.fullName.isNotEmpty ? p.fullName : p.username,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.isYou ? Colors.white : AppColors.challengeDetailAccentLightBlue,
                fontSize: 12,
                fontWeight: p.isYou ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            '${p.completedDays}/7 days',
            style: const TextStyle(
              color: AppColors.homeLuxuryGreen,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ─── BOTTOM BUTTON ───────────────────────────────────────────
  Widget _buildBottomButton(SevenDayProgressResult prog) {
    final c = _currentChallenge;
    final isJoined = c?.isJoined ?? false;
    final isEligible = prog.eligibleForCompletion;

    return Container(
      color: AppColors.sevenDayChallengeBackgroundDeepBlack,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: _isActionLoading
              ? null
              : !isJoined
              ? _handleJoin
              : isEligible
              ? _handleFinalize
              : _handleCompleteDay,
          style: ElevatedButton.styleFrom(
            backgroundColor: isEligible
                ? AppColors.homeLuxuryGreen
                : AppColors.sevenDayChallengeAccentIndigo,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: _isActionLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Text(
                  !isJoined
                      ? 'Join 7-Day Challenge'
                      : isEligible
                      ? 'Finalize & Claim Rewards 🏆'
                      : 'Complete Today\'s Day (${prog.currentDay}/7)',
                  style: TextStyle(
                    color: isEligible ? Colors.black : Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      ),
    );
  }
}
