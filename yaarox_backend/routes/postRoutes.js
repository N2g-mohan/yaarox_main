import express from 'express';
import {
  createPost,
  getAllPosts,
  getUserPosts,
  getUserPostsById,
  getPost,
  recordPostView,
  updatePost,
  deletePost,
  likePost,
  addComment,
  savePost,
  sharePost,
  getSavedPosts,
  searchPosts,
  reportPost,
  togglePostPreference,
} from '../controllers/postController.js';
import { attachUser, protect } from '../middlewares/auth.js';
import { uploadImage } from '../middlewares/multer.js';

const router = express.Router();

// 📝 POST Routes
router.post('/', protect, uploadImage, createPost); // Create post with image
router.get('/', attachUser, getAllPosts); // Get all posts
router.get('/search', attachUser, searchPosts); // Search posts
router.get('/user/posts', protect, getUserPosts); // Get current user's posts
router.get('/user/:userId/posts', attachUser, getUserPostsById); // Get another user's posts
router.get('/saved', protect, getSavedPosts); // Get saved posts
router.get('/:postId', attachUser, getPost); // Get single post
router.post('/:postId/view', protect, recordPostView); // Record post view (unique)
router.put('/:postId', protect, uploadImage, updatePost); // Update post with image
router.delete('/:postId', protect, deletePost); // Delete post
router.post('/:postId/like', protect, likePost); // Like/Unlike post
router.post('/:postId/save', protect, savePost); // Save/Unsave post
router.post('/:postId/share', protect, sharePost); // Share post
router.post('/:postId/comment', protect, addComment); // Add comment to post
router.post('/:postId/report', protect, reportPost); // Report post
router.post('/:postId/preference', protect, togglePostPreference); // Interested / Not interested

export default router;
