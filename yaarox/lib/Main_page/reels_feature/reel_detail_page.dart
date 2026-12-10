import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import 'package:yaarox_app/theme/app_colors.dart';

import '../../Api_services/reel_service.dart';
import '../../Widgets/home_post_comments_sheet.dart';
import '../reels_page.dart';
import 'reel_edit_page.dart';

class ReelDetailPage extends StatefulWidget {
  final Map<String, dynamic> reel;
  final List<Map<String, dynamic>>? searchResults;
  final bool showRelatedContent;

  const ReelDetailPage({
    super.key,
    required this.reel,
    this.searchResults,
    this.showRelatedContent = true,
  });

  @override
  State<ReelDetailPage> createState() => _ReelDetailPageState();
}

class _ReelDetailPageState extends State<ReelDetailPage> {
  late final PageController _pageController;
  VideoPlayerController? _controller;
  late Map<String, dynamic> _reelData;
  List<Map<String, dynamic>> _userReels = [];
  int _selectedReelIndex = 0;
  int _videoGeneration = 0;
  int _reelRequestGeneration = 0;
  final Set<String> _viewRecordedReelIds = {};
  bool _isRandomSearchOrder = false;
  bool _isLoadingReel = true;
  bool _isInitialized = false;
  bool _isLoadingUserReels = true;
  bool _isMuted = true;
  String? _currentUserId;
  String? _videoError;
  String? _reelLoadError;
  String? _userReelsError;

  @override
  void initState() {
    super.initState();
    _reelData = Map<String, dynamic>.from(widget.reel);
    final searchReels = widget.searchResults
        ?.map((reel) => Map<String, dynamic>.from(reel))
        .toList();
    if (searchReels == null) {
      _userReels = [Map<String, dynamic>.from(_reelData)];
      _isLoadingUserReels = widget.showRelatedContent;
    } else {
      _userReels = searchReels;
      _selectedReelIndex = _userReels.indexWhere(
        (reel) => _idOf(reel) == _idOf(_reelData),
      );
      if (_selectedReelIndex < 0) {
        _userReels.add(Map<String, dynamic>.from(_reelData));
        _selectedReelIndex = _userReels.length - 1;
      } else {
        _userReels[_selectedReelIndex] = _mergeReel(
          _userReels[_selectedReelIndex],
          _reelData,
        );
      }
      _isLoadingUserReels = false;
    }
    _pageController = PageController(initialPage: _selectedReelIndex);
    unawaited(_loadInitialReel());
    if (widget.showRelatedContent && widget.searchResults == null) {
      unawaited(_loadUserReels());
    }
    unawaited(_loadCurrentUserId());
  }

