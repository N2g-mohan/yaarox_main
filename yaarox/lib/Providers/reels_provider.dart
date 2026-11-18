import 'package:flutter/foundation.dart';

import '../Api_services/api_config.dart';
import '../Api_services/feed_config.dart';
import '../Repositories/reel_repository.dart';

class ReelsProvider extends ChangeNotifier {
  ReelsProvider({ReelRepository? repository})
    : _repository = repository ?? ReelRepository();

  final ReelRepository _repository;
  final List<Map<String, dynamic>> _reels = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  String? _nextCursor;
  String? _error;
  ApiErrorType? _errorType;
  bool _initialRequestInFlight = false;
  bool _loadMoreRequestInFlight = false;
  int _requestGeneration = 0;

  List<Map<String, dynamic>> get reels => List.unmodifiable(_reels);
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get nextCursor => _nextCursor;
  String? get error => _error;
  ApiErrorType? get errorType => _errorType;

  Future<void> loadInitial({bool useCache = true}) async {
    if (_initialRequestInFlight) return;

    final requestGeneration = ++_requestGeneration;
    _initialRequestInFlight = true;
    _isLoading = true;
    _isLoadingMore = false;
    _reels.clear();
    _nextCursor = null;
    _hasMore = false;
    _error = null;
    _errorType = null;
    notifyListeners();

    try {
      final response = await _repository.getReels(
        limit: FEED_PAGE_SIZE,
        useCache: useCache,
      );
      if (requestGeneration == _requestGeneration) {
        _applyInitialResponse(response);
      }
    } finally {
      if (requestGeneration == _requestGeneration) {
        _isLoading = false;
      }
      _initialRequestInFlight = false;
      notifyListeners();
    }
  }

  Future<void> refresh() => loadInitial(useCache: false);

  Future<void> loadMore() async {
    if (_initialRequestInFlight ||
        _loadMoreRequestInFlight ||
        !_hasMore ||
        _nextCursor == null) {
      return;
    }

    final requestGeneration = _requestGeneration;
    _loadMoreRequestInFlight = true;
    _isLoadingMore = true;
    _error = null;
    _errorType = null;
    notifyListeners();

    try {
      final response = await _repository.getReels(
        limit: FEED_PAGE_SIZE,
        cursor: _nextCursor,
      );
      if (requestGeneration != _requestGeneration) return;
      if (response.success) {
        _appendUnique(response.data ?? const []);
        _nextCursor = response.nextCursor;
        _hasMore = response.hasMore == true && _nextCursor != null;
      } else {
        _error = response.error ?? 'Failed to load more reels.';
        _errorType = response.errorType;
      }
    } finally {
      _loadMoreRequestInFlight = false;
      if (requestGeneration == _requestGeneration) {
        _isLoadingMore = false;
      }
      notifyListeners();
    }
  }

  void _applyInitialResponse(ApiResponse<List<Map<String, dynamic>>> response) {
    if (response.success) {
      _appendUnique(response.data ?? const []);
      _nextCursor = response.nextCursor;
      _hasMore = response.hasMore == true && _nextCursor != null;
    } else {
      _error = response.error ?? 'Failed to load reels.';
      _errorType = response.errorType;
    }
  }

  void _appendUnique(List<Map<String, dynamic>> incoming) {
    final existingIds = _reels.map(_itemId).whereType<String>().toSet();
    for (final item in incoming) {
      final id = _itemId(item);
      if (id == null || existingIds.add(id)) {
        _reels.add(item);
      }
    }
  }

  String? _itemId(Map<String, dynamic> item) {
    final value = item['_id'] ?? item['id'];
    final id = value?.toString();
    return id == null || id.isEmpty ? null : id;
  }

  @override
  void dispose() {
    super.dispose();
  }
}
