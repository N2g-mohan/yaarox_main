import multer from 'multer';
import path from 'path';
import { fileURLToPath } from 'url';
import fs from 'fs';

// ⚙️ Get __dirname equivalent
const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// 📁 Create uploads directory if it doesn't exist
const uploadsDir = path.join(__dirname, '../uploads');
if (!fs.existsSync(uploadsDir)) {
  fs.mkdirSync(uploadsDir, { recursive: true });
}
const imagesDir = path.join(uploadsDir, 'images');
const videosDir = path.join(uploadsDir, 'videos');
if (!fs.existsSync(imagesDir)) fs.mkdirSync(imagesDir, { recursive: true });
if (!fs.existsSync(videosDir)) fs.mkdirSync(videosDir, { recursive: true });

// 📸 Multer configuration for images
const imageStorage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, imagesDir);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
    cb(null, 'image-' + uniqueSuffix + path.extname(file.originalname));
  },
});

// 🎬 Multer configuration for videos
const videoStorage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, videosDir);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
    cb(null, 'video-' + uniqueSuffix + path.extname(file.originalname));
  },
});

// 🎬 Multer configuration for reels (same as videos)
const reelStorage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, videosDir);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
    if (file.fieldname === 'thumbnail') {
      cb(null, 'reel-thumbnail-' + uniqueSuffix + path.extname(file.originalname));
    } else {
      cb(null, 'reel-' + uniqueSuffix + path.extname(file.originalname));
    }
  },
});

const createImageUploadMiddleware = () => multer({
  storage: imageStorage,
  limits: { fileSize: 50 * 1024 * 1024 }, // 50MB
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
  storage: videoStorage,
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

const pickFirstFile = (files, fieldNames = []) => {
  if (!files) return null;

  for (const fieldName of fieldNames) {
    const matches = files[fieldName];
    if (Array.isArray(matches) && matches.length > 0) {
      return matches[0];
    }
  }

  const firstArray = Object.initialValues(files).find((initialValue) => Array.isArray(initialValue) && initialValue.length > 0);
  return firstArray?.[0] || null;
};

const createFlexibleMiddleware = (upload, fieldNames) => (req, res, next) => {
  upload.fields(fieldNames.map((fieldName) => ({ name: fieldName, maxCount: 1 })))(req, res, (err) => {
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

export { uploadsDir };

export const uploadReelMedia = multer({
  storage: reelStorage,
  limits: {
    fileSize: 250 * 1024 * 1024,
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
      const allowedImageTypes = new Set([
        'image/jpeg',
        'image/jpg',
        'image/png',
        'image/webp',
      ]);

      if (!allowedImageTypes.has(file.mimetype)) {
        return cb(
          new Error('Unsupported thumbnail format'),
        );
      }

      return cb(null, true);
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
