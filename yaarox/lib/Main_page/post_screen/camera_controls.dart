import 'dart:async';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class CameraControls extends StatefulWidget {
  const CameraControls({
    super.key,
    required this.isPhotoTaken,
    required this.isRecording,
    required this.onCapture,
    required this.onRetake,
    required this.onNext,
    required this.onSwitchCamera,
    required this.onFlash,
    required this.onGallery,
    required this.onRatio,
    required this.onShutterStart,
    required this.onShutterEnd,
    required this.onModeChanged,
    required this.currentMode,
    required this.ratioLabel,
    required this.flashOn,
    required this.isSwitching,
    required this.onSettings,
  });

  final bool isPhotoTaken;
  final bool isRecording;
  final bool isSwitching;
  final bool flashOn;

  final String currentMode;
  final String ratioLabel;

  final VoidCallback onCapture;
  final VoidCallback onRetake;
  final VoidCallback onNext;
  final VoidCallback onSwitchCamera;
  final VoidCallback onFlash;
  final VoidCallback onGallery;
  final VoidCallback onRatio;
  final VoidCallback onShutterStart;
  final VoidCallback onShutterEnd;
  final ValueChanged<String> onModeChanged;
  final VoidCallback onSettings;

  @override
  State<CameraControls> createState() => _CameraControlsState();
}

