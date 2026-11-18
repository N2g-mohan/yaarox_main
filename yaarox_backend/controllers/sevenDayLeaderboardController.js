import {
  getSevenDayLeaderboard,
  getUserSevenDayRank,
} from '../services/sevenDayLeaderboardService.js';

/*
|--------------------------------------------------------------------------
| Get 7-Day Leaderboard
|--------------------------------------------------------------------------
*/

export const getSevenDayLeaderboardController =
  async (req, res) => {
    try {
      const { challengeId } = req.params;

      const limit =
        req.query.limit || 50;

      const result =
        await getSevenDayLeaderboard(
          challengeId,
          limit
        );

      return res.status(200).json({
        success: true,
        message:
          '7-day challenge leaderboard retrieved successfully',
        data: result,
      });
    } catch (error) {
      console.error(
        'getSevenDayLeaderboardController error:',
        error
      );

      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

/*
|--------------------------------------------------------------------------
| Get My Rank
|--------------------------------------------------------------------------
*/

export const getMySevenDayRankController =
  async (req, res) => {
    try {
      const userId = req.user._id;
      const { challengeId } = req.params;

      const result =
        await getUserSevenDayRank(
          userId,
          challengeId
        );

      return res.status(200).json({
        success: true,
        message:
          '7-day challenge rank retrieved successfully',
        data: result,
      });
    } catch (error) {
      console.error(
        'getMySevenDayRankController error:',
        error
      );

      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };