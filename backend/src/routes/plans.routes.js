const express = require('express');
const plansController = require('../controllers/plans.controller');

const router = express.Router();

// Public route - get active plans
router.get('/plans', plansController.getPublicPlans);

module.exports = router;
