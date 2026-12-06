import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../../Api_services/reel_service.dart';
import '../home_page.dart';
import 'reel_edit_page.dart';
import 'reel_settings_model.dart';
import '../../Widgets/upload_error_dialog.dart';

class ReelInfoPage extends StatefulWidget {
  final File videoFile;
  final String? audioName;
  final ReelSettingsModel? settings;
  final bool isDraftResume;

  const ReelInfoPage({
    super.key,
    required this.videoFile,
    this.audioName,
    this.settings,
    this.isDraftResume = false,
  });

  @override
  State<ReelInfoPage> createState() => _ReelInfoPageState();
}

class _ReelInfoPageState extends State<ReelInfoPage> {
  static const int _maxCaptionLength = 200;

  final TextEditingController _captionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();

  VideoPlayerController? _videoController;
  late ReelSettingsModel _settings;

  bool _isVideoReady = false;
  bool _isLoading = false;
  bool _showPlayIcon = true;
  bool _isPreviewExpanded = false;

  String? _errorMessage;
  String? _selectedCategory;
  File? _thumbnailFile;

  late File _workingVideoFile;
  bool _hasUnsavedChanges = false;

  @override
  void initState() {
    super.initState();

    _settings = widget.settings ?? ReelSettingsModel();
    _workingVideoFile = widget.videoFile;
    _initVideo();
  }

  Future<void> _initVideo({bool autoPlay = false}) async {
    try {
      setState(() {
        _isVideoReady = false;
        _errorMessage = null;
        _showPlayIcon = true;
      });

      final previousController = _videoController;
      _videoController = null;

      await previousController?.pause();
      await previousController?.dispose();

      if (!await _workingVideoFile.exists()) {
        throw FileSystemException(
          'Selected reel video was not found.',
          _workingVideoFile.path,
        );
      }

      final controller = VideoPlayerController.file(_workingVideoFile);

      await controller.initialize();
      await controller.setLooping(true);

      if (autoPlay) {
        await controller.play();
      }

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _videoController = controller;
        _isVideoReady = true;
        _showPlayIcon = !autoPlay;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isVideoReady = false;
        _errorMessage = 'Unable to load selected video.';
      });
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    _locationController.dispose();
    _tagsController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    if (_videoController == null || !_videoController!.value.isInitialized) {
      return;
    }

