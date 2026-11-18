import fs from 'fs/promises';
import { v2 as cloudinary } from 'cloudinary';

const configureCloudinary = () => {
  const hasPlaceholder = (value) => !value || value.includes('<') || value.includes('replace_with_');

  if (process.env.CLOUDINARY_URL && !hasPlaceholder(process.env.CLOUDINARY_URL)) {
    cloudinary.config({ cloudinary_url: process.env.CLOUDINARY_URL });
    return true;
  }

  const cloudName = process.env.CLOUDINARY_CLOUD_NAME || process.env.CLOUDINARY_CLOUDNAME;
  const apiKey = process.env.CLOUDINARY_API_KEY;
  const apiSecret = process.env.CLOUDINARY_API_SECRET;

  if ([cloudName, apiKey, apiSecret].some(hasPlaceholder)) {
    return false;
  }

  cloudinary.config({
    cloud_name: cloudName,
    api_key: apiKey,
    api_secret: apiSecret,
  });

  return true;
};

const isConfigured = configureCloudinary();

export const isCloudinaryConfigured = isConfigured;

export const uploadVideoToCloudinary = async (filePath, options = {}) => {
  if (!isConfigured) {
    throw new Error('Cloudinary is not configured. Set CLOUDINARY_URL or CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET.');
  }

  try {
    const uploadResult = await cloudinary.uploader.upload(filePath, {
      resource_type: 'video',
      folder: options.folder || 'yaarox/reels',
      chunk_size: 6000000,
      eager: [
        {
          width: 400,
          height: 400,
          crop: 'fill',
          gravity: 'auto',
          format: 'jpg',
        },
      ],
      ...options,
    });

      const thumbnailUrl = uploadResult.eager?.[0]?.secure_url || cloudinary.url(uploadResult.public_id, {
        resource_type: 'video',
        format: 'jpg',
        secure: true,
        transformation: [{ width: 400, height: 400, crop: 'fill', gravity: 'auto' }],
      });

    return {
      publicId: uploadResult.public_id,
      secureUrl: uploadResult.secure_url,
      url: uploadResult.url,
      thumbnailUrl,
      resourceType: uploadResult.resource_type,
    };
  } finally {
    await fs.unlink(filePath).catch(() => {});
  }
};

const uploadBufferToCloudinary = (buffer, options = {}) => new Promise((resolve, reject) => {
  const uploadStream = cloudinary.uploader.upload_stream(options, (error, result) => {
    if (error) return reject(error);
    resolve(result);
  });

  uploadStream.end(buffer);
});

export const uploadVideoBufferToCloudinary = async (buffer, options = {}) => {
  if (!isConfigured) {
    throw new Error('Cloudinary is not configured. Set CLOUDINARY_URL or CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET.');
  }

  const uploadResult = await uploadBufferToCloudinary(buffer, {
    resource_type: 'video',
    folder: options.folder || 'yaarox/reels',
    chunk_size: 6000000,
    eager: [{ width: 400, height: 400, crop: 'fill', gravity: 'auto', format: 'jpg' }],
    ...options,
  });

  return {
    publicId: uploadResult.public_id,
    secureUrl: uploadResult.secure_url,
    url: uploadResult.url,
    thumbnailUrl: uploadResult.eager?.[0]?.secure_url || cloudinary.url(uploadResult.public_id, {
      resource_type: 'video',
      format: 'jpg',
      secure: true,
      transformation: [{ width: 400, height: 400, crop: 'fill', gravity: 'auto' }],
    }),
    resourceType: uploadResult.resource_type,
    bytes: uploadResult.bytes,
    width: uploadResult.width,
    height: uploadResult.height,
    format: uploadResult.format,
  };
};

export const uploadImageToCloudinary = async (filePath, options = {}) => {
  if (!isConfigured) {
    throw new Error('Cloudinary is not configured. Set CLOUDINARY_URL or CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET.');
  }

  try {
    const uploadResult = await cloudinary.uploader.upload(filePath, {
      resource_type: 'image',
      folder: options.folder || 'yaarox/reels',
      ...options,
    });

    return {
      publicId: uploadResult.public_id,
      secureUrl: uploadResult.secure_url,
      url: uploadResult.url,
      bytes: uploadResult.bytes,
      width: uploadResult.width,
      height: uploadResult.height,
      format: uploadResult.format,
    };
  } finally {
    await fs.unlink(filePath).catch(() => {});
  }
};

export const uploadImageBufferToCloudinary = async (buffer, options = {}) => {
  if (!isConfigured) {
    throw new Error('Cloudinary is not configured. Set CLOUDINARY_URL or CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET.');
  }

  const uploadResult = await uploadBufferToCloudinary(buffer, {
    resource_type: 'image',
    folder: options.folder || 'yaarox/images',
    ...options,
  });

  return {
    publicId: uploadResult.public_id,
    secureUrl: uploadResult.secure_url,
    url: uploadResult.url,
    bytes: uploadResult.bytes,
    width: uploadResult.width,
    height: uploadResult.height,
    format: uploadResult.format,
  };
};

export const deleteFromCloudinary = async (publicId, resourceType = 'image') => {
  if (!isConfigured) {
    return null;
  }

  return cloudinary.uploader.destroy(publicId, { resource_type: resourceType });
};
