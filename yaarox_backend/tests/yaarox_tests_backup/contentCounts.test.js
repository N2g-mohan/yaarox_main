import test from 'node:test';
import assert from 'node:assert/strict';
import { buildUserContentCountUpdate, applyUserContentCountDelta } from '../utils/userContentCounts.js';

test('builds an increment update for posts and reels', () => {
  const update = buildUserContentCountUpdate({ postsDelta: 1, reelsDelta: 2 });

  assert.deepEqual(update, {
    $inc: {
      posts: 1,
      reels: 2,
    },
  });
});

test('prevents counters from dropping below zero', () => {
  const updatedUser = applyUserContentCountDelta(
    { posts: 1, reels: 2 },
    { postsDelta: -3, reelsDelta: -1 }
  );

  assert.equal(updatedUser.posts, 0);
  assert.equal(updatedUser.reels, 1);
});
