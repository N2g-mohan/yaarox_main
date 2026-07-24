import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';

import 'camera_service.dart';

class CameraManager extends ChangeNotifier {
  CameraManager() {
    _service = CameraService();
  }

  late final CameraService _service;

  CameraRatio selectedRatio = CameraRatio.full;
  String currentMode = 'Post';

  bool isPhotoTaken = false;
  bool isCameraSwitching = false;
  bool isRecordingVideo = false;

  XFile? capturedPhoto;
  XFile? recordedVideo;

  String? errorMessage;
  List<AssetEntity> recentPhotos = [];

  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _zoomLevel = 1.0;
  double _baseZoomLevel = 1.0;

  bool _isDisposed = false;
  bool _isManagerInitializing = false;
  bool _isLifecycleChanging = false;
  bool _isCapturingPhoto = false;
  bool _isSettingZoom = false;

  CameraController? get cameraController {
    if (_isDisposed) return null;
    return _service.controller;
  }

  List<CameraDescription> get cameras => _service.cameras;

  CameraLensDirection get currentLens => _service.currentLens;

  bool get isCameraReady => !_isDisposed && _service.isInitialized;

  bool get isInitializing => _isManagerInitializing || _service.isInitializing;

  bool get flashOn => _service.flashOn;

  double get zoomLevel => _zoomLevel;

  double get minZoomLevel => _minZoom;

  double get maxZoomLevel => _maxZoom;

  CameraRatio get ratio => selectedRatio;

  String get ratioLabel => selectedRatio.label;

  void _safeNotifyListeners() {
    if (_isDisposed) return;
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_isDisposed || _isManagerInitializing || _service.isInitializing) {
      return;
    }

    _isManagerInitializing = true;
    errorMessage = null;
    _safeNotifyListeners();

