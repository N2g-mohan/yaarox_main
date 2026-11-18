import 'dart:async';

import 'package:flutter/foundation.dart';

class UploadStatusController extends ChangeNotifier {
  UploadStatusController._();

  static final UploadStatusController instance = UploadStatusController._();

  String? _kind;
  String? _title;
  double _progress = 0;
  bool _isUploading = false;
  String? _error;
  String? _success;
  bool _completedSuccessfully = false;
  Timer? _hideTimer;

  String? get kind => _kind;
  String? get title => _title;
  double get progress => _progress;
  bool get isUploading => _isUploading;
  String? get error => _error;

  void start({required String kind, required String title}) {
    _hideTimer?.cancel();
    _kind = kind;
    _title = title;
    _progress = 0;
    _isUploading = true;
    _error = null;
    _success = null;
    _completedSuccessfully = false;
    notifyListeners();
  }

  void update(double value) {
    if (!_isUploading) return;
    _progress = value.clamp(0, 1);
    notifyListeners();
  }

  void complete() {
    _progress = 1;
    _isUploading = false;
    _error = null;
    _success = null;
    _completedSuccessfully = true;
    notifyListeners();
    _scheduleHide();
  }

  void fail(String message) {
    _isUploading = false;
    _error = message;
    _success = null;
    _completedSuccessfully = false;
    notifyListeners();
    _scheduleHide();
  }

  String? consumeError() {
    final message = _error;
    if (message == null) return null;
    _error = null;
    return message;
  }

  String? consumeSuccess() {
    final message = _success;
    if (message == null) return null;
    _success = null;
    return message;
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      final completedKind = _kind;
      _kind = null;
      _title = null;
      _error = null;
      if (_completedSuccessfully && completedKind != null) {
        _success = completedKind;
      }
      _completedSuccessfully = false;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }
}
