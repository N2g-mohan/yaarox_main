import fs from 'fs';
import path from 'path';
import sharp from 'sharp';
import ffmpeg from 'fluent-ffmpeg';
import ffmpegPath from 'ffmpeg-static';

ffmpeg.setFfmpegPath(ffmpegPath);

export const compressImageFile = async (filePath, options = {}) => {
  const { quality = 75, maxWidth = 1080 } = options;
  const fileExt = path.extname(filePath).toLowerCase();
  const dirname = path.dirname(filePath);
  const baseName = path.basename(filePath, fileExt);
  const optimizedPath = path.join(dirname, `${baseName}-opt${fileExt}`);

  try {
    const image = sharp(filePath);
    const metadata = await image.metadata();
    let pipeline = image;

    if (metadata.width && metadata.width > maxWidth) {
      pipeline = pipeline.resize({ width: maxWidth, withoutEnlargement: true });
    }

    if (fileExt === '.png') {
      pipeline = pipeline.png({ quality, compressionLevel: 9, adaptiveFiltering: true });
    } else if (fileExt === '.webp') {
      pipeline = pipeline.webp({ quality });
    } else {
      pipeline = pipeline.jpeg({ quality, mozjpeg: true });
    }

    await pipeline.toFile(optimizedPath);

    // Replace original only if optimized file exists
    if (fs.existsSync(optimizedPath)) {
      await fs.promises.unlink(filePath);
      return optimizedPath;
    }

    return filePath;
  } catch (error) {
    console.error('❌ Image compression failed:', error);
    return filePath;
  }
};

export const compressVideoFile = async (filePath, options = {}) => {
  const { targetBitrate = '1000k', maxWidth = 1280, maxHeight = 720 } = options;
  const fileExt = path.extname(filePath).toLowerCase();
  const dirname = path.dirname(filePath);
  const baseName = path.basename(filePath, fileExt);
  const optimizedPath = path.join(dirname, `${baseName}-opt.mp4`);

  return new Promise((resolve) => {
    ffmpeg(filePath)
      .outputOptions([
        '-c:v libx264',
        '-preset fast',
        '-crf 28',
        `-b:v ${targetBitrate}`,
        '-c:a aac',
        '-movflags +faststart',
        `-vf scale='min(${maxWidth},iw)':'min(${maxHeight},ih)':force_original_aspect_ratio=decrease`,
      ])
      .on('error', (err) => {
        console.error('❌ Video compression failed:', err.message);
        resolve(filePath);
      })
      .on('end', async () => {
        try {
          if (optimizedPath !== filePath && fs.existsSync(optimizedPath)) {
            await fs.promises.unlink(filePath);
            resolve(optimizedPath);
          } else {
            resolve(filePath);
          }
        } catch (cleanupErr) {
          console.error('❌ Video cleanup failed:', cleanupErr.message);
          resolve(optimizedPath);
        }
      })
      .save(optimizedPath);
  });
};

export const generateVideoThumbnail = async (videoPath, outputDir) => {
  const fileExt = path.extname(videoPath).toLowerCase();
  const baseName = path.basename(videoPath, fileExt);
  const thumbnailPath = path.join(outputDir, `${baseName}-thumb.jpg`);

  return new Promise((resolve) => {
    ffmpeg(videoPath)
      .seekInput(1)
      .outputOptions(['-vframes 1'])
      .on('error', (err) => {
        console.error('❌ Thumbnail generation failed:', err.message);
        resolve(null);
      })
      .on('end', () => resolve(thumbnailPath))
      .save(thumbnailPath);
  });
};
