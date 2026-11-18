import {
  createAdminMission,
  publishAdminMission,
  unpublishAdminMission,
} from '../services/challengeAdminMissionService.js';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';

import {
  sendSuccess,
  sendError,
} from '../utils/response.js';

const getUserId = (req) =>
  req.user?._id || req.user?.id;

const isValidObjectId = (id) =>
  /^[0-9a-fA-F]{24}$/.test(String(id));

/**
 * POST /api/admin/challenge-missions
 */
export const createMission = async (
  req,
  res
) => {
  try {
    const adminId = getUserId(req);

    const result =
      await createAdminMission({
        payload: req.body,
        adminId,
      });

    return sendSuccess(
      res,
      'Admin controlled mission created successfully',
      {
        challenge: result.challenge,
        tasks: result.tasks,
      },
      201
    );
  } catch (error) {
    console.error(
      'createMission error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to create mission',
      400
    );
  }
};

/**
 * GET /api/admin/challenge-missions
 */
export const getAdminMissions = async (
  req,
  res
) => {
  try {
    const {
      status,
      page = 1,
      limit = 20,
    } = req.query;

    const safePage =
      Math.max(Number(page) || 1, 1);

    const safeLimit = Math.min(
      Math.max(Number(limit) || 20, 1),
      100
    );

    const filter = {
      type: 'fixed',
    };

    if (
      status &&
      [
        'draft',
        'published',
        'active',
        'completed',
        'expired',
        'archived',
      ].includes(status)
    ) {
      filter.status = status;
    }

    const skip =
      (safePage - 1) * safeLimit;

    const [missions, total] =
      await Promise.all([
        ChallengeTemplate.find(filter)
          .populate(
            'createdBy',
            'username fullName'
          )
          .sort({
            createdAt: -1,
          })
          .skip(skip)
          .limit(safeLimit)
          .lean(),

        ChallengeTemplate.countDocuments(
          filter
        ),
      ]);

    return sendSuccess(
      res,
      'Admin missions retrieved successfully',
      {
        missions,
        pagination: {
          page: safePage,
          limit: safeLimit,
          total,
          pages: Math.ceil(
            total / safeLimit
          ),
        },
      }
    );
  } catch (error) {
    console.error(
      'getAdminMissions error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve admin missions',
      500
    );
  }
};

/**
 * GET /api/admin/challenge-missions/:challengeId
 */
export const getAdminMissionDetails =
  async (req, res) => {
    try {
      const {
        challengeId,
      } = req.params;

      if (
        !isValidObjectId(challengeId)
      ) {
        return sendError(
          res,
          'Invalid challenge ID',
          400
        );
      }

      const challenge =
        await ChallengeTemplate.findOne({
          _id: challengeId,
          type: 'fixed',
        })
          .populate(
            'createdBy',
            'username fullName'
          )
          .lean();

      if (!challenge) {
        return sendError(
          res,
          'Admin mission not found',
          404
        );
      }

      const tasks =
        await ChallengeTask.find({
          challengeId,
        })
          .sort({
            order: 1,
          })
          .lean();

      return sendSuccess(
        res,
        'Admin mission retrieved successfully',
        {
          challenge,
          tasks,
        }
      );
    } catch (error) {
      console.error(
        'getAdminMissionDetails error:',
        error
      );

      return sendError(
        res,
        'Failed to retrieve admin mission',
        500
      );
    }
  };

/**
 * PATCH /api/admin/challenge-missions/:challengeId/publish
 */
export const publishMission = async (
  req,
  res
) => {
  try {
    const {
      challengeId,
    } = req.params;

    const result =
      await publishAdminMission({
        challengeId,
      });

    return sendSuccess(
      res,
      'Admin mission published successfully',
      result
    );
  } catch (error) {
    console.error(
      'publishMission error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to publish mission',
      400
    );
  }
};

/**
 * PATCH /api/admin/challenge-missions/:challengeId/unpublish
 */
export const unpublishMission = async (
  req,
  res
) => {
  try {
    const {
      challengeId,
    } = req.params;

    const challenge =
      await unpublishAdminMission({
        challengeId,
      });

    return sendSuccess(
      res,
      'Admin mission unpublished successfully',
      {
        challenge,
      }
    );
  } catch (error) {
    console.error(
      'unpublishMission error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to unpublish mission',
      400
    );
  }
};