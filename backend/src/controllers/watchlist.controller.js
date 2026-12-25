const watchlistService = require('../services/watchlist.service');
const asyncHandler = require('../utils/asyncHandler');
const logger = require('../utils/logger');

exports.addToWatchlist = asyncHandler(async (req, res) => {
  const userId = req.user.id;
  const { entryId, entryModel, source } = req.body;
  logger.info(`addToWatchlist: userId=${userId} entryId=${entryId} model=${entryModel}`, { label: 'watchlist.controller' });

  const watchlistEntry = await watchlistService.addToWatchlist(userId, { entryId, entryModel, source });
  logger.info(`Watchlist entry added: ${watchlistEntry._id}`, { label: 'watchlist.controller' });
  res.status(201).json({ success: true, message: 'Saved to Watchlist', data: watchlistEntry });
});

exports.removeFromWatchlist = asyncHandler(async (req, res) => {
  const userId = req.user.id;
  const { id } = req.params;
  logger.info(`removeFromWatchlist: userId=${userId} entryId=${id}`, { label: 'watchlist.controller' });

  const result = await watchlistService.removeFromWatchlist(userId, id);
  logger.info(`Watchlist entry removed: ${id}`, { label: 'watchlist.controller' });
  res.json({ success: true, message: result.message });
});

exports.getWatchlist = asyncHandler(async (req, res) => {
  const userId = req.user.id;
  const { page, limit, source, classification, dealType, propertyType } = req.query;
  logger.debug(`getWatchlist: userId=${userId} page=${page} limit=${limit}`, { label: 'watchlist.controller' });

  const result = await watchlistService.getWatchlist(userId, {
    page: parseInt(page) || 1,
    limit: parseInt(limit) || 20,
    source,
    classification,
    dealType,
    propertyType,
  });
  logger.debug(`getWatchlist: returned ${result.entries.length} entries`, { label: 'watchlist.controller' });
  res.json({ success: true, data: result.entries, pagination: result.pagination });
});

exports.checkWatchlist = asyncHandler(async (req, res) => {
  const userId = req.user.id;
  const { entryId, entryModel } = req.params;
  logger.debug(`checkWatchlist: userId=${userId} entryId=${entryId}`, { label: 'watchlist.controller' });
  const isInWatchlist = await watchlistService.isInWatchlist(userId, entryId, entryModel);
  res.json({ success: true, data: { isInWatchlist } });
});

exports.getWatchlistCount = asyncHandler(async (req, res) => {
  const userId = req.user.id;
  const count = await watchlistService.getWatchlistCount(userId);
  logger.debug(`getWatchlistCount: userId=${userId} count=${count}`, { label: 'watchlist.controller' });
  res.json({ success: true, data: { count } });
});

exports.getUserInterests = asyncHandler(async (req, res) => {
  const userId = req.user.id;
  logger.debug(`getUserInterests: userId=${userId}`, { label: 'watchlist.controller' });
  const interests = await watchlistService.getUserInterestProfile(userId);
  res.json({ success: true, data: interests });
});

exports.bulkCheckWatchlist = asyncHandler(async (req, res) => {
  const userId = req.user.id;
  const { entries } = req.body;
  logger.debug(`bulkCheckWatchlist: userId=${userId} count=${entries?.length}`, { label: 'watchlist.controller' });
  const result = await watchlistService.bulkCheckWatchlist(userId, entries);
  res.json({ success: true, data: result });
});
