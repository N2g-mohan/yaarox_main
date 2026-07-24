import 'dart:io';

import 'package:flutter/material.dart';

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

  static const Color _luxuryGold = Color(0xFFD9B66F);
  static const Color _lightGold = Color(0xFFF4D99B);
  static const Color _textPrimary = Color(0xFFF8F6F1);
  static const Color _textSecondary = Color(0xFFC7C8CF);

  @override
  void initState() {
    super.initState();

    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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
            });
          },
          itemBuilder: (context, index) {
            final story = widget.stories[index];

            final image = story['storyImage']?.toString() ?? '';

            final username = story['username']?.toString() ?? 'Story';

            final storyId = story['id']?.toString() ?? '';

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

                _buildStoryInformation(username: username, storyId: storyId),

                const SizedBox(height: 20),

                _buildBottomNavigationHint(),
              ],
            ),
          ),
        ),
      ],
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
          color: const Color(0xFF090A0E),
          child: const Center(
            child: SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: _luxuryGold,
              ),
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF11131A), Color(0xFF08090D)],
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

        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            margin: EdgeInsets.only(
              right: indicatorIndex == widget.stories.length - 1 ? 0 : 5,
            ),
            height: isActive ? 4 : 3,
            decoration: BoxDecoration(
              gradient: isActive
                  ? const LinearGradient(colors: [_luxuryGold, _lightGold])
                  : null,
              color: isActive
                  ? null
                  : isCompleted
                  ? Colors.white.withValues(alpha: 0.88)
                  : Colors.white.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(100),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: _luxuryGold.withValues(alpha: 0.38),
                        blurRadius: 8,
                      ),
                    ]
                  : null,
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
              colors: [_luxuryGold, _lightGold],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _luxuryGold.withValues(alpha: 0.24),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: CircleAvatar(
            radius: 21,
            backgroundColor: const Color(0xFF15171D),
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
                  color: _textPrimary,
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
                  color: _textSecondary.withValues(alpha: 0.82),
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
                color: _textPrimary,
                size: 23,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStoryInformation({
    required String username,
    required String storyId,
  }) {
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
                    color: _luxuryGold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: _luxuryGold.withValues(alpha: 0.22),
                    ),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: _luxuryGold,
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
                      color: _textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),

            if (storyId.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                storyId,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _textSecondary.withValues(alpha: 0.88),
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  height: 1.5,
                ),
              ),
            ],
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
