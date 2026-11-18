import 'dotenv/config';
import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';

const MONGO_URI = process.env.MONGODB_URI;

if (!MONGO_URI) {
  console.error(
    '❌ MONGODB_URI is not defined in .env'
  );
  process.exit(1);
}

/*
|--------------------------------------------------------------------------
| Seed Data
|--------------------------------------------------------------------------
*/

const challenges = [
  {
    title: 'Profile Starter',
    category: 'reels_video',
    description:
      'Complete the basics of your Yaarox profile and unlock your creator journey.',
    difficulty: 'easy',
    type: 'fixed',
    status: 'published',

    duration: 7,
    durationUnit: 'days',

    totalRoxReward: 200,
    totalXpReward: 100,

    image: '',
    isFeatured: true,

    tasks: [
      {
        type: 'PROFILE_NAME',
        title: 'Complete Your Full Name',
        description:
          'Add your real display name to complete this task.',
        target: 1,
        unit: 'profile',
        verificationRule:
          'USER_FULL_NAME_IS_NOT_DEFAULT',
        roxReward: 50,
        xpReward: 25,
        isRequired: true,
        order: 1,
      },

      {
        type: 'PROFILE_BIO',
        title: 'Add Your Bio',
        description:
          'Tell the Yaarox community something about yourself.',
        target: 1,
        unit: 'profile',
        verificationRule:
          'USER_BIO_IS_NOT_EMPTY',
        roxReward: 75,
        xpReward: 35,
        isRequired: true,
        order: 2,
      },

      {
        type: 'PROFILE_PHOTO',
        title: 'Update Profile Picture',
        description:
          'Add a profile picture to make your profile recognizable.',
        target: 1,
        unit: 'profile',
        verificationRule:
          'USER_PROFILE_PICTURE_EXISTS',
        roxReward: 75,
        xpReward: 40,
        isRequired: true,
        order: 3,
      },
    ],
  },

  {
    title: 'First Creator',
    category: 'reels_video',
    description:
      'Take your first steps as a creator on Yaarox.',
    difficulty: 'medium',
    type: 'fixed',
    status: 'published',

    duration: 7,
    durationUnit: 'days',

    totalRoxReward: 500,
    totalXpReward: 250,

    image: '',
    isFeatured: true,

    tasks: [
      {
        type: 'CREATE_POST',
        title: 'Create Your First Post',
        description:
          'Share your first post with the Yaarox community.',
        target: 1,
        unit: 'post',
        verificationRule:
          'USER_CREATED_POST',
        roxReward: 100,
        xpReward: 50,
        isRequired: true,
        order: 1,
      },

      {
        type: 'CREATE_REEL',
        title: 'Create Your First Reel',
        description:
          'Create and publish your first reel.',
        target: 1,
        unit: 'reel',
        verificationRule:
          'USER_CREATED_REEL',
        roxReward: 200,
        xpReward: 100,
        isRequired: true,
        order: 2,
      },

      {
        type: 'LIKE_CONTENT',
        title: 'Give 5 Likes',
        description:
          'Support other creators by liking 5 pieces of content.',
        target: 5,
        unit: 'likes',
        verificationRule:
          'USER_LIKE_COUNT',
        roxReward: 100,
        xpReward: 50,
        isRequired: true,
        order: 3,
      },

      {
        type: 'COMMENT_CONTENT',
        title: 'Write 2 Comments',
        description:
          'Join the conversation by commenting on 2 posts or reels.',
        target: 2,
        unit: 'comments',
        verificationRule:
          'USER_COMMENT_COUNT',
        roxReward: 100,
        xpReward: 50,
        isRequired: true,
        order: 4,
      },
    ],
  },

  {
    title: 'Creator Momentum',
    category: 'reels_video',
    description:
      'Stay active, create consistently and grow your Yaarox presence.',
    difficulty: 'hard',
    type: 'fixed',
    status: 'published',

    duration: 14,
    durationUnit: 'days',

    totalRoxReward: 1000,
    totalXpReward: 500,

    image: '',
    isFeatured: false,

    tasks: [
      {
        type: 'CREATE_REEL',
        title: 'Create 3 Reels',
        description:
          'Create and publish 3 reels during the challenge.',
        target: 3,
        unit: 'reels',
        verificationRule:
          'USER_REEL_COUNT_DURING_CHALLENGE',
        roxReward: 300,
        xpReward: 150,
        isRequired: true,
        order: 1,
      },

      {
        type: 'CREATE_POST',
        title: 'Create 2 Posts',
        description:
          'Share 2 original posts with the community.',
        target: 2,
        unit: 'posts',
        verificationRule:
          'USER_POST_COUNT_DURING_CHALLENGE',
        roxReward: 200,
        xpReward: 100,
        isRequired: true,
        order: 2,
      },

      {
        type: 'LIKE_CONTENT',
        title: 'Get 15 Likes',
        description:
          'Create content that receives at least 15 likes.',
        target: 15,
        unit: 'likes',
        verificationRule:
          'USER_CONTENT_LIKE_COUNT',
        roxReward: 200,
        xpReward: 100,
        isRequired: true,
        order: 3,
      },

      {
        type: 'COMMENT_CONTENT',
        title: 'Get 5 Comments',
        description:
          'Create conversations and receive 5 comments.',
        target: 5,
        unit: 'comments',
        verificationRule:
          'USER_CONTENT_COMMENT_COUNT',
        roxReward: 150,
        xpReward: 75,
        isRequired: true,
        order: 4,
      },

      {
        type: 'GAIN_FOLLOWERS',
        title: 'Gain 5 Followers',
        description:
          'Grow your Yaarox community by gaining 5 followers.',
        target: 5,
        unit: 'followers',
        verificationRule:
          'USER_FOLLOWER_GAIN',
        roxReward: 150,
        xpReward: 75,
        isRequired: true,
        order: 5,
      },
    ],
  },

  {
    title: 'Knowledge Sprint',
    category: 'quiz_knowledge',
    description:
      'Test your knowledge, complete the quiz and earn ROX and XP.',
    difficulty: 'medium',
    type: 'fixed',
    status: 'published',

    duration: 7,
    durationUnit: 'days',

    totalRoxReward: 200,
    totalXpReward: 100,

    image: '',
    isFeatured: true,

    quizQuestions: [
      {
        questionId: 'q1',
        question: 'Which language is primarily used to style web pages?',
        options: [
          'HTML',
          'CSS',
          'Python',
          'MongoDB',
        ],
        correctAnswer: 'CSS',
      },

      {
        questionId: 'q2',
        question: 'Which database is Yaarox using in its backend?',
        options: [
          'MongoDB',
          'MySQL',
          'PostgreSQL',
          'SQLite',
        ],
        correctAnswer: 'MongoDB',
      },

      {
        questionId: 'q3',
        question: 'What does API stand for?',
        options: [
          'Application Programming Interface',
          'Advanced Program Integration',
          'Application Process Internet',
          'Automated Programming Instruction',
        ],
        correctAnswer:
          'Application Programming Interface',
      },

      {
        questionId: 'q4',
        question: 'Which HTTP method is commonly used to create a resource?',
        options: [
          'GET',
          'POST',
          'DELETE',
          'HEAD',
        ],
        correctAnswer: 'POST',
      },

      {
        questionId: 'q5',
        question: 'Which technology is used to build the Yaarox backend?',
        options: [
          'Node.js',
          'Django',
          'Laravel',
          'Spring Boot',
        ],
        correctAnswer: 'Node.js',
      },
    ],

    tasks: [
      {
        type: 'QUIZ_COMPLETE',
        title: 'Complete the Quiz',
        description:
          'Complete all questions in the knowledge quiz.',
        target: 1,
        unit: 'quiz',
        verificationRule:
          'QUIZ_ATTEMPT_COMPLETED',
        roxReward: 100,
        xpReward: 50,
        isRequired: true,
        order: 1,
      },

      {
        type: 'QUIZ_SCORE',
        title: 'Score 70% or Higher',
        description:
          'Complete the quiz with a score of at least 70%.',
        target: 70,
        unit: 'percent',
        verificationRule:
          'QUIZ_SCORE_TARGET',
        roxReward: 100,
        xpReward: 50,
        isRequired: true,
        order: 2,
      },
    ],
  },

  /*
  |--------------------------------------------------------------------------
  | Personalized Mission
  |--------------------------------------------------------------------------
  |
  | This is a candidate-task template.
  |
  | personalizedMissionService decides which of these tasks actually
  | apply to the authenticated user based on current DB state.
  |
  | IMPORTANT:
  | - These tasks are NOT all shown to every user.
  | - No client-provided progress is trusted.
  | - Existing challengeVerificationService remains authoritative.
  |
  */

  {
    title: 'Personalized Mission',
    category: 'reels_video',
    description:
      'A personalized mission generated from your current Yaarox profile and content state.',
    difficulty: 'easy',
    type: 'personalized',
    status: 'published',

    duration: 1,
    durationUnit: 'days',

    totalRoxReward: 120,
    totalXpReward: 60,

    image: '',
    isFeatured: false,

    tasks: [
      {
        type: 'PROFILE_NAME',
        title: 'Complete Your Profile Name',
        description:
          'Add your real name to complete your Yaarox profile.',
        target: 1,
        unit: 'profile',
        verificationRule:
          'USER_FULL_NAME_IS_NOT_DEFAULT',
        roxReward: 20,
        xpReward: 10,
        isRequired: true,
        order: 1,
      },

      {
        type: 'PROFILE_BIO',
        title: 'Add Your Bio',
        description:
          'Tell the Yaarox community a little about yourself.',
        target: 1,
        unit: 'profile',
        verificationRule:
          'USER_BIO_IS_NOT_EMPTY',
        roxReward: 20,
        xpReward: 10,
        isRequired: true,
        order: 2,
      },

      {
        type: 'PROFILE_PHOTO',
        title: 'Add a Profile Picture',
        description:
          'Add a profile picture to make your profile more complete.',
        target: 1,
        unit: 'profile',
        verificationRule:
          'USER_PROFILE_PICTURE_EXISTS',
        roxReward: 20,
        xpReward: 10,
        isRequired: true,
        order: 3,
      },

      {
        type: 'CREATE_POST',
        title: 'Create Your First Post',
        description:
          'Share your first post with the Yaarox community.',
        target: 1,
        unit: 'post',
        verificationRule:
          'USER_CREATED_POST',
        roxReward: 30,
        xpReward: 15,
        isRequired: true,
        order: 4,
      },

      {
        type: 'CREATE_REEL',
        title: 'Create Your First Reel',
        description:
          'Create and publish your first reel on Yaarox.',
        target: 1,
        unit: 'reel',
        verificationRule:
          'USER_CREATED_REEL',
        roxReward: 30,
        xpReward: 15,
        isRequired: true,
        order: 5,
      },
    ],
  },
];

