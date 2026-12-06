import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../../Api_services/challenge_service.dart';
import '../../../Models/challenge_models.dart';
import '../widgets/user_header_widget.dart';

class MonthlyChallengeScreen extends StatefulWidget {
  final String? initialChallengeId;

  const MonthlyChallengeScreen({super.key, this.initialChallengeId});

  @override
  State<MonthlyChallengeScreen> createState() => _MonthlyChallengeScreenState();
}

class _MonthlyChallengeScreenState extends State<MonthlyChallengeScreen> {
  final ChallengeService _challengeService = ChallengeService();

  bool _isLoading = true;
  bool _isActionLoading = false;
  String? _errorMessage;

  List<ChallengeTemplateModel> _monthlyChallenges = [];
  int _selectedChallengeIndex = 0;

  MonthlyProgressResult? _progressResult;
  List<LeaderboardEntryModel> _participants = [];
  UserRankModel? _myRank;
  ChallengeWinnerResult? _winner;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  ChallengeTemplateModel? get _currentChallenge {
    if (_monthlyChallenges.isEmpty) return null;
    if (_selectedChallengeIndex >= _monthlyChallenges.length)
      return _monthlyChallenges[0];
    return _monthlyChallenges[_selectedChallengeIndex];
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
      // Filter monthly challenges (durationUnit == 'monthly' or duration >= 30)
      final monthly = all
          .where(
            (c) =>
                c.durationUnit == 'monthly' ||
                c.duration >= 30 ||
                c.category == 'monthly',
          )
          .toList();

      setState(() {
        _monthlyChallenges = monthly.isNotEmpty ? monthly : all;
        if (widget.initialChallengeId != null) {
          final idx = _monthlyChallenges.indexWhere(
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
        _errorMessage = overviewRes.error ?? 'Failed to load monthly challenge';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadChallengeProgress(
    String challengeId, {
    bool forceRefresh = false,
  }) async {
    final progRes = await _challengeService.getMonthlyProgress(
      challengeId,
      forceRefresh: forceRefresh,
    );
    final lbRes = await _challengeService.getLeaderboard(
      challengeId,
      limit: 20,
      forceRefresh: forceRefresh,
    );
    final rankRes = await _challengeService.getMyRank(
      challengeId,
      forceRefresh: forceRefresh,
    );
    final winnerRes = await _challengeService.getWinner(
      challengeId,
      type: 'monthly',
      forceRefresh: forceRefresh,
    );

    if (!mounted) return;

    setState(() {
      _progressResult = progRes.data ?? MonthlyProgressResult();
      _participants = lbRes.data ?? [];
      _myRank = rankRes.data;
      _winner = winnerRes.data;
      _isLoading = false;
    });
  }

  Future<void> _handleCompleteDay() async {
    if (_currentChallenge == null || _isActionLoading) return;

    setState(() => _isActionLoading = true);

    final res = await _challengeService.completeMonthlyDay(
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
                : 'Monthly day completed successfully! 🌟',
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

    final res = await _challengeService.finalizeMonthly(_currentChallenge!.id);

    if (!mounted) return;
    setState(() => _isActionLoading = false);

    if (res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Monthly Champion Challenge finalized! Huge rewards claimed! 👑',
          ),
          backgroundColor: AppColors.challengeDetailBackgroundGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadChallengeProgress(_currentChallenge!.id);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.error ?? 'Failed to finalize monthly challenge'),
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
          content: Text('Joined Monthly Challenge! 👑'),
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
      backgroundColor: AppColors.monthlyChallengeBackgroundDeepBlack,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.challengeCategoriesIconLightGold,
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
              color: AppColors.monthlyChallengeIconGold,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.monthlyChallengeIconGold),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadInitialData,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.challengeTextOrange,
              ),
              child: const Text('Retry', style: TextStyle(color: Colors.black)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final c = _currentChallenge;
    final prog = _progressResult ?? MonthlyProgressResult();

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              if (c != null)
                await _loadChallengeProgress(c.id, forceRefresh: true);
            },
            color: AppColors.challengeCategoriesIconLightGold,
            backgroundColor: AppColors.monthlyChallengeBackgroundDarkGold,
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

                  // 30 Days Grid Tracker
                  _build30DaysGridTracker(prog),

                  const SizedBox(height: 22),
                  _buildChooseChallengeHeader(),
                  const SizedBox(height: 12),
                  _buildChallengeCards(),
                  const SizedBox(height: 18),
                  _buildStatsRow(prog),
                  const SizedBox(height: 22),

                  // Winner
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

        // Bottom action button
        _buildBottomButton(prog),
      ],
    );
  }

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
            'Monthly Challenge',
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

  Widget _buildHeroBanner(ChallengeTemplateModel? c) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.challengeGradientDarkOrange, AppColors.challengeGradientMutedOrange],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.challengeBorderOrange, width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.challengeAccentMutedOrange,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.challengeTextOrange, width: 1),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '30',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'DAYS',
                  style: TextStyle(
                    color: AppColors.challengeTextOrange,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c?.title ?? 'Monthly Champion Challenge',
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
                      : 'Take on the 30-day challenge and become the Monthly Champion!',
                  style: const TextStyle(
                    color: AppColors.challengeTextOrange,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          const Icon(
            Icons.workspace_premium_rounded,
            color: AppColors.challengeCategoriesIconLightGold,
            size: 52,
          ),
        ],
      ),
    );
  }

  // ─── 30 DAYS GRID TRACKER ────────────────────────────────────
  Widget _build30DaysGridTracker(MonthlyProgressResult prog) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.monthlyChallengeAccentDeepBlackShade3,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.monthlyChallengeBorderDarkOrange),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '30-Day Calendar Tracker',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Day ${prog.currentDay} of 30',
                style: const TextStyle(
                  color: AppColors.challengeCategoriesIconLightGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 30,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 6,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.1,
            ),
            itemBuilder: (ctx, index) {
              final dayNum = index + 1;
              final isCurrent = dayNum == prog.currentDay;
              final isPast = dayNum < prog.currentDay;
              final isCompleted = index < prog.completedDays;

              Color bg = AppColors.monthlyChallengeBackgroundDarkGold;
              Color border = AppColors.monthlyChallengeBorderDarkOrange;
              Color text = AppColors.monthlyChallengeIconGold;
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
                bg = AppColors.challengeCategoriesIconLightGold.withValues(alpha: 0.25);
                border = AppColors.challengeCategoriesIconLightGold;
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

              return Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: border, width: isCurrent ? 1.5 : 1),
                ),
                child: Center(child: icon),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildChooseChallengeHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        'Monthly Challenges',
        style: TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildChallengeCards() {
    return SizedBox(
      height: 165,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _monthlyChallenges.length,
        itemBuilder: (context, index) {
          final c = _monthlyChallenges[index];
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
                    ? AppColors.challengeGradientDarkOrange
                    : AppColors.monthlyChallengeAccentDeepBlackShade2,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? AppColors.challengeTextOrange
                      : AppColors.monthlyChallengeBorderDarkOrange,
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
                          ? AppColors.challengeGradientMutedOrange
                          : AppColors.monthlyChallengeBackgroundDarkGold,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.workspace_premium_rounded,
                      color: AppColors.challengeTextOrange,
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
                      color: AppColors.monthlyChallengeIconGold,
                      fontSize: 10,
                      height: 1.3,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        color: AppColors.challengeCategoriesIconLightGold,
                        size: 12,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${c.totalRoxReward}',
                        style: const TextStyle(
                          color: AppColors.challengeCategoriesIconLightGold,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.bolt_rounded,
                        color: AppColors.challengeTextOrange,
                        size: 12,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${c.totalXpReward}',
                        style: const TextStyle(
                          color: AppColors.challengeTextOrange,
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

  Widget _buildStatsRow(MonthlyProgressResult prog) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.monthlyChallengeAccentDeepBlackShade3,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.monthlyChallengeBorderDarkOrange, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildStatItem(
            Icons.calendar_today_rounded,
            '${prog.completedDays}/30',
            'Days Done',
            AppColors.challengeTextOrange,
          ),
          _buildStatDivider(),
          _buildStatItem(
            Icons.pending_actions_rounded,
            '${prog.pendingDays}',
            'Pending',
            AppColors.challengeTextOrange,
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
            '👑',
            'Monthly\nReward',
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
            color: AppColors.monthlyChallengeTextOrange,
            fontSize: 9,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _buildStatDivider() {
    return Container(width: 1, height: 32, color: AppColors.monthlyChallengeBorderDarkOrange);
  }

  Widget _buildWinnerSection(WinnerDataModel winner) {
    final initial =
        (winner.fullName.isNotEmpty
                ? winner.fullName[0]
                : (winner.username.isNotEmpty ? winner.username[0] : 'C'))
            .toUpperCase();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.monthlyChallengeAccentDarkOrange,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.challengeCategoriesIconLightGold.withValues(alpha: 0.5),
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
                  'Monthly Champion 👑',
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
                    color: AppColors.monthlyChallengeIconGold,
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
                    color: AppColors.challengeTextOrange,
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
                  'No participants on monthly leaderboard yet.',
                  style: TextStyle(
                    color: AppColors.monthlyChallengeIconGold,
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

  Widget _buildParticipantRow(LeaderboardEntryModel p) {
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
            ? AppColors.challengeGradientDarkOrange.withValues(alpha: 0.6)
            : AppColors.monthlyChallengeAccentDeepBlackShade2,
        borderRadius: BorderRadius.circular(10),
        border: p.isYou
            ? Border.all(color: AppColors.challengeTextOrange, width: 1)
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
                    ? AppColors.challengeTextOrange
                    : AppColors.monthlyChallengeIconGold,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 4),
          CircleAvatar(
            radius: 14,
            backgroundColor: p.isYou
                ? AppColors.challengeTextOrange
                : AppColors.monthlyChallengeBorderDarkOrange,
            backgroundImage:
                (p.profilePicture != null && p.profilePicture!.isNotEmpty)
                ? NetworkImage(p.profilePicture!)
                : null,
            child: (p.profilePicture == null || p.profilePicture!.isEmpty)
                ? Text(
                    initial,
                    style: TextStyle(
                      color: p.isYou ? Colors.black : Colors.white,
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
                color: p.isYou ? Colors.white : AppColors.monthlyChallengeTextLightGray,
                fontSize: 12,
                fontWeight: p.isYou ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            '${p.completedTaskCount}/30 days',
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

  Widget _buildBottomButton(MonthlyProgressResult prog) {
    final c = _currentChallenge;
    final isJoined = c?.isJoined ?? false;
    final isEligible = prog.eligibleForCompletion;

    return Container(
      color: AppColors.monthlyChallengeAccentDeepBlackShade1,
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
                : AppColors.monthlyChallengeAccentGold,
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
                      ? 'Join Monthly Challenge'
                      : isEligible
                      ? 'Finalize & Claim Monthly Reward 👑'
                      : 'Complete Today\'s Day (${prog.currentDay}/30)',
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      ),
    );
  }
}
