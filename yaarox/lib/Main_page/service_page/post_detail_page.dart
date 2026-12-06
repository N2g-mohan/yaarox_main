import 'dart:async';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../Api_services/api_config.dart';
import '../../Api_services/post_service.dart';
import '../profile_page.dart';

class PostUserInfo {
  final String userId;
  final String username;
  final dynamic profilePicture;

  const PostUserInfo({
    required this.userId,
    required this.username,
    required this.profilePicture,
  });
}

PostUserInfo extractPostUserInfo(dynamic userValue) {
  if (userValue is Map<String, dynamic>) {
    return PostUserInfo(
      userId: userValue['_id']?.toString() ?? userValue['id']?.toString() ?? '',
      username: userValue['username']?.toString() ?? 'Unknown',
      profilePicture: userValue['profilePicture'],
    );
  }

  if (userValue is Map) {
    final map = Map<String, dynamic>.from(userValue);
    return PostUserInfo(
      userId: map['_id']?.toString() ?? map['id']?.toString() ?? '',
      username: map['username']?.toString() ?? 'Unknown',
      profilePicture: map['profilePicture'],
    );
  }

  final stringValue = userValue?.toString() ?? '';
  return PostUserInfo(
    userId: stringValue,
    username: 'Unknown',
    profilePicture: null,
  );
}

class PostDetailPage extends StatefulWidget {
  final Map<String, dynamic> post;

  const PostDetailPage({super.key, required this.post});

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  late Map<String, dynamic> _postData;
  late List<dynamic> imagesList;
  late final PageController _imageController;
  Timer? _imageTimer;
  int _currentImageIndex = 0;

  @override
  void initState() {
    super.initState();
    _postData = Map<String, dynamic>.from(widget.post);
    imagesList = _normalizeImages(_postData);
    _imageController = PageController();
    _startImageTimer();
    _hydrateMissingPostDetails();
    _recordPostView();
  }