/*
|--------------------------------------------------------------------------
| Seed Function
|--------------------------------------------------------------------------
*/

const seedChallenges = async () => {
  try {
    console.log('\n🔥 Yaarox Challenge Seed Started...\n');

    await mongoose.connect(MONGO_URI);

    console.log('✅ MongoDB connected');

    for (const challengeData of challenges) {
      /*
      |--------------------------------------------------------------------------
      | Check duplicate challenge
      |--------------------------------------------------------------------------
      */

      let challenge =
        await ChallengeTemplate.findOne({
          title: challengeData.title,
          category: challengeData.category,
        });

      /*
      |--------------------------------------------------------------------------
      | Create challenge
      |--------------------------------------------------------------------------
      */

      if (!challenge) {
        challenge =
          await ChallengeTemplate.create({
            title: challengeData.title,
            category: challengeData.category,
            description:
              challengeData.description,

            difficulty:
              challengeData.difficulty,

            type:
              challengeData.type,

            status:
              challengeData.status,

            duration:
              challengeData.duration,

            durationUnit:
              challengeData.durationUnit,

            startAt: null,
            endAt: null,

            totalRoxReward:
              challengeData.totalRoxReward,

            totalXpReward:
              challengeData.totalXpReward,

            quizQuestions:
              challengeData.quizQuestions || [],

            image:
              challengeData.image,

            isFeatured:
              challengeData.isFeatured,
          });

        console.log(
          `✅ Challenge created: ${challenge.title}`
        );
      } else {
        console.log(
          `ℹ️ Challenge already exists: ${challenge.title}`
        );
      }

      /*
      |--------------------------------------------------------------------------
      | Create Tasks
      |--------------------------------------------------------------------------
      */

      for (const taskData of challengeData.tasks) {
        const existingTask =
          await ChallengeTask.findOne({
            challengeId: challenge._id,
            type: taskData.type,
            order: taskData.order,
          });

        if (existingTask) {
          console.log(
            `   ↳ Task exists: ${existingTask.title}`
          );

          continue;
        }

        const task =
          await ChallengeTask.create({
            challengeId:
              challenge._id,

            type:
              taskData.type,

            title:
              taskData.title,

            description:
              taskData.description,

            target:
              taskData.target,

            unit:
              taskData.unit,

            verificationRule:
              taskData.verificationRule,

            roxReward:
              taskData.roxReward,

            xpReward:
              taskData.xpReward,

            isRequired:
              taskData.isRequired,

            order:
              taskData.order,

            isActive: true,
          });

        console.log(
          `   ↳ ✅ Task created: ${task.title}`
        );
      }

      /*
      |--------------------------------------------------------------------------
      | Print IDs
      |--------------------------------------------------------------------------
      */

      const tasks =
        await ChallengeTask.find({
          challengeId: challenge._id,
        })
          .sort({ order: 1 })
          .select(
            '_id type title target roxReward xpReward'
          )
          .lean();

      console.log(
        `\n   🆔 Challenge ID: ${challenge._id}`
      );

      for (const task of tasks) {
        console.log(
          `      ${task.type} → ${task._id}`
        );
      }

      console.log('\n----------------------------------------\n');
    }

    console.log(
      '🎉 Challenge seed completed successfully!\n'
    );

    await mongoose.disconnect();

    process.exit(0);
  } catch (error) {
    console.error(
      '\n❌ Challenge seed failed:\n',
      error
    );

    await mongoose.disconnect();

    process.exit(1);
  }
};

seedChallenges();