import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

import 'camera_manager.dart';
import 'camera_service.dart';

class CameraPreviewWidget extends StatefulWidget {
  const CameraPreviewWidget({
    super.key,
    required this.manager,
    required this.ratio,
    required this.onTapFocus,
    required this.onScaleStart,
    required this.onScale,
  });

  final CameraManager manager;
  final CameraRatio ratio;
  final ValueChanged<Offset> onTapFocus;
  final ValueChanged<ScaleStartDetails> onScaleStart;
  final ValueChanged<double> onScale;

  @override
  State<CameraPreviewWidget> createState() => _CameraPreviewWidgetState();
}

class _CameraPreviewWidgetState extends State<CameraPreviewWidget> {

  Offset? _focusPoint;
  bool _showFocusIndicator = false;
  bool _showZoomHint = false;

  int _focusRequestId = 0;
  int _zoomHintRequestId = 0;

  void _handleTapFocus(
    TapDownDetails details,
    double boxWidth,
    double boxHeight,
  ) {
    if (boxWidth <= 0 || boxHeight <= 0) return;

    final localPoint = details.localPosition;

    final normalizedX = (localPoint.dx / boxWidth).clamp(0.0, 1.0).toDouble();

    final normalizedY = (localPoint.dy / boxHeight).clamp(0.0, 1.0).toDouble();

    widget.onTapFocus(Offset(normalizedX, normalizedY));

    final currentRequestId = ++_focusRequestId;

    setState(() {
      _focusPoint = localPoint;
      _showFocusIndicator = true;
    });

    Future.delayed(const Duration(milliseconds: 1100), () {
      if (!mounted || currentRequestId != _focusRequestId) {
        return;
      }

      setState(() {
        _showFocusIndicator = false;
      });
    });
  }

  void _handleScaleStart(ScaleStartDetails details) {
    widget.onScaleStart(details);

    final currentRequestId = ++_zoomHintRequestId;

    setState(() {
      _showZoomHint = true;
    });

    Future.delayed(const Duration(milliseconds: 850), () {
      if (!mounted || currentRequestId != _zoomHintRequestId) {
        return;
      }

      setState(() {
        _showZoomHint = false;
      });
    });
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    if (details.scale == 1.0) return;

    widget.onScale(details.scale);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.manager.cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.previewSize == null) {
      return _buildLoadingState();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.maxWidth;
        final boxHeight = constraints.maxHeight;

        if (boxWidth <= 0 || boxHeight <= 0) {
          return const ColoredBox(color: Colors.black);
        }

        final frameSize = _calculateFrameSize(
          boxWidth: boxWidth,
          boxHeight: boxHeight,
        );

        final previewScale = _calculatePreviewScale(
          controller: controller,
          frameWidth: frameSize.width,
          frameHeight: frameSize.height,
        );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            _handleTapFocus(details, boxWidth, boxHeight);
          },
          onScaleStart: _handleScaleStart,
          onScaleUpdate: _handleScaleUpdate,
          child: ColoredBox(
            color: Colors.black,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: SizedBox(
                    width: frameSize.width,
                    height: frameSize.height,
                    child: ClipRect(
                      child: RepaintBoundary(
                        child: Transform.scale(
                          scale: previewScale,
                          alignment: Alignment.center,
                          child: Center(child: CameraPreview(controller)),
                        ),
                      ),
                    ),
                  ),
                ),

                _buildPreviewVignette(),

                _buildRatioFrame(
                  frameWidth: frameSize.width,
                  frameHeight: frameSize.height,
                ),

                if (_focusPoint != null)
                  _buildFocusIndicator(point: _focusPoint!),

                _buildZoomHint(),

