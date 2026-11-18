import path from 'path';
import fs from 'fs/promises';

const UPLOADS_MARKER = '/uploads/';

export const buildProtectedMediaUrl = (contentType, contentId, asset) => (
  `/api/media/${encodeURIComponent(contentType)}/${encodeURIComponent(String(contentId))}/${encodeURIComponent(asset)}`
);

export const isLocalMediaUrl = (value) => {
  if (typeof value !== 'string') return false;
  const normalized = value.replace(/\\/g, '/');
  return normalized.startsWith(UPLOADS_MARKER);
};

export const resolveLocalMediaPath = (mediaUrl, uploadsDir) => {
  if (!isLocalMediaUrl(mediaUrl)) return null;

  const normalized = mediaUrl.replace(/\\/g, '/');
  const markerIndex = normalized.indexOf(UPLOADS_MARKER);
  const relativePath = normalized.slice(markerIndex + UPLOADS_MARKER.length);

  if (
    !relativePath ||
    relativePath.includes('..') ||
    relativePath.includes('\\') ||
    path.isAbsolute(relativePath)
  ) {
    return null;
  }

  const root = path.resolve(uploadsDir);
  const resolved = path.resolve(root, relativePath);
  const rootPrefix = `${root}${path.sep}`;
  return resolved.startsWith(rootPrefix) ? resolved : null;
};

export const resolveSafeLocalMediaPath = async (mediaUrl, uploadsDir) => {
  const candidate = resolveLocalMediaPath(mediaUrl, uploadsDir);
  if (!candidate) return null;

  try {
    const [realRoot, realCandidate] = await Promise.all([
      fs.realpath(uploadsDir),
      fs.realpath(candidate),
    ]);
    return realCandidate.startsWith(`${realRoot}${path.sep}`) ? realCandidate : null;
  } catch {
    return null;
  }
};