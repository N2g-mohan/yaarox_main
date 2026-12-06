import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:share_plus/share_plus.dart';
import '../../Api_services/story_service.dart';
import '../../Api_services/message_service.dart';

class StoryViewerPage extends StatefulWidget {
  final List<Map<String, dynamic>> stories;
  final int initialIndex;

  const StoryViewerPage({
    super.key,
    required this.stories,
    required this.initialIndex,
  });

  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage> {
  late PageController _pageController;
  late int _currentIndex;
  Timer? _autoAdvanceTimer;
  double _storyProgress = 0.0;
  final TextEditingController _replyController = TextEditingController();
  final TextEditingController _chatUserController = TextEditingController();
  bool _isSendingReply = false;
  int _likes = 0;
  int _dislikes = 0;
  int _shares = 0;
  bool _isLiked = false;
  bool _isDisliked = false;
  bool _isReacting = false;

  static const Duration _storyDuration = Duration(seconds: 15);

  @override
  void initState() {
    super.initState();

    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
    _loadStoryStats(widget.stories[_currentIndex]);
    _startAutoAdvance();
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    _pageController.dispose();
    _replyController.dispose();
    _chatUserController.dispose();
    super.dispose();
  }

  void _startAutoAdvance() {
    _autoAdvanceTimer?.cancel();
    _storyProgress = 0.0;

    final startAt = DateTime.now().millisecondsSinceEpoch;
    _autoAdvanceTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || widget.stories.isEmpty) return;

      final elapsed = DateTime.now().millisecondsSinceEpoch - startAt;
      final progress = (elapsed / _storyDuration.inMilliseconds).clamp(
        0.0,
        1.0,
      );

      if (progress >= 1.0) {
        _autoAdvanceTimer?.cancel();
        if (_currentIndex >= widget.stories.length - 1) {
          if (mounted) Navigator.of(context).pop();
          return;
        }

        final nextIndex = _currentIndex + 1;
        if (_pageController.hasClients) {
          _pageController.animateToPage(
            nextIndex,
            duration: const Duration(milliseconds: 460),
            curve: Curves.easeInOutCubic,
          );
        }
        return;
      }

      if ((_storyProgress - progress).abs() >= 0.006) {
        _storyProgress = progress;
        if (mounted) setState(() {});
      }
    });
  }

  ImageProvider _resolveImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return const AssetImage('assets/images/google_icon.png');
    }

    if ((imageUrl.startsWith('http') || imageUrl.startsWith('https')) &&
        !imageUrl.startsWith('file://')) {
      return NetworkImage(imageUrl);
    }

    final file = File(imageUrl);

    if (file.existsSync()) {
      return FileImage(file);
    }

    return const AssetImage('assets/images/google_icon.png');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: ScrollConfiguration(
        behavior: const _NoStretchScrollBehavior(),
        child: PageView.builder(
          controller: _pageController,
          physics: const ClampingScrollPhysics(),
          itemCount: widget.stories.length,
          onPageChanged: (index) {
            setState(() {
              _currentIndex = index;
              _loadStoryStats(widget.stories[index]);
            });
            _startAutoAdvance();
          },
          itemBuilder: (context, index) {
            final story = widget.stories[index];

            final image = story['storyImage']?.toString() ?? '';

            final username = story['username']?.toString() ?? 'Story';

            final storyId =
                story['storyId']?.toString() ?? story['id']?.toString() ?? '';

            return _buildStoryPage(
              story: story,
              image: image,
              username: username,
              storyId: storyId,
            );
          },
        ),
      ),
    );
  }

  Widget _buildStoryPage({
    required Map<String, dynamic> story,
    required String image,
    required String username,
    required String storyId,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _buildStoryImage(image),

        const _StoryGradientOverlay(),

        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
            child: Column(
              children: [
                _buildTopProgressIndicators(),
                const SizedBox(height: 15),

                _buildStoryHeader(username: username, image: image),

                const Spacer(),

                _buildStoryInformation(username: username),

                const SizedBox(height: 20),

                _buildStoryActions(
                  story: story,
                  storyId: storyId,
                  image: image,
                ),

                const SizedBox(height: 12),

                _buildReplyComposer(storyId),

                const SizedBox(height: 12),

                _buildBottomNavigationHint(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _loadStoryStats(Map<String, dynamic> story) {
    _likes = (story['likes'] as num?)?.toInt() ?? 0;
    _dislikes = (story['dislikes'] as num?)?.toInt() ?? 0;
    _shares = (story['shares'] as num?)?.toInt() ?? 0;
    _isLiked = story['isLiked'] == true;
    _isDisliked = story['isDisliked'] == true;
  }

  Widget _buildStoryActions({
    required Map<String, dynamic> story,
    required String storyId,
    required String image,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _actionButton(
          icon: _isLiked
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          label: '$_likes',
          active: _isLiked,
          onTap: storyId.isEmpty || _isReacting
              ? null
              : () => _react(storyId, 'like'),
        ),
        const SizedBox(width: 8),
        _actionButton(
          icon: _isDisliked
              ? Icons.thumb_down_rounded
              : Icons.thumb_down_outlined,
          label: '$_dislikes',
          active: _isDisliked,
          onTap: storyId.isEmpty || _isReacting
              ? null
              : () => _react(storyId, 'dislike'),
        ),
        const SizedBox(width: 8),
        _actionButton(
          icon: Icons.share_outlined,
          label: '$_shares',
          onTap: storyId.isEmpty
              ? null
              : () => _showShareOptions(story, storyId, image),
        ),
      ],
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool active = false,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.48),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(
                icon,
                color: active ? Colors.redAccent : Colors.white,
                size: 18,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _react(String storyId, String action) async {
    setState(() => _isReacting = true);
    final response = await StoryService().reactToStory(
      storyId: storyId,
      action: action,
    );
    if (!mounted) return;
    final data = response.data;
    setState(() {
      _isReacting = false;
      if (response.success && data != null) {
        _likes = (data['likes'] as num?)?.toInt() ?? _likes;
        _dislikes = (data['dislikes'] as num?)?.toInt() ?? _dislikes;
        _isLiked = data['isLiked'] == true;
        _isDisliked = data['isDisliked'] == true;
      }
    });
  }

  Future<void> _showShareOptions(
    Map<String, dynamic> story,
    String storyId,
    String image,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.storyViewerBackgroundDeepCharcoal,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.share_rounded, color: Colors.white),
              title: const Text(
                'Share externally',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () async {
                Navigator.pop(sheetContext);
                await SharePlus.instance.share(
                  ShareParams(text: 'See this story on YaaroX: $image'),
                );
                await _recordShare(storyId);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: Colors.white,
              ),
              title: const Text(
                'Share in chat',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _showChatShareDialog(storyId, image);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showChatShareDialog(String storyId, String image) async {
    _chatUserController.clear();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Share in chat'),
        content: TextField(
          controller: _chatUserController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Enter receiver user ID'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final receiverId = _chatUserController.text.trim();
              if (receiverId.isEmpty) return;
              final response = await MessageService().sendMessage(
                receiverId: receiverId,
                content: 'Check this story on YaaroX: $image',
                messageType: 'story',
                attachment: {'storyId': storyId, 'mediaUrl': image},
              );
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              if (response.success) await _recordShare(storyId);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      response.success
                          ? 'Story shared in chat'
                          : response.error ?? 'Unable to share story',
                    ),
                  ),
                );
              }
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  Future<void> _recordShare(String storyId) async {
    final response = await StoryService().shareStory(storyId);
    if (!mounted || !response.success) return;
    setState(() => _shares = response.data ?? (_shares + 1));
  }

  Widget _buildReplyComposer(String storyId) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.48),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _replyController,
              enabled: storyId.isNotEmpty && !_isSendingReply,
              maxLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendReply(storyId),
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Reply to story...',
                hintStyle: TextStyle(color: Colors.white70, fontSize: 12),
                border: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            onPressed: storyId.isEmpty || _isSendingReply
                ? null
                : () => _sendReply(storyId),
            icon: _isSendingReply
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.darkGoldGoldLight,
                    ),
                  )
                : const Icon(
                    Icons.send_rounded,
                    color: AppColors.darkGoldGoldLight,
                    size: 20,
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendReply(String storyId) async {
    final text = _replyController.text.trim();
    if (storyId.isEmpty || text.isEmpty || _isSendingReply) return;
    setState(() => _isSendingReply = true);
    final response = await StoryService().replyToStory(
      storyId: storyId,
      text: text,
    );
    if (!mounted) return;
    setState(() {
      _isSendingReply = false;
      if (response.success) _replyController.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          response.success
              ? 'Reply sent'
              : response.error ?? 'Unable to send reply',
        ),
      ),
    );
  }

  Widget _buildStoryImage(String image) {
    return Image(
      image: _resolveImage(image),
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          return AnimatedOpacity(
            duration: const Duration(milliseconds: 350),
            opacity: 1,
            child: child,
          );
        }

        return Container(
          color: AppColors.storyViewerAccentDeepBlack,
          child: const Center(
            child: SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: AppColors.darkGoldGold,
              ),
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.storyViewerGradientDeepCharcoal, AppColors.storyViewerGradientDeepBlack],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
              ),
              child: const Icon(
                Icons.image_not_supported_outlined,
                color: Colors.white54,
                size: 38,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopProgressIndicators() {
    return Row(
      children: List.generate(widget.stories.length, (indicatorIndex) {
        final bool isActive = _currentIndex == indicatorIndex;
        final bool isCompleted = indicatorIndex < _currentIndex;
        final double fill = isCompleted
            ? 1.0
            : isActive
            ? _storyProgress
            : 0.0;

        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            margin: EdgeInsets.only(
              right: indicatorIndex == widget.stories.length - 1 ? 0 : 5,
            ),
            height: isActive ? 4 : 3,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(100),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fill,
                  alignment: Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 80),
                    curve: Curves.linear,
                    height: isActive ? 4 : 3,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          AppColors.darkGoldGold,
                          AppColors.darkGoldGoldLight,
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(100),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: AppColors.darkGoldGold.withValues(
                                  alpha: 0.38,
                                ),
                                blurRadius: 8,
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildStoryHeader({required String username, required String image}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [AppColors.darkGoldGold, AppColors.darkGoldGoldLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkGoldGold.withValues(alpha: 0.24),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: CircleAvatar(
            radius: 21,
            backgroundColor: AppColors.storyViewerBackgroundDeepCharcoal,
            backgroundImage: _resolveImage(image),
          ),
        ),
        const SizedBox(width: 11),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.darkGoldTextPrimaryAlt2,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.1,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Story',
                style: TextStyle(
                  color: AppColors.darkGoldTextSecondaryAlt.withValues(
                    alpha: 0.82,
                  ),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 7)],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 10),

        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(17),
            child: Ink(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.40),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: const Icon(
                Icons.close_rounded,
                color: AppColors.darkGoldTextPrimaryAlt2,
                size: 23,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStoryInformation({required String username}) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.black.withValues(alpha: 0.56),
              Colors.black.withValues(alpha: 0.32),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 33,
                  height: 33,
                  decoration: BoxDecoration(
                    color: AppColors.darkGoldGold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: AppColors.darkGoldGold.withValues(alpha: 0.22),
                    ),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: AppColors.darkGoldGold,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    username,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.darkGoldTextPrimaryAlt2,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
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

  Widget _buildBottomNavigationHint() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.swipe_rounded,
          size: 15,
          color: Colors.white.withValues(alpha: 0.60),
        ),
        const SizedBox(width: 7),
        Text(
          'Swipe to view more stories',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.62),
            fontSize: 11,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ],
    );
  }
}

class _StoryGradientOverlay extends StatelessWidget {
  const _StoryGradientOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.72),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.82),
                  ],
                  stops: const [0, 0.24, 0.57, 1],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),

          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.25),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.18),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoStretchScrollBehavior extends ScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}
