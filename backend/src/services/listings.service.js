const Listing = require('../models/Listing');
const { parsePagination, buildPageResponse } = require('../utils/pagination');
const ApiError = require('../utils/apiError');
const { runRealtimeMatching } = require('./matching.service');
const logger = require('../utils/logger');

function normalizePhone(phone) {
  if (!phone) return '';
  return phone
    .replace(/[\s\-\(\)\+]/g, '')
    .replace(/^91(\d{10})$/, '$1')
    .trim();
}

function phoneRegex(normalizedPhone) {
  return new RegExp(normalizedPhone, 'i');
}

async function findListings(userId, query = {}, userPhone = '') {
  const { page, limit, skip } = parsePagination(query);
  const normalizedPhone = normalizePhone(userPhone);
  logger.debug(`findListings: userId=${userId} phone=${normalizedPhone} query=${JSON.stringify(query)}`, { label: 'listings.service' });

  if (!normalizedPhone) {
    logger.warn(`findListings: no phone for userId=${userId}, returning empty`, { label: 'listings.service' });
    return buildPageResponse([], 0, 1, limit);
  }

  const filter = {
    userId,
    contactPhone: phoneRegex(normalizedPhone),
  };
  if (query.classification) filter.classification = query.classification;
  if (query.dealType) filter.dealType = query.dealType;
  if (query.location) filter.location = new RegExp(query.location, 'i');

  const [docs, total] = await Promise.all([
    Listing.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
    Listing.countDocuments(filter),
  ]);
  logger.debug(`findListings: found ${total} total, returning page ${page} (${docs.length} docs)`, { label: 'listings.service' });
  return buildPageResponse(docs, total, page, limit);
}

async function findById(id, userId) {
  logger.debug(`findById: id=${id} userId=${userId}`, { label: 'listings.service' });
  const doc = await Listing.findOne({ _id: id, userId }).lean();
  if (!doc) {
    logger.warn(`findById: listing ${id} not found for userId=${userId}`, { label: 'listings.service' });
    throw new ApiError(404, 'Listing not found');
  }
  return doc;
}

async function create(userId, data) {
  logger.info(`create: userId=${userId} classification=${data.classification}`, { label: 'listings.service' });
  const listing = await Listing.create({ ...data, userId });
  logger.info(`create: listing created ${listing._id}`, { label: 'listings.service' });

  // Trigger real-time matching in background
  runRealtimeMatching(listing._id, 'Listing', userId).catch(err => {
    logger.error(`real-time matching error for listing ${listing._id}: ${err.message}`, { label: 'listings.service' });
  });

  return listing;
}

async function update(id, userId, data) {
  logger.info(`update: id=${id} userId=${userId}`, { label: 'listings.service' });
  const doc = await Listing.findOneAndUpdate(
    { _id: id, userId },
    { $set: data },
    { new: true, runValidators: true }
  ).lean();
  if (!doc) {
    logger.warn(`update: listing ${id} not found for userId=${userId}`, { label: 'listings.service' });
    throw new ApiError(404, 'Listing not found');
  }
  logger.info(`update: listing ${id} updated`, { label: 'listings.service' });
  return doc;
}

async function remove(id, userId) {
  logger.info(`remove: id=${id} userId=${userId}`, { label: 'listings.service' });
  const doc = await Listing.findOneAndDelete({ _id: id, userId });
  if (!doc) {
    logger.warn(`remove: listing ${id} not found for userId=${userId}`, { label: 'listings.service' });
    throw new ApiError(404, 'Listing not found');
  }
  logger.info(`remove: listing ${id} deleted`, { label: 'listings.service' });
  return doc;
}

async function createMany(userId, dataArray) {
  logger.info(`createMany: userId=${userId} count=${dataArray.length}`, { label: 'listings.service' });

  const docs = dataArray.map((d) => ({ ...d, userId }));
  logger.debug(`createMany: first doc sample: ${JSON.stringify(docs[0])}`, { label: 'listings.service' });

  try {
    const result = await Listing.insertMany(docs, { ordered: false });
    logger.info(`createMany: inserted ${result.length} documents`, { label: 'listings.service' });

    logger.debug(`createMany: triggering real-time matching for ${result.length} listings`, { label: 'listings.service' });
    for (const listing of result) {
      runRealtimeMatching(listing._id, 'Listing', userId).catch(err => {
        logger.error(`real-time matching error for listing ${listing._id}: ${err.message}`, { label: 'listings.service' });
      });
    }

    return result;
  } catch (error) {
    logger.error(`createMany: insertMany failed: ${error.message}`, { label: 'listings.service' });
    throw error;
  }
}

