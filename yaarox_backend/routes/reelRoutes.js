import express from 'express';
import {
  createReel,
  uploadReel,
  getAllReels,
  getUserReels,
  getUserReelsById,
  getReel,
  getSavedReels,
  getUserSavedReels,
  updateReel,
  deleteReel,
  likeReel,
  addComment,
  shareReel,
  saveReel,
  recordReelView,
  reportReel,
  toggleReelPreference,
  createDraftReel,
  publishReel,
  searchReels,
} from '../controllers/reelController.js';
import { attachUser, protect } from '../middlewares/auth.js';
import {uploadReelMedia,} from '../middlewares/multer.js';
import { sendError } from '../utils/response.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';
import { mediaConfig } from '../config/media.js';
import {
  feedRateLimiter,
  searchRateLimiter,
  likeRateLimiter,
  saveRateLimiter,
  shareRateLimiter,
} from '../middlewares/rateLimiter.js';

const router = express.Router();

// Multer error handling middleware
const handleMulterErrors = (err, req, res, next) => {
  if (err) {
    console.error('Multer error:', err.message);
    
    if (err.code === 'LIMIT_FILE_SIZE') {
      return sendError(res, `File size exceeds the limit (max ${mediaConfig.reelMaxSizeMb}MB)`, 413);
    }
    
    if (err.code === 'LIMIT_PART_COUNT') {
      return sendError(res, 'Too many parts in request', 400);
    }
    
    if (err.code === 'LIMIT_FIELD_COUNT') {
      return sendError(res, 'Too many fields in request', 400);
    }
    
    if (err.message?.includes('Unsupported') || err.message?.includes('Unexpected')) {
      return sendError(res, err.message, 400);
    }
    
    return sendError(res, 'File upload error: ' + err.message, 400);
  }
  
  next();
};

router.post(
  '/upload',
  protect,
  uploadReelMedia,
  handleMulterErrors,
  uploadReel,
);

router.post(
  '/draft',
  protect,
  uploadReelMedia,
  handleMulterErrors,
  createDraftReel,
);

router.post(
  '/publish',
  protect,
  uploadReelMedia,
  handleMulterErrors,
  publishReel,
);

router.post(
  '/',
  protect,
  uploadReelMedia,
  handleMulterErrors,
  createReel,
);
router.get('/', attachUser, feedRateLimiter, getAllReels);
router.get('/search', attachUser, searchRateLimiter, searchReels);
router.get('/user/reels', protect, getUserReels);
router.get('/user/:userId/reels', validateObjectId('userId'), attachUser, getUserReelsById);
router.get('/user/:userId/saved', validateObjectId('userId'), attachUser, getUserSavedReels);
router.get('/saved', protect, getSavedReels);
router.get('/:reelId', validateObjectId('reelId'), attachUser, getReel);
router.put(
  '/:reelId',
  validateObjectId('reelId'),
  protect,
  uploadReelMedia,
  updateReel,
);
router.delete('/:reelId', validateObjectId('reelId'), protect, deleteReel);
router.post('/like', protect, likeRateLimiter, likeReel);
router.post('/comment', protect, addComment);
router.post('/share', protect, shareRateLimiter, shareReel);
router.post('/save', protect, saveRateLimiter, saveReel);
router.post('/view', protect, recordReelView);
router.post('/report', protect, reportReel);
router.post('/:reelId/like', validateObjectId('reelId'), protect, likeRateLimiter, likeReel);
router.post('/:reelId/comment', validateObjectId('reelId'), protect, addComment);
router.post('/:reelId/share', validateObjectId('reelId'), protect, shareRateLimiter, shareReel);
router.post('/:reelId/save', validateObjectId('reelId'), protect, saveRateLimiter, saveReel);
router.post('/:reelId/view', validateObjectId('reelId'), protect, recordReelView);
router.post('/:reelId/report', validateObjectId('reelId'), protect, reportReel);
router.post('/:reelId/preference', validateObjectId('reelId'), protect, toggleReelPreference);

export default router;
