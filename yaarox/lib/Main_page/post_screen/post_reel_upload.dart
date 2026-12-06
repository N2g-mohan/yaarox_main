import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:image_picker/image_picker.dart';
import '../../Repositories/story_local_store.dart';

import '../service_page/post_info_page.dart' show PostInfoPage;
import '../service_page/story_upload_page.dart'
    show StoryUploadPage, StoryMediaPickerPage;
import '../friends_page.dart' show FriendsPage;
import '../reels_feature/reel_info_page.dart' show ReelInfoPage;
// import '../reels_feature/reel_settings_model.dart';
import 'camera_controls.dart';
import 'camera_manager.dart';
import 'camera_preview_widget.dart';

class PostPage extends StatefulWidget {
  const PostPage({super.key});

  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final CameraManager _cameraManager;
  late final AnimationController _recordingAnimationController;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _cameraManager = CameraManager();

    _recordingAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      lowerBound: 0.75,
      upperBound: 1,
    )..repeat(reverse: true);

    _initializeCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordingAnimationController.dispose();
    _cameraManager.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;

    unawaited(_cameraManager.handleLifecycle(state));
  }

  Future<void> _initializeCamera() async {
    await _cameraManager.initialize();

    if (mounted) {
      setState(() {});
      if (_cameraManager.isCameraReady) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openGallery();
        });
      }
    }
  }

  Future<void> _capturePhoto() async {
    if (_cameraManager.isRecordingVideo || _cameraManager.isPhotoTaken) {
      return;
    }

    await _cameraManager.capturePhoto();

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _startVideoRecording() async {
    if (_cameraManager.isPhotoTaken || _cameraManager.isRecordingVideo) {
      return;
    }

    await _cameraManager.startVideoRecording();

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _stopVideoRecording() async {
    final video = await _cameraManager.stopVideoRecording();

    if (video != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReelInfoPage(
            videoFile: File(video.path),
            // settings: ReelSettingsModel(),
          ),
        ),
      );
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _retakePhoto() {
    _cameraManager.resetCapture();
    setState(() {});
  }

  void _goNextAfterPhoto() {
    final photo = _cameraManager.capturedPhoto;

    if (photo == null || !mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PostInfoPage(imageFiles: [File(photo.path)]),
      ),
    );
  }

  Future<void> _switchCamera() async {
    await _cameraManager.switchCamera();

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _toggleFlash() async {
    await _cameraManager.toggleFlash();

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openGallery() async {
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage();

    if (picked.isNotEmpty && mounted) {
      final files = picked.map((x) => File(x.path)).toList();

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PostInfoPage(imageFiles: files)),
      );
    }
  }

  Future<void> _pickVideo() async {
    final picker = ImagePicker();

    final picked = await picker.pickVideo(source: ImageSource.gallery);

    if (picked != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReelInfoPage(videoFile: File(picked.path)),
        ),
      );
    }
  }

  Future<void> _pickStoryMedia() async {
    final storyPath = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const StoryMediaPickerPage()),
    );
    if (storyPath == null || !mounted) return;

    final existingStories = await StoryLocalStore.read();
    if (existingStories.length >= StoryLocalStore.maxStories) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You can add up to 5 stories only.')),
        );
      }
      return;
    }

    await StoryLocalStore.add(storyPath);
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const FriendsPage()),
      (route) => false,
    );
    return;
  }

  Future<void> _handleFocus(Offset point) async {
    await _cameraManager.focusAt(point);
  }

  void _handleZoomStart(ScaleStartDetails details) {
    _cameraManager.startZoomGesture();
  }

  Future<void> _handleZoom(double scale) async {
    await _cameraManager.updateZoomByScale(scale);
  }

  void _changeRatio() {
    _cameraManager.cycleRatio();
    setState(() {});
  }

  void _changeMode(String mode) {
    _cameraManager.setMode(mode);
    setState(() {});

    if (mode == 'Story') {
      _pickStoryMedia();
    } else if (mode == 'Post') {
      _openGallery();
    } else if (mode == 'Reel') {
      _pickVideo();
    }
  }

  void _openCameraSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.cameraSurfaceBlack,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(top: BorderSide(color: AppColors.postUploadBorderOverlayGold)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildSettingItem(
                    icon: Icons.flip_camera_ios_rounded,
                    title: 'Switch Camera',
                    subtitle: 'Change between front and rear camera',
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await _switchCamera();
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildSettingItem(
                    icon: Icons.restart_alt_rounded,
                    title: 'Reset Camera',
                    subtitle: 'Restore and initialize the camera again',
                    isDestructive: true,
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await _initializeCamera();
                    },
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    String? trailingText,
    bool isActive = false,
    bool isDestructive = false,
  }) {
    final itemColor = isDestructive
        ? AppColors.postUploadAccentRed
        : isActive
        ? AppColors.cameraGoldSoft
        : Colors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.045),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? AppColors.cameraGold.withValues(alpha: 0.30)
                  : Colors.white.withValues(alpha: 0.07),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: isDestructive
                      ? AppColors.postUploadAccentRed.withValues(alpha: 0.10)
                      : isActive
                      ? AppColors.cameraGold.withValues(alpha: 0.15)
                      : Colors.white.withValues(alpha: 0.055),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: itemColor, size: 22),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: itemColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.postUploadTextGrayShade1,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              if (trailingText != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.cameraGold.withValues(alpha: 0.14)
                        : Colors.white.withValues(alpha: 0.055),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                      color: isActive
                          ? AppColors.cameraGold.withValues(alpha: 0.23)
                          : Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Text(
                    trailingText,
                    style: TextStyle(
                      color: isActive
                          ? AppColors.cameraGoldSoft
                          : AppColors.postUploadAccentLightGray,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.postUploadIconGray,
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraContent(CameraManager manager) {
    if (manager.isPhotoTaken && manager.capturedPhoto != null) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        child: Image.file(
          File(manager.capturedPhoto!.path),
          key: ValueKey(manager.capturedPhoto!.path),
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      );
    }

    return AnimatedBuilder(
      animation: manager,
      builder: (context, _) {
        final controller = manager.cameraController;

        if (manager.isCameraSwitching ||
            controller == null ||
            !controller.value.isInitialized) {
          return const ColoredBox(color: AppColors.cameraDeepBlack);
        }

        return CameraPreviewWidget(
          key: ValueKey(
            '${controller.description.name}_'
            '${controller.description.lensDirection}_'
            '${manager.ratioLabel}',
          ),
          manager: manager,
          ratio: manager.ratio,
          onTapFocus: _handleFocus,
          onScaleStart: _handleZoomStart,
          onScale: _handleZoom,
        );
      },
    );
  }

  Widget _buildCameraGradientOverlay() {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 190,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.72),
                    Colors.black.withValues(alpha: 0.30),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 290,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.92),
                    Colors.black.withValues(alpha: 0.58),
                    Colors.black.withValues(alpha: 0.14),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewFrame() {
    return IgnorePointer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecordingIndicator(CameraManager manager) {
    if (!manager.isRecordingVideo) {
      return const SizedBox.shrink();
    }

    return Positioned(
      top: MediaQuery.paddingOf(context).top + 18,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.postUploadAccentDeepBlack.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: AppColors.postUploadBorderRed.withValues(alpha: 0.35),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ScaleTransition(
                  scale: _recordingAnimationController,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.postUploadBorderRed,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'RECORDING',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraLoading(CameraManager manager) {
    final controller = manager.cameraController;

    final isLoading =
        manager.isCameraSwitching ||
        (controller == null && manager.errorMessage == null);

    if (!isLoading) {
      return const SizedBox.shrink();
    }

    return Positioned.fill(
      child: IgnorePointer(
        child: ColoredBox(
          color: AppColors.cameraDeepBlack,
          child: Center(
            child: Container(
              width: 86,
              height: 86,
              decoration: BoxDecoration(
                color: AppColors.cameraSurfaceBlack,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppColors.cameraGold.withValues(alpha: 0.20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.38),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: const Padding(
                padding: EdgeInsets.all(28),
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.cameraGold,
                  backgroundColor: AppColors.cameraControlsBackgroundOverlayWhite,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(CameraManager manager) {
    if (manager.errorMessage == null || manager.isCameraReady) {
      return const SizedBox.shrink();
    }

    return Positioned.fill(
      child: Container(
        color: AppColors.cameraDeepBlack.withValues(alpha: 0.92),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.cameraSurfaceBlack,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 32,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  color: AppColors.postUploadAccentRed.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.postUploadAccentRed.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.camera_alt_outlined,
                  color: AppColors.postUploadIconRed,
                  size: 29,
                ),
              ),

              const SizedBox(height: 18),

              const Text(
                'Camera unavailable',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.25,
                ),
              ),

              const SizedBox(height: 9),

              Text(
                manager.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.postUploadTextGrayShade2,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _initializeCamera,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  label: const Text('Try Again'),
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: AppColors.cameraGold,
                    foregroundColor: AppColors.postUploadForegroundDeepCharcoal,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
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

  @override
  Widget build(BuildContext context) {
    final manager = _cameraManager;

    return Scaffold(
      backgroundColor: AppColors.cameraDeepBlack,
      body: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: _buildCameraContent(manager)),

            _buildCameraGradientOverlay(),

            _buildPreviewFrame(),

            _buildRecordingIndicator(manager),

            _buildCameraLoading(manager),

            _buildErrorState(manager),

            CameraControls(
              isPhotoTaken: manager.isPhotoTaken,
              isRecording: manager.isRecordingVideo,
              isSwitching: manager.isCameraSwitching,
              flashOn: manager.flashOn,
              currentMode: manager.currentMode,
              ratioLabel: manager.ratioLabel,
              onCapture: _capturePhoto,
              onRetake: _retakePhoto,
              onNext: _goNextAfterPhoto,
              onSwitchCamera: _switchCamera,
              onFlash: _toggleFlash,
              onGallery: _openGallery,
              onRatio: _changeRatio,
              onSettings: _openCameraSettings,
              onShutterStart: _startVideoRecording,
              onShutterEnd: _stopVideoRecording,
              onModeChanged: _changeMode,
            ),
          ],
        ),
      ),
    );
  }
}
