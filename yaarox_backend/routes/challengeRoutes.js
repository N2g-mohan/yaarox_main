import express from 'express';
import {
  getChallengeOverview,
  updateChallengeProgress,
  claimChallengeReward,
  getChallengeProgress,
  resetChallenges,
} from '../controllers/challengeController.js';
import { protect } from '../middlewares/auth.js';

const router = express.Router();

router.get('/overview', protect, getChallengeOverview);
router.get('/progress', protect, getChallengeProgress);
router.post('/:challengeId/progress', protect, updateChallengeProgress);
router.post('/:challengeId/claim', protect, claimChallengeReward);
router.post('/reset', protect, resetChallenges);

export default router;
