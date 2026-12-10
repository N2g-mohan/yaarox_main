import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

import '../Api_services/api_config.dart';

Future<String?> showHomePostCommentsSheet({
  required BuildContext context,
  required List<dynamic> comments,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (_) => HomePostCommentsSheet(comments: comments),
  );
}

class HomePostCommentsSheet extends StatefulWidget {
  const HomePostCommentsSheet({super.key, required this.comments});

  final List<dynamic> comments;

  @override
  State<HomePostCommentsSheet> createState() => _HomePostCommentsSheetState();
}

class _HomePostCommentsSheetState extends State<HomePostCommentsSheet> {
  final TextEditingController _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: const BoxDecoration(
          color: AppColors.homeLuxuryBackgroundSecondary,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 11),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 17, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.homeLuxuryPurple.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.forum_rounded,
                      color: AppColors.homeLuxuryPurpleLight,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Comments',
                          style: TextStyle(
                            color: AppColors.homeLuxuryTextPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '${widget.comments.length} conversations',
                          style: const TextStyle(
                            color: AppColors.homeLuxuryTextSecondaryAlt,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.homeLuxuryTextSecondaryAlt,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
            Expanded(
              child: widget.comments.isEmpty
                  ? _buildEmptyState()
                  : ListView.separated(
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                      itemCount: widget.comments.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        return _buildComment(widget.comments[index]);
                      },
                    ),
            ),
            _buildComposer(),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  Widget _buildComment(dynamic value) {
    final comment = _asMap(value);
    final user = _asMap(comment['userId']);
    final username = user['username']?.toString() ?? 'YaaroX User';
    final profilePicture = user['profilePicture']?.toString().trim() ?? '';
    final isVerified =
        user['isVerified'] == true ||
        user['verificationStatus']?.toString().toLowerCase() == 'verified';
    final content = comment['comment']?.toString() ?? value.toString();
    final hasProfilePicture = profilePicture.isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [AppColors.homeLuxuryPurple, AppColors.homeLuxuryPink],
            ),
          ),
          child: CircleAvatar(
            backgroundColor: AppColors.homeLuxuryCardLight,
            backgroundImage: hasProfilePicture
                ? NetworkImage(getAbsoluteImageUrl(profilePicture))
                : null,
            child: !hasProfilePicture
                ? const Icon(
                    Icons.person_rounded,
                    color: AppColors.homeLuxuryTextSecondaryAlt,
                    size: 20,
                  )
                : null,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
            decoration: BoxDecoration(
              color: AppColors.homeLuxuryCard,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(5),
                topRight: Radius.circular(17),
                bottomLeft: Radius.circular(17),
                bottomRight: Radius.circular(17),
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.055)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.homeLuxuryTextPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.verified_rounded,
                        color: AppColors.homeLuxuryCyan,
                        size: 13,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  content,
                  style: const TextStyle(
                    color: AppColors.homeLuxuryTextSecondaryAlt,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                if (comment['replies'] is List)
                  for (final reply in comment['replies'] as List)
                    _buildReply(reply),
                const SizedBox(height: 9),
                const Row(
                  children: [
                    Text(
                      'Like',
                      style: TextStyle(
                        color: AppColors.homeLuxuryTextMutedAlt,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 14),
                    Text(
                      'Reply',
                      style: TextStyle(
                        color: AppColors.homeLuxuryTextMutedAlt,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReply(dynamic value) {
    final reply = _asMap(value);
    final user = _asMap(reply['userId']);
    return Padding(
      padding: const EdgeInsets.only(left: 8, top: 9),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.025),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user['username']?.toString() ?? 'YaaroX User',
              style: const TextStyle(
                color: AppColors.homeLuxuryPurpleLight,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              reply['comment']?.toString() ?? reply['text']?.toString() ?? '',
              style: const TextStyle(
                color: AppColors.homeLuxuryTextSecondaryAlt,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.homeLuxuryPurple.withValues(alpha: 0.10),
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: AppColors.homeLuxuryPurpleLight,
                size: 34,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Start the conversation',
              style: TextStyle(
                color: AppColors.homeLuxuryTextPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Be the first person to share your thoughts.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.homeLuxuryTextSecondaryAlt,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
      decoration: BoxDecoration(
        color: AppColors.homeLuxuryCard,
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _commentController,
                maxLines: 4,
                minLines: 1,
                style: const TextStyle(
                  color: AppColors.homeLuxuryTextPrimary,
                  fontSize: 13,
                ),
                decoration: InputDecoration(
                  hintText: 'Write a comment...',
                  hintStyle: const TextStyle(
                    color: AppColors.homeLuxuryTextMutedAlt,
                    fontSize: 12,
                  ),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.045),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 13,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: AppColors.homeLuxuryPurpleLight,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(17),
                onTap: _submit,
                child: Ink(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    gradient: const LinearGradient(
                      colors: [
                        AppColors.homeLuxuryPurple,
                        AppColors.homeLuxuryPink,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.homeLuxuryPurple.withValues(
                          alpha: 0.25,
                        ),
                        blurRadius: 15,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.send_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _submit() {
    final comment = _commentController.text.trim();
    if (comment.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Comment cannot be empty')));
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.pop(context, comment);
  }
}
