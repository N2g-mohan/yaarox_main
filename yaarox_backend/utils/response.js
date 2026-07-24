export const sendSuccess = (res, message, data = null, statusCode = 200, extra = {}) => {
  const payload = {
    success: true,
    message,
    ...extra,
  };

  if (data !== null) {
    payload.data = data;
  }

  return res.status(statusCode).json(payload);
};

export const sendError = (res, message, statusCode = 400, details = null, extra = {}) => {
  const payload = {
    success: false,
    message,
    error: message,
    ...extra,
  };

  if (details !== null) {
    payload.details = details;
  }

  return res.status(statusCode).json(payload);
};
