import {
  getUserRewards,
  getUserRewardById,
} from '../services/rewardStoreService.js';

import {
  sendSuccess,
  sendError,
} from '../utils/response.js';

import {
  purchaseReward,
  getMyPurchases,
  getMyRewards,
} from '../services/rewardStorePurchaseService.js';

export const getUserRewardsController =
  async (
    req,
    res
  ) => {
    try {
      const result =
        await getUserRewards({
          page:
            req.query.page,

          limit:
            req.query.limit,

          type:
            req.query.type,

          category:
            req.query.category,

          featured:
            req.query.featured,

          limited:
            req.query.limited,

          search:
            req.query.search,
        });

      return sendSuccess(
        res,
        'Rewards retrieved successfully',
        result
      );
    } catch (error) {
      console.error(
        'getUserRewardsController error:',
        error
      );

      const badRequestErrors = [
        'featured must be true or false',
        'limited must be true or false',
      ];

      if (
        error?.code ===
        'INVALID_REWARD_TYPE'
      ) {
        return sendError(
          res,
          'Invalid reward type',
          400
        );
      }

      if (
        error?.code ===
        'INVALID_REWARD_CATEGORY'
      ) {
        return sendError(
          res,
          'Invalid reward category',
          400
        );
      }

      if (
        error?.code ===
          'INVALID_FEATURED_FILTER' ||
        error?.code ===
          'INVALID_LIMITED_FILTER' ||
        badRequestErrors.includes(
          error?.message
        )
      ) {
        return sendError(
          res,
          error.message,
          400
        );
      }

      return sendError(
        res,
        'Failed to retrieve rewards',
        500
      );
    }
  };

export const purchaseRewardController =
  async (
    req,
    res
  ) => {
    try {
      const userId =
        req.user?._id ||
        req.user?.id;

      if (!userId) {
        return sendError(
          res,
          'Authentication required',
          401
        );
      }

      const {
        rewardId,
      } = req.params;

      const idempotencyKey =
        req.get(
          'Idempotency-Key'
        );

      const {
        quantity,
      } = req.body || {};

      const result =
        await purchaseReward({
          userId,
          rewardId,
          quantity,
          idempotencyKey,
        });

      return sendSuccess(
        res,
        result.message,
        {
          purchase:
            result.purchase,

          newRoxBalance:
            result.newRoxBalance,

          alreadyProcessed:
            result.alreadyProcessed,
        }
      );
    } catch (error) {
      console.error(
        'purchaseRewardController error:',
        error
      );

      const code =
        error?.code;

      const statusMap = {
        INVALID_USER: 400,
        INVALID_REWARD: 400,
        INVALID_QUANTITY: 400,
        IDEMPOTENCY_KEY_REQUIRED: 400,
        INVALID_IDEMPOTENCY_KEY: 400,

        REWARD_NOT_FOUND: 404,

        REWARD_INACTIVE: 400,
        REWARD_UNAVAILABLE: 400,
        REWARD_SOLD_OUT: 409,

        PURCHASE_LIMIT_REACHED: 409,
        ALREADY_OWNED: 409,

        INSUFFICIENT_ROX: 409,

        REWARD_FULFILLMENT_NOT_CONFIGURED:
          409,

        DUPLICATE_PURCHASE: 409,

        INVALID_REWARD: 400,
      };

      if (
        code &&
        statusMap[code]
      ) {
        return sendError(
          res,
          error.message,
          statusMap[code]
        );
      }

      if (
        error?.name ===
        'ValidationError'
      ) {
        return sendError(
          res,
          error.message,
          400
        );
      }

      if (
        error?.name ===
        'CastError'
      ) {
        return sendError(
          res,
          'Invalid reward ID',
          400
        );
      }

      return sendError(
        res,
        'Failed to process reward purchase',
        500
      );
    }
  };

  export const getUserRewardByIdController =
  async (
    req,
    res
  ) => {
    try {
      const {
        rewardId,
      } = req.params;

      const reward =
        await getUserRewardById({
          rewardId,
        });

      return sendSuccess(
        res,
        'Reward retrieved successfully',
        {
          reward,
        }
      );
    } catch (error) {
      console.error(
        'getUserRewardByIdController error:',
        error
      );

      if (
        error?.code ===
        'INVALID_REWARD'
      ) {
        return sendError(
          res,
          'Invalid reward ID',
          400
        );
      }

      if (
        error?.code ===
        'REWARD_NOT_AVAILABLE'
      ) {
        return sendError(
          res,
          'Reward not found or unavailable',
          404
        );
      }

      return sendError(
        res,
        'Failed to retrieve reward',
        500
      );
    }
  };
  export const getMyPurchasesController =
  async (
    req,
    res
  ) => {
    try {
      const userId =
        req.user?._id ||
        req.user?.id;

      if (!userId) {
        return sendError(
          res,
          'Authentication required',
          401
        );
      }

      const result =
        await getMyPurchases({
          userId,

          page:
            req.query.page,

          limit:
            req.query.limit,

          status:
            req.query.status,
        });

      return sendSuccess(
        res,
        'Purchase history retrieved successfully',
        result
      );
    } catch (error) {
      console.error(
        'getMyPurchasesController error:',
        error
      );

      if (
        error?.code ===
        'INVALID_USER'
      ) {
        return sendError(
          res,
          'Invalid user',
          400
        );
      }

      if (
        error?.code ===
        'INVALID_PURCHASE_STATUS'
      ) {
        return sendError(
          res,
          'Invalid purchase status',
          400
        );
      }

      return sendError(
        res,
        'Failed to retrieve purchase history',
        500
      );
    }
  };

  export const getMyRewardsController =
  async (
    req,
    res
  ) => {
    try {
      const userId =
        req.user?._id ||
        req.user?.id;

      if (!userId) {
        return sendError(
          res,
          'Authentication required',
          401
        );
      }

      const result =
        await getMyRewards({
          userId,

          page:
            req.query.page,

          limit:
            req.query.limit,
        });

      return sendSuccess(
        res,
        'My rewards retrieved successfully',
        result
      );
    } catch (error) {
      console.error(
        'getMyRewardsController error:',
        error
      );

      if (
        error?.code ===
        'INVALID_USER'
      ) {
        return sendError(
          res,
          'Invalid user',
          400
        );
      }

      return sendError(
        res,
        'Failed to retrieve rewards',
        500
      );
    }
  };