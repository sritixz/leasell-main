// Global Express error handler — formats error responses consistently

const ApiError = require('../utils/apiError');
const logger = require('../utils/logger');

// eslint-disable-next-line no-unused-vars
const errorHandler = (err, req, res, next) => {
  if (err instanceof ApiError) {
    logger.warn(`ApiError ${err.statusCode}: ${err.message}`, {
      label: 'errorHandler',
      method: req.method,
      url: req.originalUrl,
      userId: req.user?._id,
    });
    return res.status(err.statusCode).json({ status: 'error', message: err.message });
  }
  // Unexpected errors
  logger.error('Unhandled server error', {
    label: 'errorHandler',
    method: req.method,
    url: req.originalUrl,
    userId: req.user?._id,
    error: err.message,
    stack: err.stack,
  });
  return res.status(500).json({ status: 'error', message: 'Internal server error' });
};

module.exports = errorHandler;
