import User from '../models/User.js';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';

const DEFAULT_FULL_NAME = 'Yaarox Member';

/*
|--------------------------------------------------------------------------
| PERSONALIZED MISSION RULES
|--------------------------------------------------------------------------
|
| These rules decide WHAT mission should be shown to a user.
|
| They do NOT verify completion.
| Completion is handled by challengeVerificationService.js.
|
| Current rules:
|
| 1. Missing full name
| 2. Missing bio
| 3. Missing profile picture
| 4. No post
| 5. No reel
|
| SHARE_CONTENT is intentionally NOT included.
|--------------------------------------------------------------------------
*/

const PERSONALIZED_RULES = Object.freeze([
  {
    type: 'PROFILE_NAME',
    priority: 10,

    title: 'Complete your profile name',

    description:
      'Add your real name to complete your Yaarox profile.',

    reason: 'missing_profile_name',
  },

  {
    type: 'PROFILE_BIO',
    priority: 20,

    title: 'Add your bio',

    description:
      'Tell the Yaarox community a little about yourself.',

    reason: 'missing_profile_bio',
  },

  {
    type: 'PROFILE_PHOTO',
    priority: 30,

    title: 'Add a profile picture',

    description:
      'Add a profile picture to make your profile more complete.',

    reason: 'missing_profile_photo',
  },

  {
    type: 'CREATE_POST',
    priority: 40,

    title: 'Create your first post',

    description:
      'Share your first post with the Yaarox community.',

    reason: 'no_post',
  },

  {
    type: 'CREATE_REEL',
    priority: 50,

    title: 'Create your first reel',

    description:
      'Create and publish your first reel on Yaarox.',

    reason: 'no_reel',
  },
]);

/*
|--------------------------------------------------------------------------
| HELPERS
|--------------------------------------------------------------------------
*/

const normalizeText = (value) => {
  if (typeof value !== 'string') {
    return '';
  }

  return value.trim();
};

const isMissingFullName = (user) => {
  const fullName = normalizeText(user.fullName);

  return (
    fullName.length === 0 ||
    fullName === DEFAULT_FULL_NAME
  );
};

const isMissingBio = (user) => {
  return normalizeText(user.bio).length === 0;
};

const isMissingProfilePhoto = (user) => {
  return normalizeText(user.profilePicture).length === 0;
};

/*
|--------------------------------------------------------------------------
| USER STATE
|--------------------------------------------------------------------------
*/

/**
 * Loads only the User fields required for personalized rules.
 */
const getUserState = async (userId, session = null) => {
  if (!userId) {
    throw new Error('User ID is required');
  }

  let query = User.findById(userId).select(
    '_id fullName bio profilePicture'
  );

  if (session) {
    query = query.session(session);
  }

  const user = await query.lean();

  if (!user) {
    throw new Error('User not found');
  }

  return user;
};

/*
|--------------------------------------------------------------------------
| CONTENT STATE
|--------------------------------------------------------------------------
*/

/**
 * Count actual non-deleted posts created by the user.
 *
 * We intentionally query Post instead of trusting a User.posts
 * counter because challenge personalization must be based on
 * authoritative content state.
 */
const getPostCount = async (userId, session = null) => {
  let query = Post.countDocuments({
    userId,
    isDeleted: { $ne: true },
  });

  if (session) {
    query = query.session(session);
  }

  return query;
};

/**
 * Count actual published reels created by the user.
 */
const getReelCount = async (userId, session = null) => {
  let query = Reel.countDocuments({
    userId,
    status: 'published',
  });

  if (session) {
    query = query.session(session);
  }

  return query;
};

/*
|--------------------------------------------------------------------------
| PERSONALIZED STATE EVALUATION
|--------------------------------------------------------------------------
*/

/**
 * Evaluate the current state of the user.
 *
 * Returns only the state needed by the rule engine.
 */
export const getPersonalizedUserState = async (
  userId,
  { session = null } = {}
) => {
  const user = await getUserState(userId, session);

  const [postCount, reelCount] = await Promise.all([
    getPostCount(userId, session),
    getReelCount(userId, session),
  ]);

  return {
    userId: user._id,

    profile: {
      hasFullName: !isMissingFullName(user),
      hasBio: !isMissingBio(user),
      hasProfilePhoto: !isMissingProfilePhoto(user),
    },

    content: {
      postCount,
      reelCount,
      hasPost: postCount > 0,
      hasReel: reelCount > 0,
    },
  };
};

/*
|--------------------------------------------------------------------------
| RULE EVALUATION
|--------------------------------------------------------------------------
*/

/**
 * Returns every personalized mission applicable to the
 * user's current state.
 */
export const getApplicablePersonalizedMissions = async (
  userId,
  { session = null } = {}
) => {
  const state = await getPersonalizedUserState(userId, {
    session,
  });

  const missions = [];

  if (!state.profile.hasFullName) {
    missions.push({
      ...PERSONALIZED_RULES.find(
        (rule) => rule.type === 'PROFILE_NAME'
      ),
    });
  }

  if (!state.profile.hasBio) {
    missions.push({
      ...PERSONALIZED_RULES.find(
        (rule) => rule.type === 'PROFILE_BIO'
      ),
    });
  }

  if (!state.profile.hasProfilePhoto) {
    missions.push({
      ...PERSONALIZED_RULES.find(
        (rule) => rule.type === 'PROFILE_PHOTO'
      ),
    });
  }

  if (!state.content.hasPost) {
    missions.push({
      ...PERSONALIZED_RULES.find(
        (rule) => rule.type === 'CREATE_POST'
      ),
    });
  }

  if (!state.content.hasReel) {
    missions.push({
      ...PERSONALIZED_RULES.find(
        (rule) => rule.type === 'CREATE_REEL'
      ),
    });
  }

  return missions.sort(
    (a, b) => a.priority - b.priority
  );
};

/*
|--------------------------------------------------------------------------
| PRIMARY PERSONALIZED MISSION
|--------------------------------------------------------------------------
*/

/**
 * Returns the highest-priority mission.
 *
 * Example:
 *
 * User has no name, no bio, no post and no reel.
 *
 * Primary mission:
 * PROFILE_NAME
 */
export const getPrimaryPersonalizedMission = async (
  userId,
  { session = null } = {}
) => {
  const missions =
    await getApplicablePersonalizedMissions(userId, {
      session,
    });

  return missions[0] || null;
};

/*
|--------------------------------------------------------------------------
| PERSONALIZED MISSION SUMMARY
|--------------------------------------------------------------------------
*/

/**
 * Returns a safe API-friendly representation.
 */
export const getPersonalizedMissionSummary = async (
  userId,
  { session = null } = {}
) => {
  const state = await getPersonalizedUserState(userId, {
    session,
  });

  const missions =
    await getApplicablePersonalizedMissions(userId, {
      session,
    });

  return {
    userId: state.userId,

    hasMission: missions.length > 0,

    primaryMission: missions[0] || null,

    missions,

    state,
  };
};

/*
|--------------------------------------------------------------------------
| RULE CONFIG
|--------------------------------------------------------------------------
*/

/**
 * Exposes rule metadata for tests/admin diagnostics.
 *
 * No executable functions are returned.
 */
export const getPersonalizedRuleConfig = () => {
  return PERSONALIZED_RULES.map((rule) => ({
    type: rule.type,
    priority: rule.priority,
    title: rule.title,
    description: rule.description,
    reason: rule.reason,
  }));
};

export default {
  getPersonalizedUserState,
  getApplicablePersonalizedMissions,
  getPrimaryPersonalizedMission,
  getPersonalizedMissionSummary,
  getPersonalizedRuleConfig,
};