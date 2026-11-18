import express from 'express';
import { protect } from '../middlewares/auth.js';
import { serveProtectedMedia } from '../controllers/mediaController.js';

const router = express.Router();

router.get('/:contentType/:contentId/:asset', protect, serveProtectedMedia);

export default router;