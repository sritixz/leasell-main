const asyncHandler = require('../utils/asyncHandler');
const listingsService = require('../services/listings.service');
const Listing = require('../models/Listing');
const Match = require('../models/Match');
const Subscription = require('../models/Subscription');
const Plan = require('../models/Plan');
const logger = require('../utils/logger');

/**
 * Normalize a phone number for comparison.
 * Strips spaces, dashes, parentheses, and the +91 / 91 country code prefix.
 * @param {string} phone
 * @returns {string} 10-digit local number, or empty string
 */
function normalizePhone(phone) {
  if (!phone) return '';
  return phone
    .replace(/[\s\-\(\)\+]/g, '')
    .replace(/^91(\d{10})$/, '$1')
    .trim();
}

/**
 * Build a MongoDB contactPhone filter for the user's registered phone.
 * Phone is mandatory — returns a filter that matches nothing if phone is empty,
 * rather than leaking all listings.
 * @param {string} userPhone
 * @returns {Object}
 */
function buildPhoneFilter(userPhone) {
  const normalized = normalizePhone(userPhone);
  // Phone digits only — no special chars to escape
  if (!normalized) return { contactPhone: '__no_phone__' };
  return { contactPhone: new RegExp(normalized, 'i') };
}

const getListings = asyncHandler(async (req, res) => {
  logger.debug(`getListings: userId=${req.user._id} query=${JSON.stringify(req.query)}`, { label: 'listings.controller' });

  // Pass the user's phone so findListings filters to only their own listings
  const result = await listingsService.findListings(req.user._id, req.query, req.user.phone || '');

  // Get the user's plan limit to cap displayed listings
  const sub = await Subscription.findOne({ userId: req.user._id, status: 'active' })
    .sort({ createdAt: -1 })
    .lean();
  const planId = sub?.plan ?? 'free';
  const plan = await Plan.findOne({ planId }).lean();
  const maxListings = plan?.limits?.maxListings ?? 5;

  // Count total listings across all classifications for this user
  const phoneFilter = buildPhoneFilter(req.user.phone || '');
  const totalAllListings = await Listing.countDocuments({ userId: req.user._id, ...phoneFilter });

  logger.debug(`getListings: planId=${planId} maxListings=${maxListings} total=${totalAllListings}`, { label: 'listings.controller' });

  // Cap the data to the plan limit (show only the newest N listings overall)
  let cappedData = result.data;
  let cappedTotal = result.pagination?.total ?? cappedData.length;

  if (maxListings !== -1 && totalAllListings > maxListings) {
    const cappedForThisQuery = Math.min(cappedData.length, maxListings);
    cappedData = cappedData.slice(0, cappedForThisQuery);
    cappedTotal = Math.min(cappedTotal, cappedForThisQuery);
    logger.debug(`getListings: capped to ${cappedForThisQuery} (plan limit=${maxListings})`, { label: 'listings.controller' });
  }

  // Attach matchCount to each listing
  const listingsWithCounts = await Promise.all(
    cappedData.map(async (listing) => {
      const matchCount = await Match.countDocuments({
        userId: req.user._id,
        sourceId: listing._id,
      });
      return { ...listing, matchCount };
    })
  );

  // Rebuild pagination with capped total
  const pagination = {
    ...(result.pagination || {}),
    total: cappedTotal,
    pages: Math.ceil(cappedTotal / (result.pagination?.limit || 50)),
  };

  logger.debug(`getListings: returning ${listingsWithCounts.length} listings`, { label: 'listings.controller' });
  res.json({ status: 'ok', data: listingsWithCounts, pagination });
});

const getListingById = asyncHandler(async (req, res) => {
  logger.debug(`getListingById: id=${req.params.id} userId=${req.user._id}`, { label: 'listings.controller' });
  const doc = await listingsService.findById(req.params.id, req.user._id);
  res.json({ status: 'ok', data: doc });
});

const createListing = asyncHandler(async (req, res) => {
  logger.info(`createListing: userId=${req.user._id} type=${req.body.classification}/${req.body.propertyType}`, { label: 'listings.controller' });
  const doc = await listingsService.create(req.user._id, req.body);
  logger.info(`Listing created: ${doc._id} for userId=${req.user._id}`, { label: 'listings.controller' });
  res.status(201).json({ status: 'ok', data: doc });
});

