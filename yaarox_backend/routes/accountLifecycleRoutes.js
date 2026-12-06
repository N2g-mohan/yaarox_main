import express from 'express';
import {
  deactivateAccount,
  getLifecycleStatus,
  reactivateAccount,
} from '../controllers/accountLifecycleController.js';
import { protect, protectLifecycle } from '../middlewares/auth.js';

const router = express.Router();

router.get('/status', protectLifecycle, getLifecycleStatus);
router.post('/deactivate', protect, deactivateAccount);
router.post('/reactivate', protectLifecycle, reactivateAccount);

export default router;