    try {
      await _service.requestPermissions();

      if (_isDisposed) return;

      if (_service.errorMessage != null) {
        errorMessage = _service.errorMessage;
        return;
      }

      await _service.initializeCamera(lensDirection: CameraLensDirection.back);

      if (_isDisposed) return;

      await _loadZoomLimits();

      if (_isDisposed) return;

      errorMessage = _service.errorMessage;

      isPhotoTaken = false;
      isRecordingVideo = false;

      capturedPhoto = null;
      recordedVideo = null;
    } catch (error) {
      errorMessage = 'Unable to initialize camera: $error';
    } finally {
      _isManagerInitializing = false;
      _safeNotifyListeners();
    }
  }

  Future<void> initializeWithLens(CameraLensDirection lensDirection) async {
    if (_isDisposed || _isManagerInitializing || _service.isInitializing) {
      return;
    }

    _isManagerInitializing = true;
    errorMessage = null;
    _safeNotifyListeners();

    try {
      await _service.initializeCamera(lensDirection: lensDirection);

      if (_isDisposed) return;

      await _loadZoomLimits();

      if (_isDisposed) return;

      errorMessage = _service.errorMessage;

      isPhotoTaken = false;
      isRecordingVideo = false;

      capturedPhoto = null;
      recordedVideo = null;
    } catch (error) {
      errorMessage = 'Unable to initialize camera: $error';
    } finally {
      _isManagerInitializing = false;
      _safeNotifyListeners();
    }
  }

  Future<void> _loadZoomLimits() async {
    final controller = cameraController;

    if (_isDisposed || controller == null || !controller.value.isInitialized) {
      _resetZoomValues();
      return;
    }

    try {
      final minimumZoom = await controller.getMinZoomLevel();

      if (_isDisposed || controller != cameraController) {
        return;
      }

      final maximumZoom = await controller.getMaxZoomLevel();

      if (_isDisposed || controller != cameraController) {
        return;
      }

      _minZoom = minimumZoom;
      _maxZoom = maximumZoom;

      if (_maxZoom < _minZoom) {
        _maxZoom = _minZoom;
      }

      _zoomLevel = _minZoom;
      _baseZoomLevel = _minZoom;

      await controller.setZoomLevel(_zoomLevel);
    } catch (_) {
      _resetZoomValues();
    }
  }

  void _resetZoomValues() {
    _minZoom = 1.0;
    _maxZoom = 1.0;
    _zoomLevel = 1.0;
    _baseZoomLevel = 1.0;
  }

  Future<void> switchCamera() async {
    if (_isDisposed ||
        cameras.length < 2 ||
        isCameraSwitching ||
        isRecordingVideo ||
        isPhotoTaken ||
        _isManagerInitializing ||
        _service.isInitializing) {
      return;
    }

    isCameraSwitching = true;
    errorMessage = null;
    _safeNotifyListeners();

    try {
      await _service.switchCamera();

      if (_isDisposed) return;

      await _loadZoomLimits();

      if (_isDisposed) return;

      isPhotoTaken = false;
      isRecordingVideo = false;

      capturedPhoto = null;
      recordedVideo = null;

      errorMessage = _service.errorMessage;
    } catch (error) {
      errorMessage = 'Unable to switch camera: $error';
    } finally {
      isCameraSwitching = false;
      _safeNotifyListeners();
    }
  }

  Future<void> toggleFlash() async {
    if (_isDisposed ||
        isCameraSwitching ||
        _isManagerInitializing ||
        isPhotoTaken) {
      return;
    }

    await _service.toggleFlash();

    if (_isDisposed) return;

    errorMessage = _service.errorMessage;
    _safeNotifyListeners();
  }

  Future<XFile?> capturePhoto() async {
    if (_isDisposed ||
        isRecordingVideo ||
        isPhotoTaken ||
        _isCapturingPhoto ||
        isCameraSwitching ||
        _isManagerInitializing) {
      return null;
    }

    _isCapturingPhoto = true;
    errorMessage = null;

    try {
      final photo = await _service.capturePhoto();

      if (_isDisposed) return null;

      if (photo == null) {
        errorMessage = _service.errorMessage ?? 'Photo capture failed';

        return null;
      }

      XFile finalPhoto = photo;

      try {
        finalPhoto = await _processCapturedImage(photo);
      } catch (error) {
        /*
         * Image processing fail hone par original captured photo
         * use hoga. User ka capture lose nahi hoga.
         */
        debugPrint('Captured image processing failed: $error');
      }

      if (_isDisposed) return null;

      capturedPhoto = finalPhoto;
      isPhotoTaken = true;
      errorMessage = null;

      return capturedPhoto;
    } catch (error) {
      errorMessage = 'Photo capture failed: $error';
      return null;
    } finally {
      _isCapturingPhoto = false;
      _safeNotifyListeners();
    }
  }

  Future<XFile> _processCapturedImage(XFile photo) async {
    final originalFile = File(photo.path);

    if (!await originalFile.exists()) {
      return photo;
    }

    final bytes = await originalFile.readAsBytes();

    img.Image? image = img.decodeImage(bytes);

    if (image == null) {
      return photo;
    }

    /*
     * Camera image ke EXIF orientation ko actual pixels par apply
     * karta hai. Isse kuch Android devices par rotated capture fix
     * hota hai.
     */
    image = img.bakeOrientation(image);

    /*
     * Front camera ke captured result ko preview orientation se
     * match karne ke liye horizontal flip.
     */
    if (currentLens == CameraLensDirection.front) {
      image = img.flipHorizontal(image);
    }

    final targetRatio = selectedRatio.aspectRatio;

    if (targetRatio != null && targetRatio > 0) {
      image = _cropImageToRatio(image: image, targetRatio: targetRatio);
    }

    final outputPath = _createProcessedImagePath(photo.path);

    final processedFile = File(outputPath);

    final encodedImage = img.encodeJpg(image, quality: 95);

    await processedFile.writeAsBytes(encodedImage, flush: true);

    return XFile(processedFile.path);
  }

  img.Image _cropImageToRatio({
    required img.Image image,
    required double targetRatio,
  }) {
    final imageWidth = image.width;
    final imageHeight = image.height;

    if (imageWidth <= 0 || imageHeight <= 0) {
      return image;
    }

    final currentRatio = imageWidth / imageHeight;

    int cropWidth = imageWidth;
    int cropHeight = imageHeight;

    if (currentRatio > targetRatio) {
      cropWidth = (imageHeight * targetRatio).round();

      cropHeight = imageHeight;
    } else {
      cropWidth = imageWidth;

      cropHeight = (imageWidth / targetRatio).round();
    }

    cropWidth = cropWidth.clamp(1, imageWidth);

    cropHeight = cropHeight.clamp(1, imageHeight);

    final cropX = ((imageWidth - cropWidth) / 2).round();

    final cropY = ((imageHeight - cropHeight) / 2).round();

    return img.copyCrop(
      image,
      x: cropX,
      y: cropY,
      width: cropWidth,
      height: cropHeight,
    );
  }

  String _createProcessedImagePath(String originalPath) {
    final lastSeparator = originalPath.lastIndexOf(Platform.pathSeparator);

    final lastDot = originalPath.lastIndexOf('.');

    final hasValidExtension = lastDot > lastSeparator;

    if (hasValidExtension) {
      final pathWithoutExtension = originalPath.substring(0, lastDot);

      return '${pathWithoutExtension}_fixed.jpg';
    }

    return '${originalPath}_fixed.jpg';
  }

  Future<void> startVideoRecording() async {
    if (_isDisposed ||
        isPhotoTaken ||
        isRecordingVideo ||
        isCameraSwitching ||
        _isManagerInitializing ||
        _isCapturingPhoto) {
      return;
    }

    errorMessage = null;

    await _service.startVideoRecording();

    if (_isDisposed) return;

    if (_service.isRecording) {
      isRecordingVideo = true;
      recordedVideo = null;
      errorMessage = null;
    } else {
      isRecordingVideo = false;
      errorMessage = _service.errorMessage ?? 'Video recording failed';
    }

    _safeNotifyListeners();
  }

  Future<XFile?> stopVideoRecording() async {
    if (_isDisposed) return null;

    if (!isRecordingVideo && !_service.isRecording) {
      return null;
    }

    final video = await _service.stopVideoRecording();

    if (_isDisposed) return null;

    recordedVideo = video;
    isRecordingVideo = false;

    if (video != null) {
      errorMessage = null;
    } else {
      errorMessage = _service.errorMessage ?? 'Video stop failed';
    }

    _safeNotifyListeners();

    return video;
  }

  void resetCapture() {
    if (_isDisposed) return;

    isPhotoTaken = false;
    capturedPhoto = null;
    recordedVideo = null;
    errorMessage = null;

    _safeNotifyListeners();
  }

  void setMode(String mode) {
    if (_isDisposed || mode == currentMode || isRecordingVideo) {
      return;
    }

    currentMode = mode;
    _safeNotifyListeners();
  }

  void cycleRatio() {
    if (_isDisposed || isRecordingVideo || isCameraSwitching) {
      return;
    }

    switch (selectedRatio) {
      case CameraRatio.full:
        selectedRatio = CameraRatio.ratio916;
        break;

      case CameraRatio.ratio916:
        selectedRatio = CameraRatio.ratio11;
        break;

      case CameraRatio.ratio11:
        selectedRatio = CameraRatio.ratio43;
        break;

      case CameraRatio.ratio43:
        selectedRatio = CameraRatio.ratio45;
        break;

      case CameraRatio.ratio45:
        selectedRatio = CameraRatio.full;
        break;
    }

    _safeNotifyListeners();
  }

  void startZoomGesture() {
    if (_isDisposed) return;

    _baseZoomLevel = _zoomLevel;
  }

  Future<void> updateZoomByScale(double scale) async {
    final controller = cameraController;

    if (_isDisposed ||
        controller == null ||
        !controller.value.isInitialized ||
        isCameraSwitching ||
        _isSettingZoom ||
        scale <= 0) {
      return;
    }

    final calculatedZoom = _baseZoomLevel * scale;

    final newZoom = calculatedZoom.clamp(_minZoom, _maxZoom).toDouble();

    if ((newZoom - _zoomLevel).abs() < 0.02) {
      return;
    }

    _isSettingZoom = true;

    try {
      await controller.setZoomLevel(newZoom);

      if (_isDisposed || controller != cameraController) {
        return;
      }

      _zoomLevel = newZoom;
      _safeNotifyListeners();
    } on CameraException catch (error) {
      debugPrint(
        'Camera zoom error: ${error.code} '
        '${error.description}',
      );
    } catch (error) {
      debugPrint('Zoom error: $error');
    } finally {
      _isSettingZoom = false;
    }
  }

  Future<void> focusAt(Offset point) async {
    if (_isDisposed || isCameraSwitching || _isManagerInitializing) {
      return;
    }

    final normalizedPoint = Offset(
      point.dx.clamp(0.0, 1.0).toDouble(),
      point.dy.clamp(0.0, 1.0).toDouble(),
    );

    await _service.setFocusPoint(normalizedPoint);
  }

  Future<void> handleLifecycle(AppLifecycleState state) async {
    if (_isDisposed || _isLifecycleChanging) {
      return;
    }

    _isLifecycleChanging = true;

    try {
      switch (state) {
        case AppLifecycleState.inactive:
        case AppLifecycleState.paused:
        case AppLifecycleState.detached:
        case AppLifecycleState.hidden:
          /*
           * Camera pause hote waqt manager state bhi reset hogi.
           * Service recording ko safely stop/dispose karegi.
           */
          isRecordingVideo = false;
          isCameraSwitching = false;
          _isCapturingPhoto = false;
          _isSettingZoom = false;

          await _service.pauseCamera();

          if (_isDisposed) return;

          errorMessage = _service.errorMessage;
          _safeNotifyListeners();
          break;

        case AppLifecycleState.resumed:
          /*
           * Pehle wale code me resumeCamera ke baad
           * initializeWithLens dobara call ho raha tha.
           *
           * Ab CameraService.resumeCamera hi camera initialize karega.
           */
          await _service.resumeCamera();

          if (_isDisposed) return;

          if (_service.isInitialized) {
            await _loadZoomLimits();
          }

          if (_isDisposed) return;

          errorMessage = _service.errorMessage;
          isRecordingVideo = false;
          isCameraSwitching = false;

          _safeNotifyListeners();
          break;
      }
    } catch (error) {
      if (!_isDisposed) {
        errorMessage = 'Camera lifecycle error: $error';

        _safeNotifyListeners();
      }
    } finally {
      _isLifecycleChanging = false;
    }
  }

  Future<void> fetchRecentPhotos() async {
    if (_isDisposed) return;

    try {
      final permissionState = await PhotoManager.requestPermissionExtend();

      if (_isDisposed || !permissionState.isAuth) {
        return;
      }

      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: true,
      );

      if (_isDisposed || albums.isEmpty) {
        return;
      }

      final photos = await albums.first.getAssetListPaged(page: 0, size: 10);

      if (_isDisposed) return;

      recentPhotos = photos;
      _safeNotifyListeners();
    } catch (error) {
      debugPrint('Recent photos loading error: $error');
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;

    _isDisposed = true;

    isRecordingVideo = false;
    isCameraSwitching = false;
    _isCapturingPhoto = false;
    _isSettingZoom = false;

    /*
     * ChangeNotifier.dispose synchronous hota hai, jabki camera
     * controller dispose async hai. Isliye unawaited correct hai.
     */
    unawaited(_service.dispose());

    super.dispose();
  }
}
