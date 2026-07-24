import 'dart:io';

import 'package:flutter/material.dart';

import '../../../Api_services/post_service.dart';
import '../home_page.dart';

class PostInfoPage extends StatefulWidget {
  final List<File> imageFiles;

  const PostInfoPage({super.key, required this.imageFiles});

  @override
  State<PostInfoPage> createState() => _PostInfoPageState();
}

class _PostInfoPageState extends State<PostInfoPage> {
  final TextEditingController _captionController = TextEditingController();

  final TextEditingController _locationController = TextEditingController();

  final TextEditingController _tagsController = TextEditingController();

  final PageController _pageController = PageController();

  bool _isLoading = false;
  bool _allowComments = true;
  bool _hideLikeCount = false;
  bool _hdUpload = true;

  int _currentImageIndex = 0;
  String _privacy = 'Public';

  String? _errorMessage;

  static const Color _background = Color(0xFF07090F);
  static const Color _surface = Color(0xFF11141D);
  static const Color _surfaceLight = Color(0xFF181C27);
  static const Color _luxuryGold = Color(0xFFD9B66F);
  static const Color _lightGold = Color(0xFFF4D99B);
  static const Color _textPrimary = Color(0xFFF7F4EE);
  static const Color _textSecondary = Color(0xFFA9ADBA);
  static const Color _borderColor = Color(0xFF292E3A);
  static const Color _danger = Color(0xFFE56F6F);
  // static const Color _success = Color(0xFF66D3A0);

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
      setState(() {
        _errorMessage = 'Caption is required';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final postService = PostService();

      final response = await postService.uploadPost(
        imageFiles: widget.imageFiles,

        // Backend abhi title/description leta hai,
        // isliye caption ko title me bhej rahe hain.
        title: _captionController.text.trim(),

        description:
            '''
              ${_captionController.text.trim()}

              Location: ${_locationController.text.trim()}
              Tags: ${_tagsController.text.trim()}
              Privacy: $_privacy
              Allow Comments: $_allowComments
              Hide Like Count: $_hideLikeCount
              HD Upload: $_hdUpload
            ''',
      );

      if (!mounted) return;

      if (response.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post uploaded successfully 🎉'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomePage()),
          (route) => false,
        );
      } else {
        setState(() {
          _errorMessage = response.error ?? 'Failed to upload post';

          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
    }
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
      backgroundColor: _background,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF07090F), Color(0xFF0C1018), Color(0xFF07090F)],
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
                                  if (_errorMessage != null) ...[
                                    const SizedBox(height: 16),
                                    _buildErrorMessage(),
                                  ],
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
                    color: _surface.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: _borderColor),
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
                    color: _textPrimary,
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
                        color: _textPrimary,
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
                    color: _luxuryGold.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: _luxuryGold.withValues(alpha: 0.18),
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      'Draft',
                      style: TextStyle(
                        color: _luxuryGold,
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
        color: _surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _luxuryGold.withValues(alpha: 0.18)),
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
                        color: _luxuryGold,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.imageFiles.length == 1
                            ? '1 photo'
                            : '${widget.imageFiles.length} photos',
                        style: const TextStyle(
                          color: _textPrimary,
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
                        color: _textPrimary,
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
      color: _surfaceLight,
      child: Center(
        child: Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            color: _background.withValues(alpha: 0.52),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: _borderColor),
          ),
          child: const Icon(
            Icons.image_not_supported_outlined,
            color: _textSecondary,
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
                ? _luxuryGold
                : Colors.white.withValues(alpha: 0.44),
            borderRadius: BorderRadius.circular(100),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: _luxuryGold.withValues(alpha: 0.36),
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
              color: _background.withValues(alpha: 0.50),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: _borderColor),
            ),
            child: TextField(
              controller: _captionController,
              enabled: !_isLoading,
              maxLines: 6,
              minLines: 4,
              maxLength: 2200,
              cursorColor: _luxuryGold,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                setState(() {});
              },
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.55,
              ),
              decoration: InputDecoration(
                hintText: 'Write a caption...',
                hintStyle: TextStyle(
                  color: _textSecondary.withValues(alpha: 0.58),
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
                color: _textSecondary.withValues(alpha: 0.68),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'A meaningful caption can improve engagement.',
                  style: TextStyle(
                    color: _textSecondary.withValues(alpha: 0.70),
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
                  color: captionLength >= 2200
                      ? _danger.withValues(alpha: 0.11)
                      : _luxuryGold.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  '$captionLength / 2200',
                  style: TextStyle(
                    color: captionLength >= 2200 ? _danger : _luxuryGold,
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
            subtitle: _tagsController.text.isEmpty
                ? 'Add username like @mohan'
                : _tagsController.text,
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
            subtitle: _privacy,
            onTap: _showPrivacySheet,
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
            _surfaceLight.withValues(alpha: 0.96),
            _surface.withValues(alpha: 0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _borderColor.withValues(alpha: 0.90)),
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
                  color: _luxuryGold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _luxuryGold.withValues(alpha: 0.16),
                  ),
                ),
                child: Icon(icon, color: _luxuryGold, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: _textSecondary.withValues(alpha: 0.78),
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
                  color: _background.withValues(alpha: 0.47),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: _borderColor),
                ),
                child: Icon(icon, color: _luxuryGold, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _textPrimary,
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
                        color: _textSecondary.withValues(alpha: 0.78),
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
                  color: _background.withValues(alpha: 0.44),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  color: _textSecondary,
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
              color: _background.withValues(alpha: 0.47),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: _borderColor),
            ),
            child: Icon(icon, color: _luxuryGold, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: _textSecondary.withValues(alpha: 0.76),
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
            activeColor: const Color(0xFF18130A),
            activeTrackColor: _luxuryGold,
            inactiveThumbColor: _textSecondary,
            inactiveTrackColor: _borderColor,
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
            _borderColor.withValues(alpha: 0.92),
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
        color: _danger.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _danger.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 37,
            height: 37,
            decoration: BoxDecoration(
              color: _danger.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              color: _danger,
              size: 20,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(
                color: Color(0xFFFFBABA),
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
      color: _background,
      child: SafeArea(
        top: false,
        child: Container(
          height: 79,
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 13),
          decoration: BoxDecoration(
            color: _background.withValues(alpha: 0.98),
            border: Border(
              top: BorderSide(color: _borderColor.withValues(alpha: 0.82)),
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
                      foregroundColor: _textPrimary,
                      side: const BorderSide(color: _borderColor),
                      backgroundColor: _surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Icon(
                      Icons.bookmark_border_rounded,
                      color: _luxuryGold,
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
                                _luxuryGold.withValues(alpha: 0.42),
                                _lightGold.withValues(alpha: 0.32),
                              ],
                            )
                          : const LinearGradient(
                              colors: [_luxuryGold, _lightGold],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: _isLoading
                          ? const []
                          : [
                              BoxShadow(
                                color: _luxuryGold.withValues(alpha: 0.24),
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
                                          color: Color(0xFF18130A),
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text(
                                        'Sharing...',
                                        style: TextStyle(
                                          color: Color(0xFF18130A),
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
                                        color: Color(0xFF18130A),
                                        size: 20,
                                      ),
                                      SizedBox(width: 9),
                                      Text(
                                        'Share Post',
                                        style: TextStyle(
                                          color: Color(0xFF18130A),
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
    _showInputSheet(
      title: 'Tag people',
      subtitle: 'Mention people who appear in this post',
      hint: '@username, @friend',
      icon: Icons.person_add_alt_1_rounded,
      controller: _tagsController,
    );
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
            color: _surfaceLight,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(color: _luxuryGold.withValues(alpha: 0.20)),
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
                  color: _textSecondary.withValues(alpha: 0.28),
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
                      color: _luxuryGold.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: _luxuryGold.withValues(alpha: 0.17),
                      ),
                    ),
                    child: Icon(icon, color: _luxuryGold, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: _textSecondary,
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
                cursorColor: _luxuryGold,
                style: const TextStyle(color: _textPrimary, fontSize: 14),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: TextStyle(
                    color: _textSecondary.withValues(alpha: 0.62),
                  ),
                  prefixIcon: Icon(icon, color: _luxuryGold, size: 20),
                  filled: true,
                  fillColor: _background.withValues(alpha: 0.52),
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
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: _luxuryGold,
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
                      colors: [_luxuryGold, _lightGold],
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
                            color: Color(0xFF18130A),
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

  void _showPrivacySheet() {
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
            color: _surfaceLight,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(color: _luxuryGold.withValues(alpha: 0.20)),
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
                  color: _textSecondary.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              const SizedBox(height: 21),
              const Row(
                children: [
                  _PrivacyHeaderIcon(),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Who can see this post?',
                          style: TextStyle(
                            color: _textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Choose the audience for your content',
                          style: TextStyle(color: _textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ...options.map((option) {
                final bool selected = _privacy == option;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        setState(() {
                          _privacy = option;
                        });

                        Navigator.pop(context);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: selected
                              ? _luxuryGold.withValues(alpha: 0.11)
                              : _background.withValues(alpha: 0.46),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: selected
                                ? _luxuryGold.withValues(alpha: 0.35)
                                : _borderColor,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 39,
                              height: 39,
                              decoration: BoxDecoration(
                                color: selected
                                    ? _luxuryGold.withValues(alpha: 0.15)
                                    : _surface,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                _privacyIcon(option),
                                color: selected ? _luxuryGold : _textSecondary,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                option,
                                style: TextStyle(
                                  color: selected
                                      ? _textPrimary
                                      : _textSecondary,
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
                                color: _luxuryGold,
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

  IconData _privacyIcon(String option) {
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

class _PrivacyHeaderIcon extends StatelessWidget {
  const _PrivacyHeaderIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: const Color(0xFFD9B66F).withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFFD9B66F).withValues(alpha: 0.17),
        ),
      ),
      child: const Icon(
        Icons.visibility_outlined,
        color: Color(0xFFD9B66F),
        size: 22,
      ),
    );
  }
}

class _PostInfoLuxuryBackground extends StatelessWidget {
  const _PostInfoLuxuryBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF07090F), Color(0xFF0C1018), Color(0xFF07090F)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SizedBox.expand(),
        ),
        Positioned(
          top: -125,
          right: -100,
          child: Container(
            width: 285,
            height: 285,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFD9B66F).withValues(alpha: 0.11),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 50,
          left: -150,
          child: Container(
            width: 330,
            height: 330,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF6C63FF).withValues(alpha: 0.065),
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

class _GoldHeaderIndicator extends StatelessWidget {
  const _GoldHeaderIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 29,
      height: 3,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFD9B66F), Color(0xFFF4D99B)],
        ),
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD9B66F).withValues(alpha: 0.35),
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
