const normalizeCount = (initialValue) => {
  const number = Number(initialValue || 0);
  return Number.isFinite(number) ? number : 0;
};

export const buildUserContentCountUpdate = ({ postsDelta = 0, reelsDelta = 0 } = {}) => {
  const update = {};

  if (postsDelta !== 0) {
    update.$inc = update.$inc || {};
    update.$inc.posts = postsDelta;
  }

  if (reelsDelta !== 0) {
    update.$inc = update.$inc || {};
    update.$inc.reels = reelsDelta;
  }

  return update;
};

export const applyUserContentCountDelta = (user, { postsDelta = 0, reelsDelta = 0 } = {}) => {
  const nextUser = { ...user };
  nextUser.posts = Math.max(0, normalizeCount(nextUser.posts) + normalizeCount(postsDelta));
  nextUser.reels = Math.max(0, normalizeCount(nextUser.reels) + normalizeCount(reelsDelta));
  return nextUser;
};
