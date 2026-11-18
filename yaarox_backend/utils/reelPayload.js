const normalizeStringArray = (initialValue) => {
  if (Array.isArray(initialValue)) {
    return initialValue.map((item) => String(item).trim()).filter(Boolean);
  }

  if (typeof initialValue === 'string') {
    if (!initialValue.trim()) return [];

    return initialValue
      .split(/[,\s]+/)
      .map((item) => item.trim())
      .filter(Boolean)
      .map((item) => item.replace(/^#/, '').replace(/^@/, ''));
  }

  return [];
};

export const MAX_CAPTION_LENGTH = 200;

const normalizeCaptioninitialValue = (initialValue) => {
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

const parseFieldinitialValue = (initialValue) => {
  if (initialValue === undefined || initialValue === null) return initialValue;

  if (typeof initialValue === 'string') {
    const trimmed = initialValue.trim();
    if (!trimmed) return '';

    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) || (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        return JSON.parse(trimmed);
      } catch {
        return trimmed;
      }
    }

    if (trimmed === 'true') return true;
    if (trimmed === 'false') return false;
    if (!Number.isNaN(Number(trimmed)) && trimmed !== '') {
      return Number(trimmed);
    }

    if (trimmed.includes(',')) {
      return trimmed.split(',').map((item) => item.trim()).filter(Boolean);
    }

    return trimmed;
  }

  return initialValue;
};

export const buildReelPayloadData = ({
  userId,
  body = {},
  status = 'published',
  videoUrl,
  thumbnailUrl,
}) => {
  const caption = normalizeCaptioninitialValue(parseFieldinitialValue(body.caption ?? body.title ?? body.description ?? ''));
  const description = normalizeCaptioninitialValue(parseFieldinitialValue(body.description ?? body.caption ?? ''));
  if (caption.length > MAX_CAPTION_LENGTH || description.length > MAX_CAPTION_LENGTH) {
    throw new Error(`Caption cannot exceed ${MAX_CAPTION_LENGTH} characters`);
  }
  const location = parseFieldinitialValue(body.location ?? '');
  const hashtags = extractHashtags(caption, parseFieldinitialValue(body.hashtags ?? []), parseFieldinitialValue(body.tags ?? []));
  const mentions = extractMentions([caption, parseFieldinitialValue(body.mentions ?? [])]);
  const visibilityinitialValue = parseFieldinitialValue(body.visibility ?? body.audience ?? body.privacy ?? 'Public');
  const category = normalizeCategory(parseFieldinitialValue(body.category ?? body.categoryName ?? ''));
  const allowComments = parseFieldinitialValue(body.allowComments ?? true);
  const allowLikes = parseFieldinitialValue(body.allowLikes ?? true);
  const allowShare = parseFieldinitialValue(body.allowShare ?? true);
  const allowRemix = parseFieldinitialValue(body.allowRemix ?? true);
  const hideLikes = parseFieldinitialValue(body.hideLikes ?? false);
  const allowDownload = parseFieldinitialValue(body.allowDownload ?? true);
  const allowDuet = parseFieldinitialValue(body.allowDuet ?? true);
  const uploadHD = parseFieldinitialValue(body.uploadHD ?? true);
  const muteOriginalAudio = parseFieldinitialValue(body.muteOriginalAudio ?? false);

  return {
    userId,
    videoUrl,
    thumbnailUrl,
    caption: String(caption || description || ''),
    description: String(description || caption || ''),
    hashtags,
    mentions,
    category,
    location: String(location || ''),
    visibility: String(visibilityinitialValue || 'Public'),
    allowComments: Boolean(allowComments),
    allowLikes: Boolean(allowLikes),
    allowShare: Boolean(allowShare),
    allowRemix: Boolean(allowRemix),
    status,
    hideLikes: Boolean(hideLikes),
    allowDownload: Boolean(allowDownload),
    allowDuet: Boolean(allowDuet),
    uploadHD: Boolean(uploadHD),
    muteOriginalAudio: Boolean(muteOriginalAudio),
  };
};

export default buildReelPayloadData;
