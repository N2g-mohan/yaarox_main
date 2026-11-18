import 'package:video_player/video_player.dart';

import '../../Api_services/feed_config.dart';

typedef ReelVideoControllerFactory = VideoPlayerController Function(Uri uri);

class ReelControllerRegistry {
  ReelControllerRegistry({ReelVideoControllerFactory? factory})
    : _factory = factory ?? VideoPlayerController.networkUrl;

  final ReelVideoControllerFactory _factory;
  final Map<String, VideoPlayerController> _controllers = {};
  final Map<String, _InitializationAttempt> _initializing = {};
  final Map<String, Future<void>> _releasing = {};
  final Set<String> _requiredIds = {};
  final Map<String, int> _generations = {};

  int get activeControllerCount => _controllers.length + _releasing.length;
  bool contains(String reelId) => _controllers.containsKey(reelId);

  void retain(Iterable<String> reelIds) {
    final nextRequiredIds = reelIds.toSet();
    for (final reelId in _requiredIds.difference(nextRequiredIds)) {
      _invalidate(reelId);
    }

    _requiredIds
      ..clear()
      ..addAll(nextRequiredIds);

    for (final entry in _controllers.entries.toList()) {
      if (!_requiredIds.contains(entry.key)) {
        _controllers.remove(entry.key);
        _releasing[entry.key] = entry.value.dispose().whenComplete(() {
          _releasing.remove(entry.key);
        });
      }
    }
  }

  Future<VideoPlayerController?> ensureController({
    required String reelId,
    required Uri uri,
    bool prioritize = false,
  }) async {
    if (!_requiredIds.contains(reelId)) return null;

    final existing = _controllers[reelId];
    if (existing != null) return existing;

    final generation = _generations[reelId] ?? 0;
    final pending = _initializing[reelId];
    if (pending != null) {
      if (pending.generation == generation) return pending.future;
      await pending.future;
      if (!_requiredIds.contains(reelId)) return null;
      return ensureController(reelId: reelId, uri: uri, prioritize: prioritize);
    }

    if (_controllers.length + _initializing.length + _releasing.length >=
        MAX_ACTIVE_REEL_CONTROLLERS) {
      if (prioritize && (_initializing.isNotEmpty || _releasing.isNotEmpty)) {
        await Future.any([
          ..._initializing.values.map((attempt) => attempt.future),
          ..._releasing.values,
        ]);
        if (_requiredIds.contains(reelId)) {
          return ensureController(reelId: reelId, uri: uri, prioritize: true);
        }
      }
      return null;
    }

    late final _InitializationAttempt attempt;
    attempt = _InitializationAttempt(
      generation: generation,
      future: _initialize(reelId, uri, generation, () => attempt),
    );
    _initializing[reelId] = attempt;
    return attempt.future;
  }

  Future<VideoPlayerController?> _initialize(
    String reelId,
    Uri uri,
    int generation,
    _InitializationAttempt Function() getAttempt,
  ) async {
    VideoPlayerController? controller;
    try {
      controller = _factory(uri);
      await controller.initialize().timeout(const Duration(seconds: 10));

      if (!_requiredIds.contains(reelId) ||
          (_generations[reelId] ?? 0) != generation ||
          _controllers.length >= MAX_ACTIVE_REEL_CONTROLLERS) {
        await controller.dispose();
        return null;
      }

      _controllers[reelId] = controller;
      return controller;
    } catch (_) {
      await controller?.dispose();
      return null;
    } finally {
      final attempt = _initializing[reelId];
      if (attempt == getAttempt()) {
        _initializing.remove(reelId);
      }
    }
  }

  Future<void> disposeAll() async {
    for (final reelId in _initializing.keys) {
      _invalidate(reelId);
    }
    final initializing = _initializing.values
        .map((attempt) => attempt.future)
        .toList();
    final controllers = _controllers.values.toList();
    _controllers.clear();
    _requiredIds.clear();
    for (final controller in controllers) {
      await controller.dispose();
    }
    await Future.wait(initializing);
    await Future.wait(_releasing.values);
    _releasing.clear();
  }

  void _invalidate(String reelId) {
    _generations[reelId] = (_generations[reelId] ?? 0) + 1;
  }
}

class _InitializationAttempt {
  const _InitializationAttempt({
    required this.generation,
    required this.future,
  });

  final int generation;
  final Future<VideoPlayerController?> future;
}
