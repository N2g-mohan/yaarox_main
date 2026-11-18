import {
  getLeaderboard,
  getUserRank,
} from '../services/leaderboardService.js';

import { sendSuccess, sendError } from '../utils/response.js';

/*
|--------------------------------------------------------------------------
| Helpers
|--------------------------------------------------------------------------
*/

const getUserId = (req) => {
  return req.user?._id || req.user?.id;
};

/*
|--------------------------------------------------------------------------
| GET LEADERBOARD
|--------------------------------------------------------------------------
|
| GET /challenges/:challengeId/leaderboard
|
| Query:
|   ?limit=20
|
| Limit is intentionally capped by the service at 20.
|
*/

export const getLeaderboardController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const limit =
      req.query.limit ?? 20;

    const result =
      await getLeaderboard(
        challengeId,
        limit
      );

    return sendSuccess(
      res,
      'Challenge leaderboard retrieved successfully',
      result,
      200
    );
  } catch (error) {
    console.error(
      'getLeaderboardController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to retrieve leaderboard',
      400
    );
  }
};

/*
|--------------------------------------------------------------------------
| GET MY RANK
|--------------------------------------------------------------------------
|
| GET /challenges/:challengeId/leaderboard/my-rank
|
| Authentication required.
|
*/

export const getMyRankController = async (
  req,
  res
) => {
  try {
    const userId = getUserId(req);

    const { challengeId } = req.params;

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    const result =
      await getUserRank(
        userId,
        challengeId
      );

    return sendSuccess(
      res,
      'Challenge rank retrieved successfully',
      result,
      200
    );
  } catch (error) {
    console.error(
      'getMyRankController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to retrieve rank',
      400
    );
  }
};