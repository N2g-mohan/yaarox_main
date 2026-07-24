import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';

enum CameraRatio { full, ratio916, ratio11, ratio43, ratio45 }

extension CameraRatioExtension on CameraRatio {
  String get label {
    switch (this) {
      case CameraRatio.full:
        return 'Full';

      case CameraRatio.ratio916:
        return '9:16';

      case CameraRatio.ratio11:
        return '1:1';

      case CameraRatio.ratio43:
        return '4:3';

      case CameraRatio.ratio45:
        return '4:5';
    }
  }

  double? get aspectRatio {
    switch (this) {
      case CameraRatio.full:
        return null;

      case CameraRatio.ratio916:
        return 9 / 16;

      case CameraRatio.ratio11:
        return 1;

      case CameraRatio.ratio43:
        return 4 / 3;

      case CameraRatio.ratio45:
        return 4 / 5;
    }
  }
}

class CameraService {
  CameraController? controller;
  List<CameraDescription> cameras = [];

  CameraLensDirection currentLens = CameraLensDirection.back;

  bool isInitialized = false;
  bool isInitializing = false;
  bool flashOn = false;
  bool isRecording = false;

  String? errorMessage;

  bool _microphonePermissionGranted = false;
  bool _isDisposed = false;

  final List<ResolutionPreset> _resolutionFallbacks = [
    ResolutionPreset.medium,
    ResolutionPreset.low,
    ResolutionPreset.high,
  ];

  Future<void> requestPermissions() async {
    errorMessage = null;

    final cameraStatus = await Permission.camera.request();

    if (cameraStatus.isPermanentlyDenied) {
      errorMessage =
          'Camera permission is permanently denied. Please enable it from app settings.';
      return;
    }

    if (!cameraStatus.isGranted) {
      errorMessage = 'Camera permission required';
      return;
    }

    final microphoneStatus = await Permission.microphone.request();

    _microphonePermissionGranted = microphoneStatus.isGranted;

    /*
     * Storage permission is mainly required for older Android versions.
     * Photos and videos permissions are requested independently for
     * newer Android versions.
     *
     * Failure of these permissions should not prevent the live camera
     * preview from opening.
     */
    try {
      await Permission.storage.request();
    } catch (_) {}

    try {
      await Permission.photos.request();
    } catch (_) {}

    try {
      await Permission.videos.request();
    } catch (_) {}
  }

