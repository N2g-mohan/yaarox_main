import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizePostInput } from '../utils/postPayload.js';

test('normalizePostInput maps UI payload to the backend post schema', () => {
  const input = {
    caption: 'My first post',
    hashtags: '#travel #photo',
    location: 'Paris',
    privacy: 'Followers',
    allowComments: false,
    allowLikes: false,
    allowShare: true,
  };

  const result = normalizePostInput(input, []);

  assert.equal(result.caption, 'My first post');
  assert.deepEqual(result.hashtags, ['travel', 'photo']);
  assert.deepEqual(result.location, { name: 'Paris', latitude: null, longitude: null });
  assert.equal(result.visibility, 'followers');
  assert.equal(result.allowComments, false);
  assert.equal(result.allowLikes, false);
  assert.equal(result.allowShare, true);
  assert.deepEqual(result.media, []);
});

test('normalizePostInput maps Close Friends privacy to followers visibility', () => {
  const result = normalizePostInput({ privacy: 'Close Friends' }, []);
  assert.equal(result.visibility, 'followers');
});

test('normalizePostInput coerces string permissions to booleans', () => {
  const result = normalizePostInput({
    allowComments: 'false',
    allowLikes: 'false',
    allowShare: 'false',
  }, []);

  assert.equal(result.allowComments, false);
  assert.equal(result.allowLikes, false);
  assert.equal(result.allowShare, false);
});

test('normalizePostInput extracts mentions and trims caption lines', () => {
  const result = normalizePostInput({
    caption: '  Hello there  \n  @mohan  \n#travel #photo @sara  ',
  }, []);

  assert.equal(result.caption, 'Hello there\n@mohan\n#travel #photo @sara');
  assert.deepEqual(result.hashtags, ['travel', 'photo']);
  assert.deepEqual(result.mentions, ['mohan', 'sara']);
});
