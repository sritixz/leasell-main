const express = require('express');
const { getMatches, getMatchStats, getMatchById, computeMatches, updateInterested, backfillMatches, markMatchAsViewed } = require('../controllers/matches.controller');
const verifyJWT = require('../middleware/auth');

const router = express.Router();
router.use(verifyJWT);

router.get('/stats', getMatchStats);
router.get('/', getMatches);
router.post('/compute', computeMatches);
router.post('/backfill', backfillMatches);
router.get('/:id', getMatchById);
router.put('/:id/interested', updateInterested);
router.patch('/:matchId/viewed', markMatchAsViewed);

module.exports = router;
