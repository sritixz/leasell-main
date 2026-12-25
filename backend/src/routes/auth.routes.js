const express = require('express');
const { register, registerComplete, login } = require('../controllers/auth.controller');
const validate = require('../middleware/validate');
const { registerSchema, registerCompleteSchema, loginSchema } = require('../validators/auth.schema');

const router = express.Router();

// POST /api/auth/register — Public endpoint to create a new user account
router.post('/register', validate(registerSchema), register);

// POST /api/auth/register-complete — Public endpoint to create a new user with complete profile
router.post('/register-complete', validate(registerCompleteSchema), registerComplete);

// POST /api/auth/login — Public endpoint to authenticate existing user
router.post('/login', validate(loginSchema), login);

module.exports = router;
