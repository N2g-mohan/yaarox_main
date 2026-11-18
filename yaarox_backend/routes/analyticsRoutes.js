import express from 'express';
import { protect } from '../middlewares/auth.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';
import {
  getCurrentUserReelAnalytics,
  getCurrentUserPostAnalytics,
  getUserReelAnalytics,
  getUserPostAnalytics,
} from '../controllers/analyticsController.js';

const router = express.Router();

router.get('/reel/', protect, getCurrentUserReelAnalytics);
router.get('/reel/:reelId', validateObjectId('reelId'), protect, getCurrentUserReelAnalytics);
router.get('/post/', protect, getCurrentUserPostAnalytics);
router.get('/post/:postId', validateObjectId('postId'), protect, getCurrentUserPostAnalytics);
router.get('/user/reels', protect, getUserReelAnalytics);
router.get('/user/posts', protect, getUserPostAnalytics);

export default router;
