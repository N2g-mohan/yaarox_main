import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';
import '../../Api_services/story_service.dart';
import '../../Repositories/story_local_store.dart';
import '../friends_page.dart';

class StoryUploadPage extends StatefulWidget {
  final File mediaFile;

  const StoryUploadPage({super.key, required this.mediaFile});

  @override
  State<StoryUploadPage> createState() => _StoryUploadPageState();
}

class _StoryUploadPageState extends State<StoryUploadPage> {
  late final bool _isVideo;
  VideoPlayerController? _videoController;
  bool _isReady = false;
  bool _isPublishing = false;
  bool _showText = false;
  bool _showMusic = false;
  bool _allowReplies = true;
  bool _closeFriendsOnly = false;
  int _expiryHours = 24;
  final TextEditingController _textController = TextEditingController();

  static const _background = AppColors.storyUploadBackgroundDeepBlack;
  static const _surface = AppColors.storyUploadSurfaceDarkBlue;
  static const _purple = AppColors.luxuryPurple;
  static const _pink = AppColors.storyUploadAccentPurple;

  @override
  void initState() {
    super.initState();
    _isVideo = _looksLikeVideo(widget.mediaFile.path);
    if (_isVideo) {
      _videoController = VideoPlayerController.file(widget.mediaFile)
        ..initialize().then((_) {
          if (!mounted) return;
          setState(() => _isReady = true);
          _videoController!
            ..setLooping(true)
            ..play();
        });
    } else {
      _isReady = true;
    }
  }

  bool _looksLikeVideo(String path) {
    final lower = path.toLowerCase();
    return RegExp(
          r'\.(mp4|mov|m4v|avi|mkv|webm)$',
          caseSensitive: false,
        ).hasMatch(lower) ||
        lower.contains('video') ||
        lower.contains('.mp4') ||
        lower.contains('.mov');
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _publishStory() async {
    if (!_isReady || _isPublishing) return;
    setState(() => _isPublishing = true);

    final response = await StoryService().uploadStory(
      widget.mediaFile,
      expiresInHours: _expiryHours,
    );

    if (response.success &&
        response.data != null &&
        response.data!.isNotEmpty) {
      await StoryLocalStore.add(response.data!);

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const FriendsPage()),
        (route) => false,
      );
      return;
    }

    if (!mounted) return;
    if (!response.success || response.data == null || response.data!.isEmpty) {
      setState(() => _isPublishing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.error ?? 'Unable to post story')),
      );
      return;
    }
  }

  void _toggleText() {
    setState(() => _showText = !_showText);
  }

  @override
  Widget build(BuildContext context) {
    final keyboardIsOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildPreview(),
                      _buildPreviewScrim(),
                      if (_showText) _buildTextOverlay(),
                      _buildSideToolbar(),
                      if (!_isReady)
                        const Center(
                          child: CircularProgressIndicator(color: _purple),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (!keyboardIsOpen) _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: _surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            _circleButton(
              Icons.arrow_back_rounded,
              () => Navigator.pop(context),
            ),
            const Spacer(),
            const Text(
              'Create story',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.2,
              ),
            ),
            const Spacer(),
            const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    if (_isVideo && _videoController != null && _isReady) {
      return FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: _videoController!.value.size.width,
          height: _videoController!.value.size.height,
          child: VideoPlayer(_videoController!),
        ),
      );
    }

    return Image.file(widget.mediaFile, fit: BoxFit.cover);
  }

  Widget _buildTextOverlay() {
    return Positioned(
      left: 22,
      right: 22,
      bottom: 28,
      child: TextField(
        controller: _textController,
        autofocus: true,
        maxLines: 3,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          shadows: [Shadow(color: Colors.black, blurRadius: 8)],
        ),
        decoration: const InputDecoration(
          hintText: 'Write something...',
          hintStyle: TextStyle(color: Colors.white70),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildPreviewScrim() {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.30),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.38),
            ],
            stops: const [0, 0.48, 1],
          ),
        ),
      ),
    );
  }

  Widget _buildSideToolbar() {
    final tools = [
      (Icons.text_fields_rounded, 'Text', _toggleText),
      (Icons.emoji_emotions_outlined, 'Sticker', () {}),
      (
        Icons.music_note_rounded,
        'Music',
        () => setState(() => _showMusic = !_showMusic),
      ),
      (Icons.brush_rounded, 'Draw', () {}),
      (Icons.auto_awesome_rounded, 'Effects', () {}),
      (Icons.image_outlined, 'Background', () {}),
    ];

    return Positioned(
      top: 0,
      right: 2,
      bottom: 0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final railHeight = math.min(424.0, constraints.maxHeight);
          return Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 96,
              height: railHeight,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                ),
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ...tools.map((tool) {
                        final active =
                            (tool.$2 == 'Text' && _showText) ||
                            (tool.$2 == 'Music' && _showMusic);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: _storyToolButton(
                            tool.$1,
                            tool.$2,
                            tool.$3,
                            active: active,
                          ),
                        );
                      }),
                      _storyToolButton(
                        Icons.tune_rounded,
                        'Story settings',
                        _showStorySettings,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _storyToolButton(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool active = false,
  }) {
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 92,
          height: 56,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: active
                      ? const LinearGradient(
                          colors: [_purple, _pink],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.20),
                            Colors.black.withValues(alpha: 0.58),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: active ? 0.45 : 0.22),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (active ? _pink : Colors.black).withValues(
                        alpha: active ? 0.40 : 0.28,
                      ),
                      blurRadius: active ? 14 : 8,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 17),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(color: Colors.black87, blurRadius: 5)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showStorySettings() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              decoration: const BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Story settings',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Allow replies',
                        style: TextStyle(color: Colors.white),
                      ),
                      value: _allowReplies,
                      onChanged: (value) {
                        setSheetState(() => _allowReplies = value);
                        setState(() => _allowReplies = value);
                      },
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Close friends only',
                        style: TextStyle(color: Colors.white),
                      ),
                      value: _closeFriendsOnly,
                      onChanged: (value) {
                        setSheetState(() => _closeFriendsOnly = value);
                        setState(() => _closeFriendsOnly = value);
                      },
                    ),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Auto-delete story after',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final hours in [6, 12, 24])
                            ChoiceChip(
                              label: Text('${hours}h'),
                              selected: _expiryHours == hours,
                              onSelected: (_) {
                                setSheetState(() => _expiryHours = hours);
                                setState(() => _expiryHours = hours);
                              },
                            ),
                          ChoiceChip(
                            label: Text(
                              [6, 12, 24].contains(_expiryHours)
                                  ? 'Custom'
                                  : '${_expiryHours}h custom',
                            ),
                            selected: ![6, 12, 24].contains(_expiryHours),
                            onSelected: (_) => _chooseCustomExpiry(
                              sheetContext,
                              setSheetState,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _chooseCustomExpiry(
    BuildContext sheetContext,
    StateSetter setSheetState,
  ) async {
    final controller = TextEditingController(text: '48');
    final value = await showDialog<int>(
      context: sheetContext,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surface,
          title: const Text(
            'Custom expiry (hours)',
            style: TextStyle(color: Colors.white),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: '1 to 168 hours',
              hintStyle: TextStyle(color: Colors.white54),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final hours = int.tryParse(controller.text.trim());
                if (hours != null && hours >= 1 && hours <= 168) {
                  Navigator.pop(dialogContext, hours);
                }
              },
              child: const Text('Apply'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (value == null || !mounted) return;
    setSheetState(() => _expiryHours = value);
    setState(() => _expiryHours = value);
  }

  Widget _buildBottomBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.09),
                    _surface.withValues(alpha: 0.94),
                  ],
                ),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [_purple, _pink]),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Your story',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.lock_outline_rounded,
                    color: Colors.white.withValues(alpha: 0.42),
                    size: 15,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 112,
            height: 46,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_purple, _pink],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(17),
                boxShadow: [
                  BoxShadow(
                    color: _pink.withValues(alpha: 0.30),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: FilledButton.icon(
                onPressed: _isReady && !_isPublishing ? _publishStory : null,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  disabledForegroundColor: Colors.white54,
                  elevation: 0,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text(
                  _isPublishing ? 'Posting' : 'Post story',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleButton(IconData icon, VoidCallback onTap) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, color: Colors.white),
      style: IconButton.styleFrom(
        backgroundColor: _surface,
        shape: const CircleBorder(),
      ),
    );
  }
}

