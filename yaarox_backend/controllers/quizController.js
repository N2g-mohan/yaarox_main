import mongoose from 'mongoose';

import {
  startQuiz,
  submitQuiz,
} from '../services/quizService.js';

import { sendSuccess, sendError } from '../utils/response.js';

const getUserId = (req) => {
  return req.user?._id || req.user?.id;
};

const isValidObjectId = (id) => {
  return mongoose.Types.ObjectId.isValid(id);
};

/*
|--------------------------------------------------------------------------
| START QUIZ
|--------------------------------------------------------------------------
*/

export const startChallengeQuiz = async (req, res) => {
  try {
    const userId = getUserId(req);
    const { challengeId } = req.params;
    const { taskId } = req.body;

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    if (!isValidObjectId(challengeId)) {
      return sendError(
        res,
        'Invalid challenge ID',
        400
      );
    }

    if (!taskId) {
      return sendError(
        res,
        'Task ID is required',
        400
      );
    }

    if (!isValidObjectId(taskId)) {
      return sendError(
        res,
        'Invalid task ID',
        400
      );
    }

    const result = await startQuiz({
      userId,
      challengeId,
      taskId,
    });

    return sendSuccess(
      res,
      result.resumed
        ? 'Quiz attempt resumed successfully'
        : 'Quiz started successfully',
      {
        attempt: {
          attemptId: result.attempt._id,
          challengeId:
            result.attempt.challengeId,
          taskId:
            result.attempt.taskId,
          totalQuestions:
            result.attempt.totalQuestions,
          status:
            result.attempt.status,
          startedAt:
            result.attempt.startedAt,
        },

        questions: result.questions,
      }
    );
  } catch (error) {
    console.error(
      'startChallengeQuiz error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to start quiz',
      400
    );
  }
};

/*
|--------------------------------------------------------------------------
| SUBMIT QUIZ
|--------------------------------------------------------------------------
*/

export const submitChallengeQuiz = async (
  req,
  res
) => {
  try {
    const userId = getUserId(req);
    const { challengeId } = req.params;
    const { taskId, answers } = req.body;

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    if (!isValidObjectId(challengeId)) {
      return sendError(
        res,
        'Invalid challenge ID',
        400
      );
    }

    if (!taskId) {
      return sendError(
        res,
        'Task ID is required',
        400
      );
    }

    if (!isValidObjectId(taskId)) {
      return sendError(
        res,
        'Invalid task ID',
        400
      );
    }

    if (!Array.isArray(answers)) {
      return sendError(
        res,
        'Answers must be an array',
        400
      );
    }

    const result = await submitQuiz({
      userId,
      challengeId,
      taskId,
      answers,
    });

    return sendSuccess(
      res,
      'Quiz submitted successfully',
      {
        attempt: {
          attemptId:
            result.attempt._id,
          challengeId:
            result.attempt.challengeId,
          taskId:
            result.attempt.taskId,
          totalQuestions:
            result.totalQuestions,
          answeredQuestions:
            result.attempt
              .answeredQuestions,
          correctAnswers:
            result.correctAnswers,
          score:
            result.score,
          status:
            result.attempt.status,
          startedAt:
            result.attempt.startedAt,
          completedAt:
            result.attempt.completedAt,
        },
      }
    );
  } catch (error) {
    console.error(
      'submitChallengeQuiz error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to submit quiz',
      400
    );
  }
};