const asyncHandler = require('../utils/asyncHandler');
const matchingService = require('../services/matching.service');
const ApiError = require('../utils/apiError');
const logger = require('../utils/logger');

const getMatches = asyncHandler(async (req, res) => {
  logger.debug(`getMatches: userId=${req.user._id}`, { label: 'matches.controller' });
  const result = await matchingService.findMatches(req.user._id, req.query, req.user.phone);
  logger.debug(`getMatches: returned ${result.data?.length ?? 0} matches`, { label: 'matches.controller' });
  res.json({ status: 'ok', ...result });
});

const getMatchStats = asyncHandler(async (req, res) => {
  logger.debug(`getMatchStats: userId=${req.user._id}`, { label: 'matches.controller' });
  const stats = await matchingService.getMatchStats(req.user._id, req.user.phone);
  logger.debug(`getMatchStats: total=${stats.total} unviewed=${stats.unviewed}`, { label: 'matches.controller' });
  res.json({ status: 'ok', data: stats });
});

const getMatchById = asyncHandler(async (req, res) => {
  logger.debug(`getMatchById: id=${req.params.id} userId=${req.user._id}`, { label: 'matches.controller' });
  const doc = await matchingService.findMatchById(req.params.id, req.user._id);
  res.json({ status: 'ok', data: doc });
});

const computeMatches = asyncHandler(async (req, res) => {
  const { sourceId } = req.body;
  if (!sourceId) throw new ApiError(400, 'sourceId is required');
  logger.info(`computeMatches: userId=${req.user._id} sourceId=${sourceId}`, { label: 'matches.controller' });
  const matches = await matchingService.computeMatches(req.user._id, sourceId);
  logger.info(`computeMatches: found ${matches.length} matches for sourceId=${sourceId}`, { label: 'matches.controller' });
  res.json({ status: 'ok', data: matches });
});

const updateInterested = asyncHandler(async (req, res) => {
  const { interestedSelected } = req.body;
  if (typeof interestedSelected !== 'boolean') throw new ApiError(400, 'interestedSelected must be a boolean');
  logger.info(`updateInterested: matchId=${req.params.id} interested=${interestedSelected}`, { label: 'matches.controller' });
  const doc = await matchingService.updateInterested(req.params.id, req.user._id, interestedSelected);
  res.json({ status: 'ok', data: doc });
});

const backfillMatches = asyncHandler(async (req, res) => {
  logger.info(`backfillMatches: userId=${req.user._id}`, { label: 'matches.controller' });
  const result = await matchingService.backfillUserMatches(req.user._id);
  logger.info(`backfillMatches done: processed=${result.processed}`, { label: 'matches.controller' });
  res.json({ status: 'ok', ...result });
});

const markMatchAsViewed = asyncHandler(async (req, res) => {
  logger.debug(`markMatchAsViewed: matchId=${req.params.matchId} userId=${req.user._id}`, { label: 'matches.controller' });
  const doc = await matchingService.markMatchAsViewed(req.params.matchId, req.user._id);
  res.json({ success: true, match: doc });
});

module.exports = { getMatches, getMatchStats, getMatchById, computeMatches, updateInterested, backfillMatches, markMatchAsViewed };
