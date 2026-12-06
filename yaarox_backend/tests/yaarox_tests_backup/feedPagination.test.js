import assert from 'node:assert/strict';
import test from 'node:test';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import { feedConfig } from '../config/feed.js';
import {
  buildFeedCursorFilter,
  buildFeedPage,
  buildFeedVisibilityFilter,
  decodeFeedCursor,
  encodeFeedCursor,
  InvalidFeedCursorError,
  isFeedQueryTimeout,
  parseFeedLimit,
} from '../utils/feedPagination.js';

const viewerId = '507f1f77bcf86cd799439011';
const followingId = '507f1f77bcf86cd799439012';

const recordsFor = (count) => Array.from({ length: count }, (_, index) => ({
  _id: `${(BigInt('0x507f1f77bcf86cd799439011') - BigInt(index)).toString(16).padStart(24, '0')}`,
  createdAt: new Date(`2026-01-${String(30 - Math.floor(index / 10)).padStart(2, '0')}T00:00:00.000Z`),
}));

const collectPages = (records, limit) => {
  const pages = [];
  for (let offset = 0; offset < records.length; offset += limit) {
    pages.push(buildFeedPage(records.slice(offset, offset + limit + 1), limit));
  }
  return pages;
};

for (const feedName of ['Posts', 'Reels']) {
  test(`${feedName}: first, second, and third pages have no duplicate records`, () => {
    const pages = collectPages(recordsFor(55), 20);
    const ids = pages.flatMap((page) => page.items.map((item) => item._id));

    assert.equal(pages.length, 3);
    assert.equal(ids.length, new Set(ids).size);
    assert.equal(ids.length, 55);
    assert.equal(pages[0].hasMore, true);
    assert.equal(pages[1].hasMore, true);
    assert.equal(pages[2].hasMore, false);
  });

  test(`${feedName}: default, maximum, and capped limits`, () => {
    assert.equal(parseFeedLimit(), 20);
    assert.equal(parseFeedLimit('20'), 20);
    assert.equal(parseFeedLimit('50'), 50);
    assert.equal(parseFeedLimit('51'), 50);
    assert.equal(feedConfig.maxPageSize, 50);
  });

  test(`${feedName}: zero and negative limits return 400`, () => {
    assert.throws(() => parseFeedLimit('0'), (error) => error.statusCode === 400);
    assert.throws(() => parseFeedLimit('-1'), (error) => error.statusCode === 400);
  });

  test(`${feedName}: invalid cursors are rejected`, () => {
    assert.throws(() => decodeFeedCursor('not-a-cursor'), InvalidFeedCursorError);
    assert.throws(() => decodeFeedCursor(''), InvalidFeedCursorError);
  });

  test(`${feedName}: cursor preserves same-createdAt boundary ordering`, () => {
    const records = recordsFor(20);
    const cursor = encodeFeedCursor(records[9]);
    const decoded = decodeFeedCursor(cursor);
    const filter = buildFeedCursorFilter(decoded);

    assert.equal(filter.$or.length, 2);
    assert.equal(filter.$or[0].createdAt.$lt.getTime(), records[9].createdAt.getTime());
    assert.equal(filter.$or[1].createdAt.getTime(), records[9].createdAt.getTime());
    assert.equal(filter.$or[1]._id.$lt.toString(), records[9]._id);
  });

  test(`${feedName}: visibility query preserves public, owner, and follower access`, () => {
    const anonymousFilter = buildFeedVisibilityFilter({});
    const viewerFilter = buildFeedVisibilityFilter({
      viewerId,
      followingIds: [followingId],
    });

    assert.equal(anonymousFilter.$or.length, 1);
    assert.equal(viewerFilter.$or.length, 3);
    assert.deepEqual(viewerFilter.$or[1].userId.toString(), viewerId);
    assert.equal(viewerFilter.$or[2].userId.$in[0].toString(), followingId);
  });

  test(`${feedName}: end of feed returns null cursor`, () => {
    const page = buildFeedPage(recordsFor(3), 20);

    assert.equal(page.items.length, 3);
    assert.equal(page.nextCursor, null);
    assert.equal(page.hasMore, false);
  });
}

test('feed query timeout errors are classified without exposing database details', () => {
  assert.equal(isFeedQueryTimeout({ code: 50 }), true);
  assert.equal(isFeedQueryTimeout(new Error('operation exceeded maxTimeMS')), true);
  assert.equal(isFeedQueryTimeout(new Error('network failure')), false);
});

test('feed models declare only the required stable ordering indexes', () => {
  assert.deepEqual(Post.schema.indexes(), [
    [{ userId: 1 }, { background: true }],
    [{ createdAt: -1, _id: -1 }, { background: true }],
  ]);
  assert.deepEqual(Reel.schema.indexes(), [[{ createdAt: -1, _id: -1 }, { background: true }]]);
});
