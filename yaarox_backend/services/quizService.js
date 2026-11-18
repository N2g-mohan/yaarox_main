import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';
import UserChallenge from '../models/UserChallenge.js';
import QuizAttempt from '../models/QuizAttempt.js';

const sanitizeQuestions = (questions = []) => {
  return questions.map((question) => ({
    questionId: question.questionId,
    question: question.question,
    options: question.options,
  }));
};

const getValidChallengeContext = async ({
  userId,
  challengeId,
  taskId,
}) => {
  if (!userId) {
    throw new Error('User ID is required');
  }

  if (!mongoose.Types.ObjectId.isValid(challengeId)) {
    throw new Error('Invalid challenge ID');
  }

  if (!mongoose.Types.ObjectId.isValid(taskId)) {
    throw new Error('Invalid task ID');
  }

  const challenge = await ChallengeTemplate.findOne({
    _id: challengeId,
    status: {
      $in: ['published', 'active'],
    },
  }).lean();

  if (!challenge) {
    throw new Error('Challenge not found or not active');
  }

  const userChallenge = await UserChallenge.findOne({
    userId,
    challengeId,
  });

  if (!userChallenge) {
    throw new Error('You have not joined this challenge');
  }

  if (
    userChallenge.status === 'expired' ||
    userChallenge.status === 'abandoned'
  ) {
    throw new Error(
      `Challenge is ${userChallenge.status}`
    );
  }

  if (
    userChallenge.expiresAt &&
    new Date() > userChallenge.expiresAt
  ) {
    throw new Error('Challenge has expired');
  }

  const task = await ChallengeTask.findOne({
    _id: taskId,
    challengeId,
    type: {
      $in: ['QUIZ_COMPLETE', 'QUIZ_SCORE'],
    },
    isActive: true,
  }).lean();

  if (!task) {
    throw new Error(
      'Quiz challenge task not found'
    );
  }

  if (
    !Array.isArray(challenge.quizQuestions) ||
    challenge.quizQuestions.length === 0
  ) {
    throw new Error(
      'This challenge does not contain quiz questions'
    );
  }

  return {
    challenge,
    userChallenge,
    task,
  };
};

export const startQuiz = async ({
  userId,
  challengeId,
  taskId,
}) => {
  const {
    challenge,
    userChallenge,
    task,
  } = await getValidChallengeContext({
    userId,
    challengeId,
    taskId,
  });

    const existingAttempt =
    await QuizAttempt.findOne({
      userId,
      userChallengeId: userChallenge._id,
      challengeId: challenge._id,
      taskId: task._id,
      status: 'started',
    }).sort({
      startedAt: -1,
    });

  if (existingAttempt) {
    return {
      attempt: existingAttempt,
      questions: sanitizeQuestions(
        challenge.quizQuestions
      ),
      resumed: true,
    };
  }

  let attempt;

  try {
    attempt = await QuizAttempt.create({
      userId,
      userChallengeId: userChallenge._id,
      challengeId: challenge._id,
      taskId: task._id,
      totalQuestions:
        challenge.quizQuestions.length,
      answeredQuestions: 0,
      correctAnswers: 0,
      score: 0,
      status: 'started',
    });
  } catch (error) {
    /*
    |--------------------------------------------------------------------------
    | Concurrent start protection
    |--------------------------------------------------------------------------
    |
    | Another request may have created the active attempt between
    | our findOne() and create().
    |
    | The partial unique index guarantees that only one STARTED
    | attempt can exist.
    |
    */
    if (error?.code !== 11000) {
      throw error;
    }

    attempt =
      await QuizAttempt.findOne({
        userId,
        userChallengeId: userChallenge._id,
        challengeId: challenge._id,
        taskId: task._id,
        status: 'started',
      }).sort({
        startedAt: -1,
      });

    if (!attempt) {
      throw new Error(
        'Unable to create or resume quiz attempt'
      );
    }

    return {
      attempt,
      questions: sanitizeQuestions(
        challenge.quizQuestions
      ),
      resumed: true,
    };
  }

  return {
    attempt,
    questions: sanitizeQuestions(
      challenge.quizQuestions
    ),
    resumed: false,
  };
};

export const submitQuiz = async ({
  userId,
  challengeId,
  taskId,
  answers,
}) => {
  const {
    challenge,
    userChallenge,
    task,
  } = await getValidChallengeContext({
    userId,
    challengeId,
    taskId,
  });

  if (!Array.isArray(answers)) {
    throw new Error(
      'Answers must be an array'
    );
  }

  const attempt =
  await QuizAttempt.findOne({
    userId,
    userChallengeId: userChallenge._id,
    challengeId: challenge._id,
    taskId: task._id,
    status: 'started',
  }).sort({
    startedAt: -1,
  });

  if (!attempt) {
    throw new Error(
      'No active quiz attempt found'
    );
  }

  const questions =
    challenge.quizQuestions;

  const questionMap = new Map(
    questions.map((question) => [
      String(question.questionId),
      question,
    ])
  );

  const submittedQuestionIds =
    new Set();

  const evaluatedAnswers = [];

  for (const answer of answers) {
    if (!answer || !answer.questionId) {
      throw new Error(
        'Each answer must contain questionId'
      );
    }

    const questionId =
      String(answer.questionId);

    if (
      submittedQuestionIds.has(questionId)
    ) {
      throw new Error(
        `Duplicate answer for question: ${questionId}`
      );
    }

    submittedQuestionIds.add(
      questionId
    );

    const question =
      questionMap.get(questionId);

    if (!question) {
      throw new Error(
        `Invalid question ID: ${questionId}`
      );
    }

    const selectedAnswer =
      typeof answer.selectedAnswer === 'string'
        ? answer.selectedAnswer.trim()
        : '';

    const isValidOption =
      question.options.includes(
        selectedAnswer
      );

    if (
      selectedAnswer &&
      !isValidOption
    ) {
      throw new Error(
        `Invalid option for question: ${questionId}`
      );
    }

    const isCorrect =
      selectedAnswer.length > 0 &&
      selectedAnswer ===
        question.correctAnswer;

    evaluatedAnswers.push({
      questionId,
      selectedAnswer:
        selectedAnswer || null,
      isCorrect,
    });
  }

  if (
    evaluatedAnswers.length !==
    questions.length
  ) {
    throw new Error(
      'All quiz questions must be answered'
    );
  }

  const correctAnswers =
    evaluatedAnswers.filter(
      (answer) => answer.isCorrect
    ).length;

  const totalQuestions =
    questions.length;

  const score =
    Math.round(
      (correctAnswers /
        totalQuestions) *
        100
    );

  const completedAt = new Date();

  const updatedAttempt =
    await QuizAttempt.findOneAndUpdate(
      {
        _id: attempt._id,
        userId,
        userChallengeId:
          userChallenge._id,
        challengeId:
          challenge._id,
        taskId: task._id,
        status: 'started',
      },
      {
        $set: {
          answers: evaluatedAnswers,
          totalQuestions,
          answeredQuestions:
            evaluatedAnswers.length,
          correctAnswers,
          score,
          status: 'completed',
          completedAt,
        },
      },
      {
        new: true,
        runValidators: true,
      }
    );

  if (!updatedAttempt) {
    throw new Error(
      'Quiz attempt has already been submitted'
    );
  }

  return {
    attempt: updatedAttempt,
    totalQuestions,
    correctAnswers,
    score,
  };
};