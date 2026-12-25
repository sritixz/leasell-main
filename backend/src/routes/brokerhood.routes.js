const express = require('express');
const router = express.Router();
const verifyJWT = require('../middleware/auth');
const { getBrookerhoodStats, getBrokers } = require('../controllers/brokerhood.controller');

router.use(verifyJWT);

router.get('/stats',   getBrookerhoodStats);
router.get('/brokers', getBrokers);

module.exports = router;