const updateListing = asyncHandler(async (req, res) => {
  logger.info(`updateListing: id=${req.params.id} userId=${req.user._id}`, { label: 'listings.controller' });
  const doc = await listingsService.update(req.params.id, req.user._id, req.body);
  logger.info(`Listing updated: ${req.params.id}`, { label: 'listings.controller' });
  res.json({ status: 'ok', data: doc });
});

const deleteListing = asyncHandler(async (req, res) => {
  logger.info(`deleteListing: id=${req.params.id} userId=${req.user._id}`, { label: 'listings.controller' });
  await listingsService.remove(req.params.id, req.user._id);
  logger.info(`Listing deleted: ${req.params.id}`, { label: 'listings.controller' });
  res.json({ status: 'ok', message: 'Listing deleted' });
});

// Returns availability + requirement counts for the current user in one call.
const getListingStats = asyncHandler(async (req, res) => {
  const userId = req.user._id;
  logger.debug(`getListingStats: userId=${userId}`, { label: 'listings.controller' });
  const phoneFilter = buildPhoneFilter(req.user.phone || '');

  const sub = await Subscription.findOne({ userId, status: 'active' })
    .sort({ createdAt: -1 })
    .lean();
  const planId = sub?.plan ?? 'free';
  const plan = await Plan.findOne({ planId }).lean();
  const maxListings = plan?.limits?.maxListings ?? 5;

  const [availabilities, requirements] = await Promise.all([
    Listing.countDocuments({ userId, classification: 'availability', ...phoneFilter }),
    Listing.countDocuments({ userId, classification: 'requirement', ...phoneFilter }),
  ]);

  let cappedAvail = availabilities;
  let cappedReq = requirements;
  const total = availabilities + requirements;

  if (maxListings !== -1 && total > maxListings) {
    cappedAvail = Math.min(availabilities, maxListings);
    cappedReq = Math.min(requirements, Math.max(0, maxListings - cappedAvail));
  }

  logger.debug(`getListingStats: availabilities=${cappedAvail} requirements=${cappedReq} (plan=${planId})`, { label: 'listings.controller' });
  res.json({ status: 'ok', data: { availabilities: cappedAvail, requirements: cappedReq } });
});

/**
 * GET /api/listings/quota
 */
const getListingQuota = asyncHandler(async (req, res) => {
  const userId = req.user._id;
  logger.debug(`getListingQuota: userId=${userId}`, { label: 'listings.controller' });
  const phoneFilter = buildPhoneFilter(req.user.phone || '');

  const sub = await Subscription.findOne({ userId, status: 'active' })
    .sort({ createdAt: -1 })
    .lean();
  const planId = sub?.plan ?? 'free';
  const plan = await Plan.findOne({ planId }).lean();
  const maxListings = plan?.limits?.maxListings ?? 5;
  const used = await Listing.countDocuments({ userId, ...phoneFilter });

  logger.debug(`getListingQuota: used=${used} limit=${maxListings} planId=${planId}`, { label: 'listings.controller' });
  res.json({
    status: 'ok',
    data: {
      used,
      limit: maxListings,
      canAdd: maxListings === -1 || used < maxListings,
      planId,
      planName: plan?.displayName ?? 'Free',
    },
  });
});

/**
 * GET /api/listings/recommended
 */
const getRecommended = asyncHandler(async (req, res) => {
  const city = (req.query.city || '').trim();
  logger.debug(`getRecommended: userId=${req.user._id} city="${city}"`, { label: 'listings.controller' });
  const result = await listingsService.findRecommended(
    req.user._id,
    req.user.phone || '',
    city,
    req.query,
  );
  logger.debug(`getRecommended: returned ${result.data?.length ?? 0} listings`, { label: 'listings.controller' });
  res.json({ status: 'ok', ...result });
});

module.exports = { getListings, getListingById, createListing, updateListing, deleteListing, getListingStats, getListingQuota, getRecommended };
