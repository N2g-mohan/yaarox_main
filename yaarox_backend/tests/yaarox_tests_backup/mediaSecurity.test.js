import test, { mock } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs/promises';
import path from 'path';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import User from '../models/User.js';
import { mediaConfig } from '../config/media.js';
import { uploadsDir } from '../middlewares/multer.js';
import { serveProtectedMedia } from '../controllers/mediaController.js';
import { serveLocalMedia } from '../middlewares/mediaDelivery.js';
import {
  buildProtectedMediaUrl,
  isLocalMediaUrl,
  resolveLocalMediaPath,
} from '../utils/mediaAccess.js';

const ownerId = '507f1f77bcf86cd799439011';
const followerId = '507f1f77bcf86cd799439012';
const mediaFile = path.join(uploadsDir, 'images', 'media-security-test.jpg');

const createResponse = () => ({
  statusCode: 200,
  body: null,
  sentFile: null,
  status(code) { this.statusCode = code; return this; },
  json(body) { this.body = body; return this; },
  sendFile(filePath) { this.sentFile = filePath; return this; },
});

const mockPost = (record) => {
  mock.method(Post, 'findById', async () => record);
};

const mockViewer = (followingList = []) => {
  mock.method(User, 'findById', () => ({
    select: async () => ({ followingList }),
  }));
};

test('media configuration uses the required environment-backed limits', () => {
  assert.equal(mediaConfig.imageMaxSizeMb, 10);
  assert.equal(mediaConfig.reelMaxSizeMb, 200);
});

test('public media remains compatible with existing local URLs', () => {
  assert.equal(isLocalMediaUrl('/uploads/images/public.jpg'), true);
  assert.equal(buildProtectedMediaUrl('post', ownerId, 'image-0'), `/api/media/post/${ownerId}/image-0`);
});

test('owner can access private post media through the protected endpoint', async (t) => {
  await fs.mkdir(path.dirname(mediaFile), { recursive: true });
  await fs.writeFile(mediaFile, 'test media');
  t.after(async () => {
    await fs.unlink(mediaFile).catch(() => {});
    mock.restoreAll();
  });

  mockPost({
    _id: ownerId,
    userId: ownerId,
    visibility: 'private',
    media: [{ url: '/uploads/images/media-security-test.jpg' }],
  });
  mockViewer();

  const response = createResponse();
  await serveProtectedMedia({
    params: { contentType: 'post', contentId: ownerId, asset: 'image-0' },
    user: { id: ownerId },
  }, response);

  assert.equal(response.statusCode, 200);
  assert.equal(response.sentFile, mediaFile);
});

test('unauthorized and unauthenticated users cannot access private media', async (t) => {
  t.after(() => mock.restoreAll());
  mockPost({
    _id: ownerId,
    userId: ownerId,
    visibility: 'private',
    media: [{ url: '/uploads/images/private.jpg' }],
  });

  const unauthorized = createResponse();
  mockViewer();
  await serveProtectedMedia({
    params: { contentType: 'post', contentId: ownerId, asset: 'image-0' },
    user: { id: followerId },
  }, unauthorized);
  assert.equal(unauthorized.statusCode, 403);

  mock.restoreAll();
  mockPost({
    _id: ownerId,
    userId: ownerId,
    visibility: 'private',
    media: [{ url: '/uploads/images/private.jpg' }],
  });
  const unauthenticated = createResponse();
  await serveProtectedMedia({
    params: { contentType: 'post', contentId: ownerId, asset: 'image-0' },
  }, unauthenticated);
  assert.equal(unauthenticated.statusCode, 403);
});

test('authorized followers can access follower-only media and non-followers cannot', async (t) => {
  await fs.mkdir(path.dirname(mediaFile), { recursive: true });
  await fs.writeFile(mediaFile, 'test media');
  t.after(async () => {
    await fs.unlink(mediaFile).catch(() => {});
    mock.restoreAll();
  });
  mockPost({
    _id: ownerId,
    userId: ownerId,
    visibility: 'followers',
    media: [{ url: '/uploads/images/media-security-test.jpg' }],
  });

  mockViewer([ownerId]);
  const followerResponse = createResponse();
  await serveProtectedMedia({
    params: { contentType: 'post', contentId: ownerId, asset: 'image-0' },
    user: { id: followerId },
  }, followerResponse);
  assert.equal(followerResponse.statusCode, 200);
  assert.equal(followerResponse.sentFile, mediaFile);

  mock.restoreAll();
  mockPost({
    _id: ownerId,
    userId: ownerId,
    visibility: 'followers',
    media: [{ url: '/uploads/images/media-security-test.jpg' }],
  });
  mockViewer([]);
  const nonFollowerResponse = createResponse();
  await serveProtectedMedia({
    params: { contentType: 'post', contentId: ownerId, asset: 'image-0' },
    user: { id: followerId },
  }, nonFollowerResponse);
  assert.equal(nonFollowerResponse.statusCode, 403);
});

test('media paths reject traversal and arbitrary filesystem locations', () => {
  assert.equal(resolveLocalMediaPath('/uploads/images/../secret.jpg', uploadsDir), null);
  assert.equal(resolveLocalMediaPath('/uploads/..\\secret.jpg', uploadsDir), null);
  assert.equal(resolveLocalMediaPath('C:\\secret.jpg', uploadsDir), null);
  assert.equal(resolveLocalMediaPath('/tmp/secret.jpg', uploadsDir), null);
});

test('protected endpoint rejects unsupported assets without reading a path', async (t) => {
  t.after(() => mock.restoreAll());
  mockPost({ _id: ownerId, userId: ownerId, visibility: 'public', media: [] });
  mockViewer();

  const response = createResponse();
  await serveProtectedMedia({
    params: { contentType: 'post', contentId: ownerId, asset: '../secret' },
    user: { id: ownerId },
  }, response);

  assert.equal(response.statusCode, 404);
  assert.equal(response.sentFile, null);
});

test('direct local delivery fails closed when media authorization storage is unavailable', async (t) => {
  await fs.mkdir(path.dirname(mediaFile), { recursive: true });
  await fs.writeFile(mediaFile, 'test media');
  t.after(async () => {
    await fs.unlink(mediaFile).catch(() => {});
  });

  const response = createResponse();
  await serveLocalMedia({ path: '/images/media-security-test.jpg' }, response);

  assert.equal(response.statusCode, 503);
  assert.equal(response.sentFile, null);
});

test('owner can access protected reel video media', async (t) => {
  await fs.mkdir(path.dirname(mediaFile), { recursive: true });
  await fs.writeFile(mediaFile, 'test media');
  t.after(async () => {
    await fs.unlink(mediaFile).catch(() => {});
    mock.restoreAll();
  });

  mock.method(Reel, 'findById', async () => ({
    _id: ownerId,
    userId: ownerId,
    visibility: 'private',
    videoUrl: '/uploads/images/media-security-test.jpg',
    thumbnailUrl: null,
  }));
  mockViewer();

  const response = createResponse();
  await serveProtectedMedia({
    params: { contentType: 'reel', contentId: ownerId, asset: 'video' },
    user: { id: ownerId },
  }, response);

  assert.equal(response.statusCode, 200);
  assert.equal(response.sentFile, mediaFile);
});