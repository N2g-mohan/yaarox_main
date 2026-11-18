import {
  getSevenDayWinner,
} from '../services/sevenDayWinnerService.js';

/*
|--------------------------------------------------------------------------
| Get 7-Day Winner
|--------------------------------------------------------------------------
*/

export const getSevenDayWinnerController =
  async (req, res) => {
    try {
      const { challengeId } =
        req.params;

      const result =
        await getSevenDayWinner(
          challengeId
        );

      return res.status(200).json({
        success: true,
        message:
          result.hasWinner
            ? '7-day challenge winner retrieved successfully'
            : '7-day challenge has no winner yet',
        data: result,
      });
    } catch (error) {
      console.error(
        'getSevenDayWinnerController error:',
        error
      );

      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };