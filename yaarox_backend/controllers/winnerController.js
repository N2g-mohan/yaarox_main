import {
  getChallengeWinner,
  getWinner,
  selectWinner,
  WINNER_TYPES,
} from '../services/winnerService.js';

import {
  sendSuccess,
  sendError,
} from '../utils/response.js';

/*
|--------------------------------------------------------------------------
| GET CHALLENGE WINNER
|--------------------------------------------------------------------------
|
| GET /api/challenges/:challengeId/winner
|
| Returns the officially selected challenge winner.
|
*/

export const getChallengeWinnerController =
  async (req, res) => {
    try {
      const { challengeId } =
        req.params;

      const winner =
        await getChallengeWinner(
          challengeId
        );

      return sendSuccess(
        res,
        winner
          ? 'Challenge winner retrieved successfully'
          : 'Challenge has no winner yet',
        {
          hasWinner: Boolean(winner),
          winner,
        },
        200
      );
    } catch (error) {
      console.error(
        'getChallengeWinnerController error:',
        error
      );

      return sendError(
        res,
        error.message ||
          'Failed to retrieve challenge winner',
        400
      );
    }
  };

/*
|--------------------------------------------------------------------------
| SELECT CHALLENGE WINNER
|--------------------------------------------------------------------------
|
| POST /api/challenges/:challengeId/winner/select
|
| This endpoint is intentionally separate from GET.
|
| GET  → read existing winner
| POST → perform winner selection
|
*/

export const selectChallengeWinnerController =
  async (req, res) => {
    try {
      const { challengeId } =
        req.params;

      const result =
        await selectWinner({
          challengeId,

          winnerType:
            WINNER_TYPES.CHALLENGE,
        });

      return sendSuccess(
        res,
        result.message,
        result,
        200
      );
    } catch (error) {
      console.error(
        'selectChallengeWinnerController error:',
        error
      );

      return sendError(
        res,
        error.message ||
          'Failed to select challenge winner',
        400
      );
    }
  };    

/*
|--------------------------------------------------------------------------
| GET WEEKLY WINNER
|--------------------------------------------------------------------------
|
| GET /api/challenges/:challengeId/weekly/winner
|
*/

export const getWeeklyWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const winner = await getWinner({
      challengeId,
      winnerType: WINNER_TYPES.WEEKLY,
    });

    return sendSuccess(
      res,
      winner
        ? 'Weekly winner retrieved successfully'
        : 'Challenge has no weekly winner yet',
      {
        hasWinner: Boolean(winner),
        winner,
      },
      200
    );
  } catch (error) {
    console.error(
      'getWeeklyWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to retrieve weekly winner',
      400
    );
  }
};


/*
|--------------------------------------------------------------------------
| SELECT WEEKLY WINNER
|--------------------------------------------------------------------------
|
| POST /api/challenges/:challengeId/weekly/winner/select
|
| Admin/moderator only.
|
*/

export const selectWeeklyWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const result = await selectWinner({
      challengeId,
      winnerType: WINNER_TYPES.WEEKLY,
    });

    return sendSuccess(
      res,
      result.message,
      result,
      200
    );
  } catch (error) {
    console.error(
      'selectWeeklyWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to select weekly winner',
      400
    );
  }
};


/*
|--------------------------------------------------------------------------
| GET MONTHLY WINNER
|--------------------------------------------------------------------------
|
| GET /api/challenges/:challengeId/monthly/winner
|
*/

export const getMonthlyWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const winner = await getWinner({
      challengeId,
      winnerType: WINNER_TYPES.MONTHLY,
    });

    return sendSuccess(
      res,
      winner
        ? 'Monthly winner retrieved successfully'
        : 'Challenge has no monthly winner yet',
      {
        hasWinner: Boolean(winner),
        winner,
      },
      200
    );
  } catch (error) {
    console.error(
      'getMonthlyWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to retrieve monthly winner',
      400
    );
  }
};


/*
|--------------------------------------------------------------------------
| SELECT MONTHLY WINNER
|--------------------------------------------------------------------------
|
| POST /api/challenges/:challengeId/monthly/winner/select
|
| Admin/moderator only.
|
*/

