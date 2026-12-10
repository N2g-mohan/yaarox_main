import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import 'package:yaarox_app/theme/app_colors.dart';

import '../../Api_services/api_config.dart';
import '../../Api_services/post_service.dart';
import '../../Api_services/user_service.dart';
import '../../Screens/search_page.dart';
import '../../Widgets/home_post_comments_sheet.dart';
import '../../Widgets/home_post_card_widgets.dart';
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

  return PostUserInfo(
    userId: userValue?.toString() ?? '',
    username: 'Unknown',
    profilePicture: null,
  );
}

class PostDetailPage extends StatefulWidget {
  final Map<String, dynamic> post;
  final List<Map<String, dynamic>>? searchResults;
  final bool showRelatedContent;

  const PostDetailPage({
    super.key,
    required this.post,
    this.searchResults,
    this.showRelatedContent = true,
  });

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  late Map<String, dynamic> _postData;
  late List<Map<String, dynamic>> _mediaItems;
  late final PageController _mediaController;
  final GlobalKey _selectedPostSliverKey = GlobalKey();

  int _currentMediaIndex = 0;
  int _selectedPostIndex = 0;
  List<Map<String, dynamic>> _authorPosts = [];
  String? _currentUserId;
  String? _loadError;
  String? _authorPostsError;
  bool _isLoadingPost = true;
  bool _isLoadingAuthorPosts = true;
  bool _isRandomSearchOrder = false;
  Timer? _postViewTimer;

  @override
  void initState() {
    super.initState();
    _postData = Map<String, dynamic>.from(widget.post);
    _mediaItems = _extractMediaItems(_postData);
    final searchPosts = widget.searchResults
        ?.map((post) => Map<String, dynamic>.from(post))
        .toList();
    if (searchPosts == null) {
      _authorPosts = [Map<String, dynamic>.from(_postData)];
      _isLoadingAuthorPosts = widget.showRelatedContent;
    } else {
      _authorPosts = searchPosts;
      _selectedPostIndex = _authorPosts.indexWhere(
        (post) => _idOf(post) == _idOf(_postData),
      );
      if (_selectedPostIndex < 0) {
        _authorPosts.add(Map<String, dynamic>.from(_postData));
        _selectedPostIndex = _authorPosts.length - 1;
      } else {
        _authorPosts[_selectedPostIndex] = {
          ..._authorPosts[_selectedPostIndex],
          ..._postData,
        };
      }
      _isLoadingAuthorPosts = false;
    }
    _mediaController = PageController();
    unawaited(_loadInitialData());
    unawaited(_loadCurrentUserId());
  }

  @override
  void dispose() {
    _postViewTimer?.cancel();
    _mediaController.dispose();
    super.dispose();
  }

  String get _postId =>
      _postData['_id']?.toString() ?? _postData['id']?.toString() ?? '';

