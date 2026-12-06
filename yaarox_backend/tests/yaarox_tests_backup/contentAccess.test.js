import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeVisibility, canUserViewContent } from '../utils/contentAccess.js';

test('normalizes visibility initialValues', () => {
  assert.equal(normalizeVisibility('Public'), 'public');
  assert.equal(normalizeVisibility('Followers Only'), 'followers');
  assert.equal(normalizeVisibility('Private'), 'private');
});

test('enforces follower-only and private visibility rules', () => {
  assert.equal(
    canUserViewContent({ visibility: 'followers', ownerId: 'u1', viewerId: 'u2', viewerFollowingIds: ['u1'] }),
    true
  );
  assert.equal(
    canUserViewContent({ visibility: 'followers', ownerId: 'u1', viewerId: 'u2', viewerFollowingIds: [] }),
    false
  );
  assert.equal(
    canUserViewContent({ visibility: 'private', ownerId: 'u1', viewerId: 'u2', viewerFollowingIds: ['u1'] }),
    false
  );
  assert.equal(
    normalizeVisibility('Close Friends'),
    'followers'
  );
});