  void _startImageTimer() {
    _imageTimer?.cancel();
    if (imagesList.length < 2) return;
    _imageTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _advanceImage(),
    );
  }

  void _advanceImage() {
    if (!mounted || !_imageController.hasClients || imagesList.length < 2) {
      return;
    }

    final nextIndex = (_currentImageIndex + 1) % imagesList.length;
    _imageController.animateToPage(
      nextIndex,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _imageTimer?.cancel();
    _imageController.dispose();
    super.dispose();
  }

  Future<void> _hydrateMissingPostDetails() async {
    final postId =
        _postData['_id']?.toString() ?? _postData['id']?.toString() ?? '';
    if (postId.isEmpty) return;

    final userValue = _postData['userId'];
    final missingProfile =
        userValue == null ||
        userValue is String ||
        userValue.toString().trim().isEmpty;

    if (!missingProfile) return;

    final response = await PostService().getPost(postId);
    final data = response.data;

    if (response.success && data != null) {
      if (mounted) {
        final incoming = Map<String, dynamic>.from(data);
        final existingUser = _postData['userId'];
        final preservedAuthor = existingUser is Map
            ? Map<String, dynamic>.from(existingUser)
            : null;

        if (preservedAuthor != null && incoming['userId'] is String) {
          incoming['userId'] = preservedAuthor;
        }

        setState(() {
          _postData = {..._postData, ...incoming};
          imagesList = _normalizeImages(_postData);
          _startImageTimer();
        });
      }
    }
  }

  Future<void> _recordPostView() async {
    final postId =
        _postData['_id']?.toString() ?? _postData['id']?.toString() ?? '';
    if (postId.isEmpty) return;

    final response = await PostService().recordPostView(postId);
    final data = response.data;

    if (response.success && data != null) {
      if (mounted) {
        final incoming = Map<String, dynamic>.from(data);
        final existingUser = _postData['userId'];
        final preservedAuthor = existingUser is Map
            ? Map<String, dynamic>.from(existingUser)
            : null;

        if (preservedAuthor != null && incoming['userId'] is String) {
          incoming['userId'] = preservedAuthor;
        }

        setState(() {
          _postData = {..._postData, ...incoming};
          imagesList = _normalizeImages(_postData);
          _startImageTimer();
        });
      }
    }
  }

  String? _resolveImageUrl(dynamic rawValue) {
    if (rawValue == null) return null;

    if (rawValue is Map) {
      final map = Map<String, dynamic>.from(rawValue);
      final url = map['url'] ?? map['image'] ?? map['mediaUrl'] ?? map['src'];
      if (url != null && url.toString().trim().isNotEmpty) {
        return url.toString();
      }
      return null;
    }

    final text = rawValue.toString().trim();
    if (text.isEmpty || text == 'null' || text == 'undefined') {
      return null;
    }

    return text;
  }

  List<dynamic> _normalizeImages(Map<String, dynamic> post) {
    final List<dynamic> resolved = [];

    final imageField = post['images'];
    if (imageField is List && imageField.isNotEmpty) {
      for (final item in imageField) {
        final url = _resolveImageUrl(item);
        if (url != null) resolved.add(url);
      }
      if (resolved.isNotEmpty) return resolved;
    }

    final mediaField = post['media'];
    if (mediaField is List && mediaField.isNotEmpty) {
      for (final item in mediaField) {
        final url = _resolveImageUrl(item);
        if (url != null) resolved.add(url);
      }
      if (resolved.isNotEmpty) return resolved;
    }

    final image = post['image'];
    if (image is List && image.isNotEmpty) {
      for (final item in image) {
        final url = _resolveImageUrl(item);
        if (url != null) resolved.add(url);
      }
      if (resolved.isNotEmpty) return resolved;
    }

    if (image != null && image.toString().isNotEmpty) {
      final url = _resolveImageUrl(image);
      if (url != null) return [url];
    }

    return [];
  }

  @override
  Widget build(BuildContext context) {
    final userInfo = extractPostUserInfo(_postData['userId']);
    final username = userInfo.username;
    final profilePic = userInfo.profilePicture;
    final createdAt = _postData['createdAt']?.toString() ?? '';
    final title = _postData['caption'] ?? _postData['title'] ?? '';
    final description = _postData['description'] ?? '';
    final likes = _postData['likes'] ?? 0;
    final comments = (_postData['comments'] as List?)?.length ?? 0;
    final views = _postData['views'] ?? 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        Navigator.pop(context, _postData);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            const Positioned.fill(child: _PostDetailBackground()),

            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _buildLuxuryAppBar(),

                  Expanded(
                    child: ScrollConfiguration(
                      behavior: const _NoStretchScrollBehavior(),
                      child: ListView(
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 34),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 760,
                                ),
                                child: Column(
                                  children: [
                                    _buildAuthorCard(
                                      username: username.toString(),
                                      profilePic: profilePic,
                                      createdAt: createdAt,
                                    ),
                                    const SizedBox(height: 16),
                                    _buildPostImageSection(),
                                    const SizedBox(height: 16),
                                    _buildPostContentCard(
                                      title: title.toString(),
                                      description: description.toString(),
                                      likes: likes,
                                      comments: comments,
                                      views: views,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLuxuryAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: SizedBox(
        height: 58,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => Navigator.pop(context, _postData),
                  borderRadius: BorderRadius.circular(18),
                  child: Ink(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.darkGoldSurface.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.darkGoldGold.withValues(alpha: 0.18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.26),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppColors.darkGoldTextPrimary,
                      size: 19,
                    ),
                  ),
                ),
              ),
            ),

            const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'POST DETAILS',
                  style: TextStyle(
                    color: AppColors.darkGoldTextPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.7,
                  ),
                ),
                SizedBox(height: 4),
                _GoldIndicator(),
              ],
            ),

            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldSurface.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.darkGoldBorder.withValues(alpha: 0.72),
                  ),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.darkGoldGold,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthorCard({
    required String username,
    required dynamic profilePic,
    required String createdAt,
  }) {
    final bool hasProfileImage =
        profilePic != null && profilePic.toString().isNotEmpty;
    final userId = extractPostUserInfo(_postData['userId']).userId;

    return GestureDetector(
      onTap: () {
        if (userId.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProfilePage(viewUserId: userId),
            ),
          );
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.darkGoldSurfaceLight.withValues(alpha: 0.96),
              AppColors.darkGoldSurface.withValues(alpha: 0.94),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppColors.darkGoldGold.withValues(alpha: 0.16),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.27),
              blurRadius: 28,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Row(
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
                    color: AppColors.darkGoldGold.withValues(alpha: 0.22),
                    blurRadius: 18,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 25,
                backgroundColor: AppColors.darkGoldSurfaceLight,
                backgroundImage: hasProfileImage
                    ? NetworkImage(getAbsoluteImageUrl(profilePic))
                    : null,
                child: !hasProfileImage
                    ? const Icon(
                        Icons.person_rounded,
                        color: AppColors.darkGoldTextSecondary,
                        size: 25,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.darkGoldTextPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: AppColors.darkGoldTextSecondary.withValues(
                          alpha: 0.75,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          createdAt,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.darkGoldTextSecondary.withValues(
                              alpha: 0.78,
                            ),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.darkGoldGold.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.14),
                ),
              ),
              child: const Icon(
                Icons.article_outlined,
                color: AppColors.darkGoldGold,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostImageSection() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.darkGoldSurface,
        borderRadius: BorderRadius.circular(27),
        border: Border.all(
          color: AppColors.darkGoldBorder.withValues(alpha: 0.82),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1 / 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (imagesList.isNotEmpty)
                    PageView.builder(
                      controller: _imageController,
                      itemCount: imagesList.length,
                      onPageChanged: (index) {
                        setState(() {
                          _currentImageIndex = index;
                        });
                        _startImageTimer();
                      },
                      itemBuilder: (context, index) {
                        final rawImage = imagesList[index];
                        final imageUrl = getAbsoluteImageUrl(
                          _resolveImageUrl(rawImage),
                        );

                        return Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) {
                              return child;
                            }

                            return Container(
                              color: AppColors.darkGoldSurfaceLight,
                              child: Center(
                                child: SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: AppColors.darkGoldGold,
                                    backgroundColor: AppColors.darkGoldGold
                                        .withValues(alpha: 0.16),
                                    value: progress.expectedTotalBytes != null
                                        ? progress.cumulativeBytesLoaded /
                                              progress.expectedTotalBytes!
                                        : null,
                                  ),
                                ),
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return _buildImageFallback();
                          },
                        );
                      },
                    )
                  else
                    _buildImageFallback(),

                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 85,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.58),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ),
                  ),

                  if (imagesList.length > 1)
                    Positioned(
                      top: 14,
                      right: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.58),
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.20),
                              blurRadius: 14,
                              offset: const Offset(0, 7),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.collections_outlined,
                              color: AppColors.darkGoldTextPrimary,
                              size: 14,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${_currentImageIndex + 1}/${imagesList.length}',
                              style: const TextStyle(
                                color: AppColors.darkGoldTextPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  if (imagesList.length > 1)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 17,
                      child: _buildPageIndicators(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageFallback() {
    return Container(
      color: AppColors.darkGoldSurfaceLight,
      child: Center(
        child: Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            color: AppColors.darkGoldSurface,
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: AppColors.darkGoldBorder),
          ),
          child: Icon(
            Icons.image_not_supported_outlined,
            size: 34,
            color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.72),
          ),
        ),
      ),
    );
  }

  Widget _buildPageIndicators() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(imagesList.length, (index) {
        final bool isSelected = _currentImageIndex == index;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isSelected ? 22 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.darkGoldGold
                : Colors.white.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(100),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.darkGoldGold.withValues(alpha: 0.32),
                      blurRadius: 9,
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }

  Widget _buildPostContentCard({
    required String title,
    required String description,
    required dynamic likes,
    required int comments,
    required dynamic views,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 21, 20, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.darkGoldSurfaceLight.withValues(alpha: 0.96),
            AppColors.darkGoldSurface.withValues(alpha: 0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(27),
        border: Border.all(
          color: AppColors.darkGoldBorder.withValues(alpha: 0.86),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 32,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty)
            Text(
              title,
              style: const TextStyle(
                color: AppColors.darkGoldTextPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                height: 1.28,
                letterSpacing: 0.1,
              ),
            ),

          if (title.isNotEmpty && description.isNotEmpty)
            const SizedBox(height: 12),

          if (description.isNotEmpty)
            Text(
              description,
              style: const TextStyle(
                color: AppColors.darkGoldTextSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w400,
                height: 1.6,
              ),
            ),

          if (title.isNotEmpty || description.isNotEmpty)
            const SizedBox(height: 22),

          Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  AppColors.darkGoldBorder.withValues(alpha: 0.95),
                  Colors.transparent,
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  icon: Icons.favorite_rounded,
                  value: '$likes',
                  label: 'Likes',
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _buildStatItem(
                  icon: Icons.chat_bubble_rounded,
                  value: '$comments',
                  label: 'Comments',
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _buildStatItem(
                  icon: Icons.visibility_rounded,
                  value: '$views',
                  label: 'Views',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 74),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.darkGoldBackground.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.darkGoldBorder.withValues(alpha: 0.85),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.darkGoldGold, size: 19),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.darkGoldTextPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.73),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PostDetailBackground extends StatelessWidget {
  const _PostDetailBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.darkGoldBackground,
                AppColors.chatBackgroundDeepCharcoal,
                AppColors.darkGoldBackground,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SizedBox.expand(),
        ),

        Positioned(
          top: -120,
          right: -95,
          child: Container(
            width: 275,
            height: 275,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.darkGoldGold.withValues(alpha: 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),

        Positioned(
          bottom: 40,
          left: -140,
          child: Container(
            width: 320,
            height: 320,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.chatAccentBlue.withValues(alpha: 0.07),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GoldIndicator extends StatelessWidget {
  const _GoldIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 3,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.darkGoldGold, AppColors.darkGoldGoldLight],
        ),
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGoldGold.withValues(alpha: 0.35),
            blurRadius: 8,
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
