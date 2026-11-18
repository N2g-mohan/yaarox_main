// ignore_for_file: use_super_parameters

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

import 'package:yaarox_app/Api_services/feed_config.dart';
import 'package:yaarox_app/Main_page/reel_controller_registry.dart';

class FakeVideoController extends VideoPlayerController {
  FakeVideoController(Uri uri, {this.initialization, this.initializationError})
    : super.networkUrl(uri);

  final Future<void>? initialization;
  final Object? initializationError;
  bool disposed = false;

  @override
  Future<void> initialize() async {
    if (initialization != null) await initialization;
    if (initializationError != null) throw initializationError!;
  }

  @override
  // ignore: must_call_super
  Future<void> dispose() async {
    disposed = true;
  }
}

void main() {
  Uri uri(String id) => Uri.parse('https://example.test/$id.mp4');

  test(
    'reuses controllers and keeps current plus next within the cap',
    () async {
      final created = <String, FakeVideoController>{};
      final registry = ReelControllerRegistry(
        factory: (value) =>
            created.putIfAbsent(value.path, () => FakeVideoController(value)),
      );

      registry.retain({'1', '2'});
      final first = await registry.ensureController(reelId: '1', uri: uri('1'));
      final reused = await registry.ensureController(
        reelId: '1',
        uri: uri('1'),
      );
      await registry.ensureController(reelId: '2', uri: uri('2'));

      expect(identical(first, reused), isTrue);
      expect(registry.activeControllerCount, 2);
      expect(created, hasLength(2));
      await registry.disposeAll();
    },
  );

  test(
    'never exceeds three active controllers and releases far reels',
    () async {
      final created = <String, FakeVideoController>{};
      final registry = ReelControllerRegistry(
        factory: (value) =>
            created.putIfAbsent(value.path, () => FakeVideoController(value)),
      );

      registry.retain({'1', '2', '3'});
      await registry.ensureController(reelId: '1', uri: uri('1'));
      await registry.ensureController(reelId: '2', uri: uri('2'));
      await registry.ensureController(reelId: '3', uri: uri('3'));
      registry.retain({'3', '4'});
      await registry.ensureController(reelId: '4', uri: uri('4'));

      expect(
        registry.activeControllerCount,
        lessThanOrEqualTo(MAX_ACTIVE_REEL_CONTROLLERS),
      );
      expect(created['/1.mp4']?.disposed, isTrue);
      expect(created['/2.mp4']?.disposed, isTrue);
      await registry.disposeAll();
    },
  );

  test('stale initialization is disposed instead of resurrected', () async {
    final initialization = Completer<void>();
    late FakeVideoController controller;
    final registry = ReelControllerRegistry(
      factory: (value) => controller = FakeVideoController(
        value,
        initialization: initialization.future,
      ),
    );

    registry.retain({'old'});
    final pending = registry.ensureController(reelId: 'old', uri: uri('old'));
    registry.retain({'new'});
    initialization.complete();

    expect(await pending, isNull);
    expect(controller.disposed, isTrue);
    expect(registry.activeControllerCount, 0);
    await registry.disposeAll();
  });

  test(
    'dispose during initialization disposes the completed controller',
    () async {
      final initialization = Completer<void>();
      late FakeVideoController controller;
      final registry = ReelControllerRegistry(
        factory: (value) => controller = FakeVideoController(
          value,
          initialization: initialization.future,
        ),
      );

      registry.retain({'pending'});
      final pending = registry.ensureController(
        reelId: 'pending',
        uri: uri('pending'),
      );
      registry.retain(const {});
      initialization.complete();

      expect(await pending, isNull);
      expect(controller.disposed, isTrue);
      expect(registry.contains('pending'), isFalse);
      expect(registry.activeControllerCount, 0);
      await registry.disposeAll();
    },
  );

  test('disposeAll waits for pending initialization', () async {
    final initialization = Completer<void>();
    late FakeVideoController controller;
    final registry = ReelControllerRegistry(
      factory: (value) => controller = FakeVideoController(
        value,
        initialization: initialization.future,
      ),
    );

    registry.retain({'pending'});
    final pending = registry.ensureController(
      reelId: 'pending',
      uri: uri('pending'),
    );
    final disposing = registry.disposeAll();
    initialization.complete();

    expect(await pending, isNull);
    await disposing;
    expect(controller.disposed, isTrue);
    expect(registry.activeControllerCount, 0);
  });

  test(
    'same reel reinitializes after stale initialization completes',
    () async {
      final firstInitialization = Completer<void>();
      final created = <FakeVideoController>[];
      final registry = ReelControllerRegistry(
        factory: (value) {
          final controller = created.isEmpty
              ? FakeVideoController(
                  value,
                  initialization: firstInitialization.future,
                )
              : FakeVideoController(value);
          created.add(controller);
          return controller;
        },
      );

      registry.retain({'same'});
      final first = registry.ensureController(reelId: 'same', uri: uri('same'));
      registry.retain(const {});
      registry.retain({'same'});
      final second = registry.ensureController(
        reelId: 'same',
        uri: uri('same'),
      );
      firstInitialization.complete();

      expect(await first, isNull);
      expect(await second, same(created[1]));
      expect(created[0].disposed, isTrue);
      expect(registry.activeControllerCount, 1);
      await registry.disposeAll();
    },
  );

  test('disposeAll followed by a new reel has no stale state', () async {
    final initialization = Completer<void>();
    final registry = ReelControllerRegistry(
      factory: (value) =>
          FakeVideoController(value, initialization: initialization.future),
    );

    registry.retain({'old'});
    final old = registry.ensureController(reelId: 'old', uri: uri('old'));
    final disposing = registry.disposeAll();
    initialization.complete();
    await disposing;

    expect(await old, isNull);
    registry.retain({'new'});
    expect(
      await registry.ensureController(reelId: 'new', uri: uri('new')),
      isNotNull,
    );
    expect(registry.contains('old'), isFalse);
    expect(registry.contains('new'), isTrue);
    await registry.disposeAll();
  });

  test('controller cap and preload configuration remain unchanged', () async {
    expect(MAX_ACTIVE_REEL_CONTROLLERS, 3);
    expect(REEL_PRELOAD_COUNT, 1);

    final registry = ReelControllerRegistry(
      factory: (value) => FakeVideoController(value),
    );
    registry.retain({'1', '2', '3', '4'});
    for (final id in ['1', '2', '3', '4']) {
      await registry.ensureController(reelId: id, uri: uri(id));
      expect(
        registry.activeControllerCount,
        lessThanOrEqualTo(MAX_ACTIVE_REEL_CONTROLLERS),
      );
    }
    await registry.disposeAll();
  });

  test('preload initialization failure releases resources', () async {
    late FakeVideoController controller;
    final registry = ReelControllerRegistry(
      factory: (value) => controller = FakeVideoController(
        value,
        initializationError: StateError('preload failed'),
      ),
    );

    registry.retain({'failed'});
    final result = await registry.ensureController(
      reelId: 'failed',
      uri: uri('failed'),
    );

    expect(result, isNull);
    expect(registry.activeControllerCount, 0);
    expect(controller.disposed, isTrue);
    await registry.disposeAll();
  });

  test('long rapid index jumps never exceed the controller maximum', () async {
    final registry = ReelControllerRegistry(
      factory: (value) => FakeVideoController(value),
    );

    for (final index in [0, 1, 2, 3, 4, 5, 10, 20, 50]) {
      final currentId = '$index';
      final nextId = '${index + 1}';
      registry.retain({currentId, nextId});
      await registry.ensureController(reelId: currentId, uri: uri(currentId));
      await registry.ensureController(reelId: nextId, uri: uri(nextId));
      expect(
        registry.activeControllerCount,
        lessThanOrEqualTo(MAX_ACTIVE_REEL_CONTROLLERS),
      );
    }

    await registry.disposeAll();
  });
}
