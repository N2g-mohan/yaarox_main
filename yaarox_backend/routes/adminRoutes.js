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
import { protect, requireAdmin, requireRole } from '../middlewares/auth.js';

const router = express.Router();

// 🔓 Public Admin Login
router.post('/auth/login', adminLogin);

// 🔒 Protected Admin Routes
router.use(protect, requireAdmin);

router.get('/auth/me', getAdminProfile);
router.get('/dashboard/stats', getDashboardStats);

// 👥 User Management & Staff Management
router.get('/users', getUsers);
router.get('/verification-requests', getVerificationRequests);
router.get('/users/:userId', getUserById);
router.post('/users/create-admin', requireRole('super_admin'), createAdminUser);
router.post('/users/create', createUser);
router.patch('/users/:userId/role', requireRole('super_admin'), updateUserRole);
router.patch('/users/:userId/status', updateUserStatus);
router.patch('/users/:userId/verify', toggleUserVerify);

// 📝 Content Moderation
router.get('/posts', getPosts);
router.delete('/posts/:postId', deletePost);

router.get('/reels', getReels);
router.delete('/reels/:reelId', deleteReel);

// 🚩 Moderation Reports
router.get('/reports', getReports);
router.patch('/reports/:reportId', updateReportStatus);

// 🎮 Challenges Management
router.get('/challenges', getChallenges);
router.post('/challenges', createChallenge);
router.put('/challenges/:id', updateChallenge);
router.delete('/challenges/:id', deleteChallenge);

// 📋 Audit Logs (Admin & Super Admin)
router.get('/audit-logs', requireRole('super_admin', 'admin'), getAuditLogs);

export default router;
