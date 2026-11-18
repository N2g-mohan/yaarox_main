import {
  createReward,
  getAdminRewards,
  getAdminRewardById,
  updateReward,
  activateReward,
  deactivateReward,
  updateRewardStock,
} from '../services/rewardStoreAdminService.js';

import {
  sendSuccess,
  sendError,
} from '../utils/response.js';

/*
|--------------------------------------------------------------------------
| Helpers
|--------------------------------------------------------------------------
*/

const getUserId = (req) =>
  req.user?._id || req.user?.id;

/*
|--------------------------------------------------------------------------
| CREATE REWARD
|--------------------------------------------------------------------------
|
| POST /api/admin/rewards
|--------------------------------------------------------------------------
*/

export const createAdminReward = async (
  req,
  res
) => {
  try {
    const adminId =
      getUserId(req);

    if (!adminId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    const reward =
      await createReward({
        payload: req.body,
        adminId,
      });

    return sendSuccess(
      res,
      'Reward created successfully',
      {
        reward,
      }
    );
  } catch (error) {
    console.error(
      'createAdminReward error:',
      error
    );

    if (
      error?.code ===
      'REWARD_SLUG_ALREADY_EXISTS'
    ) {
      return sendError(
        res,
        error.message,
        409
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Mongoose duplicate key fallback
    |--------------------------------------------------------------------------
    */

    if (
      error?.code === 11000
    ) {
      return sendError(
        res,
        'A reward with this slug already exists',
        409
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Validation / business errors
    |--------------------------------------------------------------------------
    */

    const businessErrors = [
      'Reward title must contain at least 2 characters',
      'Reward title cannot exceed 150 characters',
      'Reward slug must contain at least 2 characters',
      'Reward slug cannot exceed 180 characters',
      'Invalid reward type',
      'Invalid reward category',
      'ROX cost must be a non-negative safe integer',
      'Invalid startsAt',
      'Invalid endsAt',
      'startsAt must be before endsAt',
      'Stock must be a non-negative safe integer',
      'Limited rewards cannot use unlimited stock',
      'Invalid purchase mode',
      'maxPerUser must be a positive safe integer',
      'ONE_TIME rewards can only have maxPerUser = 1 or null',
    ];

    if (
      businessErrors.includes(
        error?.message
      ) ||
      error?.message?.startsWith(
        'Category "'
      )
    ) {
      return sendError(
        res,
        error.message,
        400
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Schema validation fallback
    |--------------------------------------------------------------------------
    */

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

    return sendError(
      res,
      'Failed to create reward',
      500
    );
  }
};

export const getAdminRewardsController = async (
  req,
  res
) => {
  try {
    const result =
      await getAdminRewards({
        page: req.query.page,
        limit: req.query.limit,

        type: req.query.type,
        category: req.query.category,

        isActive:
          req.query.isActive,

        isFeatured:
          req.query.isFeatured,

        isLimited:
          req.query.isLimited,

        purchaseMode:
          req.query.purchaseMode,

        search:
          req.query.search,
      });

    return sendSuccess(
      res,
      'Admin rewards retrieved successfully',
      result
    );
  } catch (error) {
    console.error(
      'getAdminRewardsController error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve rewards',
      500
    );
  }
};

export const getAdminRewardByIdController =
  async (req, res) => {
    try {
      const {
        rewardId,
      } = req.params;

      const reward =
        await getAdminRewardById({
          rewardId,
        });

      return sendSuccess(
        res,
        'Admin reward retrieved successfully',
        {
          reward,
        }
      );
    } catch (error) {
      console.error(
        'getAdminRewardByIdController error:',
        error
      );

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

      if (
        error?.code ===
        'REWARD_NOT_FOUND'
      ) {
        return sendError(
          res,
          'Reward not found',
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

  export const updateAdminRewardController =
  async (req, res) => {
    try {
      const adminId =
        getUserId(req);

      if (!adminId) {
        return sendError(
          res,
          'Authentication required',
          401
        );
      }

      const {
        rewardId,
      } = req.params;

      const reward =
        await updateReward({
          rewardId,
          payload: req.body,
          adminId,
        });

      return sendSuccess(
        res,
        'Reward updated successfully',
        {
          reward,
        }
      );
    } catch (error) {
      console.error(
        'updateAdminRewardController error:',
        error
      );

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

      if (
        error?.code ===
        'REWARD_NOT_FOUND'
      ) {
        return sendError(
          res,
          'Reward not found',
          404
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

      const badRequestMessages = [
        'Reward ID is required',
        'Admin ID is required',
        'Reward title must contain at least 2 characters',
        'Reward title cannot exceed 150 characters',
        'Reward description cannot exceed 2000 characters',
        'Invalid reward type',
        'Invalid ROX cost',
        'ROX cost must be a non-negative safe integer',
        'Invalid startsAt',
        'Invalid endsAt',
        'startsAt must be before endsAt',
        'Limited rewards cannot use unlimited stock',
        'Invalid purchase mode',
        'maxPerUser must be a positive safe integer',
        'ONE_TIME rewards can only have maxPerUser = 1 or null',
        'Stock must be updated through the stock management endpoint',
      ];

      if (
        badRequestMessages.includes(
          error?.message
        ) ||
        error?.message?.startsWith(
          'Category "'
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
        'Failed to update reward',
        500
      );
    }
  };

  export const activateAdminRewardController =
  async (req, res) => {
    try {
      const adminId =
        getUserId(req);

      if (!adminId) {
        return sendError(
          res,
          'Authentication required',
          401
        );
      }

      const {
        rewardId,
      } = req.params;

      const result =
        await activateReward({
          rewardId,
          adminId,
        });

      return sendSuccess(
        res,
        result.alreadyActive
          ? 'Reward is already active'
          : 'Reward activated successfully',
        {
          reward: result.reward,
          alreadyActive:
            result.alreadyActive,
        }
      );
    } catch (error) {
      console.error(
        'activateAdminRewardController error:',
        error
      );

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

      if (
        error?.code ===
        'REWARD_NOT_FOUND'
      ) {
        return sendError(
          res,
          'Reward not found',
          404
        );
      }

      return sendError(
        res,
        'Failed to activate reward',
        500
      );
    }
  };    

  export const deactivateAdminRewardController =
  async (req, res) => {
    try {
      const adminId =
        getUserId(req);

      if (!adminId) {
        return sendError(
          res,
          'Authentication required',
          401
        );
      }

      const {
        rewardId,
      } = req.params;

      const result =
        await deactivateReward({
          rewardId,
          adminId,
        });

      return sendSuccess(
        res,
        result.alreadyInactive
          ? 'Reward is already inactive'
          : 'Reward deactivated successfully',
        {
          reward: result.reward,
          alreadyInactive:
            result.alreadyInactive,
        }
      );
    } catch (error) {
      console.error(
        'deactivateAdminRewardController error:',
        error
      );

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

      if (
        error?.code ===
        'REWARD_NOT_FOUND'
      ) {
        return sendError(
          res,
          'Reward not found',
          404
        );
      }

      return sendError(
        res,
        'Failed to deactivate reward',
        500
      );
    }
  };

export const updateAdminRewardStockController =
  async (req, res) => {
    try {
      const adminId =
        getUserId(req);

      if (!adminId) {
        return sendError(
          res,
          'Authentication required',
          401
        );
      }

      const {
        rewardId,
      } = req.params;

      const {
        stock,
      } = req.body;

      if (stock === undefined) {
        return sendError(
          res,
          'Stock is required',
          400
        );
      }

      const reward =
        await updateRewardStock({
          rewardId,
          stock,
          adminId,
        });

      return sendSuccess(
        res,
        'Reward stock updated successfully',
        {
          reward: {
            _id: reward._id,
            title: reward.title,
            stock: reward.stock,
            unlimitedStock:
              reward.unlimitedStock,
            updatedBy:
              reward.updatedBy,
            updatedAt:
              reward.updatedAt,
          },
        }
      );
    } catch (error) {
      console.error(
        'updateAdminRewardStockController error:',
        error
      );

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

      if (
        error?.code ===
        'REWARD_NOT_FOUND'
      ) {
        return sendError(
          res,
          'Reward not found',
          404
        );
      }

      if (
        error?.message ===
        'Stock is required'
      ) {
        return sendError(
          res,
          error.message,
          400
        );
      }

      if (
        error?.message ===
          'Stock must be a non-negative safe integer' ||
        error?.message ===
          'Cannot update stock while unlimitedStock is enabled'
      ) {
        return sendError(
          res,
          error.message,
          400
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

      return sendError(
        res,
        'Failed to update reward stock',
        500
      );
    }
  };