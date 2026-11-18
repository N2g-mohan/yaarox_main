import {
  getCurrentDayProgress,
  completeCurrentDay,
  getSevenDayProgress,
  getSevenDayCompletionStatus,
} from '../services/challengeDailyProgressService.js';

/*
|--------------------------------------------------------------------------
| Get Current Day Progress
|--------------------------------------------------------------------------
*/

export const getCurrentDayProgressController =
  async (req, res) => {
    try {
      const userId = req.user._id;
      const { challengeId } = req.params;

      const result =
        await getCurrentDayProgress(
          userId,
          challengeId
        );

      return res.status(200).json({
        success: true,
        message:
          'Current challenge day retrieved successfully',
        data: result,
      });
    } catch (error) {
      console.error(
        'getCurrentDayProgressController error:',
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
| Complete Current Day
|--------------------------------------------------------------------------
*/

export const completeCurrentDayController =
  async (req, res) => {
    try {
      const userId = req.user._id;
      const { challengeId } = req.params;

      const result =
        await completeCurrentDay(
          userId,
          challengeId
        );

      return res.status(200).json({
        success: true,
        message: result.alreadyCompleted
          ? 'Challenge day already completed'
          : 'Challenge day completed successfully',
        data: result,
      });
    } catch (error) {
      console.error(
        'completeCurrentDayController error:',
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
| Get Seven-Day Challenge Progress
|--------------------------------------------------------------------------
*/

export const getSevenDayProgressController =
  async (req, res) => {
    try {
      const userId = req.user._id;
      const { challengeId } = req.params;

      const result =
        await getSevenDayProgress(
          userId,
          challengeId
        );

      return res.status(200).json({
        success: true,
        message:
          '7-day challenge progress retrieved successfully',
        data: result,
      });
    } catch (error) {
      console.error(
        'getSevenDayProgressController error:',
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
| Get Seven-Day Completion Status
|--------------------------------------------------------------------------
*/

export const getSevenDayCompletionStatusController =
  async (req, res) => {
    try {
      const userId = req.user._id;
      const { challengeId } =
        req.params;

      const result =
        await getSevenDayCompletionStatus(
          userId,
          challengeId
        );

      return res.status(200).json({
        success: true,
        message:
          '7-day challenge completion status retrieved successfully',
        data: result,
      });
    } catch (error) {
      console.error(
        'getSevenDayCompletionStatusController error:',
        error
      );

      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };