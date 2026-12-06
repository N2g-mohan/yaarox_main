import test from 'node:test';
import assert from 'node:assert/strict';
import { buildReelPayloadData } from '../utils/reelPayload.js';

test('buildReelPayloadData normalizes reel metadata for uploads', () => {
  const payload = buildReelPayloadData({
    userId: 'user-123',
    body: {
      caption: 'Morning vibes',
      hashtags: 'sunrise,travel',
      location: 'Paris',
      privacy: 'Private',
      allowComments: 'false',
      allowRemix: 'true',
    },
    status: 'published',
    videoUrl: 'https://cdn.example.com/video.mp4',
    thumbnailUrl: 'https://cdn.example.com/thumb.jpg',
  });

  assert.equal(payload.userId, 'user-123');
  assert.equal(payload.caption, 'Morning vibes');
  assert.deepEqual(payload.hashtags, ['sunrise', 'travel']);
  assert.equal(payload.location, 'Paris');
  assert.equal(payload.visibility, 'Private');
  assert.equal(payload.allowComments, false);
  assert.equal(payload.allowRemix, true);
  assert.equal(payload.status, 'published');
});

test('buildReelPayloadData extracts mentions without putting them into hashtags', () => {
  const payload = buildReelPayloadData({
    userId: 'user-123',
    body: {
      caption: '  New reel  \n  @mohan  \n#travel #photo @sara  ',
      hashtags: '#travel #photo',
    },
    status: 'published',
    videoUrl: 'https://cdn.example.com/video.mp4',
    thumbnailUrl: 'https://cdn.example.com/thumb.jpg',
  });

  assert.equal(payload.caption, 'New reel\n@mohan\n#travel #photo @sara');
  assert.deepEqual(payload.hashtags, ['travel', 'photo']);
  assert.deepEqual(payload.mentions, ['mohan', 'sara']);
});
