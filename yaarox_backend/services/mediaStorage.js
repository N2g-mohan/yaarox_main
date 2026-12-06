import fs from 'fs/promises';
import path from 'path';
import { mediaConfig } from '../config/media.js';
import {
  deleteFromCloudinary,
  isCloudinaryConfigured,
  uploadImageToCloudinary,
  uploadImageBufferToCloudinary,
  uploadVideoToCloudinary,
  uploadVideoBufferToCloudinary,
} from './cloudinaryService.js';

const assertSafeStorageKey = (storageKey) => {
  if (
    typeof storageKey !== 'string' ||
    !storageKey ||
    storageKey.startsWith('/') ||
    path.isAbsolute(storageKey) ||
    storageKey.includes('..') ||
    storageKey.includes('\\')
  ) {
    throw new Error('Invalid media storage key');
  }
};

const buildCdnUrl = (baseUrl, storageKey) => {
  assertSafeStorageKey(storageKey);
  return `${baseUrl}/${storageKey.split('/').map(encodeURIComponent).join('/')}`;
};

export const createMediaStorage = ({
  config = mediaConfig,
  cloudinaryConfigured = isCloudinaryConfigured,
  imageUploader = uploadImageToCloudinary,
  videoUploader = uploadVideoToCloudinary,
  imageBufferUploader = uploadImageBufferToCloudinary,
  videoBufferUploader = uploadVideoBufferToCloudinary,
} = {}) => {
  const isObjectStorage = config.storageProvider === 'cloudinary';

  const upload = async (filePath, {
    localUrl,
    storageKey,
    resourceType,
    folder,
    publicMedia = false,
    file,
  }) => {
    if (!isObjectStorage) {
      return { provider: 'local', storageKey: null, url: localUrl };
    }

    if (!cloudinaryConfigured) {
      throw new Error('Configured media storage provider is unavailable');
    }

    assertSafeStorageKey(storageKey);
    const isVideoResource = resourceType === 'video' || resourceType === 'audio';
    const uploadOptions = resourceType === 'audio'
      ? { folder, eager: [] }
      : { folder };
    const uploadResult = file?.buffer
      ? (isVideoResource
        ? await videoBufferUploader(file.buffer, uploadOptions)
        : await imageBufferUploader(file.buffer, { folder }))
      : (isVideoResource
        ? await videoUploader(filePath, uploadOptions)
        : await imageUploader(filePath, { folder }));
    const publicUrl = config.cdnEnabled && config.cdnBaseUrl
      ? buildCdnUrl(config.cdnBaseUrl, storageKey)
      : uploadResult.secureUrl;

    return {
      provider: 'cloudinary',
      storageKey: uploadResult.publicId || storageKey,
      url: publicUrl,
      publicId: uploadResult.publicId || '',
      thumbnailUrl: uploadResult.thumbnailUrl || null,
      size: uploadResult.bytes || 0,
      width: uploadResult.width || 0,
      height: uploadResult.height || 0,
      format: uploadResult.format || '',
    };
  };

  const exists = async (filePath) => {
    try {
      await fs.access(filePath);
      return true;
    } catch {
      return false;
    }
  };

  const remove = async ({ provider = 'local', storageKey, resourceType = 'image', filePath } = {}) => {
    if (provider === 'cloudinary' && storageKey && cloudinaryConfigured) {
      return deleteFromCloudinary(storageKey, resourceType === 'audio' ? 'video' : resourceType);
    }
    if (provider === 'local' && filePath) {
      await fs.unlink(filePath).catch(() => {});
      return true;
    }
    return false;
  };

  const getPublicUrl = ({ url, storageKey } = {}) => {
    if (isObjectStorage && config.cdnEnabled && config.cdnBaseUrl && storageKey) {
      return buildCdnUrl(config.cdnBaseUrl, storageKey);
    }
    return url || null;
  };

  const getProtectedUrl = ({ url } = {}) => url || null;

  return Object.freeze({ upload, exists, delete: remove, getPublicUrl, getProtectedUrl });
};

export const mediaStorage = createMediaStorage();

export { assertSafeStorageKey, buildCdnUrl };