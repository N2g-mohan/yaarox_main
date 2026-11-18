import {
  finalizeSevenDayChallenge,
} from '../services/sevenDayCompletionService.js';

export const finalizeSevenDayChallengeController =
  async (req, res) => {
    try {
      const userId = req.user._id;

      const { challengeId } =
        req.params;

      const result =
        await finalizeSevenDayChallenge(
          userId,
          challengeId
        );

      if (
        result.eligibleForCompletion ===
        false
      ) {
        return res.status(400).json({
          success: false,

          message:
            result.message,

          data: {
            completedDays:
              result.completedDays,

            totalDays:
              result.totalDays,

            eligibleForCompletion:
              false,

            reward:
              result.reward,
          },
        });
      }

      return res.status(200).json({
        success: true,

        message:
          result.message,

        data: {
          challenge: {
            userChallengeId:
              result.userChallenge._id,

            status:
              result.userChallenge.status,

            completedAt:
              result.userChallenge
                .completedAt,

            completedTaskCount:
              result.userChallenge
                .completedTaskCount,

            totalTaskCount:
              result.userChallenge
                .totalTaskCount,
          },

          completion: {
            completedDays:
              result.completedDays,

            totalDays:
              result.totalDays,

            eligibleForCompletion:
              result.eligibleForCompletion,
          },

          reward:
            result.reward,
        },
      });
    } catch (error) {
      console.error(
        'finalizeSevenDayChallengeController error:',
        error
      );

      return res.status(400).json({
        success: false,

        message:
          error.message,

        error:
          error.message,
      });
    }
  };