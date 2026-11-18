import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:yaarox_app/Api_services/api_config.dart';
import 'package:yaarox_app/Providers/posts_provider.dart';
import 'package:yaarox_app/Providers/reels_provider.dart';
import 'package:yaarox_app/Repositories/post_repository.dart';
import 'package:yaarox_app/Repositories/reel_repository.dart';

Map<String, dynamic> item(String id) => {'_id': id};

ApiResponse<List<Map<String, dynamic>>> page(
  List<Map<String, dynamic>> items, {
  String? nextCursor,
  bool hasMore = false,
}) {
  return ApiResponse(
    success: true,
    data: items,
    nextCursor: nextCursor,
    hasMore: hasMore,
  );
}

ApiResponse<List<Map<String, dynamic>>> failure(ApiErrorType type) {
  return ApiResponse(success: false, error: type.name, errorType: type);
}

class FakePostRepository extends PostRepository {
  FakePostRepository(this.responses);

  final List<Future<ApiResponse<List<Map<String, dynamic>>>>> responses;
  int calls = 0;
  final List<String?> cursors = [];

  @override
  Future<ApiResponse<List<Map<String, dynamic>>>> getPosts({
    int limit = 4,
    String? cursor,
    bool useCache = true,
  }) {
    expect(limit, 4);
    cursors.add(cursor);
    return responses[calls++];
  }
}

class FakeReelRepository extends ReelRepository {
  FakeReelRepository(this.responses);

  final List<Future<ApiResponse<List<Map<String, dynamic>>>>> responses;
  int calls = 0;
  final List<String?> cursors = [];

  @override
  Future<ApiResponse<List<Map<String, dynamic>>>> getReels({
    int limit = 20,
    String? cursor,
    bool useCache = true,
  }) {
    expect(limit, 20);
    cursors.add(cursor);
    return responses[calls++];
  }
}