    setState(() {
      if (_videoController!.value.isPlaying) {
        _videoController!.pause();
        _showPlayIcon = true;
      } else {
        _videoController!.play();
        _showPlayIcon = false;
      }
    });
  }

  Future<void> _pickThumbnail() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    setState(() {
      _thumbnailFile = File(picked.path);
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _shareReel() async {
    if (_captionController.text.trim().isEmpty) {
      await _showUploadErrorDialog('Caption is required');
      return;
    }

    if (_captionController.text.length > _maxCaptionLength) {
      await _showUploadErrorDialog(
        'Caption cannot be longer than $_maxCaptionLength characters',
      );
      return;
    }

    if (_selectedCategory == null || _selectedCategory!.trim().isEmpty) {
      await _showUploadErrorDialog('Please select a category before uploading');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final reelService = ReelService();
      final normalizedCaption = _normalizeCaption(_captionController.text);
      final mentions = _extractMentions(_captionController.text);
      final hashtags = _extractHashtags(
        _captionController.text,
        _tagsController.text,
      );

      final uploadFuture = reelService.uploadReel(
        mentions: mentions,
        videoFile: _workingVideoFile,
        caption: normalizedCaption,
        hashtags: hashtags,
        location: _locationController.text.trim(),
        visibility: _settings.privacy.isNotEmpty ? _settings.privacy : 'Public',
        category: _selectedCategory,
        allowComments: _settings.allowComments,
        allowLikes: !_settings.hideLikes,
        allowShare: true,
        allowRemix: _settings.allowRemix,
        hideLikes: _settings.hideLikes,
        allowDownload: _settings.allowDownload,
        allowDuet: _settings.allowDuet,
        uploadHD: _settings.uploadHD,
        muteOriginalAudio: _settings.muteOriginalAudio,
        thumbnailFile: _thumbnailFile,
      );

      if (!mounted) return;

      unawaited(uploadFuture);
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
      await _showUploadErrorDialog('Reel upload failed: $e');
    }
  }

  Future<void> _showUploadErrorDialog(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.74),
      builder: (_) => UploadErrorDialog(
        message: message,
        accentColor: AppColors.charcoalGoldAlt,
        borderColor: AppColors.charcoalGoldAlt,
        iconColor: AppColors.charcoalDanger,
        buttonForegroundColor: AppColors.charcoalBackground,
      ),
    );
  }

  String _normalizeCaption(String value) {
    return value
        .replaceAll(RegExp(r'\r\n'), '\n')
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .join('\n')
        .trim();
  }

  List<String> _extractMentions(String caption) {
    final matches = RegExp(r'@([\w.]+)').allMatches(caption).toList();
    return matches.map((match) => match.group(1)!).toSet().toList();
  }

  String _extractHashtags(String caption, String manualTags) {
    final tags = <String>{};

    for (final match in RegExp(r'#([A-Za-z0-9_]+)').allMatches(caption)) {
      tags.add(match.group(1)!.toLowerCase());
    }

    for (final tag in manualTags.split(RegExp(r'[,\s]+'))) {
      final cleaned = tag.trim().toLowerCase();
      if (cleaned.isNotEmpty && cleaned.startsWith('#')) {
        tags.add(cleaned.substring(1));
      }
    }

    return tags.join(',');
  }

  Future<bool> _confirmLeavePage() async {
    if (!_hasUnsavedChanges) {
      return true;
    }

    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.charcoalSurfaceAlt,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      isDismissible: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _sheetHandle(),
                const SizedBox(height: 20),
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppColors.charcoalGoldAlt.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.charcoalGoldAlt.withValues(alpha: 0.25),
                    ),
                  ),
                  child: const Icon(
                    Icons.movie_edit,
                    color: AppColors.charcoalGoldSoftAlt,
                    size: 29,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Save your reel?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'You have unsaved changes. Save them as a draft before leaving.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.charcoalTextMuted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                _sheetActionButton(
                  label: 'Save draft',
                  icon: Icons.bookmark_add_outlined,
                  onPressed: () {
                    Navigator.pop(sheetContext, 'save');
                  },
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(sheetContext, 'discard');
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.charcoalDanger,
                      side: BorderSide(
                        color: AppColors.charcoalDanger.withValues(alpha: 0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Discard changes',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(sheetContext, 'cancel');
                  },
                  child: const Text(
                    'Continue editing',
                    style: TextStyle(color: AppColors.charcoalTextMuted),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (result == 'discard') {
      return true;
    }

    return false;
  }

  Future<void> _openEditorPage() async {
    await _videoController?.pause();
    if (!mounted) return;

    final updatedSession = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReelEditorPage()),
    );

    if (updatedSession == null || !mounted) return;

    final resultFile = File(updatedSession.finalVideoPath);

    setState(() {
      _workingVideoFile = resultFile;
      final coverPath = updatedSession.coverPath;

      if (coverPath != null && coverPath.isNotEmpty) {
        final cover = File(coverPath);

        if (cover.existsSync()) {
          _thumbnailFile = cover;
        }
      }

      _hasUnsavedChanges = true;
    });

    await _initVideo(autoPlay: true);
  }

  @override
  Widget build(BuildContext context) {
    final captionLength = _captionController.text.length;

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        final canLeave = await _confirmLeavePage();

        if (canLeave && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.charcoalBackground,
        extendBodyBehindAppBar: false,
        appBar: AppBar(
          backgroundColor: AppColors.charcoalBackground,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          leading: IconButton(
            onPressed: () async {
              final canLeave = await _confirmLeavePage();

              if (canLeave && context.mounted) {
                Navigator.pop(context);
              }
            },
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            color: Colors.white,
          ),
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'New Reel',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Create something unforgettable',
                style: TextStyle(
                  color: AppColors.charcoalTextMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 120),
            children: [
              _videoPreview(),
              const SizedBox(height: 18),

              _sectionTitle(
                icon: Icons.edit_note_rounded,
                title: 'Caption',
                subtitle: 'Tell viewers what your reel is about',
              ),
              _captionBox(captionLength),

              const SizedBox(height: 18),
              _sectionTitle(
                icon: Icons.image_outlined,
                title: 'Cover thumbnail',
                subtitle: 'Choose a cover or let Cloudinary use a video frame',
              ),
              _settingsCard(
                children: [
                  _optionTile(
                    icon: _thumbnailFile == null
                        ? Icons.add_photo_alternate_outlined
                        : Icons.check_circle_outline_rounded,
                    title: _thumbnailFile == null
                        ? 'Add thumbnail'
                        : 'Change thumbnail',
                    subtitle: _thumbnailFile == null
                        ? 'Optional. A video frame will be used automatically.'
                        : 'Custom cover selected',
                    onTap: _pickThumbnail,
                  ),
                ],
              ),

              const SizedBox(height: 22),
              _sectionTitle(
                icon: Icons.auto_awesome_rounded,
                title: 'Edit reel',
                subtitle: 'Enhance your reel before sharing',
              ),
              _settingsCard(
                children: [
                  _optionTile(
                    icon: Icons.movie_creation_outlined,
                    title: 'Advanced edit',
                    subtitle: 'Open the complete reel editor',
                    onTap: _openEditorPage,
                  ),
                  _divider(),
                ],
              ),

              if (_thumbnailFile != null) ...[
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      children: [
                        Image.file(
                          _thumbnailFile!,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.58),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const Positioned(
                          left: 14,
                          bottom: 12,
                          child: Text(
                            'Selected cover',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 22),
              _sectionTitle(
                icon: Icons.public_rounded,
                title: 'Audience & details',
                subtitle: 'Control discovery and visibility',
              ),
              _settingsCard(
                children: [
                  _optionTile(
                    icon: Icons.person_add_alt_1_rounded,
                    title: 'Tag people',
                    subtitle: _tagsController.text.isEmpty
                        ? 'Add @username'
                        : _tagsController.text,
                    onTap: _showTagSheet,
                  ),
                  _divider(),
                  _optionTile(
                    icon: Icons.location_on_outlined,
                    title: 'Add location',
                    subtitle: _locationController.text.isEmpty
                        ? 'Search or enter a location'
                        : _locationController.text,
                    onTap: _showLocationSheet,
                  ),
                  _divider(),
                  _optionTile(
                    icon: Icons.lock_outline_rounded,
                    title: 'Audience',
                    subtitle: "public",
                    onTap: _showPrivacySheet,
                  ),
                  _divider(),
                  _optionTile(
                    icon: Icons.category_rounded,
                    title: 'Category',
                    subtitle: _selectedCategory ?? 'Select a category',
                    onTap: _showCategorySheet,
                  ),
                  _divider(),
                  _optionTile(
                    icon: Icons.speed_rounded,
                    title: 'Playback speed',
                    subtitle: '1.0x',
                    onTap: () {},
                  ),
                ],
              ),

              const SizedBox(height: 22),
              _sectionTitle(
                icon: Icons.tune_rounded,
                title: 'Sharing preferences',
                subtitle: 'Choose how people interact with this reel',
              ),
              _settingsCard(
                children: [
                  _switchTile(
                    icon: Icons.comment_outlined,
                    title: 'Allow comments',
                    subtitle: 'Viewers can comment on this reel',
                    value: _settings.allowComments,
                    onChanged: (v) {
                      setState(() {
                        _settings.allowComments = v;
                        _hasUnsavedChanges = true;
                      });
                    },
                  ),
                  _divider(),
                  _switchTile(
                    icon: Icons.favorite_border_rounded,
                    title: 'Hide like count',
                    subtitle: 'Only you can see the total likes',
                    value: _settings.hideLikes,
                    onChanged: (v) {
                      setState(() {
                        _settings.hideLikes = v;
                        _hasUnsavedChanges = true;
                      });
                    },
                  ),
                  _divider(),
                  _switchTile(
                    icon: Icons.auto_awesome_rounded,
                    title: 'Allow remix',
                    subtitle: 'Others can remix this reel',
                    value: _settings.allowRemix,
                    onChanged: (v) {
                      setState(() {
                        _settings.allowRemix = v;
                        _hasUnsavedChanges = true;
                      });
                    },
                  ),
                  _divider(),
                  _switchTile(
                    icon: Icons.download_outlined,
                    title: 'Allow download',
                    subtitle: 'Viewers can save this reel',
                    value: _settings.allowDownload,
                    onChanged: (v) {
                      setState(() {
                        _settings.allowDownload = v;
                        _hasUnsavedChanges = true;
                      });
                    },
                  ),
                  _divider(),
                  _switchTile(
                    icon: Icons.group_outlined,
                    title: 'Allow duet',
                    subtitle: 'Others can create a duet',
                    value: _settings.allowDuet,
                    onChanged: (v) {
                      setState(() {
                        _settings.allowDuet = v;
                        _hasUnsavedChanges = true;
                      });
                    },
                  ),
                ],
              ),

              const SizedBox(height: 22),
              _sectionTitle(
                icon: Icons.high_quality_outlined,
                title: 'Advanced publishing',
                subtitle: 'Quality, audio and scheduling options',
              ),
              _settingsCard(
                children: [
                  _optionTile(
                    icon: Icons.download_for_offline_outlined,
                    title: 'Save to device',
                    subtitle:
                        'Sorry, We are working on this feature. It will be available in the next update.',
                    onTap: () {},
                  ),
                  _divider(),
                  _switchTile(
                    icon: Icons.hd_outlined,
                    title: 'Upload in HD',
                    subtitle: 'Preserve the highest available quality',
                    value: _settings.uploadHD,
                    onChanged: (v) {
                      setState(() {
                        _settings.uploadHD = v;
                        _hasUnsavedChanges = true;
                      });
                    },
                  ),
                  _divider(),
                  _switchTile(
                    icon: Icons.volume_off_outlined,
                    title: 'Mute original audio',
                    subtitle: 'Disable audio recorded with the video',
                    value: _settings.muteOriginalAudio,
                    onChanged: (v) => {
                      setState(() {
                        _settings.muteOriginalAudio = v;
                        _hasUnsavedChanges = true;
                      }),
                    },
                  ),
                  _divider(),
                  _switchTile(
                    icon: Icons.schedule_rounded,
                    title: 'Schedule reel',
                    subtitle: 'Publish this reel at a later time',
                    value: _settings.schedulePost,
                    onChanged: (v) => {
                      setState(() {
                        _settings.schedulePost = v;
                        _hasUnsavedChanges = true;
                      }),
                    },
                  ),
                ],
              ),

              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.charcoalDanger.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.charcoalDanger.withValues(alpha: 0.34),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.charcoalDanger,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AppColors.reelInfoTextLightRed,
                              fontWeight: FontWeight.w600,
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
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: AppColors.charcoalBackground,
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                blurRadius: 24,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: SizedBox(
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AppColors.charcoalGoldSoftAlt,
                        AppColors.charcoalGoldAlt,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.charcoalGoldAlt.withValues(
                          alpha: 0.22,
                        ),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _shareReel,
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: Colors.transparent,
                      disabledBackgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.black,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.send_rounded,
                                color: Colors.black,
                                size: 20,
                              ),
                              SizedBox(width: 9),
                              Text(
                                'Share Reel',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _videoPreview() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final videoAspectRatio = _videoController?.value.isInitialized == true
            ? _videoController!.value.aspectRatio
            : 9 / 16;
        final maxPreviewWidth = constraints.maxWidth - 32;
        final expandedHeight = (maxPreviewWidth / videoAspectRatio).clamp(
          240.0,
          560.0,
        );
        final previewHeight = _isPreviewExpanded ? expandedHeight : 240.0;
        final previewWidth = _isPreviewExpanded
            ? (previewHeight * videoAspectRatio).clamp(0.0, maxPreviewWidth)
            : (previewHeight * videoAspectRatio).clamp(0.0, maxPreviewWidth);

        return Center(
          child: GestureDetector(
            onVerticalDragUpdate: (details) {
              if (details.delta.dy > 2 && !_isPreviewExpanded) {
                setState(() => _isPreviewExpanded = true);
              } else if (details.delta.dy < -2 && _isPreviewExpanded) {
                setState(() => _isPreviewExpanded = false);
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: previewWidth,
              height: previewHeight,
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: AppColors.charcoalGoldAlt.withValues(alpha: 0.22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 30,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: _isVideoReady && _videoController != null
                    ? GestureDetector(
                        onTap: _togglePlayPause,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned.fill(
                              child: FittedBox(
                                fit: BoxFit.cover,
                                child: SizedBox(
                                  width: _videoController!.value.size.width,
                                  height: _videoController!.value.size.height,
                                  child: VideoPlayer(_videoController!),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.05),
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.45),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (_showPlayIcon)
                              Container(
                                width: 74,
                                height: 74,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.52),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.charcoalGoldSoftAlt
                                        .withValues(alpha: 0.55),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.4,
                                      ),
                                      blurRadius: 24,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 46,
                                ),
                              ),
                            Positioned(
                              top: 14,
                              left: 14,
                              child: _glassBadge(
                                icon: Icons.movie_filter_outlined,
                                label: 'Original preview',
                              ),
                            ),
                            Positioned(
                              bottom: 18,
                              left: 14,
                              right: 14,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: VideoProgressIndicator(
                                  _videoController!,
                                  allowScrubbing: true,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  colors: VideoProgressColors(
                                    playedColor: AppColors.charcoalGoldSoftAlt,
                                    bufferedColor: Colors.white.withValues(
                                      alpha: 0.28,
                                    ),
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(
                          color: AppColors.charcoalGoldSoftAlt,
                          strokeWidth: 2.5,
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _glassBadge({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.charcoalGoldSoftAlt),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _captionBox(int captionLength) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.charcoalSurfaceAlt,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        children: [
          TextField(
            controller: _captionController,
            maxLines: 5,
            minLines: 4,
            maxLength: _maxCaptionLength,
            onChanged: (_) {
              setState(() {});
            },
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              height: 1.5,
            ),
            decoration: const InputDecoration(
              hintText: 'Write a caption...',
              hintStyle: TextStyle(color: AppColors.charcoalTextMuted),
              border: InputBorder.none,
              counterText: '',
              contentPadding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 13),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 15,
                  color: AppColors.charcoalGoldAlt,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Make it meaningful',
                  style: TextStyle(
                    color: AppColors.charcoalTextMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Text(
                  '$captionLength / $_maxCaptionLength',
                  style: TextStyle(
                    color: captionLength > 2100
                        ? AppColors.charcoalDanger
                        : AppColors.charcoalTextMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.charcoalGoldAlt.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.charcoalGoldAlt.withValues(alpha: 0.18),
              ),
            ),
            child: Icon(icon, color: AppColors.charcoalGoldSoftAlt, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.charcoalTextMuted,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingsCard({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.charcoalSurfaceAlt,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _divider() {
    return Padding(
      padding: const EdgeInsets.only(left: 68),
      child: Divider(
        height: 1,
        thickness: 1,
        color: Colors.white.withValues(alpha: 0.055),
      ),
    );
  }

  Widget _optionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              _tileIcon(icon),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.charcoalTextMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.charcoalTextMuted,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tileIcon(IconData icon) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.charcoalSurfaceSoftAlt,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Icon(icon, color: AppColors.charcoalGoldSoftAlt, size: 21),
    );
  }

  void _showTagSheet() {
    _showInputSheet(
      title: 'Tag people',
      hint: '@username, @friend',
      controller: _tagsController,
      icon: Icons.person_add_alt_1_rounded,
    );
  }

  void _showLocationSheet() {
    _showInputSheet(
      title: 'Add location',
      hint: 'Enter location',
      controller: _locationController,
      icon: Icons.location_on_outlined,
    );
  }

  void _showInputSheet({
    required String title,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoalSurfaceAlt,
      barrierColor: Colors.black.withValues(alpha: 0.70),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 14,
            bottom: MediaQuery.of(context).viewInsets.bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _sheetHandle(),
              const SizedBox(height: 18),
              Row(
                children: [
                  _tileIcon(icon),
                  const SizedBox(width: 12),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: controller,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: const TextStyle(
                    color: AppColors.charcoalTextMuted,
                  ),
                  filled: true,
                  fillColor: AppColors.charcoalSurfaceSoftAlt,
                  prefixIcon: Icon(icon, color: AppColors.charcoalGoldSoftAlt),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: AppColors.charcoalGoldAlt,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _sheetActionButton(
                label: 'Done',
                icon: Icons.check_rounded,
                onPressed: () {
                  setState(() {
                    _hasUnsavedChanges = true;
                  });

                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCategorySheet() {
    final categories = [
      {'title': 'Lifestyle', 'subtitle': 'Daily life, routine', 'emoji': '📸'},
      {
        'title': 'Music',
        'subtitle': 'Songs, singing, instruments',
        'emoji': '🎵',
      },
      {'title': 'Comedy', 'subtitle': 'Funny videos, memes', 'emoji': '😂'},
      {'title': 'Gaming', 'subtitle': 'Gameplay, streaming', 'emoji': '🎮'},
      {'title': 'Technology', 'subtitle': 'Coding, gadgets, AI', 'emoji': '💻'},
      {'title': 'Education', 'subtitle': 'Tutorials, learning', 'emoji': '📚'},
      {'title': 'Fitness', 'subtitle': 'Gym, workout', 'emoji': '🏋️'},
      {
        'title': 'Food',
        'subtitle': 'Cooking, recipes, restaurants',
        'emoji': '🍔',
      },
      {'title': 'Travel', 'subtitle': 'Trips, vlogs', 'emoji': '✈️'},
      {
        'title': 'Art & Design',
        'subtitle': 'Drawing, photography',
        'emoji': '🎨',
      },
      {
        'title': 'Business',
        'subtitle': 'Startup, finance, marketing',
        'emoji': '💼',
      },
      {'title': 'Fashion', 'subtitle': 'Style, beauty', 'emoji': '👗'},
      {'title': 'Pets', 'subtitle': 'Animals', 'emoji': '🐶'},
      {'title': 'Sports', 'subtitle': 'Cricket, football, etc.', 'emoji': '⚽'},
      {
        'title': 'Entertainment',
        'subtitle': 'Movies, celebrities',
        'emoji': '🎬',
      },
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.charcoalSurfaceAlt,
      barrierColor: Colors.black.withValues(alpha: 0.70),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _sheetHandle(),
                const SizedBox(height: 18),
                const Text(
                  'Choose a category',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This field is required for every post and reel.',
                  style: TextStyle(
                    color: AppColors.charcoalTextMuted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: categories.map((entry) {
                        final title = entry['title'] as String;
                        final subtitle = entry['subtitle'] as String;
                        final emoji = entry['emoji'] as String;
                        final selected = _selectedCategory == title;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.charcoalGoldAlt.withValues(
                                    alpha: 0.12,
                                  )
                                : AppColors.charcoalSurfaceSoftAlt,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: selected
                                  ? AppColors.charcoalGoldAlt
                                  : Colors.white.withValues(alpha: 0.05),
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            leading: CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.charcoalGoldAlt
                                  .withValues(alpha: 0.16),
                              child: Text(
                                emoji,
                                style: const TextStyle(fontSize: 18),
                              ),
                            ),
                            title: Text(
                              title,
                              style: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : AppColors.charcoalTextMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              subtitle,
                              style: TextStyle(
                                color: selected
                                    ? Colors.white.withValues(alpha: 0.78)
                                    : AppColors.charcoalTextMuted,
                                fontSize: 12.5,
                              ),
                            ),
                            trailing: selected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.charcoalGoldSoftAlt,
                                  )
                                : null,
                            onTap: () {
                              setState(() {
                                _selectedCategory = title;
                                _hasUnsavedChanges = true;
                              });
                              Navigator.pop(context);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showPrivacySheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.charcoalSurfaceAlt,
      barrierColor: Colors.black.withValues(alpha: 0.70),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        final options = ['Public', 'Followers', 'Close Friends', 'Private'];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _sheetHandle(),
                const SizedBox(height: 18),
                const Text(
                  'Who can see this reel?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),

                RadioGroup<String>(
                  onChanged: (value) {
                    setState(() {
                      _hasUnsavedChanges = true;
                    });

                    Navigator.pop(context);
                  },
                  child: Column(
                    children: options
                        .map(
                          (option) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: AppColors.charcoalSurfaceSoftAlt,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.05),
                              ),
                            ),
                            child: RadioListTile<String>(
                              value: option,
                              activeColor: AppColors.charcoalGoldSoftAlt,
                              title: Text(
                                option,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sheetHandle() {
    return Container(
      width: 46,
      height: 4,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(100),
      ),
    );
  }

  Widget _sheetActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.charcoalGoldSoftAlt, AppColors.charcoalGoldAlt],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, color: Colors.black),
          label: Text(
            label,
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w900,
            ),
          ),
          style: ElevatedButton.styleFrom(
            elevation: 0,
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
    );
  }

  Widget _switchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          _tileIcon(icon),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.charcoalTextMuted,
                    fontSize: 12.2,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.black,
            activeTrackColor: AppColors.charcoalGoldSoftAlt,
            inactiveThumbColor: AppColors.reelInfoInactiveThumbGray,
            inactiveTrackColor: AppColors.reelInfoInactiveTrackDarkCharcoal,
          ),
        ],
      ),
    );
  }
}
