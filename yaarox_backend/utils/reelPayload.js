const normalizeStringArray = (value) => {
  if (Array.isArray(value)) {
    return value.map((item) => String(item).trim()).filter(Boolean);
  }

  if (typeof value === 'string') {
    if (!value.trim()) return [];

    return value
      .split(/[,\s]+/)
      .map((item) => item.trim())
      .filter(Boolean)
      .map((item) => item.replace(/^#/, '').replace(/^@/, ''));
  }

  return [];
};

const normalizeCaptionValue = (value) => {
  if (value === undefined || value === null) return '';

  return String(value)
    .replace(/\r\n/g, '\n')
    .split('\n')
    .map((line) => line.replace(/\s+/g, ' ').trim())
    .filter((line) => line.length > 0)
    .join('\n')
    .trim();
};

const extractMentions = (value) => {
  if (!value) return [];

  const entries = Array.isArray(value) ? value : [value];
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

const extractHashtags = (caption, ...explicitValues) => {
  const tags = [];

  if (typeof caption === 'string') {
    const hashMatches = caption.match(/#([A-Za-z0-9_]+)/g) || [];
    if (hashMatches.length) {
      tags.push(...hashMatches.map((tag) => tag.slice(1).trim().toLowerCase()));
    }
  }

  explicitValues.flat().forEach((entry) => {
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

const normalizeCategory = (value) => {
  if (value === undefined || value === null) return '';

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

  const normalized = String(value).trim();
  if (!normalized) return '';

  const exactMatch = categories.find((option) => option.toLowerCase() === normalized.toLowerCase());
  return exactMatch ?? normalized;
};

const parseFieldValue = (value) => {
  if (value === undefined || value === null) return value;

  if (typeof value === 'string') {
    const trimmed = value.trim();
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

  return value;
};

export const buildReelPayloadData = ({
  userId,
  body = {},
  status = 'published',
  videoUrl,
  thumbnailUrl,
}) => {
  const caption = normalizeCaptionValue(parseFieldValue(body.caption ?? body.title ?? body.description ?? ''));
  const description = normalizeCaptionValue(parseFieldValue(body.description ?? body.caption ?? ''));
  const location = parseFieldValue(body.location ?? '');
  const hashtags = extractHashtags(caption, parseFieldValue(body.hashtags ?? []), parseFieldValue(body.tags ?? []));
  const mentions = extractMentions([caption, parseFieldValue(body.mentions ?? [])]);
  const visibilityValue = parseFieldValue(body.visibility ?? body.audience ?? body.privacy ?? 'Public');
  const category = normalizeCategory(parseFieldValue(body.category ?? body.categoryName ?? ''));
  const allowComments = parseFieldValue(body.allowComments ?? true);
  const allowLikes = parseFieldValue(body.allowLikes ?? true);
  const allowShare = parseFieldValue(body.allowShare ?? true);
  const allowRemix = parseFieldValue(body.allowRemix ?? true);
  const hideLikes = parseFieldValue(body.hideLikes ?? false);
  const allowDownload = parseFieldValue(body.allowDownload ?? true);
  const allowDuet = parseFieldValue(body.allowDuet ?? true);
  const uploadHD = parseFieldValue(body.uploadHD ?? true);
  const muteOriginalAudio = parseFieldValue(body.muteOriginalAudio ?? false);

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
    visibility: String(visibilityValue || 'Public'),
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
