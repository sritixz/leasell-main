const asyncHandler = require('../utils/asyncHandler');
const authService = require('../services/auth.service');
const logger = require('../utils/logger');

/**
 * POST /api/auth/register
 * Creates a new user with email and password, then issues a JWT.
 */
const register = asyncHandler(async (req, res) => {
  const { email } = req.body;
  logger.info(`Register attempt: ${email}`, { label: 'auth.controller' });

  const user = await authService.registerUser({ email, password: req.body.password });
  const token = authService.issueJWT(user._id);

  logger.info(`User registered: ${user._id} (${email})`, { label: 'auth.controller' });
  return res.json({ token, isRegistered: false });
});

/**
 * POST /api/auth/register-complete
 * Creates a new user with email, password, and complete profile data.
 */
const registerComplete = asyncHandler(async (req, res) => {
  const { email, password, fullName, phone, rera, secondaryPhone, address, website, avatarUrl } = req.body;
  logger.info(`Register-complete attempt: ${email}`, { label: 'auth.controller' });

  const user = await authService.registerUserComplete({
    email, password, fullName, phone, rera, secondaryPhone, address, website, avatarUrl,
  });
  const token = authService.issueJWT(user._id);

  logger.info(`User fully registered: ${user._id} (${email})`, { label: 'auth.controller' });
  return res.json({ token, isRegistered: true });
});

/**
 * POST /api/auth/login
 * Authenticates user, then issues a JWT. Returns isRegistered based on profile completion.
 */
const login = asyncHandler(async (req, res) => {
  const { email } = req.body;
  logger.info(`Login attempt: ${email}`, { label: 'auth.controller' });

  const user = await authService.loginUser({ email, password: req.body.password });
  const token = authService.issueJWT(user._id);

  logger.info(`Login success: ${user._id} (${email}), profileComplete=${user.isProfileComplete}`, { label: 'auth.controller' });
  return res.json({ token, isRegistered: user.isProfileComplete });
});

module.exports = { register, registerComplete, login };
