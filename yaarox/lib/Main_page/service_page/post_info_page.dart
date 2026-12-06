import 'dart:io';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:image/image.dart' as img;

import '../../../Api_services/post_service.dart';
import '../../../Api_services/user_service.dart';
import '../home_page.dart';
import '../../Widgets/upload_error_dialog.dart';

class PostInfoPage extends StatefulWidget {
  final List<File> imageFiles;

  const PostInfoPage({super.key, required this.imageFiles});

  @override
  State<PostInfoPage> createState() => _PostInfoPageState();
}

class _PostInfoPageState extends State<PostInfoPage> {
  static const int _maxCaptionLength = 200;
  final TextEditingController _captionController = TextEditingController();

  final TextEditingController _locationController = TextEditingController();

  final TextEditingController _tagsController = TextEditingController();

  final PageController _pageController = PageController();

  bool _isLoading = false;
  bool _allowComments = true;
  bool _hideLikeCount = false;
  bool _allowShare = true;
  bool _hdUpload = false;

  final UserService _userService = UserService();
  final List<Map<String, dynamic>> _taggedUsers = [];
  final List<Map<String, dynamic>> _userSearchResults = [];
  bool _isSearchingUsers = false;

  int _currentImageIndex = 0;
  String _visibility = 'public';
  String? _selectedCategory;

  String? _errorMessage;

