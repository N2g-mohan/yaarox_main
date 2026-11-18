import {
  completeCurrentMonthlyDay,
  getMonthlyProgressSummary,
} from '../services/monthlyChallengeDailyProgressService.js';

import {
  finalizeMonthlyChallenge,
} from '../services/monthlyChallengeCompletionService.js';

import {
  sendSuccess,
  sendError,
} from '../utils/response.js';

/*
|--------------------------------------------------------------------------
| GET CURRENT MONTHLY DAY
|--------------------------------------------------------------------------
*/

export const getCurrentMonthlyDay = async (
  req,
  res
) => {
  try {
    const {
      challengeId,
    } = req.params;

    const userId =
      req.user._id;

    const result =
      await getMonthlyProgressSummary({
        userId,
        challengeId,
      });

    return sendSuccess(
      res,
      'Monthly challenge current day fetched successfully',
      {
        currentDay:
          result.currentDay,

        totalDays:
          result.totalDays,

        state:
          result.challengeWindowExpired
            ? 'expired'
            : result.currentDay > 0
              ? 'active'
              : 'not_started',

        startAt:
          result.startAt,

        endAt:
          result.endAt,
      }
    );
  } catch (error) {
    console.error(
      'getCurrentMonthlyDay error:',
      error
    );

    return sendError(
      res,
      error.message,
      400
    );
  }
};

/*
|--------------------------------------------------------------------------
| COMPLETE CURRENT MONTHLY DAY
|--------------------------------------------------------------------------
*/

export const completeMonthlyDay =
  async (req, res) => {
    try {
      const {
        challengeId,
      } = req.params;

      const userId =
        req.user._id;

      const result =
        await completeCurrentMonthlyDay({
          userId,
          challengeId,
        });

      return sendSuccess(
        res,
        result.message ||
          'Monthly day completed successfully',
        result
      );
    } catch (error) {
      console.error(
        'completeMonthlyDay error:',
        error
      );

      return sendError(
        res,
        error.message,
        400
      );
    }
  };

/*
|--------------------------------------------------------------------------
| GET MONTHLY PROGRESS
|--------------------------------------------------------------------------
*/

export const getMonthlyProgress =
  async (req, res) => {
    try {
      const {
        challengeId,
      } = req.params;

      const userId =
        req.user._id;

      const result =
        await getMonthlyProgressSummary({
          userId,
          challengeId,
        });

      return sendSuccess(
        res,
        'Monthly challenge progress fetched successfully',
        {
          currentDay:
            result.currentDay,

          totalDays:
            result.totalDays,

          completedDays:
            result.completedDays,

          missedDays:
            result.missedDays,

          pendingDays:
            result.pendingDays,

          allDaysCompleted:
            result.allDaysCompleted,

          challengeWindowExpired:
            result.challengeWindowExpired,

          eligibleForCompletion:
            result.eligibleForCompletion,

          startAt:
            result.startAt,

          endAt:
            result.endAt,

          days:
            result.days,
        }
      );
    } catch (error) {
      console.error(
        'getMonthlyProgress error:',
        error
      );

      return sendError(
        res,
        error.message,
        400
      );
    }
  };

/*
|--------------------------------------------------------------------------
| GET MONTHLY COMPLETION STATUS
|--------------------------------------------------------------------------
*/

export const getMonthlyCompletionStatus =
  async (req, res) => {
    try {
      const {
        challengeId,
      } = req.params;

      const userId =
        req.user._id;

      const result =
        await getMonthlyProgressSummary({
          userId,
          challengeId,
        });

      return sendSuccess(
        res,
        'Monthly challenge completion status fetched successfully',
        {
          completedDays:
            result.completedDays,

          totalDays:
            result.totalDays,

          missedDays:
            result.missedDays,

          pendingDays:
            result.pendingDays,

          allDaysCompleted:
            result.allDaysCompleted,

          challengeWindowExpired:
            result.challengeWindowExpired,

          eligibleForCompletion:
            result.eligibleForCompletion,

          rewardClaimed:
            result.userChallenge
              ?.rewardClaimed ??
            false,

          status:
            result.userChallenge
              ?.status ??
            null,
        }
      );
    } catch (error) {
      console.error(
        'getMonthlyCompletionStatus error:',
        error
      );

      return sendError(
        res,
        error.message,
        400
      );
    }
  };

/*
|--------------------------------------------------------------------------
| FINALIZE MONTHLY CHALLENGE
|--------------------------------------------------------------------------
*/

export const finalizeMonthly =
  async (req, res) => {
    try {
      const {
        challengeId,
      } = req.params;

      const userId =
        req.user._id;

      const result =
        await finalizeMonthlyChallenge(
          userId,
          challengeId
        );

      return sendSuccess(
        res,
        result.reward?.message ||
          result.message ||
          'Monthly challenge finalized successfully',
        result
      );
    } catch (error) {
      console.error(
        'finalizeMonthly error:',
        error
      );

      return sendError(
        res,
        error.message,
        400
      );
    }
  };