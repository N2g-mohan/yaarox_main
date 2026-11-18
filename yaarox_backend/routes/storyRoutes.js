import express from 'express';
import { attachUser, protect } from '../middlewares/auth.js';
import { uploadStoryMedia } from '../middlewares/multer.js';
import {
	addStoryReply,
	createStory,
	deleteStory,
	getStories,
	reactToStory,
	shareStory,
} from '../controllers/storyController.js';

const router = express.Router();

router.post('/', protect, uploadStoryMedia, createStory);
router.get('/', protect, getStories);
router.post('/:storyId/replies', protect, addStoryReply);
router.post('/:storyId/react', protect, reactToStory);
router.post('/:storyId/share', protect, shareStory);
router.delete('/:storyId', protect, deleteStory);

export default router;
