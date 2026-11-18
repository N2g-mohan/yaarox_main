import express from 'express';
import {
  adminLogin,
  getAdminProfile,
  getDashboardStats,
  getUsers,
  getVerificationRequests,
  getUserById,
  updateUserStatus,
  updateUserRole,
  createAdminUser,
  createUser,
  toggleUserVerify,
  getPosts,
  deletePost,
  getReels,
  deleteReel,
  getReports,
  updateReportStatus,
  getChallenges,
  createChallenge,
  updateChallenge,
  deleteChallenge,
  getAuditLogs,
} from '../controllers/adminController.js';
import { protect, requireAdmin, requireRole, requireSystemSuperAdmin } from '../middlewares/auth.js';
import { loginRateLimiter } from '../middlewares/rateLimiter.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';

import {
  createMission,
  getAdminMissions,
  getAdminMissionDetails,
  publishMission,
  unpublishMission,
} from '../controllers/challengeAdminMissionController.js';

import {
  createAdminReward,
  getAdminRewardsController,
  getAdminRewardByIdController,
  updateAdminRewardController,
  activateAdminRewardController,
  deactivateAdminRewardController,
  updateAdminRewardStockController,
} from '../controllers/rewardStoreAdminController.js';
import { getAdminFeedback, updateAdminFeedback } from '../controllers/feedbackController.js';

const router = express.Router();

// 🔓 Public Admin Login
router.post('/auth/login', loginRateLimiter, adminLogin);

// 🔒 Protected Admin Routes
router.use(protect, requireAdmin);

router.get('/auth/me', getAdminProfile);
router.get('/dashboard/stats', getDashboardStats);

// 👥 User Management & Staff Management
router.get('/users', getUsers);
router.get('/verification-requests', getVerificationRequests);
router.get('/users/:userId', validateObjectId('userId'), getUserById);
router.post('/users/create-admin', requireSystemSuperAdmin, createAdminUser);
router.post('/users/create', createUser);
router.patch('/users/:userId/role', validateObjectId('userId'), requireSystemSuperAdmin, updateUserRole);
router.patch('/users/:userId/status', validateObjectId('userId'), updateUserStatus);
router.patch('/users/:userId/verify', validateObjectId('userId'), toggleUserVerify);

// 📝 Content Moderation
router.get('/posts', getPosts);
router.delete('/posts/:postId', validateObjectId('postId'), deletePost);

router.get('/reels', getReels);
router.delete('/reels/:reelId', validateObjectId('reelId'), deleteReel);

// 🚩 Moderation Reports
router.get('/reports', getReports);
router.patch('/reports/:reportId', validateObjectId('reportId'), updateReportStatus);
router.get('/feedback', getAdminFeedback);
router.patch('/feedback/:feedbackId', validateObjectId('feedbackId'), updateAdminFeedback);

// =====================================================
// 🎯 ADMIN CONTROLLED CHALLENGE MISSIONS
// =====================================================

router.post(
  '/challenge-missions',
  createMission
);

router.get(
  '/challenge-missions',
  getAdminMissions
);

router.get(
  '/challenge-missions/:challengeId',
  validateObjectId('challengeId'),
  getAdminMissionDetails
);

router.patch(
  '/challenge-missions/:challengeId/publish',
  validateObjectId('challengeId'),
  publishMission
);

router.patch(
  '/challenge-missions/:challengeId/unpublish',
  validateObjectId('challengeId'),
  unpublishMission
);

// 🛍️ Reward Store Management

router.get(
  '/rewards',
  requireRole('admin'),
  getAdminRewardsController
);

router.get(
  '/rewards/:rewardId',
  validateObjectId('rewardId'),
  requireRole('admin'),
  getAdminRewardByIdController
);

router.post(
  '/rewards',
  requireRole('admin'),
  createAdminReward
);

router.patch(
  '/rewards/:rewardId',
  validateObjectId('rewardId'),
  requireRole('admin'),
  updateAdminRewardController
);

router.patch(
  '/rewards/:rewardId/activate',
  validateObjectId('rewardId'),
  requireRole('admin'),
  activateAdminRewardController
);

router.patch(
  '/rewards/:rewardId/deactivate',
  validateObjectId('rewardId'),
  requireRole('admin'),
  deactivateAdminRewardController
);

router.patch(
  '/rewards/:rewardId/stock',
  validateObjectId('rewardId'),
  requireRole('admin'),
  updateAdminRewardStockController
);

// 🎮 Challenges Management
router.get('/challenges', getChallenges);
router.post('/challenges', createChallenge);
router.put('/challenges/:id', validateObjectId('id'), updateChallenge);
router.delete('/challenges/:id', validateObjectId('id'), deleteChallenge);

// 📋 Audit Logs (Admin & Super Admin)
router.get('/audit-logs', requireRole('admin'), getAuditLogs);

export default router;
