const normalizeCount = (initialValue) => {
  const number = Number(initialValue || 0);
  return Number.isFinite(number) ? number : 0;
};

export const applySaveCountDelta = (content, delta = 0) => ({
  ...content,
  saveCount: Math.max(0, normalizeCount(content?.saveCount) + normalizeCount(delta)),
});

export const applyShareCountDelta = (content, delta = 0) => ({
  ...content,
  shareCount: normalizeCount(content?.shareCount) + normalizeCount(delta),
});

export const applyCommentCountDelta = (content, delta = 0) => ({
  ...content,
  commentsCount: normalizeCount(content?.commentsCount) + normalizeCount(delta),
});