class _CameraControlsState extends State<CameraControls>
    with SingleTickerProviderStateMixin {

  late final AnimationController _recordingPulseController;

  Timer? _recordingTimer;

  Duration _recordingDuration = Duration.zero;

  bool _isHoldingShutter = false;
  bool _isModeSelectorVisible = true;
  double _flipTurns = 0;

  @override
  void initState() {
    super.initState();

    _recordingPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
      lowerBound: 0.86,
      upperBound: 1,
    );

    if (widget.isRecording) {
      _startRecordingVisuals();
    }
  }

  @override
  void didUpdateWidget(covariant CameraControls oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!oldWidget.isRecording && widget.isRecording) {
      _startRecordingVisuals();
    }

    if (oldWidget.isRecording && !widget.isRecording) {
      _stopRecordingVisuals();
    }

    if (widget.isPhotoTaken && !oldWidget.isPhotoTaken) {
      _stopRecordingVisuals();
    }

    if (widget.isSwitching && !oldWidget.isSwitching) {
      _isHoldingShutter = false;
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _recordingPulseController.dispose();
    super.dispose();
  }

  void _startRecordingVisuals() {
    if (!_recordingPulseController.isAnimating) {
      _recordingPulseController.repeat(reverse: true);
    }

    _recordingTimer?.cancel();

    if (_recordingDuration == Duration.zero) {
      _recordingDuration = Duration.zero;
    }

    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;

      setState(() {
        _recordingDuration += const Duration(seconds: 1);
      });
    });

    if (mounted) {
      setState(() {});
    }
  }

  void _stopRecordingVisuals() {
    _recordingTimer?.cancel();
    _recordingTimer = null;

    _recordingPulseController
      ..stop()
      ..reset();

    _isHoldingShutter = false;
    _recordingDuration = Duration.zero;

    if (mounted) {
      setState(() {});
    }
  }

  void _handleShutterTap() {
    if (widget.isSwitching || widget.isRecording) {
      return;
    }

    if (widget.isPhotoTaken) {
      widget.onRetake();
    } else {
      widget.onCapture();
    }
  }

  void _handleFlipTap() {
    if (widget.isSwitching || widget.isRecording || widget.isPhotoTaken) {
      return;
    }

    setState(() {
      _flipTurns += 0.5;
    });
    widget.onSwitchCamera();
  }

  void _handleLongPressStart(LongPressStartDetails details) {
    if (widget.isPhotoTaken ||
        widget.isSwitching ||
        widget.isRecording ||
        _isHoldingShutter) {
      return;
    }

    _isHoldingShutter = true;
    _recordingDuration = Duration.zero;

    setState(() {});

    widget.onShutterStart();
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    _finishLongPressRecording();
  }

  void _handleLongPressCancel() {
    _finishLongPressRecording();
  }

  void _finishLongPressRecording() {
    if (!_isHoldingShutter) return;

    _isHoldingShutter = false;

    if (widget.isRecording || _recordingTimer != null) {
      widget.onShutterEnd();
    }

    if (mounted) {
      setState(() {});
    }
  }

  String get _formattedRecordingDuration {
    final minutes = _recordingDuration.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');

    final seconds = _recordingDuration.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');

    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);

    final topPadding = mediaQuery.padding.top;
    final bottomPadding = mediaQuery.padding.bottom;

    return Stack(
      fit: StackFit.expand,
      children: [
        _buildTopControls(topPadding: topPadding),

        _buildCenterStatus(),

        if (widget.isPhotoTaken)
          _buildPhotoPreviewActions(topPadding: topPadding),

        _buildBottomGradient(),

        _buildBottomControls(bottomPadding: bottomPadding),

        if (widget.isSwitching) _buildSwitchingOverlay(),
      ],
    );
  }

  Widget _buildTopControls({required double topPadding}) {
    return Positioned(
      top: topPadding + 14,
      left: 16,
      right: 16,
      child: Row(
        children: [
          _buildTopActionButton(
            icon: widget.flashOn
                ? Icons.flash_on_rounded
                : Icons.flash_off_rounded,
            isActive: widget.flashOn,
            onTap: widget.onFlash,
            tooltip: widget.flashOn ? 'Turn flash off' : 'Turn flash on',
          ),

          const Spacer(),

          _buildRatioButton(),

          const Spacer(),

          _buildTopActionButton(
            icon: Icons.tune_rounded,
            onTap: widget.onSettings,
            tooltip: 'Camera settings',
          ),
        ],
      ),
    );
  }

  Widget _buildTopActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
    bool isActive = false,
  }) {
    return IgnorePointer(
      ignoring: widget.isSwitching,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: widget.isSwitching ? 0.45 : 1,
        child: Tooltip(
          message: tooltip,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Ink(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.cameraGold.withValues(alpha: 0.17)
                      : AppColors.cameraSurfaceBlack.withValues(alpha: 0.58),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isActive
                        ? AppColors.cameraGold.withValues(alpha: 0.42)
                        : Colors.white.withValues(alpha: 0.10),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 9),
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  color: isActive ? AppColors.cameraGoldSoft : Colors.white,
                  size: 23,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRatioButton() {
    return IgnorePointer(
      ignoring: widget.isSwitching || widget.isRecording,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: widget.isSwitching || widget.isRecording ? 0.48 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onRatio,
            borderRadius: BorderRadius.circular(100),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 74, minHeight: 46),
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cameraSurfaceBlack.withValues(alpha: 0.60),
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(
                    color: AppColors.cameraGold.withValues(alpha: 0.20),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.20),
                      blurRadius: 18,
                      offset: const Offset(0, 9),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.aspect_ratio_rounded,
                      color: AppColors.cameraGoldSoft,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.ratioLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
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
    );
  }

  Widget _buildCenterStatus() {
    return Positioned(
      bottom: 208,
      left: 20,
      right: 20,
      child: IgnorePointer(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: widget.isRecording
              ? _buildRecordingStatus()
              : widget.isPhotoTaken
              ? _buildCapturedStatus()
              : _buildCaptureHint(),
        ),
      ),
    );
  }

  Widget _buildRecordingStatus() {
    return Center(
      key: const ValueKey('recording-status'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cameraSurfaceBlack.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: AppColors.cameraRecordingRed.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
              blurRadius: 18,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: _recordingPulseController,
              child: Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: AppColors.cameraRecordingRed,
                  shape: BoxShape.circle,
                ),
              ),
            ),

            const SizedBox(width: 9),

            Text(
              _formattedRecordingDuration,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),

            const SizedBox(width: 9),

            Text(
              'RECORDING',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCapturedStatus() {
    return Center(
      key: const ValueKey('captured-status'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.cameraSurfaceBlack.withValues(alpha: 0.76),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: AppColors.cameraGold.withValues(alpha: 0.24),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: AppColors.cameraGoldSoft,
              size: 18,
            ),
            SizedBox(width: 8),
            Text(
              'Photo captured',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaptureHint() {
    return Center(
      key: const ValueKey('capture-hint'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.cameraSurfaceBlack.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.touch_app_rounded,
              color: AppColors.cameraGoldSoft,
              size: 17,
            ),

            const SizedBox(width: 8),

            Text(
              widget.currentMode == 'Post'
                  ? 'Tap for photo  •  Hold for video'
                  : 'Tap to capture  •  Hold to record',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.05,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoPreviewActions({required double topPadding}) {
    return Positioned(
      top: topPadding + 82,
      left: 18,
      right: 18,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onNext,
              borderRadius: BorderRadius.circular(100),
              child: Ink(
                padding: const EdgeInsets.fromLTRB(18, 11, 14, 11),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.cameraControlsGradientLightGold, AppColors.cameraControlsGradientGold],
                  ),
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.cameraGold.withValues(alpha: 0.28),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Next',
                      style: TextStyle(
                        color: AppColors.chatAccentDeepCharcoal,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.1,
                      ),
                    ),

                    SizedBox(width: 7),

                    Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.chatAccentDeepCharcoal,
                      size: 19,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomGradient() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 210,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                AppColors.cameraDeepBlack.withValues(alpha: 0.98),
                AppColors.cameraDeepBlack.withValues(alpha: 0.84),
                AppColors.cameraDeepBlack.withValues(alpha: 0.24),
                Colors.transparent,
              ],
              stops: const [0, 0.46, 0.82, 1],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls({required double bottomPadding}) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(22, 4, 22, bottomPadding > 0 ? 2 : 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMainControlRow(),

              const SizedBox(height: 7),

              _buildModeSelector(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainControlRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildSideControl(
          icon: Icons.cameraswitch_rounded,
          label: 'Flip',
          onTap: _handleFlipTap,
          isFlip: true,
          isDisabled:
              widget.isSwitching || widget.isRecording || widget.isPhotoTaken,
        ),

        _buildShutterButton(),

        _buildSideControl(
          icon: Icons.photo_library_outlined,
          label: 'Gallery',
          onTap: widget.onGallery,
          isDisabled:
              widget.isSwitching || widget.isRecording || widget.isPhotoTaken,
        ),
      ],
    );
  }

  Widget _buildSideControl({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDisabled,
    bool isFlip = false,
  }) {
    return IgnorePointer(
      ignoring: isDisabled,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: isDisabled ? 0.35 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.075),
                      borderRadius: BorderRadius.circular(19),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.20),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: isFlip
                        ? AnimatedRotation(
                            turns: _flipTurns,
                            duration: const Duration(milliseconds: 420),
                            curve: Curves.easeInOutCubic,
                            child: Icon(icon, color: Colors.white, size: 24),
                          )
                        : Icon(icon, color: Colors.white, size: 24),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.62),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShutterButton() {
    final isRecordingState = widget.isRecording || _isHoldingShutter;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleShutterTap,
      onLongPressStart: widget.isPhotoTaken ? null : _handleLongPressStart,
      onLongPressEnd: widget.isPhotoTaken ? null : _handleLongPressEnd,
      onLongPressCancel: widget.isPhotoTaken ? null : _handleLongPressCancel,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: isRecordingState ? 84 : 82,
        height: isRecordingState ? 84 : 82,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.transparent,
          border: Border.all(
            color: isRecordingState
                ? AppColors.cameraRecordingRed
                : widget.isPhotoTaken
                ? AppColors.cameraGold
                : Colors.white,
            width: isRecordingState ? 4.5 : 4,
          ),
          boxShadow: [
            BoxShadow(
              color: isRecordingState
                  ? AppColors.cameraRecordingRed.withValues(alpha: 0.34)
                  : AppColors.cameraGold.withValues(alpha: 0.13),
              blurRadius: isRecordingState ? 28 : 20,
              spreadRadius: isRecordingState ? 3 : 0,
            ),
          ],
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: isRecordingState
                ? AppColors.cameraRecordingRed
                : widget.isPhotoTaken
                ? AppColors.cameraGold
                : Colors.white,
            shape: isRecordingState ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: isRecordingState ? BorderRadius.circular(19) : null,
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: widget.isPhotoTaken
                ? const Icon(
                    Icons.refresh_rounded,
                    key: ValueKey('retake'),
                    color: AppColors.cameraControlsIconDeepBlack,
                    size: 31,
                  )
                : isRecordingState
                ? const Icon(
                    Icons.stop_rounded,
                    key: ValueKey('recording'),
                    color: Colors.white,
                    size: 30,
                  )
                : const SizedBox(key: ValueKey('capture')),
          ),
        ),
      ),
    );
  }

  Widget _buildModeSelector() {
    final modes = <String>['Story', 'Post', 'Reel'];

    return GestureDetector(
      onVerticalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -120 && _isModeSelectorVisible) {
          setState(() => _isModeSelectorVisible = false);
        } else if (velocity > 120 && !_isModeSelectorVisible) {
          setState(() => _isModeSelectorVisible = true);
        }
      },
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _isModeSelectorVisible
            ? IgnorePointer(
                ignoring:
                    widget.isRecording ||
                    widget.isSwitching ||
                    widget.isPhotoTaken,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity:
                      widget.isRecording ||
                          widget.isSwitching ||
                          widget.isPhotoTaken
                      ? 0.38
                      : 1,
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.055),
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.075),
                      ),
                    ),
                    child: Row(
                      children: modes.map((mode) {
                        return Expanded(
                          child: _buildModeButton(label: mode, mode: mode),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              )
            : Container(
                height: 14,
                width: 54,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
      ),
    );
  }

  Widget _buildModeButton({required String label, required String mode}) {
    final isSelected = widget.currentMode == mode;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => widget.onModeChanged(mode),
        borderRadius: BorderRadius.circular(100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.cameraGold.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: isSelected
                  ? AppColors.cameraGold.withValues(alpha: 0.24)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: isSelected ? 5 : 0,
                height: isSelected ? 5 : 0,
                margin: EdgeInsets.only(right: isSelected ? 7 : 0),
                decoration: const BoxDecoration(
                  color: AppColors.cameraGoldSoft,
                  shape: BoxShape.circle,
                ),
              ),

              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? AppColors.cameraGoldSoft
                      : Colors.white.withValues(alpha: 0.56),
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: isSelected ? 0.25 : 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchingOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: Colors.black.withValues(alpha: 0.16),
          alignment: Alignment.center,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.cameraSurfaceBlack.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.cameraGold.withValues(alpha: 0.20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.34),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.1,
                    color: AppColors.cameraGold,
                    backgroundColor: AppColors.cameraControlsBackgroundOverlayWhite,
                  ),
                ),

                SizedBox(width: 11),

                Text(
                  'Switching camera',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
