const normalizePrivacy = (privacy) => {
  if (!privacy) return 'public';

  const normalized = privacy.toString().trim().toLowerCase();
  if (normalized.includes('private')) return 'private';
  if (
    normalized.includes('follower') ||
    normalized.includes('follow') ||
    normalized.includes('friend') ||
    normalized.includes('close')
  ) {
    return 'followers';
  }
  return 'public';
};

export const MAX_CAPTION_LENGTH = 200;

const normalizeCaption = (initialValue) => {
  if (initialValue === undefined || initialValue === null) return '';

  return String(initialValue)
    .replace(/\r\n/g, '\n')
    .split('\n')
    .map((line) => line.replace(/\s+/g, ' ').trim())
    .filter((line) => line.length > 0)
    .join('\n')
    .trim();
};

const extractMentions = (initialValue) => {
  if (!initialValue) return [];

  const entries = Array.isArray(initialValue) ? initialValue : [initialValue];
  const mentions = [];

  entries.forEach((entry) => {
    if (typeof entry !== 'string') {
      return;
    }

    const matches = entry.match(/@([\w.]+)/g) || [];
    mentions.push(...matches.map((mention) => mention.slice(1).trim()));
  });

  return [...new Set(mentions.filter(Boolean))];
};

const extractHashtags = (caption, ...explicitinitialValues) => {
  const tags = [];

  if (typeof caption === 'string') {
    const hashMatches = caption.match(/#([A-Za-z0-9_]+)/g) || [];
    if (hashMatches.length) {
      tags.push(...hashMatches.map((tag) => tag.slice(1).trim().toLowerCase()));
    }
  }

  explicitinitialValues.flat().forEach((entry) => {
    if (Array.isArray(entry)) {
      entry.forEach((item) => {
        if (typeof item === 'string' && item.trim()) {
          tags.push(...item
            .split(/[\s,]+/)
            .map((tag) => tag.trim().toLowerCase())
            .filter(Boolean)
            .map((tag) => tag.replace(/^#/, '')));
        }
      });
      return;
    }

    if (typeof entry !== 'string') {
      return;
    }

    const normalized = entry.trim();
    if (!normalized) return;

    tags.push(...normalized
      .split(/[\s,]+/)
      .map((tag) => tag.trim().toLowerCase())
      .filter(Boolean)
      .map((tag) => tag.replace(/^#/, '')));
  });

  return [...new Set(tags.filter(Boolean))];
};

const normalizeBoolean = (initialValue, fallback = true) => {
  if (typeof initialValue === 'boolean') return initialValue;
  if (typeof initialValue === 'number') return initialValue !== 0;

  if (typeof initialValue === 'string') {
    const normalized = initialValue.trim().toLowerCase();
    if (['true', '1', 'yes', 'on'].includes(normalized)) return true;
    if (['false', '0', 'no', 'off'].includes(normalized)) return false;
  }

  return fallback;
};

const normalizeCategory = (initialValue) => {
  if (initialValue === undefined || initialValue === null) return '';

  const categories = [
    'Lifestyle',
    'Music',
    'Comedy',
    'Gaming',
    'Technology',
    'Education',
    'Fitness',
    'Food',
    'Travel',
    'Art & Design',
    'Business',
    'Fashion',
    'Pets',
    'Sports',
    'Entertainment',
  ];

  const normalized = String(initialValue).trim();
  if (!normalized) return '';

  const exactMatch = categories.find((option) => option.toLowerCase() === normalized.toLowerCase());
  return exactMatch ?? normalized;
};

export const normalizePostInput = (payload = {}, media = []) => {
  const caption = normalizeCaption(payload.caption ?? payload.title ?? payload.description ?? '');
  const hashtags = extractHashtags(caption, payload.hashtags ?? payload.tags ?? '');
  const mentions = extractMentions([caption, payload.mentions ?? '']);

  const locationName = payload.location?.name ?? payload.location ?? '';

  const location = {
    name: locationName?.toString() ?? '',
    latitude: payload.location?.latitude ?? null,
    longitude: payload.location?.longitude ?? null,
  };

  return {
    caption,
    hashtags,
    mentions,
    category: normalizeCategory(payload.category ?? payload.categoryName ?? ''),
    media: media.map((item, index) => ({
      url: item.url ?? '',
      publicId: item.publicId ?? '',
      size: item.size ?? 0,
      width: item.width ?? 0,
      height: item.height ?? 0,
      format: item.format ?? '',
      order: index,
      alt: item.alt ?? '',
    })),
    location,
    visibility: normalizePrivacy(payload.privacy ?? payload.visibility),
    allowComments: normalizeBoolean(payload.allowComments, true),
    allowLikes: normalizeBoolean(payload.allowLikes, true),
    allowShare: normalizeBoolean(payload.allowShare, true),
  };
};
