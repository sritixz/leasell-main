const User = require('../models/User');
const logger = require('../utils/logger');

async function getProfile(userId) {
  logger.debug(`getProfile: userId=${userId}`, { label: 'users.service' });
  return User.findById(userId).select('-__v');
}

async function updateProfile(userId, data) {
  logger.info(`updateProfile: userId=${userId} fields=${Object.keys(data).join(',')}`, { label: 'users.service' });
  const update = { ...data, isProfileComplete: true };
  const updated = await User.findByIdAndUpdate(userId, { $set: update }, { new: true, runValidators: true }).select('-__v');
  logger.info(`updateProfile: done for userId=${userId}`, { label: 'users.service' });
  return updated;
}

module.exports = { getProfile, updateProfile };
