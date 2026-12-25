const jwt = require('jsonwebtoken');
const User = require('../models/User');
const ApiError = require('../utils/apiError');
const logger = require('../utils/logger');

// Startup validation for JWT env vars
const missingJwtVars = ['JWT_SECRET', 'JWT_EXPIRES_IN'].filter((v) => !process.env[v]);
if (missingJwtVars.length > 0) {
  logger.error(`Missing required env var(s): ${missingJwtVars.join(', ')}`, { label: 'auth.service' });
  process.exit(1);
}

async function registerUser({ email, password }) {
  logger.debug(`registerUser: checking existing user for ${email}`, { label: 'auth.service' });
  const existingUser = await User.findOne({ email });
  if (existingUser) {
    logger.warn(`registerUser: duplicate email ${email}`, { label: 'auth.service' });
    throw new ApiError(400, 'User with this email already exists');
  }

  const user = await User.create({ email, password });
  logger.info(`registerUser: created user ${user._id}`, { label: 'auth.service' });
  return user;
}

async function registerUserComplete(data) {
  const { email, password, fullName, phone, rera, secondaryPhone, address, website, avatarUrl } = data;
  logger.debug(`registerUserComplete: email=${email}`, { label: 'auth.service' });

  const existingUser = await User.findOne({ email });
  if (existingUser) {
    logger.warn(`registerUserComplete: duplicate email ${email}`, { label: 'auth.service' });
    throw new ApiError(400, 'User with this email already exists');
  }

  const user = await User.create({
    email, password, fullName: fullName || '', phone: phone || '',
    rera: rera || '', secondaryPhone: secondaryPhone || '',
    address: address || '', website: website || '', avatarUrl: avatarUrl || '',
    isProfileComplete: true,
  });
  logger.info(`registerUserComplete: created user ${user._id} (${email})`, { label: 'auth.service' });
  return user;
}

async function loginUser({ email, password }) {
  logger.debug(`loginUser: email=${email}`, { label: 'auth.service' });
  const user = await User.findOne({ email });
  if (!user) {
    logger.warn(`loginUser: user not found for ${email}`, { label: 'auth.service' });
    throw new ApiError(401, 'Invalid email or password');
  }

  const isMatch = await user.comparePassword(password);
  if (!isMatch) {
    logger.warn(`loginUser: wrong password for ${email}`, { label: 'auth.service' });
    throw new ApiError(401, 'Invalid email or password');
  }

  logger.info(`loginUser: success for ${user._id} (${email})`, { label: 'auth.service' });
  return user;
}

function issueJWT(userId) {
  const token = jwt.sign({ sub: String(userId) }, process.env.JWT_SECRET, {
    expiresIn: process.env.JWT_EXPIRES_IN,
  });
  logger.debug(`issueJWT: issued for userId=${userId}`, { label: 'auth.service' });
  return token;
}

module.exports = { registerUser, registerUserComplete, loginUser, issueJWT };
