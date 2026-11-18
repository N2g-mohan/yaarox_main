import express from 'express';
import { protect } from '../middlewares/auth.js';
import { uploadImage } from '../middlewares/multer.js';
import { createFeedback } from '../controllers/feedbackController.js';

const router = express.Router();
router.post('/', protect, uploadImage, createFeedback);
export default router;