  Future<void> _loadCurrentUserId() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _currentUserId = preferences.getString('userId');
    });
  }

  Future<void> _loadInitialData() async {
    final postId = _postId;
    if (postId.isEmpty) {
      setState(() {
        _isLoadingPost = false;
        _loadError = 'This post does not have a valid ID.';
        _isLoadingAuthorPosts = false;
        _authorPostsError = 'Could not load more posts from this user.';
      });
      return;
    }

    final response = await PostService().getPost(postId);
    if (!mounted) return;

    final data = response.data;
    if (!response.success || data == null) {
      setState(() {
        _isLoadingPost = false;
        _loadError = response.error ?? 'Unable to load this post.';
      });
      if (widget.showRelatedContent &&
          widget.searchResults == null &&
          extractPostUserInfo(_postData['userId']).userId.isNotEmpty) {
        unawaited(_loadAuthorPosts());
      }
      return;
    }

    final fetchedId = data['_id']?.toString() ?? data['id']?.toString();
    if (fetchedId != null && fetchedId != postId) {
      setState(() {
        _isLoadingPost = false;
        _loadError = 'The server returned a different post.';
        _isLoadingAuthorPosts = false;
        _authorPostsError = 'Could not load more posts from this user.';
      });
      return;
    }

    _applyPost(data);
    setState(() {
      _isLoadingPost = false;
      _loadError = null;
    });
    if (widget.showRelatedContent && widget.searchResults == null) {
      unawaited(_loadAuthorPosts());
    }
    _postViewTimer?.cancel();
    _postViewTimer = Timer(const Duration(seconds: 2), () {
      unawaited(_recordPostView());
    });
  }

  Future<void> _loadAuthorPosts() async {
    if (!widget.showRelatedContent || widget.searchResults != null) return;
    final authorId = extractPostUserInfo(_postData['userId']).userId;
    if (authorId.isEmpty) {
      setState(() {
        _isLoadingAuthorPosts = false;
        _authorPostsError = 'Could not identify the post author.';
      });
      return;
    }

    final response = await PostService().getUserPosts(
      authorId,
      forceRefresh: true,
    );
    if (!mounted) return;

    if (!response.success || response.data == null) {
      setState(() {
        _isLoadingAuthorPosts = false;
        _authorPostsError =
            response.error ?? 'Unable to load more posts from this user.';
      });
      return;
    }

    final posts = response.data!
        .map((post) => Map<String, dynamic>.from(post))
        .toList();
    var selectedIndex = posts.indexWhere((post) => _idOf(post) == _postId);
    if (selectedIndex >= 0) {
      posts[selectedIndex] = {...posts[selectedIndex], ..._postData};
    } else {
      final selectedDate = DateTime.tryParse(
        _postData['createdAt']?.toString() ?? '',
      );
      final insertionIndex = selectedDate == null
          ? -1
          : posts.indexWhere((post) {
              final postDate = DateTime.tryParse(
                post['createdAt']?.toString() ?? '',
              );
              return postDate != null && postDate.isBefore(selectedDate);
            });
      selectedIndex = insertionIndex < 0 ? posts.length : insertionIndex;
      posts.insert(selectedIndex, Map<String, dynamic>.from(_postData));
    }

    setState(() {
      _authorPosts = posts;
      _selectedPostIndex = selectedIndex;
      _isLoadingAuthorPosts = false;
      _authorPostsError = null;
    });
  }

  void _setSearchOrder(bool randomOrder) {
    final searchResults = widget.searchResults;
    if (searchResults == null) return;

    final selectedId = _postId;
    final posts = searchResults
        .map((post) => Map<String, dynamic>.from(post))
        .toList();
    if (randomOrder) posts.shuffle();

    var selectedIndex = posts.indexWhere((post) => _idOf(post) == selectedId);
    if (selectedIndex < 0) {
      posts.add(Map<String, dynamic>.from(_postData));
      selectedIndex = posts.length - 1;
    } else {
      posts[selectedIndex] = {...posts[selectedIndex], ..._postData};
    }

    setState(() {
      _authorPosts = posts;
      _selectedPostIndex = selectedIndex;
      _isRandomSearchOrder = randomOrder;
    });
  }

  Future<void> _recordPostView() async {
    final response = await PostService().recordPostView(_postId);
    if (!mounted || !response.success || response.data == null) return;
    _applyPost(response.data!);
  }

  void _applyPost(Map<String, dynamic> incomingPost) {
    final incoming = Map<String, dynamic>.from(incomingPost);
    final existingAuthor = _postData['userId'];
    if (incoming['userId'] is String && existingAuthor is Map) {
      incoming['userId'] = Map<String, dynamic>.from(existingAuthor);
    }
    final updatedPost = {..._postData, ...incoming};

    setState(() {
      _postData = updatedPost;
      _authorPosts = _authorPosts
          .map((post) => _idOf(post) == _postId ? updatedPost : post)
          .toList();
      _mediaItems = _extractMediaItems(_postData);
      if (_currentMediaIndex >= _mediaItems.length) {
        _currentMediaIndex = 0;
      }
    });
  }

  List<dynamic> _readComments(Map<String, dynamic> post) {
    final comments = post['comments'];
    return comments is List ? List<dynamic>.from(comments) : <dynamic>[];
  }

  List<Map<String, dynamic>> _extractMediaItems(Map<String, dynamic> post) {
    final media = post['media'];
    if (media is List && media.isNotEmpty) {
      return media
          .map((item) {
            if (item is Map) return Map<String, dynamic>.from(item);
            return <String, dynamic>{'url': item};
          })
          .where((item) => _mediaUrl(item).isNotEmpty)
          .toList();
    }

    for (final fieldName in ['images', 'image']) {
      final value = post[fieldName];
      if (value is List && value.isNotEmpty) {
        final items = value
            .map((item) {
              if (item is Map) return Map<String, dynamic>.from(item);
              return <String, dynamic>{'url': item};
            })
            .where((item) => _mediaUrl(item).isNotEmpty)
            .toList();
        if (items.isNotEmpty) return items;
      } else if (value != null && value.toString().trim().isNotEmpty) {
        return [
          if (value is Map)
            Map<String, dynamic>.from(value)
          else
            <String, dynamic>{'url': value},
        ];
      }
    }

    final videoUrl = post['videoUrl']?.toString();
    if (videoUrl != null && videoUrl.trim().isNotEmpty) {
      return [
        {'url': videoUrl, 'type': 'video'},
      ];
    }
    return [];
  }

  String _mediaUrl(Map<String, dynamic> item) {
    final value =
        item['url'] ??
        item['mediaUrl'] ??
        item['videoUrl'] ??
        item['image'] ??
        item['src'];
    return value?.toString().trim() ?? '';
  }

  bool _isVideo(Map<String, dynamic> item) {
    final mediaType =
        '${item['type'] ?? ''} ${item['mediaType'] ?? ''} ${item['mimeType'] ?? ''} ${item['format'] ?? ''}'
            .toLowerCase();
    if (mediaType.contains('video') || item['videoUrl'] != null) return true;
    return RegExp(
      r'\.(mp4|mov|m4v|webm|mkv)(?:[?#].*)?$',
      caseSensitive: false,
    ).hasMatch(_mediaUrl(item));
  }

  int _numberValue(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.pop(context, _postData);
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
                  _buildHeader(),
                  if (_isLoadingPost)
                    const LinearProgressIndicator(
                      minHeight: 2,
                      color: AppColors.homeLuxuryPurpleLight,
                      backgroundColor: AppColors.homeLuxuryCard,
                    ),
                  Expanded(
                    child: CustomScrollView(
                      center: _selectedPostSliverKey,
                      physics: const ClampingScrollPhysics(),
                      slivers: [
                        if (_loadError != null)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                            sliver: SliverToBoxAdapter(
                              child: _buildLoadError(),
                            ),
                          ),
                        if ((widget.showRelatedContent ||
                                widget.searchResults != null) &&
                            _selectedPostIndex > 0)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate((
                                context,
                                index,
                              ) {
                                final postIndex =
                                    _selectedPostIndex - index - 1;
                                return _buildTimelinePost(
                                  _authorPosts[postIndex],
                                );
                              }, childCount: _selectedPostIndex),
                            ),
                          ),
                        SliverPadding(
                          key: _selectedPostSliverKey,
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                          sliver: SliverToBoxAdapter(child: _buildPostCard()),
                        ),
                        if ((widget.showRelatedContent ||
                                widget.searchResults != null) &&
                            _selectedPostIndex + 1 < _authorPosts.length)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) => _buildTimelinePost(
                                  _authorPosts[_selectedPostIndex + index + 1],
                                ),
                                childCount:
                                    _authorPosts.length -
                                    _selectedPostIndex -
                                    1,
                              ),
                            ),
                          ),
                        if (widget.showRelatedContent ||
                            widget.searchResults != null)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 18),
                            sliver: SliverToBoxAdapter(
                              child: _buildTimelineFooter(),
                            ),
                          ),
                      ],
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

  Widget _buildHeader() {
    return SizedBox(
      height: 58,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: () => Navigator.pop(context, _postData),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.homeLuxuryTextPrimary,
                size: 19,
              ),
            ),
          ),
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'POST DETAILS',
                style: TextStyle(
                  color: AppColors.homeLuxuryTextPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              ),
              SizedBox(height: 4),
              _HomeAccentLine(),
            ],
          ),
          if (widget.searchResults != null)
            Align(
              alignment: Alignment.centerRight,
              child: PopupMenuButton<bool>(
                tooltip: 'Search result order',
                onSelected: _setSearchOrder,
                itemBuilder: (context) => [
                  CheckedPopupMenuItem<bool>(
                    value: false,
                    checked: !_isRandomSearchOrder,
                    child: const Text('Line by line'),
                  ),
                  CheckedPopupMenuItem<bool>(
                    value: true,
                    checked: _isRandomSearchOrder,
                    child: const Text('Random order'),
                  ),
                ],
                icon: const Icon(
                  Icons.tune_rounded,
                  color: AppColors.homeLuxuryTextPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoadError() {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.homeLuxuryCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.homeLuxuryCardBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.orangeAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _loadError!,
              style: const TextStyle(
                color: AppColors.homeLuxuryTextSecondaryAlt,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _isLoadingPost = true;
                _loadError = null;
              });
              unawaited(_loadInitialData());
            },
            child: const Text(
              'Retry',
              style: TextStyle(color: AppColors.homeLuxuryPurpleLight),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostCard() {
    final userInfo = extractPostUserInfo(_postData['userId']);
    final description = _postData['description']?.toString().trim() ?? '';

    return HomePostCardSurface(
      color: AppColors.homeLuxuryCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAuthorHeader(userInfo, createdAt: _postData['createdAt']),
          if (_mediaItems.isNotEmpty) _buildPostMedia(),
          if (_captionText.isNotEmpty || description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_captionText.isNotEmpty)
                    _PostCaption(
                      text: _captionText,
                      hashtags: _postData['hashtags'],
                      onHashtagTap: _openHashtag,
                      onMentionTap: _openMention,
                    ),
                  if (description.isNotEmpty) ...[
                    if (_captionText.isNotEmpty) const SizedBox(height: 8),
                    Text(
                      description,
                      style: const TextStyle(
                        color: AppColors.homeLuxuryTextSecondaryAlt,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          _buildPostActions(_postData),
        ],
      ),
    );
  }

  String get _captionText =>
      (_postData['caption'] ?? _postData['title'])?.toString().trim() ?? '';

  Widget _buildTimelinePost(Map<String, dynamic> post) {
    final userInfo = extractPostUserInfo(post['userId']);
    final mediaItems = _extractMediaItems(post);
    final caption = (post['caption'] ?? post['title'])?.toString().trim() ?? '';
    final description = post['description']?.toString().trim() ?? '';
    final postId = post['_id']?.toString() ?? post['id']?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: HomePostCardSurface(
        color: AppColors.homeLuxuryCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAuthorHeader(userInfo, createdAt: post['createdAt']),
            if (mediaItems.isNotEmpty) _buildTimelineMedia(mediaItems, postId),
            if (caption.isNotEmpty || description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (caption.isNotEmpty)
                      _PostCaption(
                        text: caption,
                        hashtags: post['hashtags'],
                        onHashtagTap: _openHashtag,
                        onMentionTap: _openMention,
                      ),
                    if (description.isNotEmpty) ...[
                      if (caption.isNotEmpty) const SizedBox(height: 8),
                      Text(
                        description,
                        style: const TextStyle(
                          color: AppColors.homeLuxuryTextSecondaryAlt,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            _buildPostActions(post),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineMedia(List<Map<String, dynamic>> items, String postId) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 5),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                key: ValueKey(postId),
                itemCount: items.length,
                itemBuilder: (context, index) => _buildMediaItem(items[index]),
              ),
              if (items.length > 1)
                Positioned(
                  top: 13,
                  right: 13,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.48),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.13),
                      ),
                    ),
                    child: Text(
                      '${items.length} media',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaItem(Map<String, dynamic> item) {
    final url = getAbsoluteImageUrl(_mediaUrl(item));
    if (url.isEmpty) return _buildMediaFallback();
    if (_isVideo(item)) return _PostDetailVideo(url: url);
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => _buildMediaFallback(),
    );
  }

  Widget _buildTimelineFooter() {
    if (_isLoadingAuthorPosts) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 22),
        child: Center(
          child: CircularProgressIndicator(
            color: AppColors.homeLuxuryPurpleLight,
          ),
        ),
      );
    }

    final error = _authorPostsError;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 24, 12, 30),
        child: Column(
          children: [
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.homeLuxuryTextSecondaryAlt,
                fontSize: 12,
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _isLoadingAuthorPosts = true;
                  _authorPostsError = null;
                });
                unawaited(_loadAuthorPosts());
              },
              child: const Text(
                'Retry',
                style: TextStyle(color: AppColors.homeLuxuryPurpleLight),
              ),
            ),
          ],
        ),
      );
    }

    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Text(
          'No more posts',
          style: TextStyle(
            color: AppColors.homeLuxuryTextMutedAlt,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildAuthorHeader(
    PostUserInfo userInfo, {
    required dynamic createdAt,
  }) {
    final profilePicture = userInfo.profilePicture?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: InkWell(
        onTap: userInfo.userId.isEmpty
            ? null
            : () => _openProfile(userInfo.userId),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.025),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      AppColors.homeLuxuryPurple,
                      AppColors.homeLuxuryPink,
                      AppColors.homeLuxuryOrange,
                    ],
                  ),
                ),
                child: CircleAvatar(
                  backgroundColor: AppColors.homeLuxuryCard,
                  backgroundImage: profilePicture.isEmpty
                      ? null
                      : NetworkImage(getAbsoluteImageUrl(profilePicture)),
                  child: profilePicture.isEmpty
                      ? const Icon(
                          Icons.person_rounded,
                          color: AppColors.homeLuxuryTextSecondaryAlt,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userInfo.username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.homeLuxuryTextPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatTimestamp(createdAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.homeLuxuryTextMutedAlt,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.more_horiz_rounded,
                color: AppColors.homeLuxuryTextSecondaryAlt,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return value?.toString() ?? '';
    final difference = DateTime.now().difference(date.toLocal());
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m ago';
    if (difference.inDays < 1) return '${difference.inHours}h ago';
    if (difference.inDays < 7) return '${difference.inDays}d ago';
    return '${date.toLocal().year}-${date.toLocal().month.toString().padLeft(2, '0')}-${date.toLocal().day.toString().padLeft(2, '0')}';
  }

  Widget _buildPostMedia() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 5),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                onDoubleTap: () => _toggleLike(_postData),
                child: PageView.builder(
                  controller: _mediaController,
                  itemCount: _mediaItems.length,
                  onPageChanged: (index) {
                    setState(() {
                      _currentMediaIndex = index;
                    });
                  },
                  itemBuilder: (context, index) {
                    final item = _mediaItems[index];
                    final url = getAbsoluteImageUrl(_mediaUrl(item));
                    if (url.isEmpty) return _buildMediaFallback();
                    return _isVideo(item)
                        ? _PostDetailVideo(url: url)
                        : Image.network(
                            url,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return Container(
                                color: AppColors.homeLuxuryCardLight,
                                alignment: Alignment.center,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: AppColors.homeLuxuryPurpleLight,
                                  value: progress.expectedTotalBytes == null
                                      ? null
                                      : progress.cumulativeBytesLoaded /
                                            progress.expectedTotalBytes!,
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) =>
                                _buildMediaFallback(),
                          );
                  },
                ),
              ),
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.transparent,
                        Color(0x55000000),
                      ],
                    ),
                  ),
                ),
              ),
              if (_mediaItems.length > 1)
                Positioned(top: 13, right: 13, child: _mediaCounter()),
              if (_mediaItems.length > 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 14,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_mediaItems.length, (index) {
                      final selected = index == _currentMediaIndex;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: selected ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      );
                    }),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mediaCounter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.48),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
      ),
      child: Text(
        '${_currentMediaIndex + 1}/${_mediaItems.length}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildMediaFallback() {
    return Container(
      color: AppColors.homeLuxuryCardLight,
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            color: AppColors.homeLuxuryTextMutedAlt,
            size: 42,
          ),
          SizedBox(height: 10),
          Text(
            'Media could not be loaded',
            style: TextStyle(
              color: AppColors.homeLuxuryTextMutedAlt,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostActions(Map<String, dynamic> post) {
    final isLiked = _isPostLiked(post);
    final isSaved = post['isSaved'] == true;
    final allowComments = post['allowComments'] != false;
    final allowLikes = post['allowLikes'] != false;
    final allowShare = post['allowShare'] != false;

    return HomePostActions(
      isLiked: isLiked,
      isSaved: isSaved,
      likesCount: _numberValue(post['likes'] ?? post['likeCount']),
      commentsCount: _numberValue(
        post['commentsCount'] ??
            post['commentCount'] ??
            _readComments(post).length,
      ),
      savesCount: _numberValue(post['saveCount'] ?? post['saves']),
      sharesCount: _numberValue(post['shareCount'] ?? post['shares']),
      allowComments: allowComments,
      allowLikes: allowLikes,
      allowShare: allowShare,
      onLike: () => _toggleLike(post),
      onComment: () => _openCommentsPopup(post),
      onShare: () => _sharePost(post),
      onSave: () => _savePost(post),
    );
  }

  String _idOf(Map<String, dynamic> post) =>
      post['_id']?.toString() ?? post['id']?.toString() ?? '';

  bool _isPostLiked(Map<String, dynamic> post) {
    if (post['isLiked'] == true) return true;
    final userId = _currentUserId;
    final likedBy = post['likedBy'];
    if (userId == null || userId.isEmpty || likedBy is! List) return false;
    return likedBy.any((item) {
      if (item is Map) {
        return (item['_id'] ?? item['id'])?.toString() == userId;
      }
      return item?.toString() == userId;
    });
  }

  void _applyPostFor(
    Map<String, dynamic> target,
    Map<String, dynamic> incomingPost,
  ) {
    final targetId = _idOf(target);
    if (targetId == _postId) {
      _applyPost(incomingPost);
      return;
    }

    final incoming = Map<String, dynamic>.from(incomingPost);
    if (incoming['userId'] is String && target['userId'] is Map) {
      incoming['userId'] = Map<String, dynamic>.from(target['userId'] as Map);
    }
    setState(() {
      _authorPosts = _authorPosts.map((post) {
        return _idOf(post) == targetId ? {...post, ...incoming} : post;
      }).toList();
    });
  }

  Future<void> _toggleLike(Map<String, dynamic> targetPost) async {
    if (targetPost['allowLikes'] == false) {
      _showMessage('Likes are disabled for this post.');
      return;
    }
    final response = await PostService().likePost(_idOf(targetPost));
    if (!mounted) return;
    if (response.success && response.data != null) {
      _applyPostFor(targetPost, response.data!);
    } else {
      _showMessage(response.error ?? 'Failed to update the like.');
    }
  }

  Future<void> _savePost(Map<String, dynamic> targetPost) async {
    final response = await PostService().savePost(_idOf(targetPost));
    if (!mounted) return;
    final data = response.data;
    if (response.success && data != null) {
      final post = data['post'];
      final updatedPost = post is Map
          ? Map<String, dynamic>.from(post)
          : Map<String, dynamic>.from(targetPost);
      updatedPost['isSaved'] = data['isSaved'] ?? updatedPost['isSaved'];
      updatedPost['saveCount'] = data['saveCount'] ?? updatedPost['saveCount'];
      _applyPostFor(targetPost, {...updatedPost});
    } else {
      _showMessage(response.error ?? 'Failed to save this post.');
    }
  }

  Future<void> _sharePost(Map<String, dynamic> targetPost) async {
    if (targetPost['allowShare'] == false) {
      _showMessage('Sharing is disabled for this post.');
      return;
    }

    final postId = _idOf(targetPost);
    final response = await PostService().sharePost(postId);
    if (!mounted) return;
    if (!response.success) {
      _showMessage(response.error ?? 'Failed to share this post.');
      return;
    }

    final data = response.data;
    if (data != null) {
      final post = data['post'];
      if (post is Map) {
        _applyPostFor(targetPost, Map<String, dynamic>.from(post));
      } else if (data['shareCount'] != null) {
        _applyPostFor(targetPost, {
          ...targetPost,
          'shareCount': data['shareCount'],
        });
      }
    }

    final caption =
        (targetPost['caption'] ?? targetPost['title'])?.toString() ?? '';
    final shareText =
        '${caption.isEmpty ? '' : '$caption\n\n'}See this on YaaroX: https://yaarox.app/post/$postId';
    try {
      await SharePlus.instance.share(ShareParams(text: shareText));
    } catch (error) {
      if (mounted) _showMessage('Unable to open sharing: $error');
    }
  }

  Future<void> _openCommentsPopup(Map<String, dynamic> targetPost) async {
    if (targetPost['allowComments'] == false) {
      _showMessage('Comments are disabled for this post.');
      return;
    }

    final comment = await showHomePostCommentsSheet(
      context: context,
      comments: _readComments(targetPost),
    );
    if (!mounted || comment == null) return;

    final response = await PostService().addComment(_idOf(targetPost), comment);
    if (!mounted) return;
    if (!response.success || response.data == null) {
      _showMessage(response.error ?? 'Failed to add your comment.');
      return;
    }

    _applyPostFor(targetPost, response.data!);
    _showMessage('Comment added.');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openMention(String username) async {
    final response = await UserService().searchUsers(username);
    if (!mounted) return;
    if (!response.success || response.data == null) {
      _showMessage(response.error ?? 'Unable to find @$username.');
      return;
    }

    Map<String, dynamic>? target;
    for (final user in response.data!) {
      if (user['username']?.toString().toLowerCase() ==
          username.toLowerCase()) {
        target = user;
        break;
      }
    }
    final userId = target?['_id']?.toString() ?? target?['id']?.toString();
    if (userId == null || userId.isEmpty) {
      _showMessage('No profile found for @$username.');
      return;
    }
    _openProfile(userId);
  }

  void _openHashtag(String hashtag) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            SearchPage(initialQuery: hashtag, initialSearchType: 'Posts'),
      ),
    );
  }

  void _openProfile(String userId) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfilePage(viewUserId: userId)),
    );
  }
}

