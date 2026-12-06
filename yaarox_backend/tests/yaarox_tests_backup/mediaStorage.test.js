import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs/promises';
import os from 'os';
import path from 'path';
import { mediaConfig } from '../config/media.js';
import { createMediaStorage, assertSafeStorageKey, buildCdnUrl } from '../services/mediaStorage.js';

test('local storage remains the default and supports upload, exists, and delete', async () => {
  const directory = await fs.mkdtemp(path.join(os.tmpdir(), 'yaarox-media-'));
  const filePath = path.join(directory, 'asset.jpg');
  await fs.writeFile(filePath, 'media');
  const storage = createMediaStorage({ config: mediaConfig });

  const stored = await storage.upload(filePath, { localUrl: '/uploads/images/asset.jpg', publicMedia: true });
  assert.equal(stored.provider, 'local');
  assert.equal(stored.url, '/uploads/images/asset.jpg');
  assert.equal(await storage.exists(filePath), true);
  assert.equal(await storage.delete({ provider: 'local', filePath }), true);
  assert.equal(await storage.exists(filePath), false);
  await fs.rm(directory, { recursive: true, force: true });
});

test('configured Cloudinary storage uploads public media and uses CDN URL when enabled', async () => {
  const uploads = [];
  const storage = createMediaStorage({
    config: {
      storageProvider: 'cloudinary',
      cdnEnabled: true,
      cdnBaseUrl: 'https://cdn.example.test/media',
    },
    cloudinaryConfigured: true,
    imageBufferUploader: async (buffer, options) => {
      uploads.push({ buffer, options });
      return { publicId: 'yaarox/posts/image-1', secureUrl: 'https://cloudinary.test/image-1' };
    },
  });

  const stored = await storage.upload(null, {
    storageKey: 'posts/post-1/image-1',
    resourceType: 'image',
    folder: 'yaarox/posts',
    publicMedia: true,
    file: { buffer: Buffer.from('media') },
  });

  assert.equal(uploads.length, 1);
  assert.equal(stored.provider, 'cloudinary');
  assert.equal(stored.url, 'https://cdn.example.test/media/posts/post-1/image-1');
  assert.equal(storage.getPublicUrl({ url: stored.url, storageKey: 'posts/post-1/image-1' }), stored.url);
});

test('private media is uploaded to Cloudinary when object storage is selected', async () => {
  let uploaded = false;
  const storage = createMediaStorage({
    config: { storageProvider: 'cloudinary', cdnEnabled: true, cdnBaseUrl: 'https://cdn.example.test' },
    cloudinaryConfigured: true,
    imageUploader: async () => { uploaded = true; return { publicId: 'private/image-1', secureUrl: 'https://cloudinary.test/private-image' }; },
  });

  const stored = await storage.upload('private.jpg', {
    localUrl: '/uploads/images/private.jpg',
    storageKey: 'posts/post-1/private',
    resourceType: 'image',
    publicMedia: false,
  });

  assert.equal(uploaded, true);
  assert.equal(stored.provider, 'cloudinary');
  assert.equal(stored.url, 'https://cdn.example.test/posts/post-1/private');
});

test('missing configured provider fails safely and storage keys reject traversal', async () => {
  const storage = createMediaStorage({
    config: { storageProvider: 'cloudinary', cdnEnabled: false, cdnBaseUrl: '' },
    cloudinaryConfigured: false,
  });

  await assert.rejects(
    storage.upload('image.jpg', {
      storageKey: 'posts/post-1/image',
      resourceType: 'image',
      publicMedia: true,
    }),
    /provider is unavailable/,
  );
  assert.throws(() => assertSafeStorageKey('../secret'), /Invalid media storage key/);
  assert.throws(() => buildCdnUrl('https://cdn.example.test', '../secret'), /Invalid media storage key/);
});