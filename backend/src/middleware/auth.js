const jwt = require('jsonwebtoken');
const User = require('../models/User');
const ApiError = require('../utils/apiError');
const logger = require('../utils/logger');

/**
 * Express middleware that verifies a Bearer JWT.
 * Attaches the authenticated user document to req.user.
 */
const verifyJWT = async (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw new ApiError(401, 'No token provided');
    }

    const token = authHeader.split(' ')[1];
    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    const user = await User.findById(decoded.sub).select('-__v');
    if (!user) {
      logger.warn('JWT valid but user not found', { label: 'auth', userId: decoded.sub });
      throw new ApiError(401, 'User not found');
    }

    req.user = user;
    logger.debug(`Authenticated user ${user._id}`, { label: 'auth', userId: user._id });
    next();
  } catch (err) {
    if (err instanceof ApiError) return next(err);

    // Handle specific JWT errors
    if (err.name === 'TokenExpiredError') {
      logger.warn('Token expired', { label: 'auth', url: req.originalUrl });
      return next(new ApiError(401, 'Token has expired. Please log in again.'));
    }
    if (err.name === 'JsonWebTokenError') {
      logger.warn('Invalid JWT', { label: 'auth', url: req.originalUrl });
      return next(new ApiError(401, 'Invalid token. Please log in again.'));
    }

    logger.error('JWT verification failed', { label: 'auth', error: err.message });
    return next(new ApiError(401, 'Invalid or expired token'));
  }
};

module.exports = verifyJWT;
