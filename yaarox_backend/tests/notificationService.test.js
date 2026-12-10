import test from 'node:test';
import assert from 'node:assert/strict';
import { NOTIFICATION_TYPES } from '../models/Notification.js';
import {
  allowedInAppNotificationTypes,
  isInAppNotificationEnabled,
  normalizeNotificationType,
} from '../services/notificationService.js';

test('notification type constants include the complete supported event vocabulary', () => {
  assert.deepEqual(NOTIFICATION_TYPES, [
    'FOLLOW',
    'FOLLOW_REQUEST',
    'FOLLOW_ACCEPTED',
    'POST_LIKE',
    'POST_COMMENT',
    'COMMENT_REPLY',
    'POST_MENTION',
    'POST_SHARE',
    'REEL_LIKE',
    'REEL_COMMENT',
    'STORY_MENTION',
    'STORY_REPLY',
    'STORY_REACTION',
    'GROUP_INVITATION',
    'GROUP_JOIN_APPROVED',
    'GROUP_MENTION',
    'GROUP_ROLE_CHANGED',
    'ACCOUNT_VERIFIED',
    'SECURITY_ALERT',
    'SYSTEM_ANNOUNCEMENT',
  ]);
});

test('legacy notification values normalize to their canonical type identifiers', () => {
  assert.equal(normalizeNotificationType('like'), 'POST_LIKE');
  assert.equal(normalizeNotificationType('comment'), 'POST_COMMENT');
  assert.equal(normalizeNotificationType('mention'), 'POST_MENTION');
  assert.equal(normalizeNotificationType('follow'), 'FOLLOW');
});

test('security alerts remain in-app enabled regardless of ordinary preferences', () => {
  const preferences = {
    inApp: { security: false, posts: false, system: false },
  };
  assert.equal(isInAppNotificationEnabled('SECURITY_ALERT', preferences), true);
  assert.equal(isInAppNotificationEnabled('POST_LIKE', preferences), false);
  assert.equal(isInAppNotificationEnabled('SYSTEM_ANNOUNCEMENT', preferences), false);
  assert.ok(allowedInAppNotificationTypes(preferences).includes('SECURITY_ALERT'));
});
