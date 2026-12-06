const parsePositiveInteger = (name, fallback) => {
  const rawValue = process.env[name];
  const value = rawValue === undefined || rawValue === '' ? fallback : Number(rawValue);

  if (!Number.isInteger(value) || value <= 0) {
    throw new Error(`${name} must be a positive integer`);
  }

  return value;
};

export const mediaConfig = Object.freeze({
  imageMaxSizeMb: parsePositiveInteger('MEDIA_IMAGE_MAX_SIZE_MB', 10),
  chatAudioMaxSizeMb: parsePositiveInteger('CHAT_AUDIO_MAX_SIZE_MB', 20),
  postMaxImages: parsePositiveInteger('MEDIA_POST_MAX_IMAGES', 10),
  reelMaxSizeMb: parsePositiveInteger('MEDIA_REEL_MAX_SIZE_MB', 200),
  storageProvider: String(process.env.MEDIA_STORAGE_PROVIDER || 'local').trim().toLowerCase(),
  cdnEnabled: String(process.env.MEDIA_CDN_ENABLED || 'false').toLowerCase() === 'true',
  cdnBaseUrl: String(process.env.MEDIA_CDN_BASE_URL || '').trim().replace(/\/$/, ''),
  signedUrlTtlSeconds: parsePositiveInteger('MEDIA_SIGNED_URL_TTL_SECONDS', 600),
});

if (!['local', 'cloudinary'].includes(mediaConfig.storageProvider)) {
  throw new Error('MEDIA_STORAGE_PROVIDER must be local or cloudinary');
}

if (mediaConfig.cdnEnabled && !mediaConfig.cdnBaseUrl) {
  throw new Error('MEDIA_CDN_BASE_URL is required when MEDIA_CDN_ENABLED is true');
}