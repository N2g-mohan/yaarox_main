import express from 'express';

import {
  protect,
} from '../middlewares/auth.js';

import {
  getUserRewardsController,
  getUserRewardByIdController,
  purchaseRewardController,
  getMyPurchasesController,
  getMyRewardsController,
} from '../controllers/rewardStoreController.js';

const router =
  express.Router();


/*
|--------------------------------------------------------------------------
| User Reward Catalog
|--------------------------------------------------------------------------
*/

router.get(
  '/rewards',
  protect,
  getUserRewardsController
);

router.get(
  '/rewards/:rewardId',
  protect,
  getUserRewardByIdController
);
/*
|--------------------------------------------------------------------------
| Purchase Reward
|--------------------------------------------------------------------------
*/

router.post(
  '/rewards/:rewardId/purchase',
  protect,
  purchaseRewardController
);

router.get(
  '/my-purchases',
  protect,
  getMyPurchasesController
);

router.get(
  '/my-rewards',
  protect,
  getMyRewardsController
);

export default router;