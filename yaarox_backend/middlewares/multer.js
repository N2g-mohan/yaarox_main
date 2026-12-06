import multer from 'multer';
import path from 'path';
import { mediaConfig } from '../config/media.js';

// Kept for protected-media route compatibility; uploads are no longer written here.
export const uploadsDir = path.resolve(process.cwd(), 'uploads');

// Keep uploads in memory until the backend sends them to the configured provider.
// This prevents user media from being persisted on the application server.
const uploadStorage = multer.memoryStorage();

const createImageUploadMiddleware = () => multer({
  storage: uploadStorage,
  limits: { fileSize: mediaConfig.imageMaxSizeMb * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    if (file.mimetype && (file.mimetype.startsWith('image/') || file.mimetype.includes('octet-stream'))) {
      cb(null, true);
    } else if (!file.mimetype) {
      cb(null, true);
    } else {
      cb(new Error('Invalid file type. Only images are allowed'));
    }
  },
});

const createVideoUploadMiddleware = () => multer({
  storage: uploadStorage,
  limits: { fileSize: 500 * 1024 * 1024 }, // 500MB
  fileFilter: (req, file, cb) => {
    if (file.mimetype && (file.mimetype.startsWith('video/') || file.mimetype.includes('octet-stream'))) {
      cb(null, true);
    } else if (!file.mimetype) {
      cb(null, true);
    } else {
      cb(new Error('Invalid file type. Only videos are allowed'));
    }
  },
});

const audioExtensions = new Set(['.m4a', '.aac', '.mp3', '.wav', '.ogg', '.opus', '.3gp', '.caf']);

const createAudioUploadMiddleware = () => multer({
  storage: uploadStorage,
  limits: { fileSize: mediaConfig.chatAudioMaxSizeMb * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    const mimeType = String(file.mimetype || '').toLowerCase();
    const extension = path.extname(String(file.originalname || '')).toLowerCase();
    const hasAudioMimeType = mimeType.startsWith('audio/');
    const hasAllowedExtension = audioExtensions.has(extension);

    if (hasAllowedExtension && (hasAudioMimeType || mimeType === 'application/octet-stream' || !mimeType)) {
      cb(null, true);
    } else {
      cb(new Error('Invalid file type. Only supported audio files are allowed'));
    }
  },
});

const pickFirstFile = (files, fieldNames = []) => {
  if (!files) return null;

  for (const fieldName of fieldNames) {
    const matches = files[fieldName];
    if (Array.isArray(matches) && matches.length > 0) {
      return matches[0];
    }
  }

  const firstArray = Object.values(files).find((initialValue) => Array.isArray(initialValue) && initialValue.length > 0);
  return firstArray?.[0] || null;
};

const createFlexibleMiddleware = (upload, fieldNames) => (req, res, next) => {
  upload.fields(fieldNames.map((fieldName) => ({
    name: fieldName,
    maxCount: fieldName === 'images' || fieldName === 'image'
      ? mediaConfig.postMaxImages
      : 1,
  })))(req, res, (err) => {
    if (err) {
      return next(err);
    }

    req.file = pickFirstFile(req.files, fieldNames);
    next();
  });
};

// 📸 Image upload middleware
export const uploadImage = createFlexibleMiddleware(createImageUploadMiddleware(), ['image', 'images', 'file', 'profilePicture']);

// 🎬 Video upload middleware
export const uploadVideo = createFlexibleMiddleware(createVideoUploadMiddleware(), ['video', 'videos', 'file']);

export const uploadAudio = createFlexibleMiddleware(createAudioUploadMiddleware(), ['audio', 'file']);

export const uploadReelMedia = multer({
  storage: uploadStorage,
  limits: {
    fileSize: mediaConfig.reelMaxSizeMb * 1024 * 1024,
  },
  fileFilter: (req, file, cb) => {
    if (file.fieldname === 'video') {
      const allowedVideoExtensions = new Set([
        '.mp4',
        '.mov',
        '.m4v',
        '.webm',
        '.mkv',
        '.avi',
        '.3gp',
        '.3gpp',
        '.ts',
        '.mpeg',
        '.mpg',
        '.ogg',
        '.ogv',
        '.wmv',
      ]);

      if (file.mimetype && file.mimetype.startsWith('video/')) {
        return cb(null, true);
      }

      const extension = path.extname(file.originalname || '').toLowerCase();
      if (allowedVideoExtensions.has(extension)) {
        return cb(null, true);
      }

      return cb(
        new Error(`Unsupported video format: ${file.mimetype || 'unknown'} (${extension})`),
      );
    }

    if (file.fieldname === 'thumbnail') {
      if (
        !file.mimetype ||
        file.mimetype.startsWith('image/') ||
        file.mimetype.includes('octet-stream')
      ) {
        return cb(null, true);
      }

      return cb(new Error('Unsupported thumbnail format. Please select an image file'));
    }

    return cb(
      new Error('Unexpected upload field'),
    );
  },
}).fields([
  {
    name: 'video',
    maxCount: 1,
  },
  {
    name: 'thumbnail',
    maxCount: 1,
  },
]);

const storyImageExtensions = new Set([
  '.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.heic', '.heif', '.tif', '.tiff',
]);

const storyVideoExtensions = new Set([
  '.mp4', '.mov', '.m4v', '.webm', '.mkv', '.avi', '.3gp', '.3gpp', '.mpeg', '.mpg', '.ogg', '.ogv',
]);

export const uploadStoryMedia = multer({
  storage: uploadStorage,
  limits: { fileSize: 200 * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    const mime = String(file.mimetype || '').toLowerCase();
    const ext = path.extname(String(file.originalname || '')).toLowerCase();

    const looksImage = mime.startsWith('image/') || storyImageExtensions.has(ext);
    const looksVideo = mime.startsWith('video/') || storyVideoExtensions.has(ext);

    if (looksImage || looksVideo) {
      return cb(null, true);
    }

    if (mime === 'application/octet-stream' && storyImageExtensions.has(ext)) {
      return cb(null, true);
    }

    if (mime === 'application/octet-stream' && storyVideoExtensions.has(ext)) {
      return cb(null, true);
    }

    return cb(new Error('Unsupported story media. Select an image or video.'));
  },
}).single('media');
