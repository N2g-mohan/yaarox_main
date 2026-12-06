import test from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import request from 'supertest';
import { uploadAudio } from '../middlewares/multer.js';
import { createMediaStorage } from '../services/mediaStorage.js';
import { validateChatMessagePayload } from '../utils/chatValidation.js';

test('audio upload middleware accepts recorded M4A and rejects other files', async () => {
  const app = express();
  app.post('/upload', uploadAudio, (req, res) => {
    res.status(200).json({ fileName: req.file.originalname });
  });
  app.use((error, req, res, next) => {
    res.status(400).json({ error: error.message });
  });

  const accepted = await request(app)
    .post('/upload')
    .attach('file', Buffer.from('recorded audio'), {
      filename: 'voice.m4a',
      contentType: 'audio/mp4',
    });
  const rejected = await request(app)
    .post('/upload')
    .attach('file', Buffer.from('not audio'), {
      filename: 'voice.exe',
      contentType: 'audio/mp4',
    });

  assert.equal(accepted.status, 200);
  assert.equal(accepted.body.fileName, 'voice.m4a');
  assert.equal(rejected.status, 400);
  assert.match(rejected.body.error, /supported audio files/i);
});

test('audio chat messages require a complete audio attachment', () => {
  const valid = validateChatMessagePayload({
    receiverId: '507f1f77bcf86cd799439012',
    content: '',
    messageType: 'audio',
    attachment: {
      type: 'audio',
      url: 'https://media.example.test/voice.m4a',
      mediaId: 'chat/voice-1',
      durationMs: 1200,
    },
  });
  const invalid = validateChatMessagePayload({
    receiverId: '507f1f77bcf86cd799439012',
    content: '',
    messageType: 'audio',
  });

  assert.equal(valid.valid, true);
  assert.equal(invalid.valid, false);
  assert.match(invalid.error, /attachment is required/i);
});

test('audio chat uploads use Cloudinary video resources without video thumbnails', async () => {
  let uploadedOptions;
  const storage = createMediaStorage({
    config: {
      storageProvider: 'cloudinary',
      cdnEnabled: false,
      cdnBaseUrl: '',
    },
    cloudinaryConfigured: true,
    videoBufferUploader: async (buffer, options) => {
      uploadedOptions = options;
      return {
        publicId: 'yaarox/chat/voice-1',
        secureUrl: 'https://cloudinary.test/voice-1',
        format: 'm4a',
      };
    },
  });

  const stored = await storage.upload(null, {
    storageKey: 'chat/user-1/voice-1',
    resourceType: 'audio',
    folder: 'yaarox/chat',
    file: { buffer: Buffer.from('audio') },
  });

  assert.deepEqual(uploadedOptions, { folder: 'yaarox/chat', eager: [] });
  assert.equal(stored.url, 'https://cloudinary.test/voice-1');
  assert.equal(stored.format, 'm4a');
});
