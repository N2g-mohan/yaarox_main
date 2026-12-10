import express from 'express';
import {
  signup,
  login,
  logout,
  getCurrentUser,
  getProfile,
  getChatSecuritySettings,
  updateUserPresence,
  updateInterests,
  updateProfile,
  updateChatSecurity,
  uploadProfilePicture,
  getUserById,
  followUser,
  unfollowUser,
  blockUser,
  hideAccountFromUser,
  removeFollowConnection,
  getFollowers,
  getFollowing,
  getFollowRequests,
  approveFollowRequest,
  rejectFollowRequest,
  updateFollowerPermissions,
  updateProfileVisibility,
  searchUsers,
  unhideAccountFromUser,
  changePassword,
  forgotPassword,
  resetPassword,
  requestVerification,
  cancelVerificationRequest,
  googleAuth,
  linkGoogleAccount,
  setupPassword,
} from '../controllers/authController.js';
import { protect, attachUser } from '../middlewares/auth.js';
import { uploadImage } from '../middlewares/multer.js';
import { loginRateLimiter } from '../middlewares/rateLimiter.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';
import {
  getNearbyUsers,
  resetLocation,
  updateLocation,
} from '../controllers/locationController.js';

const router = express.Router();

// 📝 Public Routes
router.post('/signup', signup);
router.post('/login', loginRateLimiter, login);
router.post('/logout', logout);
router.post('/forgot-password', forgotPassword);
router.post('/reset-password', resetPassword);
router.post('/google', googleAuth);
router.post('/google/link', linkGoogleAccount);

// 🔒 Protected Routes
router.get('/me', protect, getCurrentUser);
router.get('/profile', protect, getProfile);
router.get('/chat-security', protect, getChatSecuritySettings);
router.put('/presence', protect, updateUserPresence);
router.put('/interests', protect, updateInterests);
router.put('/profile', protect, updateProfile);
router.put('/profile-visibility', protect, updateProfileVisibility);
router.get('/follow-requests', protect, getFollowRequests);
router.post('/follow-requests/:requesterId/approve', validateObjectId('requesterId'), protect, approveFollowRequest);
router.delete('/follow-requests/:requesterId', validateObjectId('requesterId'), protect, rejectFollowRequest);
router.put('/chat-security', protect, updateChatSecurity);
router.put('/location', protect, updateLocation);
router.delete('/location', protect, resetLocation);
router.get('/nearby-users', protect, getNearbyUsers);
router.post('/profile/picture', protect, uploadImage, uploadProfilePicture);
router.post('/change-password', protect, changePassword);
router.post('/setup-password', protect, setupPassword);
router.post('/request-verification', protect, requestVerification);
router.post('/cancel-verification-request', protect, cancelVerificationRequest);

// 👥 User Routes
router.get('/user/:userId', validateObjectId('userId'), attachUser, getUserById);
router.post('/user/:userId/follow', validateObjectId('userId'), protect, followUser);
router.post('/user/:userId/unfollow', validateObjectId('userId'), protect, unfollowUser);
router.post('/user/:userId/block', validateObjectId('userId'), protect, blockUser);
router.post('/user/:userId/hide-account', validateObjectId('userId'), protect, hideAccountFromUser);
router.delete('/user/:userId/hide-account', validateObjectId('userId'), protect, unhideAccountFromUser);
router.delete('/user/:userId/remove-follow', validateObjectId('userId'), protect, removeFollowConnection);
router.put('/user/:followerId/profile-permissions', validateObjectId('followerId'), protect, updateFollowerPermissions);
router.get('/user/:userId/followers', validateObjectId('userId'), attachUser, getFollowers);
router.get('/user/:userId/following', validateObjectId('userId'), attachUser, getFollowing);
router.get('/search/users', protect, searchUsers);

export default router;