  @override
  void dispose() {
    _captionController.dispose();
    _locationController.dispose();
    _tagsController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _uploadPost() async {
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
      final postService = PostService();
      final normalizedCaption = _normalizeCaption(_captionController.text);
      final mentions = _getSelectedMentions(
        _extractMentions(_captionController.text),
      );
      final hashtags = _extractHashtags(_captionController.text);
      final uploadFiles = await _prepareUploadImages();

      final response = await postService.uploadPost(
        imageFiles: uploadFiles,
        caption: normalizedCaption,
        hashtags: hashtags,
        mentions: mentions,
        location: _locationController.text.trim(),
        visibility: _visibility,
        category: _selectedCategory,
        allowComments: _allowComments,
        allowLikes: !_hideLikeCount,
        allowShare: _allowShare,
        uploadHD: _hdUpload,
      );

      if (!mounted) return;

      if (!response.success) {
        throw Exception(response.error ?? 'Post upload failed');
      }

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    } catch (e) {
      final errorMessage = 'Upload error: ${e.toString()}';
      if (mounted) setState(() => _isLoading = false);
      await _showUploadErrorDialog(errorMessage);
    }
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

  Future<void> _showUploadErrorDialog(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.74),
      builder: (_) => UploadErrorDialog(
        message: message,
        accentColor: AppColors.darkGoldGold,
        borderColor: AppColors.darkGoldGold,
        iconColor: AppColors.darkGoldDanger,
        buttonForegroundColor: AppColors.darkGoldBackground,
      ),
    );
  }

  List<String> _extractMentions(String caption) {
    final matches = RegExp(r'@([\w.]+)').allMatches(caption).toList();
    return matches.map((match) => match.group(1)!).toSet().toList();
  }

  String _extractHashtags(String caption, [String manualTags = '']) {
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

  void _saveDraft() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Draft saved locally')));
  }

  @override
  Widget build(BuildContext context) {
    final captionLength = _captionController.text.length;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.darkGoldBackground,
      body: Container(
        decoration: const BoxDecoration(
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
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildLuxuryHeader(),
              Expanded(
                child: ScrollConfiguration(
                  behavior: const _NoStretchScrollBehavior(),
                  child: CustomScrollView(
                    physics: const ClampingScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 128),
                        sliver: SliverToBoxAdapter(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _mediaPreview(),
                                  const SizedBox(height: 17),
                                  _buildCaptionSection(captionLength),
                                  const SizedBox(height: 16),
                                  _buildPostDetailsSection(),
                                  const SizedBox(height: 16),
                                  _buildAdvancedSettingsSection(),
                                ],
                              ),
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
      ),
      bottomNavigationBar: _buildBottomShareArea(),
    );
  }

  Widget _buildLuxuryHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 7),
      child: SizedBox(
        height: 58,
        child: Row(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _isLoading ? null : () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(17),
                child: Ink(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: AppColors.darkGoldSurface.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: AppColors.darkGoldBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 16,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: AppColors.darkGoldTextPrimary,
                    size: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'NEW POST',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.darkGoldTextPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const _GoldHeaderIndicator(),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _isLoading ? null : _saveDraft,
                borderRadius: BorderRadius.circular(17),
                child: Ink(
                  height: 45,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppColors.darkGoldGold.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: AppColors.darkGoldGold.withValues(alpha: 0.18),
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      'Draft',
                      style: TextStyle(
                        color: AppColors.darkGoldGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mediaPreview() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.darkGoldSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.darkGoldGold.withValues(alpha: 0.18),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.31),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pageController,
                physics: const ClampingScrollPhysics(),
                itemCount: widget.imageFiles.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentImageIndex = index;
                  });
                },
                itemBuilder: (context, index) {
                  return Image.file(
                    widget.imageFiles[index],
                    fit: BoxFit.cover,
                    width: double.infinity,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (context, error, stackTrace) {
                      return _buildMediaFallback();
                    },
                  );
                },
              ),

              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 95,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.67),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ),
              ),

              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.56),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.photo_library_outlined,
                        color: AppColors.darkGoldGold,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.imageFiles.length == 1
                            ? '1 photo'
                            : '${widget.imageFiles.length} photos',
                        style: const TextStyle(
                          color: AppColors.darkGoldTextPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (widget.imageFiles.length > 1)
                Positioned(
                  top: 14,
                  right: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.56),
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Text(
                      '${_currentImageIndex + 1}/${widget.imageFiles.length}',
                      style: const TextStyle(
                        color: AppColors.darkGoldTextPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),

              if (widget.imageFiles.length > 1)
                Positioned(
                  bottom: 18,
                  left: 0,
                  right: 0,
                  child: _buildImageIndicators(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaFallback() {
    return Container(
      color: AppColors.darkGoldSurfaceLight,
      child: Center(
        child: Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            color: AppColors.darkGoldBackground.withValues(alpha: 0.52),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: AppColors.darkGoldBorder),
          ),
          child: const Icon(
            Icons.image_not_supported_outlined,
            color: AppColors.darkGoldTextSecondary,
            size: 34,
          ),
        ),
      ),
    );
  }

  Widget _buildImageIndicators() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(widget.imageFiles.length, (index) {
        final bool isSelected = _currentImageIndex == index;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          height: 7,
          width: isSelected ? 23 : 7,
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.darkGoldGold
                : Colors.white.withValues(alpha: 0.44),
            borderRadius: BorderRadius.circular(100),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.darkGoldGold.withValues(alpha: 0.36),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }

  Widget _buildCaptionSection(int captionLength) {
    return _luxurySection(
      title: 'Caption',
      subtitle: 'Tell people the story behind this post',
      icon: Icons.edit_note_rounded,
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.darkGoldBackground.withValues(alpha: 0.50),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: AppColors.darkGoldBorder),
            ),
            child: TextField(
              controller: _captionController,
              enabled: !_isLoading,
              maxLines: 6,
              minLines: 4,
              maxLength: _maxCaptionLength,
              cursorColor: AppColors.darkGoldGold,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                setState(() {});
              },
              style: const TextStyle(
                color: AppColors.darkGoldTextPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.55,
              ),
              decoration: InputDecoration(
                hintText: 'Write a caption...',
                hintStyle: TextStyle(
                  color: AppColors.darkGoldTextSecondary.withValues(
                    alpha: 0.58,
                  ),
                  fontSize: 14,
                ),
                counterText: '',
                contentPadding: const EdgeInsets.all(17),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.68),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'A meaningful caption can improve engagement.',
                  style: TextStyle(
                    color: AppColors.darkGoldTextSecondary.withValues(
                      alpha: 0.70,
                    ),
                    fontSize: 10.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: captionLength >= _maxCaptionLength
                      ? AppColors.darkGoldDanger.withValues(alpha: 0.11)
                      : AppColors.darkGoldGold.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  '$captionLength / $_maxCaptionLength',
                  style: TextStyle(
                    color: captionLength >= _maxCaptionLength
                        ? AppColors.darkGoldDanger
                        : AppColors.darkGoldGold,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPostDetailsSection() {
    return _luxurySection(
      title: 'Post details',
      subtitle: 'Add people, location and audience settings',
      icon: Icons.tune_rounded,
      child: Column(
        children: [
          _optionTile(
            icon: Icons.person_add_alt_1_rounded,
            title: 'Tag people',
            subtitle: _taggedUsers.isEmpty
                ? 'Add username like @mohan'
                : _taggedUsers
                      .map((user) => '@${user['username'] ?? ''}')
                      .where((value) => value.trim().isNotEmpty)
                      .join(', '),
            onTap: _showTagSheet,
          ),
          _sectionDivider(),
          _optionTile(
            icon: Icons.location_on_outlined,
            title: 'Add location',
            subtitle: _locationController.text.isEmpty
                ? 'Search or enter location'
                : _locationController.text,
            onTap: _showLocationSheet,
          ),
          _sectionDivider(),
          _optionTile(
            icon: Icons.lock_outline_rounded,
            title: 'Audience',
            subtitle: _visibility,
            onTap: _showVisibilitySheet,
          ),
          _sectionDivider(),
          _optionTile(
            icon: Icons.category_rounded,
            title: 'Category',
            subtitle: _selectedCategory ?? 'Select a category',
            onTap: _showCategorySheet,
          ),
        ],
      ),
    );
  }

  Widget _buildAdvancedSettingsSection() {
    return _luxurySection(
      title: 'Advanced settings',
      subtitle: 'Control engagement and upload quality',
      icon: Icons.settings_suggest_outlined,
      child: Column(
        children: [
          _switchTile(
            icon: Icons.comment_outlined,
            title: 'Allow comments',
            subtitle: 'People can comment on your post',
            value: _allowComments,
            onChanged: (value) {
              setState(() {
                _allowComments = value;
              });
            },
          ),
          _sectionDivider(),
          _switchTile(
            icon: Icons.favorite_border_rounded,
            title: 'Hide like count',
            subtitle: 'Keep total likes private from viewers',
            value: _hideLikeCount,
            onChanged: (value) {
              setState(() {
                _hideLikeCount = value;
              });
            },
          ),
          _sectionDivider(),
          _switchTile(
            icon: Icons.ios_share_rounded,
            title: 'Allow sharing',
            subtitle: _allowShare
                ? 'Others can share this post'
                : 'Post can only be viewed and not shared',
            value: _allowShare,
            onChanged: (value) {
              setState(() {
                _allowShare = value;
              });
            },
          ),
          _sectionDivider(),
          _switchTile(
            icon: Icons.hd_outlined,
            title: 'Upload in HD',
            subtitle: 'Publish your post in higher quality',
            value: _hdUpload,
            onChanged: (value) {
              setState(() {
                _hdUpload = value;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _luxurySection({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 19),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.darkGoldSurfaceLight.withValues(alpha: 0.96),
            AppColors.darkGoldSurface.withValues(alpha: 0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: AppColors.darkGoldBorder.withValues(alpha: 0.90),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.darkGoldGold.withValues(alpha: 0.16),
                  ),
                ),
                child: Icon(icon, color: AppColors.darkGoldGold, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.darkGoldTextPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: AppColors.darkGoldTextSecondary.withValues(
                          alpha: 0.78,
                        ),
                        fontSize: 10.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          child,
        ],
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
        onTap: _isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldBackground.withValues(alpha: 0.47),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AppColors.darkGoldBorder),
                ),
                child: Icon(icon, color: AppColors.darkGoldGold, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.darkGoldTextPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.darkGoldTextSecondary.withValues(
                          alpha: 0.78,
                        ),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldBackground.withValues(alpha: 0.44),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.darkGoldTextSecondary,
                  size: 19,
                ),
              ),
            ],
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
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: AppColors.darkGoldBackground.withValues(alpha: 0.47),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.darkGoldBorder),
            ),
            child: Icon(icon, color: AppColors.darkGoldGold, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.darkGoldTextPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppColors.darkGoldTextSecondary.withValues(
                      alpha: 0.76,
                    ),
                    fontSize: 10.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Switch.adaptive(
            value: value,
            onChanged: _isLoading ? null : onChanged,
            activeThumbColor: AppColors.postUploadForegroundDeepCharcoal,
            activeTrackColor: AppColors.darkGoldGold,
            inactiveThumbColor: AppColors.darkGoldTextSecondary,
            inactiveTrackColor: AppColors.darkGoldBorder,
          ),
        ],
      ),
    );
  }

  Widget _sectionDivider() {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            AppColors.darkGoldBorder.withValues(alpha: 0.92),
            Colors.transparent,
          ],
        ),
      ),
    );
  }

  Widget _buildErrorMessage() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.darkGoldDanger.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: AppColors.darkGoldDanger.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 37,
            height: 37,
            decoration: BoxDecoration(
              color: AppColors.darkGoldDanger.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              color: AppColors.darkGoldDanger,
              size: 20,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(
                color: AppColors.postInfoTextLightRed,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomShareArea() {
    return Material(
      color: AppColors.darkGoldBackground,
      child: SafeArea(
        top: false,
        child: Container(
          height: 79,
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 13),
          decoration: BoxDecoration(
            color: AppColors.darkGoldBackground.withValues(alpha: 0.98),
            border: Border(
              top: BorderSide(
                color: AppColors.darkGoldBorder.withValues(alpha: 0.82),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.30),
                blurRadius: 26,
                offset: const Offset(0, -10),
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Row(
              mainAxisSize: MainAxisSize.max,
              children: [
                SizedBox(
                  width: 54,
                  height: 55,
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : _saveDraft,
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: AppColors.darkGoldTextPrimary,
                      side: const BorderSide(color: AppColors.darkGoldBorder),
                      backgroundColor: AppColors.darkGoldSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Icon(
                      Icons.bookmark_border_rounded,
                      color: AppColors.darkGoldGold,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Container(
                    height: 55,
                    decoration: BoxDecoration(
                      gradient: _isLoading
                          ? LinearGradient(
                              colors: [
                                AppColors.darkGoldGold.withValues(alpha: 0.42),
                                AppColors.darkGoldGoldLight.withValues(
                                  alpha: 0.32,
                                ),
                              ],
                            )
                          : const LinearGradient(
                              colors: [
                                AppColors.darkGoldGold,
                                AppColors.darkGoldGoldLight,
                              ],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: _isLoading
                          ? const []
                          : [
                              BoxShadow(
                                color: AppColors.darkGoldGold.withValues(
                                  alpha: 0.24,
                                ),
                                blurRadius: 22,
                                offset: const Offset(0, 10),
                              ),
                            ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _isLoading ? null : _uploadPost,
                        borderRadius: BorderRadius.circular(18),
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: _isLoading
                                ? const Row(
                                    key: ValueKey('uploading'),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 19,
                                        height: 19,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: AppColors.postUploadForegroundDeepCharcoal,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text(
                                        'Sharing...',
                                        style: TextStyle(
                                          color: AppColors.postUploadForegroundDeepCharcoal,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  )
                                : const Row(
                                    key: ValueKey('share'),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.publish_rounded,
                                        color: AppColors.postUploadForegroundDeepCharcoal,
                                        size: 20,
                                      ),
                                      SizedBox(width: 9),
                                      Text(
                                        'Share Post',
                                        style: TextStyle(
                                          color: AppColors.postUploadForegroundDeepCharcoal,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.2,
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showTagSheet() {
    _tagsController.clear();
    _userSearchResults.clear();
    _isSearchingUsers = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, sheetSetState) {
            return Container(
              height: MediaQuery.of(sheetContext).size.height * 0.74,
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.viewInsetsOf(sheetContext).bottom + 22,
              ),
              decoration: BoxDecoration(
                color: AppColors.darkGoldSurfaceLight,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
                border: Border(
                  top: BorderSide(
                    color: AppColors.darkGoldGold.withValues(alpha: 0.20),
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.42),
                    blurRadius: 40,
                    offset: const Offset(0, -15),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.darkGoldTextSecondary.withValues(
                        alpha: 0.28,
                      ),
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppColors.darkGoldGold.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: AppColors.darkGoldGold.withValues(
                              alpha: 0.17,
                            ),
                          ),
                        ),
                        child: Icon(
                          Icons.person_add_alt_1_rounded,
                          color: AppColors.darkGoldGold,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Tag people',
                          style: TextStyle(
                            color: AppColors.darkGoldTextPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _tagsController,
                    autofocus: true,
                    cursorColor: AppColors.darkGoldGold,
                    style: const TextStyle(
                      color: AppColors.darkGoldTextPrimary,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Type username or user ID',
                      hintStyle: TextStyle(
                        color: AppColors.darkGoldTextSecondary.withValues(
                          alpha: 0.62,
                        ),
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: AppColors.darkGoldGold,
                        size: 20,
                      ),
                      filled: true,
                      fillColor: AppColors.darkGoldBackground.withValues(
                        alpha: 0.52,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(
                          color: AppColors.darkGoldBorder,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(
                          color: AppColors.darkGoldGold,
                          width: 1.2,
                        ),
                      ),
                    ),
                    onChanged: _searchUsers,
                  ),
                  const SizedBox(height: 14),
                  if (_taggedUsers.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _taggedUsers.map((user) {
                        final username = user['username']?.toString() ?? '';
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.darkGoldGold.withValues(
                              alpha: 0.16,
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.darkGoldGold.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '@$username',
                                style: const TextStyle(
                                  color: AppColors.darkGoldTextPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  sheetSetState(() {
                                    _taggedUsers.removeWhere(
                                      (item) =>
                                          item['_id']?.toString() ==
                                          user['_id']?.toString(),
                                    );
                                  });
                                  setState(() {});
                                },
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: AppColors.darkGoldGold,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Expanded(
                    child: _isSearchingUsers
                        ? const Center(child: CircularProgressIndicator())
                        : _buildUserSearchResults(sheetSetState),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 51,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            AppColors.darkGoldGold,
                            AppColors.darkGoldGoldLight,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(17),
                          onTap: () {
                            setState(() {});
                            Navigator.pop(sheetContext);
                          },
                          child: const Center(
                            child: Text(
                              'Done',
                              style: TextStyle(
                                color: AppColors.postUploadForegroundDeepCharcoal,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _searchUsers(String query) async {
    final searchQuery = query.trim();
    if (searchQuery.isEmpty) {
      setState(() {
        _userSearchResults.clear();
        _isSearchingUsers = false;
      });
      return;
    }

    setState(() {
      _isSearchingUsers = true;
    });

    final response = await _userService.searchUsers(searchQuery);
    if (!mounted) return;

    if (response.success) {
      setState(() {
        _userSearchResults
          ..clear()
          ..addAll(response.data ?? []);
        _isSearchingUsers = false;
      });

      if (_userSearchResults.isEmpty && _looksLikeUserId(searchQuery)) {
        final userByIdResponse = await _userService.getUserById(searchQuery);
        if (!mounted) return;

        if (userByIdResponse.success && userByIdResponse.data != null) {
          setState(() {
            _userSearchResults
              ..clear()
              ..add(userByIdResponse.data!);
          });
        }
      }
    } else {
      setState(() {
        _userSearchResults.clear();
        _isSearchingUsers = false;
      });
    }
  }

  bool _looksLikeUserId(String value) {
    return RegExp(r'^[0-9a-fA-F]{24}\$').hasMatch(value);
  }

  Widget _buildUserSearchResults(StateSetter sheetSetState) {
    if (_userSearchResults.isEmpty) {
      return Center(
        child: Text(
          _tagsController.text.trim().isEmpty
              ? 'Type a username or user ID to find people.'
              : 'No users found for that query.',
          style: TextStyle(
            color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.78),
            fontSize: 13,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      itemCount: _userSearchResults.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final user = _userSearchResults[index];
        final userId = user['_id']?.toString() ?? '';
        final username = user['username']?.toString() ?? 'Unknown';
        final alreadySelected = _taggedUsers.any(
          (item) => item['_id']?.toString() == userId,
        );

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              sheetSetState(() {
                if (alreadySelected) {
                  _taggedUsers.removeWhere(
                    (item) => item['_id']?.toString() == userId,
                  );
                } else {
                  _taggedUsers.add(user);
                }
              });
              setState(() {});
            },
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: alreadySelected
                    ? AppColors.darkGoldGold.withValues(alpha: 0.14)
                    : AppColors.darkGoldBackground.withValues(alpha: 0.34),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: alreadySelected
                      ? AppColors.darkGoldGold.withValues(alpha: 0.38)
                      : AppColors.darkGoldBorder.withValues(alpha: 0.72),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.darkGoldGold.withValues(
                      alpha: 0.18,
                    ),
                    child: Text(
                      username.isNotEmpty ? username[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: AppColors.darkGoldGold,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '@$username',
                          style: const TextStyle(
                            color: AppColors.darkGoldTextPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          userId.isNotEmpty ? userId : 'User ID unavailable',
                          style: TextStyle(
                            color: AppColors.darkGoldTextSecondary.withValues(
                              alpha: 0.72,
                            ),
                            fontSize: 11.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: alreadySelected
                          ? AppColors.darkGoldGold.withValues(alpha: 0.2)
                          : AppColors.darkGoldSurface.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          alreadySelected
                              ? Icons.check_rounded
                              : Icons.add_rounded,
                          size: 15,
                          color: alreadySelected
                              ? AppColors.darkGoldGold
                              : AppColors.darkGoldTextSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          alreadySelected ? 'Selected' : 'Select',
                          style: TextStyle(
                            color: alreadySelected
                                ? AppColors.darkGoldGold
                                : AppColors.darkGoldTextSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<String> _getSelectedMentions(List<String> captionMentions) {
    final selectedMentions = _taggedUsers
        .map((user) => user['username']?.toString().trim())
        .where((username) => username != null && username.isNotEmpty)
        .cast<String>()
        .toSet();

    return {...captionMentions, ...selectedMentions}.toList();
  }

  Future<List<File>> _prepareUploadImages() async {
    if (_hdUpload || widget.imageFiles.isEmpty) {
      return widget.imageFiles;
    }

    final tempDir = await Directory.systemTemp.createTemp('yaarox_upload_');
    final compressedFiles = <File>[];

    for (final file in widget.imageFiles) {
      try {
        final bytes = await file.readAsBytes();
        final image = img.decodeImage(bytes);
        if (image == null) {
          compressedFiles.add(file);
          continue;
        }

        final resizedImage = img.copyResize(
          image,
          width: image.width > 1080 ? 1080 : image.width,
        );
        final encodedBytes = img.encodeJpg(resizedImage, quality: 45);
        final fileName = file.uri.pathSegments.isNotEmpty
            ? file.uri.pathSegments.last
            : file.path.split(Platform.pathSeparator).last;
        final tempFile = File(
          '${tempDir.path}${Platform.pathSeparator}$fileName',
        );
        await tempFile.writeAsBytes(encodedBytes);
        compressedFiles.add(tempFile);
      } catch (_) {
        compressedFiles.add(file);
      }
    }

    return compressedFiles.isNotEmpty ? compressedFiles : widget.imageFiles;
  }

  void _showLocationSheet() {
    _showInputSheet(
      title: 'Add location',
      subtitle: 'Let people know where this was captured',
      hint: 'Enter location',
      icon: Icons.location_on_outlined,
      controller: _locationController,
    );
  }

  void _showInputSheet({
    required String title,
    required String subtitle,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Container(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 22,
          ),
          decoration: BoxDecoration(
            color: AppColors.darkGoldSurfaceLight,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(
                color: AppColors.darkGoldGold.withValues(alpha: 0.20),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.42),
                blurRadius: 40,
                offset: const Offset(0, -15),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldTextSecondary.withValues(
                    alpha: 0.28,
                  ),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.darkGoldGold.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: AppColors.darkGoldGold.withValues(alpha: 0.17),
                      ),
                    ),
                    child: Icon(icon, color: AppColors.darkGoldGold, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: AppColors.darkGoldTextPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: AppColors.darkGoldTextSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 19),
              TextField(
                controller: controller,
                autofocus: true,
                cursorColor: AppColors.darkGoldGold,
                style: const TextStyle(
                  color: AppColors.darkGoldTextPrimary,
                  fontSize: 14,
                ),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: TextStyle(
                    color: AppColors.darkGoldTextSecondary.withValues(
                      alpha: 0.62,
                    ),
                  ),
                  prefixIcon: Icon(
                    icon,
                    color: AppColors.darkGoldGold,
                    size: 20,
                  ),
                  filled: true,
                  fillColor: AppColors.darkGoldBackground.withValues(
                    alpha: 0.52,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: AppColors.darkGoldBorder,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: AppColors.darkGoldGold,
                      width: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 17),
              SizedBox(
                width: double.infinity,
                height: 51,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AppColors.darkGoldGold,
                        AppColors.darkGoldGoldLight,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(17),
                      onTap: () {
                        setState(() {});
                        Navigator.pop(context);
                      },
                      child: const Center(
                        child: Text(
                          'Done',
                          style: TextStyle(
                            color: AppColors.postUploadForegroundDeepCharcoal,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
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
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
            color: AppColors.darkGoldSurfaceLight,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(
                color: AppColors.darkGoldGold.withValues(alpha: 0.20),
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldTextSecondary.withValues(
                    alpha: 0.28,
                  ),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Icon(
                    Icons.category_rounded,
                    color: AppColors.darkGoldGold,
                    size: 22,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Choose a category',
                      style: TextStyle(
                        color: AppColors.darkGoldTextPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Pick the category that best fits your content. This field is required.',
                style: TextStyle(
                  color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.8),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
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
                              ? AppColors.darkGoldGold.withValues(alpha: 0.12)
                              : AppColors.darkGoldBackground.withValues(
                                  alpha: 0.46,
                                ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected
                                ? AppColors.darkGoldGold
                                : AppColors.darkGoldBorder,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.darkGoldGold.withValues(
                              alpha: 0.16,
                            ),
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 18),
                            ),
                          ),
                          title: Text(
                            title,
                            style: TextStyle(
                              color: selected
                                  ? AppColors.darkGoldTextPrimary
                                  : AppColors.darkGoldTextSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            subtitle,
                            style: TextStyle(
                              color: selected
                                  ? AppColors.darkGoldTextPrimary.withValues(
                                      alpha: 0.84,
                                    )
                                  : AppColors.darkGoldTextSecondary.withValues(
                                      alpha: 0.76,
                                    ),
                              fontSize: 12,
                            ),
                          ),
                          trailing: selected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.darkGoldGold,
                                )
                              : null,
                          onTap: () {
                            setState(() {
                              _selectedCategory = title;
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
        );
      },
    );
  }

  void _showVisibilitySheet() {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        final options = ['Public', 'Followers', 'Close Friends', 'Private'];

        return Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
            color: AppColors.darkGoldSurfaceLight,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(
                color: AppColors.darkGoldGold.withValues(alpha: 0.20),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.42),
                blurRadius: 40,
                offset: const Offset(0, -15),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldTextSecondary.withValues(
                    alpha: 0.28,
                  ),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              const SizedBox(height: 21),
              const Row(
                children: [
                  _VisibilityHeaderIcon(),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Who can see this post?',
                          style: TextStyle(
                            color: AppColors.darkGoldTextPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Choose the audience for your content',
                          style: TextStyle(
                            color: AppColors.darkGoldTextSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ...options.map((option) {
                final bool selected = _visibility == option;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        setState(() {
                          _visibility = option;
                        });

                        Navigator.pop(context);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.darkGoldGold.withValues(alpha: 0.11)
                              : AppColors.darkGoldBackground.withValues(
                                  alpha: 0.46,
                                ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: selected
                                ? AppColors.darkGoldGold.withValues(alpha: 0.35)
                                : AppColors.darkGoldBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 39,
                              height: 39,
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.darkGoldGold.withValues(
                                        alpha: 0.15,
                                      )
                                    : AppColors.darkGoldSurface,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                _visibilityIcon(option),
                                color: selected
                                    ? AppColors.darkGoldGold
                                    : AppColors.darkGoldTextSecondary,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                option,
                                style: TextStyle(
                                  color: selected
                                      ? AppColors.darkGoldTextPrimary
                                      : AppColors.darkGoldTextSecondary,
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            if (selected)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.darkGoldGold,
                                size: 21,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  IconData _visibilityIcon(String option) {
    switch (option) {
      case 'Public':
        return Icons.public_rounded;

      case 'Followers':
        return Icons.people_alt_outlined;

      case 'Close Friends':
        return Icons.star_outline_rounded;

      case 'Private':
        return Icons.lock_rounded;

      default:
        return Icons.public_rounded;
    }
  }
}

class _VisibilityHeaderIcon extends StatelessWidget {
  const _VisibilityHeaderIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: AppColors.darkGoldGold.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppColors.darkGoldGold.withValues(alpha: 0.17),
        ),
      ),
      child: const Icon(
        Icons.visibility_outlined,
        color: AppColors.darkGoldGold,
        size: 22,
      ),
    );
  }
}

class _GoldHeaderIndicator extends StatelessWidget {
  const _GoldHeaderIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 29,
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