void main() {
  group('PostsProvider', () {
    test('loads initial page, appends next page, and refreshes', () async {
      final repository = FakePostRepository([
        Future.value(
          page([item('1'), item('2')], nextCursor: 'cursor-1', hasMore: true),
        ),
        Future.value(
          page([item('2'), item('3')], nextCursor: null, hasMore: false),
        ),
        Future.value(page([item('4')], nextCursor: null, hasMore: false)),
      ]);
      final provider = PostsProvider(repository: repository);

      await provider.loadInitial();
      expect(provider.posts.map((post) => post['_id']), ['1', '2']);
      expect(provider.hasMore, isTrue);
      expect(provider.nextCursor, 'cursor-1');

      await provider.loadMore();
      expect(provider.posts.map((post) => post['_id']), ['1', '2', '3']);
      expect(provider.hasMore, isFalse);
      expect(provider.nextCursor, isNull);
      expect(repository.cursors, [null, 'cursor-1']);

      await provider.loadMore();
      expect(repository.calls, 2);

      await provider.refresh();
      expect(provider.posts.map((post) => post['_id']), ['4']);
      expect(repository.cursors, [null, 'cursor-1', null]);
    });

    test('prevents duplicate initial and load-more requests', () async {
      final initial = Completer<ApiResponse<List<Map<String, dynamic>>>>();
      final next = Completer<ApiResponse<List<Map<String, dynamic>>>>();
      final repository = FakePostRepository([initial.future, next.future]);
      final provider = PostsProvider(repository: repository);

      final firstInitial = provider.loadInitial();
      final secondInitial = provider.loadInitial();
      expect(repository.calls, 1);
      initial.complete(
        page([item('1')], nextCursor: 'cursor-1', hasMore: true),
      );
      await Future.wait([firstInitial, secondInitial]);

      final firstMore = provider.loadMore();
      final secondMore = provider.loadMore();
      expect(repository.calls, 2);
      next.complete(page([item('2')], hasMore: false));
      await Future.wait([firstMore, secondMore]);
      expect(provider.posts.map((post) => post['_id']), ['1', '2']);
    });

    test('exposes 401, 403, 429, and timeout errors', () async {
      for (final errorType in [
        ApiErrorType.unauthorized,
        ApiErrorType.forbidden,
        ApiErrorType.rateLimited,
        ApiErrorType.timeout,
      ]) {
        final provider = PostsProvider(
          repository: FakePostRepository([Future.value(failure(errorType))]),
        );
        await provider.loadInitial();
        expect(provider.errorType, errorType);
      }
    });

    test('refresh wins over a stale load-more response', () async {
      final stalePage = Completer<ApiResponse<List<Map<String, dynamic>>>>();
      final refreshedPage =
          Completer<ApiResponse<List<Map<String, dynamic>>>>();
      final repository = FakePostRepository([
        Future.value(page([item('old')], nextCursor: 'cursor', hasMore: true)),
        stalePage.future,
        refreshedPage.future,
      ]);
      final provider = PostsProvider(repository: repository);

      await provider.loadInitial();
      final loadMore = provider.loadMore();
      final refresh = provider.refresh();
      refreshedPage.complete(page([item('fresh')], hasMore: false));
      await refresh;
      stalePage.complete(page([item('stale')], hasMore: false));
      await loadMore;

      expect(provider.posts.map((post) => post['_id']), ['fresh']);
    });

    test(
      'exposes initial and append failures without deleting loaded items',
      () async {
        final repository = FakePostRepository([
          Future.value(failure(ApiErrorType.unauthorized)),
          Future.value(
            page([item('1')], nextCursor: 'cursor-1', hasMore: true),
          ),
          Future.value(failure(ApiErrorType.forbidden)),
        ]);
        final provider = PostsProvider(repository: repository);

        await provider.loadInitial();
        expect(provider.errorType, ApiErrorType.unauthorized);
        expect(provider.posts, isEmpty);

        await provider.loadInitial();
        await provider.loadMore();
        expect(provider.errorType, ApiErrorType.forbidden);
        expect(provider.posts.map((post) => post['_id']), ['1']);
      },
    );
  });

  group('ReelsProvider', () {
    test('loads and appends pages using backend cursor metadata', () async {
      final repository = FakeReelRepository([
        Future.value(
          page(
            [item('r1'), item('r2')],
            nextCursor: 'reel-cursor',
            hasMore: true,
          ),
        ),
        Future.value(page([item('r3')], nextCursor: null, hasMore: false)),
      ]);
      final provider = ReelsProvider(repository: repository);

      await provider.loadInitial();
      await provider.loadMore();

      expect(provider.reels.map((reel) => reel['_id']), ['r1', 'r2', 'r3']);
      expect(provider.nextCursor, isNull);
      expect(provider.hasMore, isFalse);
      expect(repository.cursors, [null, 'reel-cursor']);
    });

    test('stops when hasMore is false or cursor is null', () async {
      final repository = FakeReelRepository([
        Future.value(page([item('r1')], nextCursor: null, hasMore: true)),
      ]);
      final provider = ReelsProvider(repository: repository);

      await provider.loadInitial();
      await provider.loadMore();

      expect(repository.calls, 1);
      expect(provider.reels, hasLength(1));
    });

    test('exposes 401, 403, 429, and timeout errors', () async {
      for (final errorType in [
        ApiErrorType.unauthorized,
        ApiErrorType.forbidden,
        ApiErrorType.rateLimited,
        ApiErrorType.timeout,
      ]) {
        final provider = ReelsProvider(
          repository: FakeReelRepository([Future.value(failure(errorType))]),
        );
        await provider.loadInitial();
        expect(provider.errorType, errorType);
      }
    });

    test('refresh wins over a stale load-more response', () async {
      final stalePage = Completer<ApiResponse<List<Map<String, dynamic>>>>();
      final refreshedPage =
          Completer<ApiResponse<List<Map<String, dynamic>>>>();
      final repository = FakeReelRepository([
        Future.value(page([item('old')], nextCursor: 'cursor', hasMore: true)),
        stalePage.future,
        refreshedPage.future,
      ]);
      final provider = ReelsProvider(repository: repository);

      await provider.loadInitial();
      final loadMore = provider.loadMore();
      final refresh = provider.refresh();
      refreshedPage.complete(page([item('fresh')], hasMore: false));
      await refresh;
      stalePage.complete(page([item('stale')], hasMore: false));
      await loadMore;

      expect(provider.reels.map((reel) => reel['_id']), ['fresh']);
    });

    test(
      'prevents duplicate load-more calls and exposes rate-limit and timeout errors',
      () async {
        final initial = Completer<ApiResponse<List<Map<String, dynamic>>>>();
        final next = Completer<ApiResponse<List<Map<String, dynamic>>>>();
        final repository = FakeReelRepository([initial.future, next.future]);
        final provider = ReelsProvider(repository: repository);

        final initialLoad = provider.loadInitial();
        initial.complete(
          page([item('r1')], nextCursor: 'cursor', hasMore: true),
        );
        await initialLoad;

        final firstMore = provider.loadMore();
        final secondMore = provider.loadMore();
        expect(repository.calls, 2);
        next.complete(failure(ApiErrorType.rateLimited));
        await Future.wait([firstMore, secondMore]);
        expect(provider.errorType, ApiErrorType.rateLimited);
        expect(provider.reels.map((reel) => reel['_id']), ['r1']);

        final timeoutRepository = FakeReelRepository([
          Future.value(failure(ApiErrorType.timeout)),
        ]);
        final timeoutProvider = ReelsProvider(repository: timeoutRepository);
        await timeoutProvider.loadInitial();
        expect(timeoutProvider.errorType, ApiErrorType.timeout);
      },
    );
  });
}
