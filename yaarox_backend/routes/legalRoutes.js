import express from 'express';
import { legalLinks } from '../config/legalLinks.js';

const router = express.Router();

router.get('/', (_req, res) => {
  res.json({ links: legalLinks });
});

export default router;