  @override
  void dispose() {
    _videoGeneration++;
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onPlaybackProgress);
      unawaited(controller.dispose());
    }
    _pageController.dispose();
    super.dispose();
  }

  String _idOf(Map<String, dynamic> reel) =>
      reel['_id']?.toString() ?? reel['id']?.toString() ?? '';

  Map<String, dynamic> _userOf(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  String _authorId(Map<String, dynamic> reel) {
    final userId = reel['userId'];
    if (userId is Map) {
      return userId['_id']?.toString() ?? userId['id']?.toString() ?? '';
    }
    return userId?.toString() ?? '';
  }

  Map<String, dynamic> _mergeReel(
    Map<String, dynamic> existing,
    Map<String, dynamic> incoming,
  ) {
    final merged = {...existing, ...incoming};
    if (incoming['userId'] is String && existing['userId'] is Map) {
      merged['userId'] = Map<String, dynamic>.from(existing['userId'] as Map);
    }
    return merged;
  }

  void _applyReelData(Map<String, dynamic> incoming) {
    final updated = _mergeReel(_reelData, incoming);
    final reelId = _idOf(updated);
    setState(() {
      _reelData = updated;
      _userReels = _userReels
          .map(
            (reel) => _idOf(reel) == reelId ? _mergeReel(reel, updated) : reel,
          )
          .toList();
    });
  }

  Future<void> _loadInitialReel() async {
    final request = ++_reelRequestGeneration;
    final reelId = _idOf(_reelData);
    if (reelId.isEmpty) {
      setState(() {
        _reelLoadError = 'This reel does not have a valid ID.';
      });
      await _initializeVideo();
      return;
    }

    final response = await ReelService().getReel(reelId);
    if (!mounted || request != _reelRequestGeneration) return;

    final data = response.data;
    if (response.success && data != null && _idOf(data) == reelId) {
      _applyReelData(data);
      setState(() {
        _reelLoadError = null;
      });
    } else {
      setState(() {
        _reelLoadError =
            response.error ?? 'Unable to refresh this reel right now.';
      });
    }

    await _initializeVideo();
  }

  Future<void> _loadUserReels() async {
    if (!widget.showRelatedContent || widget.searchResults != null) return;
    final authorId = _authorId(_reelData);
    if (authorId.isEmpty) {
      setState(() {
        _isLoadingUserReels = false;
        _userReelsError = 'Could not identify the reel author.';
      });
      return;
    }

    final response = await ReelService().getUserReels(
      authorId,
      forceRefresh: true,
    );
    if (!mounted) return;

    if (!response.success || response.data == null) {
      setState(() {
        _isLoadingUserReels = false;
        _userReelsError = response.error ?? 'Unable to load more reels.';
      });
      return;
    }

    final reels = response.data!
        .map((reel) => Map<String, dynamic>.from(reel))
        .toList();
    final selectedId = _idOf(_reelData);
    var selectedIndex = reels.indexWhere((reel) => _idOf(reel) == selectedId);

    if (selectedIndex >= 0) {
      reels[selectedIndex] = _mergeReel(reels[selectedIndex], _reelData);
    } else {
      final selectedDate = DateTime.tryParse(
        _reelData['createdAt']?.toString() ?? '',
      );
      final insertionIndex = selectedDate == null
          ? -1
          : reels.indexWhere((reel) {
              final reelDate = DateTime.tryParse(
                reel['createdAt']?.toString() ?? '',
              );
              return reelDate != null && reelDate.isBefore(selectedDate);
            });
      selectedIndex = insertionIndex < 0 ? reels.length : insertionIndex;
      reels.insert(selectedIndex, Map<String, dynamic>.from(_reelData));
    }

    setState(() {
      _userReels = reels;
      _selectedReelIndex = selectedIndex;
      _isLoadingUserReels = false;
      _userReelsError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pageController.hasClients) {
        _pageController.jumpToPage(selectedIndex);
      }
    });
  }

  void _setSearchOrder(bool randomOrder) {
    final searchResults = widget.searchResults;
    if (searchResults == null) return;

    final selectedId = _idOf(_reelData);
    final reels = searchResults
        .map((reel) => Map<String, dynamic>.from(reel))
        .toList();
    if (randomOrder) reels.shuffle();

    var selectedIndex = reels.indexWhere((reel) => _idOf(reel) == selectedId);
    if (selectedIndex < 0) {
      reels.add(Map<String, dynamic>.from(_reelData));
      selectedIndex = reels.length - 1;
    } else {
      reels[selectedIndex] = _mergeReel(reels[selectedIndex], _reelData);
    }

    setState(() {
      _userReels = reels;
      _selectedReelIndex = selectedIndex;
      _isLoadingUserReels = false;
      _userReelsError = null;
      _isRandomSearchOrder = randomOrder;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pageController.hasClients) {
        _pageController.jumpToPage(selectedIndex);
      }
    });
  }

  void _handleSearchMenu(String action) {
    switch (action) {
      case 'line_by_line':
        _setSearchOrder(false);
        break;
      case 'random':
        _setSearchOrder(true);
        break;
    }
  }

  Future<void> _openInReels() async {
    final controller = _controller;
    if (controller?.value.isPlaying == true) await controller!.pause();
    if (!mounted) return;

    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ReelsPage(initialReel: _reelData)),
    );

    if (mounted && controller?.value.isInitialized == true) {
      await controller!.play();
    }
  }

  void _handlePageChanged(int index) {
    if (index >= _userReels.length) {
      final controller = _controller;
      if (controller?.value.isPlaying == true) {
        unawaited(
          controller!.pause().then((_) {
            if (mounted) setState(() {});
          }),
        );
      }
      return;
    }

    final reel = _userReels[index];
    if (_idOf(reel) == _idOf(_reelData)) {
      final controller = _controller;
      if (controller?.value.isInitialized == true &&
          controller?.value.isPlaying != true) {
        unawaited(
          controller!.play().then((_) {
            if (mounted) setState(() {});
          }),
        );
      }
      return;
    }

    unawaited(_selectReel(reel, index));
  }

  Future<void> _selectReel(Map<String, dynamic> reel, int index) async {
    final reelId = _idOf(reel);
    if (reelId.isEmpty || reelId == _idOf(_reelData)) return;

    final request = ++_reelRequestGeneration;
    _videoGeneration++;
    final previousController = _controller;
    setState(() {
      _reelData = Map<String, dynamic>.from(reel);
      _selectedReelIndex = index;
      _controller = null;
      _isInitialized = false;
      _isLoadingReel = true;
      _videoError = null;
      _reelLoadError = null;
    });

    if (previousController != null) {
      previousController.removeListener(_onPlaybackProgress);
      await previousController.dispose();
    }
    if (!mounted || request != _reelRequestGeneration) return;

    final response = await ReelService().getReel(reelId);
    if (!mounted || request != _reelRequestGeneration) return;
    if (response.success &&
        response.data != null &&
        _idOf(response.data!) == reelId) {
      _applyReelData(response.data!);
    } else {
      setState(() {
        _reelLoadError =
            response.error ?? 'The server returned a different reel.';
      });
    }

    await _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    final videoUrl = _reelData['videoUrl']?.toString().trim() ?? '';
    final generation = ++_videoGeneration;

    if (videoUrl.isEmpty) {
      setState(() {
        _isInitialized = false;
        _isLoadingReel = false;
        _videoError = 'No video is available for this reel.';
      });
      return;
    }

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(_toAbsoluteUrl(videoUrl)),
    );
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || generation != _videoGeneration) return;

      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0 : 1);
      controller.addListener(_onPlaybackProgress);
      await controller.play();
      if (!mounted || generation != _videoGeneration) return;

      setState(() {
        _isInitialized = true;
        _isLoadingReel = false;
        _videoError = null;
      });
    } catch (error) {
      if (!mounted || generation != _videoGeneration) return;
      await controller.dispose();
      if (!mounted || generation != _videoGeneration) return;
      setState(() {
        _controller = null;
        _isInitialized = false;
        _isLoadingReel = false;
        _videoError = 'Unable to play this reel: $error';
      });
    }
  }

  void _onPlaybackProgress() {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        !controller.value.isPlaying ||
        controller.value.position < const Duration(seconds: 1)) {
      return;
    }

    final reelId = _idOf(_reelData);
    if (reelId.isNotEmpty && _viewRecordedReelIds.add(reelId)) {
      unawaited(_recordReelView(reelId, 1));
    }
  }

  Future<void> _recordReelView(String reelId, int duration) async {
    if (reelId.isEmpty) return;
    final response = await ReelService().recordReelView(
      reelId,
      duration: duration,
    );
    if (!mounted ||
        !response.success ||
        response.data == null ||
        reelId != _idOf(_reelData)) {
      return;
    }
    _applyReelData(response.data!);
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleMute() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final nextMuted = !_isMuted;
    await controller.setVolume(nextMuted ? 0 : 1);
    if (mounted) setState(() => _isMuted = nextMuted);
  }

  Future<void> _openEditorPage() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ReelEditorPage(reel: _reelData)),
    );
  }

  String _toAbsoluteUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://localhost') ||
        trimmed.startsWith('https://localhost') ||
        trimmed.startsWith('http://127.0.0.1') ||
        trimmed.startsWith('https://127.0.0.1')) {
      return trimmed
          .replaceFirst('http://localhost', 'http://10.0.2.2')
          .replaceFirst('https://localhost', 'http://10.0.2.2')
          .replaceFirst('http://127.0.0.1', 'http://10.0.2.2')
          .replaceFirst('https://127.0.0.1', 'http://10.0.2.2');
    }
    if (trimmed.startsWith('http')) return trimmed;
    if (trimmed.startsWith('/')) return 'http://10.0.2.2:5000$trimmed';
    return 'http://10.0.2.2:5000/$trimmed';
  }

  int _countValue(dynamic value) {
    if (value is num) return value.toInt();
    if (value is List) return value.length;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _dateLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final localDate = date.toLocal();
    return '${localDate.day}/${localDate.month}/${localDate.year}';
  }

  String _captionFor(Map<String, dynamic> reel) =>
      (reel['caption'] ?? reel['title'])?.toString().trim() ?? '';

  String _thumbnailFor(Map<String, dynamic> reel) {
    final value =
        reel['thumbnail'] ?? reel['thumbnailUrl'] ?? reel['coverImage'];
    return value?.toString().trim() ?? '';
  }

  Future<void> _loadCurrentUserId() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _currentUserId = preferences.getString('userId');
    });
  }

  bool _isReelLiked() {
    if (_reelData['isLiked'] == true) return true;
    final userId = _currentUserId;
    final likedBy = _reelData['likedBy'];
    if (userId == null || userId.isEmpty || likedBy is! List) return false;
    return likedBy.any((value) {
      if (value is Map) {
        return (value['_id'] ?? value['id'])?.toString() == userId;
      }
      return value?.toString() == userId;
    });
  }

  bool _isActionAllowed(String field) {
    final value = _reelData[field];
    return value != false && value?.toString().toLowerCase() != 'false';
  }

  Future<void> _toggleLike() async {
    if (!_isActionAllowed('allowLikes')) {
      _showMessage('Likes are disabled for this reel.');
      return;
    }

    final reelId = _idOf(_reelData);
    final response = await ReelService().likeReel(reelId);
    if (!mounted) return;
    if (response.success && response.data != null) {
      _applyReelData(response.data!);
    } else {
      _showMessage(response.error ?? 'Failed to update the like.');
    }
  }

  Future<void> _openComments() async {
    if (!_isActionAllowed('allowComments')) {
      _showMessage('Comments are disabled for this reel.');
      return;
    }

    final comment = await showHomePostCommentsSheet(
      context: context,
      comments: _readComments(_reelData),
    );
    if (!mounted || comment == null) return;

    final response = await ReelService().addComment(_idOf(_reelData), comment);
    if (!mounted) return;
    if (response.success && response.data != null) {
      _applyReelData(response.data!);
      _showMessage('Comment added.');
    } else {
      _showMessage(response.error ?? 'Failed to add your comment.');
    }
  }

  Future<void> _shareReel() async {
    if (!_isActionAllowed('allowShare')) {
      _showMessage('Sharing is disabled for this reel.');
      return;
    }

    final reelId = _idOf(_reelData);
    if (reelId.isEmpty) return;

    final caption = _captionFor(_reelData);
    final text =
        '${caption.isEmpty ? '' : '$caption\n\n'}'
        'See this reel on YaaroX: https://yaarox.app/reel/$reelId';
    try {
      await SharePlus.instance.share(ShareParams(text: text));
      if (!mounted) return;

      final response = await ReelService().shareReel(reelId);
      if (!mounted) return;
      if (!response.success || response.data == null) {
        _showMessage(response.error ?? 'Failed to share this reel.');
        return;
      }

      final data = response.data!;
      final reel = data['reel'];
      if (reel is Map) {
        _applyReelData(Map<String, dynamic>.from(reel));
      } else {
        _applyReelData({
          'shareCount':
              data['shareCount'] ??
              _countValue(_reelData['shareCount'] ?? _reelData['shares']) + 1,
        });
      }
    } catch (error) {
      if (mounted) _showMessage('Unable to share this reel: $error');
    }
  }

  Future<void> _toggleSave() async {
    final reelId = _idOf(_reelData);
    if (reelId.isEmpty) return;

    final response = await ReelService().saveReel(reelId);
    if (!mounted) return;

    final responseData = response.data;
    final nestedData = responseData?['data'];
    final data = nestedData is Map
        ? Map<String, dynamic>.from(nestedData)
        : responseData;
    if (!response.success || data == null || data['isSaved'] is! bool) {
      _showMessage(response.error ?? 'Could not confirm reel save status.');
      return;
    }

    _applyReelData({
      'isSaved': data['isSaved'],
      'saveCount': data['saveCount'] ?? data['saves'] ?? data['save_count'],
    });
  }

  List<dynamic> _readComments(Map<String, dynamic> reel) {
    final comments = reel['comments'];
    return comments is List ? List<dynamic>.from(comments) : <dynamic>[];
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.pop(context, _reelData);
      },
      child: Scaffold(
        backgroundColor: AppColors.homeLuxuryBackground,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.homeLuxuryBackground,
                AppColors.homeLuxuryBackgroundSecondary,
                Color(0xFF090B14),
              ],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHeader(),
                if (_isLoadingReel)
                  const LinearProgressIndicator(
                    minHeight: 2,
                    color: AppColors.homeLuxuryPurpleLight,
                    backgroundColor: Colors.transparent,
                  ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const ClampingScrollPhysics(),
                    scrollDirection: Axis.vertical,
                    itemCount:
                        _userReels.length +
                        ((widget.showRelatedContent ||
                                    widget.searchResults != null) &&
                                !_isLoadingUserReels
                            ? 1
                            : 0),
                    onPageChanged: _handlePageChanged,
                    itemBuilder: (context, index) {
                      if (index >= _userReels.length) {
                        return Center(child: _buildTimelineFooter());
                      }
                      if (index == _selectedReelIndex) {
                        return _buildSelectedReel();
                      }
                      return _buildReelPreview(_userReels[index], index);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return SizedBox(
      height: 58,
      child: Row(
        children: [
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.pop(context, _reelData),
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: AppColors.homeLuxuryTextPrimary,
            ),
          ),
          const SizedBox(width: 4),
          const Text(
            'REEL DETAILS',
            style: TextStyle(
              color: AppColors.homeLuxuryTextPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.3,
            ),
          ),
          const Spacer(),
          if (widget.searchResults != null) ...[
            ElevatedButton.icon(
              onPressed: () => unawaited(_openInReels()),
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: const Text('Reels'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.homeLuxuryPurpleLight,
                foregroundColor: Colors.white,
                minimumSize: const Size(82, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 6),
            PopupMenuButton<String>(
              tooltip: 'Filter search results',
              color: AppColors.homeLuxuryCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.homeLuxuryCardBorder),
              ),
              onSelected: _handleSearchMenu,
              itemBuilder: (context) => [
                CheckedPopupMenuItem<String>(
                  value: 'line_by_line',
                  checked: !_isRandomSearchOrder,
                  child: const Text(
                    'Line by line',
                    style: TextStyle(color: AppColors.homeLuxuryTextPrimary),
                  ),
                ),
                CheckedPopupMenuItem<String>(
                  value: 'random',
                  checked: _isRandomSearchOrder,
                  child: const Text(
                    'Random order',
                    style: TextStyle(color: AppColors.homeLuxuryTextPrimary),
                  ),
                ),
              ],
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.homeLuxuryCard,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AppColors.homeLuxuryCardBorder),
                ),
                child: const Icon(
                  Icons.filter_list_rounded,
                  color: AppColors.homeLuxuryPurpleLight,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ] else
            const SizedBox(width: 16),
        ],
      ),
    );
  }

  Widget _buildSelectedReel() {
    final user = _userOf(_reelData['userId']);
    final username = user['username']?.toString() ?? 'YaaroX User';
    final profilePicture = user['profilePicture']?.toString() ?? '';
    final caption = _captionFor(_reelData);
    final description = _reelData['description']?.toString().trim() ?? '';
    final comments = _countValue(
      _reelData['commentsCount'] ??
          _reelData['commentCount'] ??
          _reelData['comments'],
    );
    final likes = _countValue(
      _reelData['likes'] ?? _reelData['likeCount'] ?? _reelData['likedBy'],
    );
    final shares = _countValue(
      _reelData['shareCount'] ??
          _reelData['shares'] ??
          _reelData['share_count'],
    );
    final saves = _countValue(
      _reelData['saveCount'] ?? _reelData['saves'] ?? _reelData['save_count'],
    );
    final views = _countValue(_reelData['views'] ?? _reelData['viewCount']);
    final duration = _countValue(
      _reelData['duration'] ??
          (_controller?.value.isInitialized == true
              ? _controller!.value.duration.inSeconds
              : 0),
    );
    final isLiked = _isReelLiked();
    final isSaved = _reelData['isSaved'] == true;
    final allowLikes = _isActionAllowed('allowLikes');
    final allowComments = _isActionAllowed('allowComments');
    final allowShare = _isActionAllowed('allowShare');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _togglePlayback,
      child: ClipRRect(
        borderRadius: BorderRadius.zero,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildVideoSurface(),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.42),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.80),
                  ],
                  stops: const [0, 0.22, 0.53, 1],
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 14,
              child: Row(
                children: [
                  _buildGlassPill(
                    icon: Icons.play_circle_fill_rounded,
                    label: 'REEL',
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: _controller?.value.isPlaying == true
                        ? 'Pause'
                        : 'Play',
                    onPressed: _togglePlayback,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.42),
                      foregroundColor: Colors.white,
                      fixedSize: const Size(38, 38),
                    ),
                    icon: Icon(
                      _controller?.value.isPlaying == true
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: _isMuted ? 'Unmute' : 'Mute',
                onPressed: _toggleMute,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.42),
                  foregroundColor: Colors.white,
                ),
                icon: Icon(
                  _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                ),
              ),
            ),
            if (_isLoadingReel)
              const Center(
                child: CircularProgressIndicator(
                  color: AppColors.homeLuxuryPurpleLight,
                ),
              )
            else if (_videoError != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Text(
                    _videoError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              )
            else if (_controller?.value.isPlaying != true)
              Center(
                child: IconButton.filled(
                  onPressed: _togglePlayback,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    foregroundColor: Colors.white,
                    fixedSize: const Size(72, 72),
                  ),
                  iconSize: 42,
                  icon: const Icon(Icons.play_arrow_rounded),
                ),
              ),
            Positioned(
              left: 12,
              right: 72,
              bottom: 22,
              child: Container(
                padding: const EdgeInsets.fromLTRB(13, 12, 12, 11),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 19,
                          backgroundColor: AppColors.homeLuxuryCardLight,
                          backgroundImage: profilePicture.isEmpty
                              ? null
                              : NetworkImage(_toAbsoluteUrl(profilePicture)),
                          child: profilePicture.isEmpty
                              ? const Icon(
                                  Icons.person_rounded,
                                  color: AppColors.homeLuxuryTextSecondaryAlt,
                                  size: 19,
                                )
                              : null,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '@$username',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _dateLabel(_reelData['createdAt']),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (caption.isNotEmpty || description.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      if (caption.isNotEmpty)
                        Text(
                          caption,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            height: 1.3,
                          ),
                        ),
                      if (description.isNotEmpty) ...[
                        if (caption.isNotEmpty) const SizedBox(height: 4),
                        Text(
                          description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 8),
                    Text(
                      '$views views  ·  ${duration}s',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_reelLoadError != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        _reelLoadError!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                        ),
                      ),
                    ],
                    const SizedBox(height: 9),
                    SizedBox(
                      height: 34,
                      child: ElevatedButton.icon(
                        onPressed: _openEditorPage,
                        icon: const Icon(Icons.content_cut_rounded, size: 16),
                        label: const Text('Cut Reel'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.luxuryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 26,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: allowLikes ? 1 : 0.45,
                    child: _buildActionButton(
                      onTap: () => unawaited(_toggleLike()),
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Icon(
                          isLiked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          key: ValueKey(isLiked),
                          color: isLiked ? Colors.redAccent : Colors.white,
                          size: 27,
                        ),
                      ),
                      label: likes > 0 ? '$likes' : 'Like',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Opacity(
                    opacity: allowComments ? 1 : 0.45,
                    child: _buildActionButton(
                      onTap: () => unawaited(_openComments()),
                      icon: const Icon(
                        Icons.mode_comment_outlined,
                        color: Colors.white,
                        size: 25,
                      ),
                      label: comments > 0 ? '$comments' : 'Comment',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Opacity(
                    opacity: allowShare ? 1 : 0.45,
                    child: _buildActionButton(
                      onTap: () => unawaited(_shareReel()),
                      icon: const Icon(
                        Icons.near_me_outlined,
                        color: Colors.white,
                        size: 25,
                      ),
                      label: shares > 0 ? '$shares' : 'Share',
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildActionButton(
                    onTap: () => unawaited(_toggleSave()),
                    labelColor: isSaved
                        ? AppColors.midnightTextSecondary
                        : Colors.white,
                    icon: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        key: ValueKey(isSaved),
                        color: isSaved
                            ? AppColors.midnightTextSecondary
                            : Colors.white,
                        size: 25,
                      ),
                    ),
                    label: saves > 0 ? '$saves' : (isSaved ? 'Saved' : 'Save'),
                  ),
                ],
              ),
            ),
            if (_controller?.value.isInitialized == true)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: VideoProgressIndicator(
                  _controller!,
                  allowScrubbing: true,
                  padding: EdgeInsets.zero,
                  colors: VideoProgressColors(
                    playedColor: AppColors.homeLuxuryPurpleLight,
                    bufferedColor: Colors.white.withValues(alpha: 0.32),
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoSurface() {
    final controller = _controller;
    if (_isInitialized &&
        controller != null &&
        controller.value.isInitialized) {
      final size = controller.value.size;
      return FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.width > 0 ? size.width : 360,
          height: size.height > 0 ? size.height : 640,
          child: VideoPlayer(controller),
        ),
      );
    }

    final thumbnail = _thumbnailFor(_reelData);
    if (thumbnail.isNotEmpty) {
      return Image.network(
        _toAbsoluteUrl(thumbnail),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildVideoPlaceholder(),
      );
    }
    return _buildVideoPlaceholder();
  }

  Widget _buildVideoPlaceholder() {
    return Container(
      color: AppColors.homeLuxuryBackgroundSecondary,
      alignment: Alignment.center,
      child: Icon(
        _videoError == null
            ? Icons.movie_creation_outlined
            : Icons.videocam_off_rounded,
        color: AppColors.homeLuxuryPurpleLight,
        size: 62,
      ),
    );
  }

  Widget _buildReelPreview(Map<String, dynamic> reel, int index) {
    final user = _userOf(reel['userId']);
    final username = user['username']?.toString() ?? 'YaaroX User';
    final caption = _captionFor(reel);
    final thumbnail = _thumbnailFor(reel);

    return ClipRRect(
      borderRadius: BorderRadius.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: thumbnail.isEmpty
                ? _buildVideoPlaceholder()
                : Image.network(
                    _toAbsoluteUrl(thumbnail),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _buildVideoPlaceholder(),
                  ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.20),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.82),
                  ],
                  stops: const [0, 0.35, 1],
                ),
              ),
            ),
          ),
          Positioned(
            top: 15,
            left: 15,
            child: _buildGlassPill(
              icon: Icons.play_circle_outline_rounded,
              label: index < _selectedReelIndex ? 'PREVIOUS' : 'NEXT',
            ),
          ),
          const Center(
            child: Icon(
              Icons.play_circle_fill_rounded,
              color: Colors.white,
              size: 58,
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '@$username',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassPill({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required Widget icon,
    required String label,
    required VoidCallback onTap,
    Color labelColor = AppColors.midnightTextPrimary,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 54,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 40, height: 32, child: Center(child: icon)),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: labelColor,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineFooter() {
    if (_isLoadingUserReels) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: CircularProgressIndicator(
            color: AppColors.homeLuxuryPurpleLight,
          ),
        ),
      );
    }

    final error = _userReelsError;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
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
                  _isLoadingUserReels = true;
                  _userReelsError = null;
                });
                unawaited(_loadUserReels());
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
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: Text(
          'No more reels',
          style: TextStyle(
            color: AppColors.homeLuxuryTextMutedAlt,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
