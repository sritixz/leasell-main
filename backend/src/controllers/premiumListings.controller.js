const premiumListingsService = require('../services/premiumListings.service');
const asyncHandler = require('../utils/asyncHandler');
const ApiError = require('../utils/apiError');
const logger = require('../utils/logger');

// User endpoint: Get premium listings for authenticated user
exports.getMyPremiumListings = asyncHandler(async (req, res) => {
  logger.debug(`getMyPremiumListings: userId=${req.user.id}`, { label: 'premiumListings.controller' });
  const listings = await premiumListingsService.getListingsForUser(req.user.id);
  logger.debug(`getMyPremiumListings: returned ${listings.length} listings`, { label: 'premiumListings.controller' });
  res.status(200).json({ success: true, count: listings.length, data: listings });
});

// Feed endpoint: Get all active sponsored listings for any authenticated user
exports.getFeedListings = asyncHandler(async (req, res) => {
  logger.debug('getFeedListings called', { label: 'premiumListings.controller' });
  const listings = await premiumListingsService.getFeedListings();
  logger.debug(`getFeedListings: returned ${listings.length} listings`, { label: 'premiumListings.controller' });
  res.status(200).json({ success: true, count: listings.length, data: listings });
});

// Track impression
exports.trackImpression = asyncHandler(async (req, res) => {
  const { listingId } = req.params;
  logger.debug(`trackImpression: listingId=${listingId}`, { label: 'premiumListings.controller' });
  await premiumListingsService.trackImpression(listingId);
  res.status(200).json({ success: true, message: 'Impression tracked' });
});

// Track click
exports.trackClick = asyncHandler(async (req, res) => {
  const { listingId } = req.params;
  logger.debug(`trackClick: listingId=${listingId}`, { label: 'premiumListings.controller' });
  await premiumListingsService.trackClick(listingId);
  res.status(200).json({ success: true, message: 'Click tracked' });
});

// Admin: Create premium listing
exports.createPremiumListing = asyncHandler(async (req, res) => {
  logger.info('createPremiumListing called', { label: 'premiumListings.controller', body: req.body });
  const listing = await premiumListingsService.createListing(req.body);
  logger.info(`Premium listing created: ${listing._id}`, { label: 'premiumListings.controller' });
  res.status(201).json({ success: true, data: listing });
});

// Admin: Get all premium listings
exports.getAllPremiumListings = asyncHandler(async (req, res) => {
  const filters = {
    isActive: req.query.isActive,
    category: req.query.category,
    sponsorType: req.query.sponsorType,
  };
  logger.debug(`getAllPremiumListings: filters=${JSON.stringify(filters)}`, { label: 'premiumListings.controller' });
  const listings = await premiumListingsService.getAllListings(filters);
  logger.debug(`getAllPremiumListings: returned ${listings.length}`, { label: 'premiumListings.controller' });
  res.status(200).json({ success: true, count: listings.length, data: listings });
});

// Admin: Get single premium listing
exports.getPremiumListing = asyncHandler(async (req, res) => {
  logger.debug(`getPremiumListing: id=${req.params.id}`, { label: 'premiumListings.controller' });
  const listing = await premiumListingsService.getListingById(req.params.id);
  res.status(200).json({ success: true, data: listing });
});

// Admin: Update premium listing
exports.updatePremiumListing = asyncHandler(async (req, res) => {
  logger.info(`updatePremiumListing: id=${req.params.id}`, { label: 'premiumListings.controller' });
  const listing = await premiumListingsService.updateListing(req.params.id, req.body);
  logger.info(`Premium listing updated: ${req.params.id}`, { label: 'premiumListings.controller' });
  res.status(200).json({ success: true, data: listing });
});

// Admin: Delete premium listing
exports.deletePremiumListing = asyncHandler(async (req, res) => {
  logger.info(`deletePremiumListing: id=${req.params.id}`, { label: 'premiumListings.controller' });
  await premiumListingsService.deleteListing(req.params.id);
  logger.info(`Premium listing deleted: ${req.params.id}`, { label: 'premiumListings.controller' });
  res.status(200).json({ success: true, message: 'Premium listing deleted successfully' });
});
