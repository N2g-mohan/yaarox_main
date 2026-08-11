export const normalizeReportPayload = (payload = {}) => {
  const contentType = String(payload.contentType || '').trim().toLowerCase();
  const contentId = String(payload.contentId || '').trim();
  const reason = String(payload.reason || '').trim() || 'Other';
  const details = String(payload.details || '').trim();

  return {
    contentType: contentType || 'post',
    contentId,
    reason,
    details,
  };
};
