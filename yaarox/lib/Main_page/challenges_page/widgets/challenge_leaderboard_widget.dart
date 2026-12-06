import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../../../Api_services/challenge_service.dart';
import '../../../../Models/challenge_models.dart';

/// ---------------------------------------------------------------------------
/// Challenge Leaderboard Bottom Sheet
/// ---------------------------------------------------------------------------

class ChallengeLeaderboardSheet extends StatefulWidget {
  final String challengeId;

  const ChallengeLeaderboardSheet({super.key, required this.challengeId});

  @override
  State<ChallengeLeaderboardSheet> createState() =>
      _ChallengeLeaderboardSheetState();
}

class _ChallengeLeaderboardSheetState extends State<ChallengeLeaderboardSheet> {
  final ChallengeService _challengeService = ChallengeService();
  bool _isLoading = true;
  String? _error;
  List<LeaderboardEntryModel> _leaderboard = [];
  UserRankModel? _myRank;

  @override
  void initState() {
    super.initState();
    _fetchLeaderboard();
  }

  Future<void> _fetchLeaderboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final lbRes = await _challengeService.getLeaderboard(
      widget.challengeId,
      limit: 20,
    );
    final rankRes = await _challengeService.getMyRank(widget.challengeId);

    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (lbRes.success) {
        _leaderboard = lbRes.data ?? [];
      } else {
        _error = lbRes.error ?? 'Failed to load leaderboard';
      }
      if (rankRes.success) {
        _myRank = rankRes.data;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.leaderboard_rounded,
                    color: AppColors.homeLuxuryCyan,
                    size: 22,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Challenge Leaderboard',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white60),
              ),
            ],
          ),

          // User Rank Card if available
          if (_myRank != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.homeLuxuryPurple.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.homeLuxuryPurple.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      color: AppColors.homeLuxuryPurple,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '#${_myRank!.rank}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your Rank',
                          style: TextStyle(
                            color: AppColors.homeLuxuryPurpleLight,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _myRank!.fullName.isNotEmpty
                              ? _myRank!.fullName
                              : _myRank!.username,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        color: AppColors.homeLuxuryGold,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_myRank!.roxEarned} ROX',
                        style: const TextStyle(
                          color: AppColors.homeLuxuryGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Leaderboard list
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.homeLuxuryPurple,
                    ),
                  )
                : _error != null
                ? Center(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.homeLuxuryTextSecondary,
                        fontSize: 13,
                      ),
                    ),
                  )
                : _leaderboard.isEmpty
                ? const Center(
                    child: Text(
                      'No participants on the leaderboard yet.',
                      style: TextStyle(
                        color: AppColors.homeLuxuryTextSecondary,
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _leaderboard.length,
                    itemBuilder: (ctx, i) {
                      final entry = _leaderboard[i];
                      return _buildRankRow(entry);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankRow(LeaderboardEntryModel entry) {
    Color rankColor = AppColors.homeLuxuryTextSecondary;
    Widget rankWidget = Text(
      '#${entry.rank}',
      style: TextStyle(
        color: rankColor,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );

    if (entry.rank == 1) {
      rankWidget = const Icon(
        Icons.emoji_events_rounded,
        color: AppColors.homeLuxuryGold,
        size: 20,
      );
    } else if (entry.rank == 2) {
      rankWidget = const Icon(
        Icons.emoji_events_rounded,
        color: AppColors.challengeLeaderboardIconPaleGray,
        size: 19,
      );
    } else if (entry.rank == 3) {
      rankWidget = const Icon(
        Icons.emoji_events_rounded,
        color: AppColors.challengeLeaderboardIconOrange,
        size: 18,
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: entry.isYou
            ? AppColors.homeLuxuryPurple.withValues(alpha: 0.1)
            : AppColors.homeLuxuryCardLight,
        borderRadius: BorderRadius.circular(12),
        border: entry.isYou
            ? Border.all(
                color: AppColors.homeLuxuryPurple.withValues(alpha: 0.4),
              )
            : null,
      ),
      child: Row(
        children: [
          SizedBox(width: 28, child: Center(child: rankWidget)),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.challengeDetailAccentDarkBlue,
            backgroundImage:
                entry.profilePicture != null && entry.profilePicture!.isNotEmpty
                ? NetworkImage(entry.profilePicture!)
                : null,
            child: entry.profilePicture == null || entry.profilePicture!.isEmpty
                ? const Icon(
                    Icons.person_rounded,
                    size: 16,
                    color: AppColors.homeLuxuryTextSecondary,
                  )
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.fullName.isNotEmpty ? entry.fullName : entry.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '@${entry.username}',
                  style: const TextStyle(
                    color: AppColors.homeLuxuryTextSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              const Icon(
                Icons.stars_rounded,
                color: AppColors.homeLuxuryGold,
                size: 14,
              ),
              const SizedBox(width: 4),
              Text(
                '${entry.roxEarned}',
                style: const TextStyle(
                  color: AppColors.homeLuxuryGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.bolt_rounded,
                color: AppColors.homeLuxuryPurpleLight,
                size: 14,
              ),
              const SizedBox(width: 2),
              Text(
                '${entry.xpEarned}',
                style: const TextStyle(
                  color: AppColors.homeLuxuryPurpleLight,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Challenge Winner Bottom Sheet
/// ---------------------------------------------------------------------------

class ChallengeWinnerSheet extends StatefulWidget {
  final String challengeId;

  const ChallengeWinnerSheet({super.key, required this.challengeId});

  @override
  State<ChallengeWinnerSheet> createState() => _ChallengeWinnerSheetState();
}

class _ChallengeWinnerSheetState extends State<ChallengeWinnerSheet> {
  final ChallengeService _challengeService = ChallengeService();
  bool _isLoading = true;
  ChallengeWinnerResult? _winnerRes;

  @override
  void initState() {
    super.initState();
    _fetchWinner();
  }

  Future<void> _fetchWinner() async {
    setState(() => _isLoading = true);
    final res = await _challengeService.getWinner(
      widget.challengeId,
      type: 'challenge',
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _winnerRes = res.data;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.emoji_events_rounded,
                    color: AppColors.homeLuxuryGold,
                    size: 22,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Official Winner',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white60),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(30.0),
              child: CircularProgressIndicator(
                color: AppColors.homeLuxuryPurple,
              ),
            )
          else if (_winnerRes == null ||
              !_winnerRes!.hasWinner ||
              _winnerRes!.winner == null)
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: const [
                  Icon(
                    Icons.hourglass_empty_rounded,
                    color: AppColors.homeLuxuryTextSecondary,
                    size: 40,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No winner officially selected for this challenge yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.homeLuxuryTextSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          else
            _buildWinnerCard(_winnerRes!.winner!),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildWinnerCard(WinnerDataModel winner) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.homeLuxuryCardLight,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.homeLuxuryGold.withValues(alpha: 0.4),
          width: 1.2,
        ),
        gradient: LinearGradient(
          colors: [
            AppColors.homeLuxuryGold.withValues(alpha: 0.15),
            AppColors.homeLuxuryCardLight,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.workspace_premium_rounded,
            color: AppColors.homeLuxuryGold,
            size: 48,
          ),
          const SizedBox(height: 10),
          Text(
            winner.fullName.isNotEmpty ? winner.fullName : winner.username,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            '@${winner.username}',
            style: const TextStyle(
              color: AppColors.homeLuxuryTextSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (winner.roxReward > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.homeLuxuryGold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        color: AppColors.homeLuxuryGold,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${winner.roxReward} ROX',
                        style: const TextStyle(
                          color: AppColors.homeLuxuryGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              if (winner.xpReward > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.homeLuxuryPurple.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        color: AppColors.homeLuxuryPurpleLight,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${winner.xpReward} XP',
                        style: const TextStyle(
                          color: AppColors.homeLuxuryPurpleLight,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
