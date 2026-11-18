import {
  completeLearning,
  performDailyCheckin,
  updateUserStreak,
  createBattle,
  joinBattle,
  completeBattle,
  createTeam,
  joinTeam,
  addTeamContribution,
} from '../services/advancedChallengeService.js';

/*
|--------------------------------------------------------------------------
| Learning
|--------------------------------------------------------------------------
*/

export const completeLearningController =
  async (req, res) => {
    try {
      const {
        learningId,
      } = req.body;

      if (!learningId) {
        return res.status(400).json({
          success: false,
          message:
            'learningId is required',
        });
      }

      const progress =
        await completeLearning(
          req.user._id,
          learningId
        );

      return res.status(200).json({
        success: true,
        message:
          'Learning completed successfully',
        data: {
          progress,
        },
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

/*
|--------------------------------------------------------------------------
| Daily Check-in
|--------------------------------------------------------------------------
*/

export const dailyCheckin =
  async (req, res) => {
    try {
      const result =
        await performDailyCheckin(
          req.user._id
        );

      /*
       * Streak is updated only for a
       * newly-created check-in.
       */
      let streak = null;

      if (!result.alreadyCheckedIn) {
        streak =
          await updateUserStreak(
            req.user._id
          );
      }

      return res.status(
        result.alreadyCheckedIn
          ? 200
          : 201
      ).json({
        success: true,
        message:
          result.alreadyCheckedIn
            ? 'Already checked in today'
            : 'Daily check-in completed',
        data: {
          checkin:
            result.checkin,
          alreadyCheckedIn:
            result.alreadyCheckedIn,
          streak,
        },
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

/*
|--------------------------------------------------------------------------
| Streak
|--------------------------------------------------------------------------
*/

export const getStreak =
  async (req, res) => {
    try {
      const streak =
        await updateUserStreak(
          req.user._id
        );

      return res.status(200).json({
        success: true,
        message:
          'Streak retrieved successfully',
        data: {
          streak,
        },
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

/*
|--------------------------------------------------------------------------
| Battle
|--------------------------------------------------------------------------
*/

export const createBattleController =
  async (req, res) => {
    try {
      const {
        opponentId,
      } = req.body;

      if (!opponentId) {
        return res.status(400).json({
          success: false,
          message:
            'opponentId is required',
        });
      }

      const battle =
        await createBattle(
          req.user._id,
          opponentId
        );

      return res.status(201).json({
        success: true,
        message:
          'Battle created successfully',
        data: {
          battle,
        },
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

export const joinBattleController =
  async (req, res) => {
    try {
      const {
        battleId,
      } = req.body;

      if (!battleId) {
        return res.status(400).json({
          success: false,
          message:
            'battleId is required',
        });
      }

      const result =
        await joinBattle(
          req.user._id,
          battleId
        );

      return res.status(200).json({
        success: true,
        message:
          result.alreadyJoined
            ? 'Already joined battle'
            : 'Battle joined successfully',
        data: result,
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

export const completeBattleController =
  async (req, res) => {
    try {
      const {
        battleId,
        winnerId,
        challengerScore,
        opponentScore,
      } = req.body;

      if (
        !battleId ||
        !winnerId
      ) {
        return res.status(400).json({
          success: false,
          message:
            'battleId and winnerId are required',
        });
      }

      const battle =
        await completeBattle(
          battleId,
          winnerId,
          challengerScore,
          opponentScore
        );

      return res.status(200).json({
        success: true,
        message:
          'Battle completed successfully',
        data: {
          battle,
        },
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

/*
|--------------------------------------------------------------------------
| Team
|--------------------------------------------------------------------------
*/

export const createTeamController =
  async (req, res) => {
    try {
      const {
        name,
        maxMembers,
      } = req.body;

      const team =
        await createTeam(
          req.user._id,
          name,
          maxMembers
        );

      return res.status(201).json({
        success: true,
        message:
          'Team created successfully',
        data: {
          team,
        },
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

export const joinTeamController =
  async (req, res) => {
    try {
      const {
        teamId,
      } = req.body;

      if (!teamId) {
        return res.status(400).json({
          success: false,
          message:
            'teamId is required',
        });
      }

      const result =
        await joinTeam(
          req.user._id,
          teamId
        );

      return res.status(200).json({
        success: true,
        message:
          result.alreadyJoined
            ? 'Already joined team'
            : 'Team joined successfully',
        data: result,
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };

export const teamContributionController =
  async (req, res) => {
    try {
      const {
        teamId,
        contributionType,
        referenceId,
        value,
      } = req.body;

      if (
        !teamId ||
        !contributionType
      ) {
        return res.status(400).json({
          success: false,
          message:
            'teamId and contributionType are required',
        });
      }

      const contribution =
        await addTeamContribution(
          req.user._id,
          teamId,
          contributionType,
          referenceId,
          value
        );

      return res.status(201).json({
        success: true,
        message:
          'Team contribution recorded successfully',
        data: {
          contribution,
        },
      });
    } catch (error) {
      return res.status(400).json({
        success: false,
        message: error.message,
        error: error.message,
      });
    }
  };