const asyncHandler = require('../utils/asyncHandler');
const usersService = require('../services/users.service');
const logger = require('../utils/logger');

/**
 * GET /api/users/me
 * Returns the authenticated user's profile.
 */
const getMe = asyncHandler(async (req, res) => {
  logger.debug(`getMe: userId=${req.user._id}`, { label: 'users.controller' });
  const profile = await usersService.getProfile(req.user._id);
  const data = profile.toObject ? profile.toObject() : { ...profile };
  delete data.password;
  return res.json({ status: 'ok', data });
});

/**
 * PATCH /api/users/me
 * Updates the authenticated user's profile.
 */
const updateMe = asyncHandler(async (req, res) => {
  logger.info(`updateMe: userId=${req.user._id}, fields=${Object.keys(req.body).join(',')}`, { label: 'users.controller' });
  const updated = await usersService.updateProfile(req.user._id, req.body);
  logger.info(`Profile updated for userId=${req.user._id}`, { label: 'users.controller' });
  return res.json({ status: 'ok', data: updated });
});

module.exports = { getMe, updateMe };