class _PostCaption extends StatefulWidget {
  const _PostCaption({
    required this.text,
    required this.hashtags,
    required this.onHashtagTap,
    required this.onMentionTap,
  });

  final String text;
  final dynamic hashtags;
  final ValueChanged<String> onHashtagTap;
  final ValueChanged<String> onMentionTap;

  @override
  State<_PostCaption> createState() => _PostCaptionState();
}

class _PostCaptionState extends State<_PostCaption> {
  static const TextStyle _style = TextStyle(
    color: AppColors.homeLuxuryTextPrimary,
    fontSize: 16,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.25,
    height: 1.3,
  );

  final List<TapGestureRecognizer> _recognizers = [];
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant _PostCaption oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.hashtags != widget.hashtags) {
      _disposeRecognizers();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  List<String> _hashtags() {
    final value = widget.hashtags;
    if (value is Iterable) {
      return value
          .map((item) => item?.toString().trim() ?? '')
          .where((item) => item.isNotEmpty)
          .toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(RegExp(r'[\s,]+'))
          .where((item) => item.isNotEmpty)
          .toList();
    }
    return [];
  }

  TextSpan _buildTextSpan() {
    _disposeRecognizers();
    var text = widget.text;
    final additions = _hashtags()
        .map((tag) => tag.startsWith('#') ? tag : '#$tag')
        .where(
          (tag) =>
              !RegExp(RegExp.escape(tag), caseSensitive: false).hasMatch(text),
        )
        .toList();
    if (additions.isNotEmpty) text = '$text ${additions.join(' ')}';

    final spans = <InlineSpan>[];
    final expression = RegExp(r'([#@][A-Za-z0-9_.]+)');
    var offset = 0;
    for (final match in expression.allMatches(text)) {
      if (match.start > offset) {
        spans.add(TextSpan(text: text.substring(offset, match.start)));
      }
      final token = match.group(0)!;
      final recognizer = TapGestureRecognizer()
        ..onTap = () {
          if (token.startsWith('#')) {
            widget.onHashtagTap(token.substring(1));
          } else {
            widget.onMentionTap(token.substring(1));
          }
        };
      _recognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: token,
          style: const TextStyle(color: AppColors.homeLuxuryPurpleLight),
          recognizer: recognizer,
        ),
      );
      offset = match.end;
    }
    if (offset < text.length) spans.add(TextSpan(text: text.substring(offset)));
    return TextSpan(style: _style, children: spans);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textSpan = _buildTextSpan();
        final painter = TextPainter(
          text: textSpan,
          textDirection: Directionality.of(context),
          maxLines: 3,
          ellipsis: '...',
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              textSpan,
              maxLines: _expanded ? null : 3,
              overflow: _expanded
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
            ),
            if (overflows)
              GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _expanded ? 'Read less' : 'Read more',
                    style: _style.copyWith(
                      color: AppColors.homeLuxuryPurpleLight,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PostDetailVideo extends StatefulWidget {
  const _PostDetailVideo({required this.url});

  final String url;

  @override
  State<_PostDetailVideo> createState() => _PostDetailVideoState();
}

class _PostDetailVideoState extends State<_PostDetailVideo> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (mounted) setState(() {});
    } catch (error) {
      await controller.dispose();
      if (mounted) {
        setState(() {
          _failed = true;
          _controller = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed) {
      return const ColoredBox(
        color: AppColors.homeLuxuryCardLight,
        child: Center(
          child: Icon(
            Icons.videocam_off_outlined,
            color: AppColors.homeLuxuryTextMutedAlt,
            size: 42,
          ),
        ),
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(
        color: AppColors.homeLuxuryCardLight,
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: AppColors.homeLuxuryPurpleLight,
          ),
        ),
      );
    }

    final videoSize = controller.value.size;
    return GestureDetector(
      onTap: () {
        if (controller.value.isPlaying) {
          controller.pause();
        } else {
          controller.play();
        }
        setState(() {});
      },
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: videoSize.width,
              height: videoSize.height,
              child: VideoPlayer(controller),
            ),
          ),
          if (!controller.value.isPlaying)
            const Icon(
              Icons.play_circle_fill_rounded,
              color: Colors.white,
              size: 58,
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
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.homeLuxuryBackground,
            AppColors.homeLuxuryBackgroundSecondary,
            AppColors.homeLuxuryBackground,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}

class _HomeAccentLine extends StatelessWidget {
  const _HomeAccentLine();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 3,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.homeLuxuryPurple, AppColors.homeLuxuryPink],
        ),
        borderRadius: BorderRadius.circular(100),
      ),
    );
  }
}
