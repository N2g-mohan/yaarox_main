import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yaarox_app/Repositories/feed_cache.dart';

Map<String, dynamic> feedItem(String id) => {'_id': id, 'caption': 'item $id'};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'userId': 'user-a'});
  });

  test('Posts cache miss and cache hit preserve pagination metadata', () async {
    final preferences = await SharedPreferences.getInstance();
    final cache = FeedCache(preferences: preferences);

    expect(await cache.readPosts(), isNull);
    await cache.writePosts(
      items: [feedItem('1')],
      nextCursor: 'cursor-1',
      hasMore: true,
    );

    final entry = await cache.readPosts();
    expect(entry?.items.single['_id'], '1');
    expect(entry?.nextCursor, 'cursor-1');
    expect(entry?.hasMore, isTrue);
    expect(entry?.timestamp, isNotNull);
  });

  test('Reel metadata cache stores metadata only and isolates users', () async {
    final preferences = await SharedPreferences.getInstance();
    final cache = FeedCache(preferences: preferences);

    await cache.writeReels(
      items: [feedItem('reel-1')],
      nextCursor: 'reel-cursor',
      hasMore: true,
    );
    expect((await cache.readReels())?.items.single['videoUrl'], isNull);

    await preferences.setString('userId', 'user-b');
    expect(await cache.readReels(), isNull);
    await cache.writeReels(
      items: [feedItem('reel-2')],
      nextCursor: null,
      hasMore: false,
    );
    expect((await cache.readReels())?.items.single['_id'], 'reel-2');

    await preferences.setString('userId', 'user-a');
    expect((await cache.readReels())?.items.single['_id'], 'reel-1');
  });

  test('cache evicts oldest items above the 20-item maximum', () async {
    final preferences = await SharedPreferences.getInstance();
    final cache = FeedCache(preferences: preferences);
    final items = List.generate(30, (index) => feedItem('$index'));

    await cache.writePosts(items: items, nextCursor: null, hasMore: false);

    final entry = await cache.readPosts();
    expect(entry?.items, hasLength(20));
    expect(entry?.items.first['_id'], '0');
    expect(entry?.items.last['_id'], '19');
  });

  test('expired cache is removed and treated as a miss', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'posts_feed_v2_user-a',
      jsonEncode({
        'items': [feedItem('expired')],
        'nextCursor': 'old-cursor',
        'hasMore': true,
        'timestamp': DateTime.now()
            .subtract(const Duration(minutes: 16))
            .toIso8601String(),
      }),
    );

    final cache = FeedCache(preferences: preferences);
    expect(await cache.readPosts(), isNull);
    expect(preferences.containsKey('posts_feed_v2_user-a'), isFalse);
  });

  test('corrupted cache is deleted without throwing', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('posts_feed_v2_user-a', '{bad json');
    final cache = FeedCache(preferences: preferences);

    expect(await cache.readPosts(), isNull);
    expect(preferences.containsKey('posts_feed_v2_user-a'), isFalse);
  });

  test('cache write failures do not throw or create a usable entry', () async {
    final preferences = await SharedPreferences.getInstance();
    final cache = FeedCache(preferences: preferences);

    await cache.writePosts(
      items: [
        {'invalid': Object()},
      ],
      nextCursor: null,
      hasMore: false,
    );

    expect(await cache.readPosts(), isNull);
  });

  test('logout invalidation clears Posts and Reel caches', () async {
    final preferences = await SharedPreferences.getInstance();
    final cache = FeedCache(preferences: preferences);
    await cache.writePosts(
      items: [feedItem('post')],
      nextCursor: null,
      hasMore: false,
    );
    await cache.writeReels(
      items: [feedItem('reel')],
      nextCursor: null,
      hasMore: false,
    );

    await cache.clearAll();

    expect(await cache.readPosts(), isNull);
    expect(await cache.readReels(), isNull);
  });
}
