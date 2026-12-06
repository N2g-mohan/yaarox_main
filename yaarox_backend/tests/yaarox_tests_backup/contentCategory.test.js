import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizePostInput } from '../utils/postPayload.js';
import { buildReelPayloadData } from '../utils/reelPayload.js';

test('normalizePostInput preserves category selection', () => {
  const payload = normalizePostInput({
    caption: 'Test caption',
    category: 'Lifestyle',
    privacy: 'Public',
  });

  assert.equal(payload.category, 'Lifestyle');
});

test('buildReelPayloadData preserves category selection', () => {
  const payload = buildReelPayloadData({
    userId: 'user-1',
    body: {
      caption: 'Reel caption',
      category: 'Music',
      privacy: 'Public',
    },
    videoUrl: '/uploads/video.mp4',
    thumbnailUrl: '/uploads/thumb.jpg',
  });

  assert.equal(payload.category, 'Music');
});
