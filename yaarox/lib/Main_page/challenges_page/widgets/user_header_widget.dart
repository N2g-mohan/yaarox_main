import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../profile_page.dart';
import '../reward_store/reward_store_page.dart';
import '../../../Api_services/auth_service.dart';
import '../../../Api_services/api_config.dart';

/// 👤 Real User Profile Avatar for all Challenge AppBars
/// Displays user's real avatar from backend and navigates to ProfilePage on click!
class UserProfileHeaderAvatar extends StatefulWidget {
  final double size;

  const UserProfileHeaderAvatar({
    super.key,
    this.size = 36,
  });

  @override
  State<UserProfileHeaderAvatar> createState() => _UserProfileHeaderAvatarState();
}

class _UserProfileHeaderAvatarState extends State<UserProfileHeaderAvatar> {
  String? _avatarUrl;
  String _userName = 'User';

  @override
  void initState() {
    super.initState();
    _loadUserAvatar();
  }

  Future<void> _loadUserAvatar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedAvatar = prefs.getString('user_profile_picture');
      final cachedName = prefs.getString('user_name') ?? prefs.getString('username') ?? 'User';

      if (mounted && cachedAvatar != null && cachedAvatar.isNotEmpty) {
        setState(() {
          _avatarUrl = cachedAvatar;
          _userName = cachedName;
        });
      }

      // Refresh live from AuthService
      final profileRes = await AuthService().getProfile();
      if (profileRes.success && profileRes.data != null) {
        final user = profileRes.data!;
        final rawAvatar = user['profilePicture'] ?? user['avatar'] ?? user['avatarUrl'];
        final name = user['username'] ?? user['name'] ?? user['fullName'] ?? 'User';

        String? absAvatar;
        if (rawAvatar != null && rawAvatar.toString().isNotEmpty) {
          absAvatar = getAbsoluteImageUrl(rawAvatar.toString());
          await prefs.setString('user_profile_picture', absAvatar);
        }
        await prefs.setString('user_name', name.toString());

        if (mounted) {
          setState(() {
            _avatarUrl = absAvatar ?? _avatarUrl;
            _userName = name.toString();
          });
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProfilePage()),
        );
      },
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.luxuryPurple.withValues(alpha: 0.6),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.challengeAccentPurple.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipOval(
          child: _avatarUrl != null && _avatarUrl!.isNotEmpty
              ? Image.network(
                  _avatarUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      _buildInitialAvatar(_userName),
                )
              : _buildInitialAvatar(_userName),
        ),
      ),
    );
  }

  Widget _buildInitialAvatar(String name) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';
    return Container(
      color: AppColors.challengeUserHeaderAccentDarkIndigo,
      child: Center(
        child: Text(
          initial,
          style: const TextStyle(
            color: AppColors.techCodingCodeDebugPopularAccentIndigo,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

/// 🪙 Live User Token / Coin Chip Widget
class LiveTokenChipWidget extends StatefulWidget {
  final VoidCallback? onTap;
  final bool showStoreSubtitle;

  const LiveTokenChipWidget({
    super.key,
    this.onTap,
    this.showStoreSubtitle = false,
  });

  @override
  State<LiveTokenChipWidget> createState() => _LiveTokenChipWidgetState();
}

class _LiveTokenChipWidgetState extends State<LiveTokenChipWidget> {
  int _tokens = 0;

  @override
  void initState() {
    super.initState();
    _loadTokens();
  }

  Future<void> _loadTokens() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getInt('challenge_user_rox');
      if (cached != null && mounted) {
        setState(() => _tokens = cached);
      }

      final profileRes = await AuthService().getProfile();
      if (profileRes.success && profileRes.data != null) {
        final user = profileRes.data!;
        // roxBalance is the authoritative field on the User model
        final dynamic rawBalance = user['roxBalance'];
        if (rawBalance != null) {
          final int parsed =
              rawBalance is int ? rawBalance : int.tryParse(rawBalance.toString()) ?? 0;
          await prefs.setInt('challenge_user_rox', parsed);
          if (mounted) {
            setState(() => _tokens = parsed);
          }
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final formattedTokens = _formatNumber(_tokens);

    return GestureDetector(
      onTap: widget.onTap ??
          () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RewardStorePage(userCoins: _tokens),
              ),
            );
          },
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: widget.showStoreSubtitle ? 4 : 5,
        ),
        decoration: BoxDecoration(
          color: AppColors.challengeCategoriesBackgroundDeepCharcoal,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.challengeAccentPurple.withValues(alpha: 0.6),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.challengeAccentPurple.withValues(alpha: 0.15),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.showStoreSubtitle) ...[
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.challengeAccentPurple.withValues(alpha: 0.25),
                ),
                child: const Center(
                  child: Icon(
                    Icons.storefront_rounded,
                    color: AppColors.techCodingCodeDebugPopularAccentIndigo,
                    size: 13,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: widget.showStoreSubtitle ? 14 : 18,
                      height: widget.showStoreSubtitle ? 14 : 18,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [AppColors.challengeCategoriesIconLightGold, AppColors.rewardCategoriesGradientOrange],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.star_rounded,
                          color: AppColors.socialCategoryBadgeBackgroundMutedRed,
                          size: widget.showStoreSubtitle ? 10 : 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      formattedTokens,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: widget.showStoreSubtitle ? 12 : 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (widget.showStoreSubtitle)
                  const Text(
                    'Reward Store',
                    style: TextStyle(
                      color: AppColors.techCodingCodeDebugPopularAccentIndigo,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      height: 1.0,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    }
    if (number >= 1000) {
      final str = number.toString();
      final length = str.length;
      return '${str.substring(0, length - 3)},${str.substring(length - 3)}';
    }
    return number.toString();
  }
}
