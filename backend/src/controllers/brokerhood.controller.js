const asyncHandler = require('../utils/asyncHandler');
const Listing = require('../models/Listing');
const Match = require('../models/Match');
const User = require('../models/User');
const mongoose = require('mongoose');
const logger = require('../utils/logger');

/**
 * GET /api/brokerhood/stats
 *
 * leadsMatched = matches where YOUR availability listing was matched by
 *                another user's requirement (i.e. real inbound leads on your properties).
 *                This mirrors what shows up on your Leads/Matches screen.
 */
exports.getBrookerhoodStats = asyncHandler(async (req, res) => {
  const userId = req.user._id;
  logger.debug(`getBrookerhoodStats: userId=${userId}`, { label: 'brokerhood.controller' });

  // Get user's availability listings (properties they're selling/renting)
  const availabilityListingIds = await Listing.distinct('_id', {
    userId,
    classification: 'availability',
  });

  const [
    totalListings,
    leadsMatched,
    exportsCount,
    brokersReached,
  ] = await Promise.all([
    Listing.countDocuments({ userId }),

    // Leads = other users' match records whose sourceId is a requirement
    // and matchedId is one of THIS user's availability listings.
    // This means "X people with a requirement found your property as a match."
    Match.countDocuments({
      matchedId: { $in: availabilityListingIds },
      userId: { $ne: userId },
    }),

    User.findById(userId).select('zipFiles').lean().then(u => (u?.zipFiles?.length ?? 0)),

    Match.aggregate([
      { $lookup: { from: 'listings', localField: 'matchedId', foreignField: '_id', as: 'matchedListing' } },
      { $unwind: '$matchedListing' },
      { $match: { 'matchedListing.userId': new mongoose.Types.ObjectId(userId), userId: { $ne: new mongoose.Types.ObjectId(userId) } } },
      { $group: { _id: '$userId' } },
      { $count: 'total' },
    ]).then(r => r[0]?.total ?? 0),
  ]);

  const ripple = {
    exports: exportsCount,
    listingsParsed: totalListings,
    alertsSent: leadsMatched,
    brokersJoined: brokersReached,
  };

  logger.debug(`getBrookerhoodStats: listings=${totalListings} leads=${leadsMatched} brokers=${brokersReached}`, { label: 'brokerhood.controller' });
  res.json({ success: true, data: { totalListings, leadsMatched, brokersJoined: brokersReached, ripple } });
});

/**
 * GET /api/brokerhood/brokers?page=1&limit=20
 */
exports.getBrokers = asyncHandler(async (req, res) => {
  const userId = req.user._id;
  const page  = Math.max(1, parseInt(req.query.page)  || 1);
  const limit = Math.min(50, parseInt(req.query.limit) || 20);
  const skip  = (page - 1) * limit;
  logger.debug(`getBrokers: userId=${userId} page=${page} limit=${limit}`, { label: 'brokerhood.controller' });

  const brokerIdDocs = await Match.aggregate([
    { $lookup: { from: 'listings', localField: 'matchedId', foreignField: '_id', as: 'matchedListing' } },
    { $unwind: '$matchedListing' },
    { $match: { 'matchedListing.userId': new mongoose.Types.ObjectId(userId), userId: { $ne: new mongoose.Types.ObjectId(userId) } } },
    { $group: { _id: '$userId', listingCount: { $sum: 1 } } },
    { $sort: { listingCount: -1 } },
    { $skip: skip },
    { $limit: limit },
  ]);

  const totalDocs = await Match.aggregate([
    { $lookup: { from: 'listings', localField: 'matchedId', foreignField: '_id', as: 'matchedListing' } },
    { $unwind: '$matchedListing' },
    { $match: { 'matchedListing.userId': new mongoose.Types.ObjectId(userId), userId: { $ne: new mongoose.Types.ObjectId(userId) } } },
    { $group: { _id: '$userId' } },
    { $count: 'total' },
  ]);

  const total = totalDocs[0]?.total ?? 0;
  const brokerIds = brokerIdDocs.map(d => d._id);
  logger.debug(`getBrokers: found ${total} brokers, returning page ${page}`, { label: 'brokerhood.controller' });

  if (brokerIds.length === 0) {
    return res.json({
      success: true,
      data: [],
      pagination: { page, limit, total, pages: 0, remaining: 0 },
    });
  }

  const [users, listingStats] = await Promise.all([
    User.find({ _id: { $in: brokerIds } }).select('fullName phone avatarUrl').lean(),
    Listing.aggregate([
      { $match: { userId: { $in: brokerIds } } },
      { $group: { _id: '$userId', count: { $sum: 1 }, cities: { $addToSet: '$location' }, categories: { $addToSet: '$propertyType' } } },
    ]),
  ]);

  const statsMap = {};
  for (const s of listingStats) statsMap[s._id.toString()] = s;

  const brokers = brokerIds.map(id => {
    const user = users.find(u => u._id.toString() === id.toString());
    const stats = statsMap[id.toString()] || { count: 0, cities: [], categories: [] };
    return {
      id: id.toString(),
      fullName: user?.fullName ?? 'Broker',
      phone: user?.phone ?? '',
      avatarUrl: user?.avatarUrl ?? '',
      listingCount: stats.count,
      city: stats.cities?.[0] ?? '',
      category: stats.categories?.[0] ?? '',
    };
  });

  res.json({
    success: true,
    data: brokers,
    pagination: { page, limit, total, pages: Math.ceil(total / limit), remaining: Math.max(0, total - page * limit) },
  });
});
