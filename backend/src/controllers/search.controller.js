const asyncHandler = require('../utils/asyncHandler');
const { searchListings, getFilterOptions } = require('../services/search.service');
const logger = require('../utils/logger');

/**
 * GET /api/search
 */
const search = asyncHandler(async (req, res) => {
  logger.debug(`search: query=${JSON.stringify(req.query)}`, { label: 'search.controller' });
  const result = await searchListings(req.query);
  logger.debug(`search: returned ${result.data?.length ?? 0} results`, { label: 'search.controller' });
  res.json({ status: 'ok', ...result });
});

/**
 * GET /api/search/filters
 */
const filters = asyncHandler(async (req, res) => {
  logger.debug('getFilterOptions called', { label: 'search.controller' });
  const options = await getFilterOptions();
  res.json({ status: 'ok', data: options });
});

module.exports = { search, filters };