class StoryMediaPickerPage extends StatefulWidget {
  const StoryMediaPickerPage({super.key});

  @override
  State<StoryMediaPickerPage> createState() => _StoryMediaPickerPageState();
}

class _StoryMediaPickerPageState extends State<StoryMediaPickerPage> {
  final Color _background = AppColors.storyUploadBackgroundDeepBlack;
  final Color _surface = AppColors.storyUploadSurfaceDarkBlue;
  final Color _purple = AppColors.luxuryPurple;
  final Color _pink = AppColors.storyUploadAccentPurple;

  bool _loading = true;
  List<AssetEntity> _assets = const [];

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  Future<void> _loadAssets() async {
    final permission = await PhotoManager.requestPermissionExtend();
    if (!permission.isAuth) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gallery permission is required')),
      );
      Navigator.pop(context);
      return;
    }

    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.common,
    );
    final recent = albums.isNotEmpty ? albums.first : null;
    if (recent == null) {
      if (!mounted) return;
      setState(() => _loading = false);
      return;
    }

    final albumAssets = await recent.getAssetListPaged(page: 0, size: 80);
    if (!mounted) return;
    setState(() {
      _assets = albumAssets;
      _loading = false;
    });
  }

  Future<void> _openUpload(AssetEntity asset) async {
    final file = await asset.file;
    if (file == null || !mounted) return;

    final storyPath = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => StoryUploadPage(mediaFile: file)),
    );

    if (storyPath != null && storyPath.isNotEmpty && mounted) {
      Navigator.pop(context, storyPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Add to story',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.account_circle_outlined,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Recents',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.luxuryPurple,
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 0.78,
                          ),
                      itemCount: _assets.length,
                      itemBuilder: (context, index) {
                        final asset = _assets[index];
                        final isVideo = asset.type == AssetType.video;
                        return GestureDetector(
                          onTap: () => _openUpload(asset),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                FutureBuilder<Uint8List?>(
                                  future: isVideo
                                      ? asset.thumbnailDataWithSize(
                                          const ThumbnailSize(80, 80),
                                        )
                                      : asset.thumbnailData,
                                  builder: (context, snapshot) {
                                    if (snapshot.hasData &&
                                        snapshot.data != null) {
                                      return Image.memory(
                                        snapshot.data!,
                                        fit: BoxFit.cover,
                                      );
                                    }
                                    return Container(color: _surface);
                                  },
                                ),
                                if (isVideo)
                                  Positioned(
                                    right: 8,
                                    top: 8,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.play_arrow_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
