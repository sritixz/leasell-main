const express = require('express');
const { getMe, updateMe } = require('../controllers/users.controller');
const verifyJWT = require('../middleware/auth');
const validate = require('../middleware/validate');
const { updateProfileSchema } = require('../validators/users.schema');

const router = express.Router();

// All user routes require a valid JWT
router.use(verifyJWT);

// GET /api/users/me — fetch authenticated user's profile
router.get('/me', getMe);

// PATCH /api/users/me — update authenticated user's profile
router.patch('/me', validate(updateProfileSchema), updateMe);

module.exports = router;