async function findRecommended(userId, userPhone = '', city = '', query = {}) {
  const { page, limit, skip } = parsePagination(query);

  // seed enables a stable-per-session shuffle: same seed produces the same ordering
  // across pages (so pagination is consistent) but each new feed refresh sends a
  // fresh seed, making the feed feel different every time the user opens the app.
  // We use the seed as the modulus divisor on the ObjectId's integer value to
  // produce a pseudo-random but deterministic score per document.
  const rawSeed = parseInt(query.seed, 10);
  const seed = Number.isFinite(rawSeed) && rawSeed > 0 ? rawSeed : null;

  logger.debug(`findRecommended: userId=${userId} city="${city}" page=${page} seed=${seed ?? 'none'}`, { label: 'listings.service' });

  const normalizedPhone = normalizePhone(userPhone);
  // Use $not with $regex syntax — plain JS RegExp is not supported inside $not
  // for aggregation $match stages and can silently return no results.
  const baseFilter = normalizedPhone
    ? { contactPhone: { $not: { $regex: normalizedPhone, $options: 'i' } } }
    : {};

  // Build an optional $addFields stage that computes a per-seed random score.
  // { $mod: [{ $toLong: '$_id' }, seed] } gives each document a value in [0, seed)
  // that is deterministic for a given (document, seed) pair.
  const randScoreField = seed !== null
    ? { _randScore: { $mod: [{ $toLong: '$_id' }, seed] } }
    : null;

  if (city && city.trim()) {
    const cityRegex = new RegExp(city.trim(), 'i');

    const addFieldsStage = { $addFields: { _cityPriority: { $cond: [{ $regexMatch: { input: '$location', regex: cityRegex } }, 0, 1] }, ...(randScoreField ?? {}) } };

    // When a seed is present, sort by city-priority → random score (varied order).
    // Without a seed, fall back to city-priority → newest first (legacy behaviour).
    const sortStage = seed !== null
      ? { $sort: { _cityPriority: 1, _randScore: 1 } }
      : { $sort: { _cityPriority: 1, createdAt: -1 } };

    const [docs, totalArr] = await Promise.all([
      Listing.aggregate([
        { $match: baseFilter },
        addFieldsStage,
        sortStage,
        { $skip: skip },
        { $limit: limit },
        { $project: { _cityPriority: 0, _randScore: 0 } },
      ]),
      Listing.aggregate([{ $match: baseFilter }, { $count: 'total' }]),
    ]);

    const total = totalArr[0]?.total ?? 0;
    logger.debug(`findRecommended: city="${city}" total=${total}`, { label: 'listings.service' });

    const normalised = docs.map((d) => {
      const obj = { ...d, id: d._id.toString() };
      delete obj._id;
      delete obj.__v;
      return obj;
    });
    return buildPageResponse(normalised, total, page, limit);
  }

  // No city filter — use aggregation with random score when seed is present,
  // otherwise fall back to plain recency sort.
  if (seed !== null) {
    const [docs, totalArr] = await Promise.all([
      Listing.aggregate([
        { $match: baseFilter },
        { $addFields: randScoreField },
        { $sort: { _randScore: 1 } },
        { $skip: skip },
        { $limit: limit },
        { $project: { _randScore: 0 } },
      ]),
      Listing.aggregate([{ $match: baseFilter }, { $count: 'total' }]),
    ]);

    const total = totalArr[0]?.total ?? 0;
    logger.debug(`findRecommended: no city, seed shuffle, total=${total}`, { label: 'listings.service' });

    const normalised = docs.map((d) => {
      const obj = { ...d, id: d._id.toString() };
      delete obj._id;
      delete obj.__v;
      return obj;
    });
    return buildPageResponse(normalised, total, page, limit);
  }

  const [docs, total] = await Promise.all([
    Listing.find(baseFilter).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
    Listing.countDocuments(baseFilter),
  ]);
  logger.debug(`findRecommended: no city filter, total=${total}`, { label: 'listings.service' });
  return buildPageResponse(docs, total, page, limit);
}

module.exports = { findListings, findById, create, createMany, update, remove, findRecommended };
