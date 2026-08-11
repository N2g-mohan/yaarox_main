import express from 'express';
import { protect } from '../middlewares/auth.js';
import {
  getCurrentUserReelAnalytics,
  getCurrentUserPostAnalytics,
  getUserReelAnalytics,
  getUserPostAnalytics,
} from '../controllers/analyticsController.js';

const router = express.Router();

router.get('/reel/', protect, getCurrentUserReelAnalytics);
router.get('/reel/:reelId', protect, getCurrentUserReelAnalytics);
router.get('/post/', protect, getCurrentUserPostAnalytics);
router.get('/post/:postId', protect, getCurrentUserPostAnalytics);
router.get('/user/reels', protect, getUserReelAnalytics);
router.get('/user/posts', protect, getUserPostAnalytics);

export default router;
