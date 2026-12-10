import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class HomePostCardSurface extends StatelessWidget {
  const HomePostCardSurface({super.key, required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: color,
      margin: EdgeInsets.zero,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(
            left: BorderSide(color: AppColors.homeLuxuryCardBorder),
            right: BorderSide(color: AppColors.homeLuxuryCardBorder),
          ),
        ),
        child: child,
      ),
    );
  }
}

class HomePostActions extends StatelessWidget {
  const HomePostActions({
    super.key,
    required this.isLiked,
    required this.isSaved,
    required this.likesCount,
    required this.commentsCount,
    required this.savesCount,
    required this.sharesCount,
    required this.allowComments,
    required this.allowLikes,
    required this.allowShare,
    required this.onLike,
    required this.onComment,
    required this.onShare,
    required this.onSave,
  });

  final bool isLiked;
  final bool isSaved;
  final int likesCount;
  final int commentsCount;
  final int savesCount;
  final int sharesCount;
  final bool allowComments;
  final bool allowLikes;
  final bool allowShare;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onShare;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 4),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.025),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _HomePostActionButton(
                icon: isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: allowLikes && likesCount > 0 ? '$likesCount' : 'Like',
                color: isLiked
                    ? AppColors.homeLuxuryPink
                    : AppColors.homeLuxuryTextSecondaryAlt,
                isActive: isLiked,
                onTap: onLike,
              ),
            ),
            const _HomePostActionDivider(),
            Expanded(
              child: _HomePostActionButton(
                icon: Icons.chat_bubble_outline_rounded,
                label: allowComments && commentsCount > 0
                    ? '$commentsCount'
                    : 'Comment',
                color: AppColors.homeLuxuryTextSecondaryAlt,
                onTap: onComment,
              ),
            ),
            const _HomePostActionDivider(),
            Expanded(
              child: _HomePostActionButton(
                icon: Icons.ios_share_rounded,
                label: allowShare && sharesCount > 0 ? '$sharesCount' : 'Share',
                color: AppColors.homeLuxuryTextSecondaryAlt,
                onTap: onShare,
              ),
            ),
            const _HomePostActionDivider(),
            Expanded(
              child: _HomePostActionButton(
                icon: isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                label: savesCount > 0 ? '$savesCount' : 'Save',
                color: isSaved
                    ? AppColors.homeLuxuryPurpleLight
                    : AppColors.homeLuxuryTextSecondaryAlt,
                isActive: isSaved,
                onTap: onSave,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomePostActionDivider extends StatelessWidget {
  const _HomePostActionDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 24,
      color: Colors.white.withValues(alpha: 0.055),
    );
  }
}

class _HomePostActionButton extends StatelessWidget {
  const _HomePostActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        splashColor: color.withValues(alpha: 0.10),
        highlightColor: color.withValues(alpha: 0.05),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            color: isActive
                ? color.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: isActive ? 1.08 : 1,
                duration: const Duration(milliseconds: 220),
                child: Icon(icon, color: color, size: 20),
              ),
              if (label.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