  Future<void> initializeCamera({
    required CameraLensDirection lensDirection,
  }) async {
    if (isInitializing || _isDisposed) return;

    isInitializing = true;
    isInitialized = false;
    errorMessage = null;

    try {
      final cameraPermission = await Permission.camera.status;

      if (!cameraPermission.isGranted) {
        await requestPermissions();

        if (errorMessage != null) {
          return;
        }
      } else {
        final microphonePermission = await Permission.microphone.status;

        _microphonePermissionGranted = microphonePermission.isGranted;
      }

      cameras = await availableCameras().timeout(const Duration(seconds: 10));

      if (_isDisposed) return;

      if (cameras.isEmpty) {
        errorMessage = 'No camera found on this device';
        return;
      }

      final selectedCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == lensDirection,
        orElse: () => cameras.first,
      );

      await _disposeCurrentController();

      if (_isDisposed) return;

      /*
       * Android ko old camera texture aur native camera resource
       * completely release karne ke liye small delay diya gaya hai.
       */
      if (Platform.isAndroid) {
        await Future.delayed(const Duration(milliseconds: 250));
      }

      if (_isDisposed) return;

      CameraController? initializedController;

      for (final preset in _resolutionFallbacks) {
        if (_isDisposed) return;

        CameraController? temporaryController;

        try {
          temporaryController = CameraController(
            selectedCamera,
            preset,
            enableAudio: _microphonePermissionGranted,
            imageFormatGroup: Platform.isAndroid
                ? ImageFormatGroup.jpeg
                : ImageFormatGroup.bgra8888,
          );

          await temporaryController.initialize().timeout(
            const Duration(seconds: 10),
          );

          if (_isDisposed) {
            await temporaryController.dispose();
            return;
          }

          initializedController = temporaryController;
          break;
        } catch (_) {
          try {
            await temporaryController?.dispose();
          } catch (_) {}

          temporaryController = null;
        }
      }

      if (initializedController == null) {
        errorMessage =
            'Unable to start camera. Please close other camera apps and try again.';
        isInitialized = false;
        return;
      }

      controller = initializedController;
      currentLens = selectedCamera.lensDirection;

      flashOn = false;
      isRecording = false;
      isInitialized = true;

      try {
        await controller!.setFlashMode(FlashMode.off);
      } catch (_) {}
    } on CameraException catch (error) {
      errorMessage = _cameraExceptionMessage(error);
      isInitialized = false;

      await _disposeCurrentController();
    } on TimeoutException {
      errorMessage = 'Camera took too long to start. Please try again.';
      isInitialized = false;

      await _disposeCurrentController();
    } catch (error) {
      errorMessage = 'Camera error: $error';
      isInitialized = false;

      await _disposeCurrentController();
    } finally {
      isInitializing = false;
    }
  }

  Future<void> switchCamera() async {
    if (_isDisposed || isInitializing || isRecording || cameras.length < 2) {
      return;
    }

    final nextLens = currentLens == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;

    await initializeCamera(lensDirection: nextLens);
  }

  Future<void> toggleFlash() async {
    final activeController = controller;

    if (_isDisposed ||
        activeController == null ||
        !activeController.value.isInitialized ||
        isInitializing) {
      return;
    }

    if (currentLens == CameraLensDirection.front) {
      errorMessage = 'Front camera flash is not supported';
      return;
    }

    final nextFlashState = !flashOn;

    try {
      await activeController.setFlashMode(
        nextFlashState ? FlashMode.torch : FlashMode.off,
      );

      flashOn = nextFlashState;
      errorMessage = null;
    } on CameraException {
      errorMessage = 'Flash is not available on this camera';
    } catch (_) {
      errorMessage = 'Unable to change flash mode';
    }
  }

  Future<XFile?> capturePhoto() async {
    final activeController = controller;

    if (_isDisposed ||
        activeController == null ||
        !activeController.value.isInitialized ||
        activeController.value.isTakingPicture ||
        activeController.value.isRecordingVideo ||
        isRecording ||
        isInitializing) {
      return null;
    }

    try {
      errorMessage = null;

      return await activeController.takePicture();
    } on CameraException catch (error) {
      errorMessage = _cameraExceptionMessage(
        error,
        fallback: 'Photo capture failed',
      );

      return null;
    } catch (_) {
      errorMessage = 'Photo capture failed';
      return null;
    }
  }

  Future<void> startVideoRecording() async {
    final activeController = controller;

    if (_isDisposed ||
        activeController == null ||
        !activeController.value.isInitialized ||
        activeController.value.isRecordingVideo ||
        activeController.value.isTakingPicture ||
        isInitializing) {
      return;
    }

    try {
      errorMessage = null;

      await activeController.startVideoRecording();

      isRecording = true;
    } on CameraException catch (error) {
      errorMessage = _cameraExceptionMessage(
        error,
        fallback: 'Video recording failed',
      );

      isRecording = false;
    } catch (_) {
      errorMessage = 'Video recording failed';
      isRecording = false;
    }
  }

  Future<XFile?> stopVideoRecording() async {
    final activeController = controller;

    if (_isDisposed ||
        activeController == null ||
        !activeController.value.isInitialized ||
        !activeController.value.isRecordingVideo) {
      isRecording = false;
      return null;
    }

    try {
      final video = await activeController.stopVideoRecording();

      isRecording = false;
      errorMessage = null;

      return video;
    } on CameraException catch (error) {
      errorMessage = _cameraExceptionMessage(
        error,
        fallback: 'Unable to stop video recording',
      );

      isRecording = false;
      return null;
    } catch (_) {
      errorMessage = 'Unable to stop video recording';
      isRecording = false;
      return null;
    }
  }

  Future<void> setFocusPoint(Offset point) async {
    final activeController = controller;

    if (_isDisposed ||
        activeController == null ||
        !activeController.value.isInitialized ||
        isInitializing) {
      return;
    }

    final normalizedPoint = Offset(
      point.dx.clamp(0.0, 1.0).toDouble(),
      point.dy.clamp(0.0, 1.0).toDouble(),
    );

    try {
      await activeController.setFocusPoint(normalizedPoint);

      await activeController.setExposurePoint(normalizedPoint);
    } catch (_) {
      /*
       * Kuch devices manual focus/exposure support nahi karte.
       * Is failure se camera preview ko stop nahi karna hai.
       */
    }
  }

  Future<void> pauseCamera() async {
    if (_isDisposed) return;

    final activeController = controller;

    /*
     * Lifecycle pause ke time recording active ho to pehle safely
     * stop karne ki koshish karte hain.
     */
    if (activeController != null &&
        activeController.value.isInitialized &&
        activeController.value.isRecordingVideo) {
      try {
        await activeController.stopVideoRecording();
      } catch (_) {}
    }

    isRecording = false;
    flashOn = false;

    await _disposeCurrentController();
  }

  Future<void> resumeCamera() async {
    if (_isDisposed || isInitializing || isInitialized) {
      return;
    }

    await initializeCamera(lensDirection: currentLens);
  }

  Future<void> dispose() async {
    if (_isDisposed) return;

    _isDisposed = true;
    isInitializing = false;
    isRecording = false;
    flashOn = false;

    await _disposeCurrentController();
  }

  Future<void> _disposeCurrentController() async {
    final oldController = controller;

    controller = null;
    isInitialized = false;

    if (oldController == null) return;

    try {
      if (oldController.value.isInitialized &&
          oldController.value.isRecordingVideo) {
        try {
          await oldController.stopVideoRecording();
        } catch (_) {}
      }

      await oldController.dispose();
    } catch (_) {}
  }

  String _cameraExceptionMessage(
    CameraException error, {
    String fallback = 'Unable to use camera',
  }) {
    switch (error.code) {
      case 'CameraAccessDenied':
        return 'Camera permission required';

      case 'CameraAccessDeniedWithoutPrompt':
        return 'Please enable camera permission from app settings';

      case 'CameraAccessRestricted':
        return 'Camera access is restricted on this device';

      case 'AudioAccessDenied':
        return 'Microphone permission is required for video audio';

      case 'AudioAccessDeniedWithoutPrompt':
        return 'Please enable microphone permission from app settings';

      case 'AudioAccessRestricted':
        return 'Microphone access is restricted on this device';

      case 'CameraInUse':
        return 'Camera is currently being used by another app';

      case 'VideoRecordingFailed':
        return 'Video recording failed';

      default:
        return error.description?.isNotEmpty == true
            ? error.description!
            : fallback;
    }
  }
}
