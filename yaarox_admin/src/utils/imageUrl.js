/**
 * Yaarox Admin — Image URL Helper
 *
 * DB mein image URLs 3 formats mein aa sakti hain:
 *   1. Relative:  /uploads/images/image-123.jpg
 *   2. Full:      http://localhost:5000/uploads/images/image-123.jpg
 *   3. External:  https://res.cloudinary.com/... (cloud)
 *   4. null/undefined — no image
 */

const BACKEND_URL = import.meta.env.VITE_BACKEND_URL || 'http://localhost:5000';

export const getImageUrl = (url) => {
  if (!url) return null;

  // Already a full URL (http/https)
  if (url.startsWith('http://') || url.startsWith('https://')) {
    return url;
  }

  // Relative path — prefix with backend base URL
  if (url.startsWith('/')) {
    return `${BACKEND_URL}${url}`;
  }

  // Bare filename or unknown — try uploads/images
  return `${BACKEND_URL}/uploads/images/${url}`;
};

/**
 * Returns initials from a username or name for avatar fallback
 */
export const getInitials = (str) => {
  if (!str) return '?';
  return str.substring(0, 2).toUpperCase();
};