export const selectMonthlyWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const result = await selectWinner({
      challengeId,
      winnerType: WINNER_TYPES.MONTHLY,
    });

    return sendSuccess(
      res,
      result.message,
      result,
      200
    );
  } catch (error) {
    console.error(
      'selectMonthlyWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to select monthly winner',
      400
    );
  }
};

/*
|--------------------------------------------------------------------------
| GET HIGHEST STREAK WINNER
|--------------------------------------------------------------------------
|
| GET /api/challenges/:challengeId/highest-streak/winner
|
*/

export const getHighestStreakWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const winner = await getWinner({
      challengeId,
      winnerType: WINNER_TYPES.HIGHEST_STREAK,
    });

    return sendSuccess(
      res,
      winner
        ? 'Highest streak winner retrieved successfully'
        : 'Challenge has no highest streak winner yet',
      {
        hasWinner: Boolean(winner),
        winner,
      },
      200
    );
  } catch (error) {
    console.error(
      'getHighestStreakWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to retrieve highest streak winner',
      400
    );
  }
};


/*
|--------------------------------------------------------------------------
| SELECT HIGHEST STREAK WINNER
|--------------------------------------------------------------------------
|
| POST /api/challenges/:challengeId/highest-streak/winner/select
|
| Admin/moderator only.
|
*/

export const selectHighestStreakWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const result = await selectWinner({
      challengeId,
      winnerType: WINNER_TYPES.HIGHEST_STREAK,
    });

    return sendSuccess(
      res,
      result.message,
      result,
      200
    );
  } catch (error) {
    console.error(
      'selectHighestStreakWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to select highest streak winner',
      400
    );
  }
};


/*
|--------------------------------------------------------------------------
| GET LUCKIEST USER WINNER
|--------------------------------------------------------------------------
|
| GET /api/challenges/:challengeId/luckiest/winner
|
*/

export const getLuckiestWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const winner = await getWinner({
      challengeId,
      winnerType: WINNER_TYPES.LUCKIEST,
    });

    return sendSuccess(
      res,
      winner
        ? 'Luckiest user retrieved successfully'
        : 'Challenge has no luckiest winner yet',
      {
        hasWinner: Boolean(winner),
        winner,
      },
      200
    );
  } catch (error) {
    console.error(
      'getLuckiestWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to retrieve luckiest winner',
      400
    );
  }
};


/*
|--------------------------------------------------------------------------
| SELECT LUCKIEST USER
|--------------------------------------------------------------------------
|
| POST /api/challenges/:challengeId/luckiest/winner/select
|
| Admin/moderator only.
|
*/

export const selectLuckiestWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const result = await selectWinner({
      challengeId,
      winnerType: WINNER_TYPES.LUCKIEST,
    });

    return sendSuccess(
      res,
      result.message,
      result,
      200
    );
  } catch (error) {
    console.error(
      'selectLuckiestWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to select luckiest winner',
      400
    );
  }
};


/*
|--------------------------------------------------------------------------
| GET TOP CREATOR WINNER
|--------------------------------------------------------------------------
|
| GET /api/challenges/:challengeId/top-creator/winner
|
*/

export const getTopCreatorWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const winner = await getWinner({
      challengeId,
      winnerType: WINNER_TYPES.TOP_CREATOR,
    });

    return sendSuccess(
      res,
      winner
        ? 'Top creator winner retrieved successfully'
        : 'Challenge has no top creator winner yet',
      {
        hasWinner: Boolean(winner),
        winner,
      },
      200
    );
  } catch (error) {
    console.error(
      'getTopCreatorWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to retrieve top creator winner',
      400
    );
  }
};


/*
|--------------------------------------------------------------------------
| SELECT TOP CREATOR WINNER
|--------------------------------------------------------------------------
|
| POST /api/challenges/:challengeId/top-creator/winner/select
|
| Admin/moderator only.
|
*/

export const selectTopCreatorWinnerController = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;

    const result = await selectWinner({
      challengeId,
      winnerType: WINNER_TYPES.TOP_CREATOR,
    });

    return sendSuccess(
      res,
      result.message,
      result,
      200
    );
  } catch (error) {
    console.error(
      'selectTopCreatorWinnerController error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to select top creator winner',
      400
    );
  }
};