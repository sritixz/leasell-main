// Wraps async route handlers to forward errors to Express error middleware

/**
 * @param {Function} fn - async Express route handler
 * @returns {Function} Express middleware that catches promise rejections
 */
const asyncHandler = (fn) => (req, res, next) =>
  Promise.resolve(fn(req, res, next)).catch(next);

module.exports = asyncHandler;