                if (widget.manager.isCameraSwitching) _buildSwitchingOverlay(),
              ],
            ),
          ),
        );
      },
    );
  }

  Size _calculateFrameSize({
    required double boxWidth,
    required double boxHeight,
  }) {
    final selectedRatio = widget.ratio.aspectRatio;

    if (selectedRatio == null || selectedRatio <= 0) {
      return Size(boxWidth, boxHeight);
    }

    double frameWidth = boxWidth;
    double frameHeight = boxWidth / selectedRatio;

    if (frameHeight > boxHeight) {
      frameHeight = boxHeight;
      frameWidth = boxHeight * selectedRatio;
    }

    frameWidth = frameWidth.clamp(1.0, boxWidth);

    frameHeight = frameHeight.clamp(1.0, boxHeight);

    return Size(frameWidth, frameHeight);
  }

  double _calculatePreviewScale({
    required CameraController controller,
    required double frameWidth,
    required double frameHeight,
  }) {
    final previewSize = controller.value.previewSize;

    if (previewSize == null ||
        previewSize.width <= 0 ||
        previewSize.height <= 0 ||
        frameWidth <= 0 ||
        frameHeight <= 0) {
      return 1;
    }

    /*
     * Camera previewSize generally comes in landscape orientation.
     * Because this screen is portrait, height/width is used to obtain
     * the correct portrait preview ratio.
     */
    final previewRatio = previewSize.height / previewSize.width;

    final frameRatio = frameWidth / frameHeight;

    if (previewRatio <= 0 || frameRatio <= 0) {
      return 1;
    }

    double scale = previewRatio / frameRatio;

    if (scale < 1) {
      scale = 1 / scale;
    }

    /*
     * Protect the preview against invalid or unexpectedly huge values.
     * Transform.scale remains uniform, so the camera image is cropped
     * instead of being stretched.
     */
    return scale.clamp(1.0, 5.0);
  }

  Widget _buildLoadingState() {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: AppColors.cameraSurfaceBlack,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppColors.cameraGold.withValues(alpha: 0.18),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.42),
              blurRadius: 28,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: const Padding(
          padding: EdgeInsets.all(23),
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: AppColors.cameraGold,
            backgroundColor: AppColors.cameraControlsBackgroundOverlayWhite,
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewVignette() {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.92,
            colors: [
              Colors.transparent,
              Colors.transparent,
              Colors.black.withValues(alpha: 0.08),
              Colors.black.withValues(alpha: 0.25),
            ],
            stops: const [0, 0.58, 0.82, 1],
          ),
        ),
      ),
    );
  }

  Widget _buildRatioFrame({
    required double frameWidth,
    required double frameHeight,
  }) {
    return IgnorePointer(
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          width: frameWidth,
          height: frameHeight,
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.055),
              width: 1,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFocusIndicator({required Offset point}) {
    const indicatorSize = 68.0;

    return Positioned(
      left: point.dx - (indicatorSize / 2),
      top: point.dy - (indicatorSize / 2),
      child: IgnorePointer(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: _showFocusIndicator ? 1 : 0,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutBack,
            scale: _showFocusIndicator ? 1 : 1.28,
            child: SizedBox(
              width: indicatorSize,
              height: indicatorSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.cameraGoldSoft,
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.cameraGold.withValues(alpha: 0.22),
                          blurRadius: 15,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),

                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: AppColors.cameraGoldSoft,
                      shape: BoxShape.circle,
                    ),
                  ),

                  Positioned(
                    top: 0,
                    child: Container(
                      width: 15,
                      height: 2,
                      decoration: BoxDecoration(
                        color: AppColors.cameraGoldSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  Positioned(
                    bottom: 0,
                    child: Container(
                      width: 15,
                      height: 2,
                      decoration: BoxDecoration(
                        color: AppColors.cameraGoldSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  Positioned(
                    left: 0,
                    child: Container(
                      width: 2,
                      height: 15,
                      decoration: BoxDecoration(
                        color: AppColors.cameraGoldSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  Positioned(
                    right: 0,
                    child: Container(
                      width: 2,
                      height: 15,
                      decoration: BoxDecoration(
                        color: AppColors.cameraGoldSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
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

  Widget _buildZoomHint() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 175,
      child: IgnorePointer(
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          offset: _showZoomHint ? Offset.zero : const Offset(0, 0.25),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: _showZoomHint ? 1 : 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cameraPreviewAccentDeepCharcoal.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.zoom_in_rounded,
                      color: AppColors.cameraGoldSoft,
                      size: 17,
                    ),
                    SizedBox(width: 7),
                    Text(
                      'Pinch to zoom',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.15,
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

  Widget _buildSwitchingOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          color: Colors.black.withValues(alpha: 0.72),
          alignment: Alignment.center,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.cameraSurfaceBlack,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.cameraGold.withValues(alpha: 0.20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.cameraGold,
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
