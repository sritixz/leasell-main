const Match = require('../models/Match');
const Listing = require('../models/Listing');
const User = require('../models/User');
const ApiError = require('../utils/apiError');
const { parsePagination, buildPageResponse } = require('../utils/pagination');
const whatsappService = require('./whatsapp.service');
const logger = require('../utils/logger');

const WEIGHTS = { location: 40, propertyType: 25, size: 20, budget: 15 };
const MATCH_THRESHOLD = 65; // Minimum match score percentage

/**
 * Categorize transaction type into a standardized canonical group.
 * Enforces transaction type compatibility (e.g. lease vs outright vs pre-lease vs pg).
 */
function getCanonicalDealType(dealType) {
  if (!dealType) return '';
  const dt = dealType.toLowerCase().trim();
  if (dt === 'sale' || dt === 'outright' || dt === 'purchase') {
    return 'outright';
  }
  if (dt === 'lease' || dt === 'rent' || dt === 'rental') {
    return 'lease';
  }
  if (dt === 'pre lease' || dt === 'prelease' || dt === 'pre-lease' || dt === 'pre-leased' || dt === 'preleased') {
    return 'pre lease';
  }
  if (dt === 'pg' || dt === 'paying guest') {
    return 'pg';
  }
  return dt;
}


/**
 * Calculate location score based on exact city match and area match
 * Location format expected: "City, Area" or "Area, City" or just "City"
 */
function calculateLocationScore(sourceLocation, candidateLocation) {
  if (!sourceLocation || !candidateLocation) return 0;
  
  const source = sourceLocation.toLowerCase().trim();
  const candidate = candidateLocation.toLowerCase().trim();
  
  // Exact match
  if (source === candidate) return 1;
  
  // Parse location components (city, area, society/project)
  const sourceParts = source.split(',').map(p => p.trim());
  const candidateParts = candidate.split(',').map(p => p.trim());
  
  // Check if city matches (first or last part typically)
  let cityMatch = false;
  let matchedCity = '';
  for (const sPart of sourceParts) {
    for (const cPart of candidateParts) {
      if (sPart === cPart && sPart.length > 3) { // Avoid matching short words
        cityMatch = true;
        matchedCity = sPart;
        break;
      }
    }
    if (cityMatch) break;
  }
  
  // City must match for any score
  if (!cityMatch) return 0;
  
  // Check if there's additional area match beyond just the city
  // Count how many parts match beyond the city
  let additionalMatches = 0;
  for (const sPart of sourceParts) {
    if (sPart === matchedCity) continue; // Skip the city part
    for (const cPart of candidateParts) {
      if (cPart === matchedCity) continue; // Skip the city part
      if (sPart === cPart || candidate.includes(sPart) || source.includes(cPart)) {
        additionalMatches++;
        break;
      }
    }
  }
  
  // City match + area match = full score
  if (additionalMatches > 0) return 1;
  
  // Only city match = partial score
  return 0.6;
}

/**
 * Calculate property type score
 * Exact match required for full score (propertyType + subType)
 */
function calculatePropertyTypeScore(source, candidate) {
  if (!source.propertyType || !candidate.propertyType) return 0;
  
  const sourceType = source.propertyType.toLowerCase().trim();
  const candidateType = candidate.propertyType.toLowerCase().trim();
  const sourceSubType = (source.subType || '').toLowerCase().trim();
  const candidateSubType = (candidate.subType || '').toLowerCase().trim();
  
  // Exact match: propertyType + subType
  if (sourceType === candidateType && sourceSubType === candidateSubType) {
    return 1;
  }
  
  // Partial match: only propertyType matches
  if (sourceType === candidateType) {
    return 0.5;
  }
  
  return 0;
}

/**
 * Calculate size tolerance score
 * Availability size must fall within ±20% of Requirement size
 * Size = 0 on either side disqualifies this criterion
 */
function calculateSizeScore(sourceSize, candidateSize) {
  // If either size is 0 or missing, return 0 (disqualified)
  if (!sourceSize || sourceSize === 0 || !candidateSize || candidateSize === 0) {
    return 0;
  }
  
  const lowerBound = sourceSize * 0.8;
  const upperBound = sourceSize * 1.2;
  
  // Candidate size must be within ±20% of source size
  if (candidateSize >= lowerBound && candidateSize <= upperBound) {
    return 1;
  }
  
  return 0;
}

/**
 * Calculate budget overlap score
 * Availability price must fall within Requirement's Min-Max budget range
 * If Requirement has no Max, uses Min as sole threshold with ±15% tolerance
 */
function calculateBudgetScore(source, candidate) {
  const sourceMin = source.budgetMin || 0;
  const sourceMax = source.budgetMax || 0;
  const candidateMin = candidate.budgetMin || 0;
  
  if (sourceMin === 0 || candidateMin === 0) return 0;
  
  // If source has a max budget, check if candidate falls within range
  if (sourceMax > 0) {
    if (candidateMin >= sourceMin && candidateMin <= sourceMax) {
      return 1;
    }
    return 0;
  }
  
  // If no max budget, use ±15% tolerance on min budget
  const lowerBound = sourceMin * 0.85;
  const upperBound = sourceMin * 1.15;
  
  if (candidateMin >= lowerBound && candidateMin <= upperBound) {
    return 1;
  }
  
  return 0;
}

function buildScoreBreakdown(source, candidate) {
  const locScore = calculateLocationScore(source.location, candidate.location);
  const typeScore = calculatePropertyTypeScore(source, candidate);
  const sizeScore = calculateSizeScore(source.size, candidate.size);
  const budgetScore = calculateBudgetScore(source, candidate);

  return [
    { 
      category: `Location Score: ${Math.round(locScore * WEIGHTS.location)}/${WEIGHTS.location} (${Math.round(locScore * 100)}%)`, 
      score: `${Math.round(locScore * WEIGHTS.location)}/${WEIGHTS.location}`, 
      barValue: locScore, 
      colorHex: locScore >= 0.8 ? '0xFF4CAF50' : '0xFF1F6DB2', 
      details: [
        { text: `Source: ${source.location}`, type: 'sub' }, 
        { text: `Candidate: ${candidate.location}`, type: 'sub' }
      ] 
    },
    { 
      category: `Property Type: ${Math.round(typeScore * WEIGHTS.propertyType)}/${WEIGHTS.propertyType} (${Math.round(typeScore * 100)}%)`, 
      score: `${Math.round(typeScore * WEIGHTS.propertyType)}/${WEIGHTS.propertyType}`, 
      barValue: typeScore, 
      colorHex: typeScore >= 0.8 ? '0xFF4CAF50' : '0xFF1F6DB2', 
      details: [
        { text: `Type: ${candidate.propertyType}`, type: 'tick' }, 
        { text: `Sub-type: ${candidate.subType}`, type: 'tick' }
      ] 
    },
    { 
      category: `Size Match: ${Math.round(sizeScore * WEIGHTS.size)}/${WEIGHTS.size} (${Math.round(sizeScore * 100)}%)`, 
      score: `${Math.round(sizeScore * WEIGHTS.size)}/${WEIGHTS.size}`, 
      barValue: sizeScore, 
      colorHex: sizeScore >= 0.8 ? '0xFF4CAF50' : '0xFF1F6DB2', 
      details: [
        { text: `Required: ${source.size} ${source.sizeUnit}`, type: 'sub' }, 
        { text: `Candidate: ${candidate.size} ${candidate.sizeUnit}`, type: 'sub' }
      ] 
    },
    { 
      category: `Budget Match: ${Math.round(budgetScore * WEIGHTS.budget)}/${WEIGHTS.budget} (${Math.round(budgetScore * 100)}%)`, 
      score: `${Math.round(budgetScore * WEIGHTS.budget)}/${WEIGHTS.budget}`, 
      barValue: budgetScore, 
      colorHex: budgetScore >= 0.8 ? '0xFF4CAF50' : '0xFF1F6DB2', 
      details: [
        { text: `Budget: ${source.budgetMin}-${source.budgetMax || source.budgetMin}`, type: 'sub' }, 
        { text: `Candidate: ${candidate.budgetMin}`, type: 'sub' }
      ] 
    },
  ];
}

function computeMatchPercent(breakdown) {
  return Math.round(
    breakdown[0].barValue * WEIGHTS.location +
    breakdown[1].barValue * WEIGHTS.propertyType +
    breakdown[2].barValue * WEIGHTS.size +
    breakdown[3].barValue * WEIGHTS.budget
  );
}


/**
 * Compute matches for a single source Listing against all opposite-classification
 * Listings from OTHER users. Implements self-match prevention and 65% threshold.
 */
async function computeMatches(userId, sourceId) {
  logger.info(`computeMatches: userId=${userId} sourceId=${sourceId}`, { label: 'matching.service' });
  const source = await Listing.findOne({ _id: sourceId, userId }).lean();
  if (!source) throw new ApiError(404, 'Source listing not found');

  const oppositeClass = source.classification === 'availability' ? 'requirement' : 'availability';

  const candidates = await Listing.find({
    classification: oppositeClass,
    userId: { $ne: userId },
  }).lean();

  logger.debug(`computeMatches: ${candidates.length} candidates for sourceId=${sourceId}`, { label: 'matching.service' });

  const results = [];
  for (const candidate of candidates) {
    // Deal type must match (hard constraint)
    if (getCanonicalDealType(source.dealType) !== getCanonicalDealType(candidate.dealType)) {
      continue;
    }

    const breakdown = buildScoreBreakdown(source, candidate);
    const percent = computeMatchPercent(breakdown);

    if (percent < MATCH_THRESHOLD) continue;

    const tagColorHex = percent >= 85 ? '0xFF4CAF50' : percent >= 70 ? '0xFF1F6DB2' : '0xFF9E9E9E';

    const existingMatch = await Match.findOne({ userId, sourceId, matchedId: candidate._id });

    if (existingMatch) {
      existingMatch.matchPercent = `${percent}% MATCH`;
      existingMatch.barPercent = percent / 100;
      existingMatch.matchText = `Matches your ${source.classification}:\n"${source.displayTitle || source.configuration + ' ' + source.subType}"`;
      existingMatch.tag = `${percent}% match`;
      existingMatch.tagColorHex = tagColorHex;
      existingMatch.scoreBreakdown = breakdown;
      existingMatch.snapshot = candidate;
      await existingMatch.save();
      results.push(existingMatch);
    } else {
      const match = await Match.create({
        userId,
        sourceId,
        sourceModel: 'Listing',
        matchedId: candidate._id,
        matchedModel: 'Listing',
        matchPercent: `${percent}% MATCH`,
        barPercent: percent / 100,
        matchText: `Matches your ${source.classification}:\n"${source.displayTitle || source.configuration + ' ' + source.subType}"`,
        tag: `${percent}% match`,
        tagColorHex,
        showInterestedButton: true,
        scoreBreakdown: breakdown,
        snapshot: candidate,
      });
      results.push(match);
    }
  }

  logger.info(`computeMatches: ${results.length} matches found for sourceId=${sourceId}`, { label: 'matching.service' });
  return results.sort((a, b) => b.barPercent - a.barPercent);
}

/**
 * Send WhatsApp notification to broker when a lead is generated
 * @param {Object} match - The match object
 * @param {Object} brokerListing - The broker's listing (availability)
 * @param {Object} leadListing - The lead's listing (requirement)
 * @param {string} leadUserId - The user ID of the lead
 */
async function notifyBrokerOnWhatsApp(match, brokerListing, leadListing, leadUserId) {
  try {
    if (brokerListing.classification !== 'availability') {
      return;
    }

    const brokerPhone = brokerListing.contactPhone;
    if (!brokerPhone) {
      logger.warn(`No contact phone for listing ${brokerListing._id}, skipping WhatsApp notification`, { label: 'matching.service' });
      return;
    }

    const leadUser = await User.findById(leadUserId).lean();
    if (!leadUser) {
      logger.warn(`Lead user not found: ${leadUserId}`, { label: 'matching.service' });
      return;
    }

    const result = await whatsappService.sendLeadNotification(brokerPhone, match, brokerListing, leadUser);

    if (result.success) {
      logger.info(`WhatsApp notification sent to broker at ${brokerPhone}`, { label: 'matching.service' });
    } else {
      logger.warn(`Failed to send WhatsApp notification: ${result.error}`, { label: 'matching.service' });
    }
  } catch (error) {
    logger.error(`Error sending WhatsApp notification: ${error.message}`, { label: 'matching.service' });
    // Don't throw - notification failure shouldn't break the matching process
  }
}

/**
 * Run real-time matching for a newly created Listing.
 * Matches the new listing against all existing opposite-classification listings
 * from OTHER users, and also creates the reciprocal match for those users.
 * Sends WhatsApp notifications to brokers when leads are generated.
 */
async function runRealtimeMatching(recordId, recordModel, userId) {
  logger.info(`runRealtimeMatching: listingId=${recordId} userId=${userId}`, { label: 'matching.service' });

  const newRecord = await Listing.findById(recordId).lean();
  if (!newRecord) {
    logger.warn(`runRealtimeMatching: listing ${recordId} not found`, { label: 'matching.service' });
    return;
  }

  const oppositeClass = newRecord.classification === 'availability' ? 'requirement' : 'availability';

  const oppositeRecords = await Listing.find({
    classification: oppositeClass,
    userId: { $ne: userId },
  }).lean();

  logger.debug(`runRealtimeMatching: ${oppositeRecords.length} opposite-class listings to match against`, { label: 'matching.service' });

  let matchCount = 0;
  for (const oppositeRecord of oppositeRecords) {
    // Deal type must match (hard constraint)
    if (getCanonicalDealType(newRecord.dealType) !== getCanonicalDealType(oppositeRecord.dealType)) {
      continue;
    }

    const breakdown = buildScoreBreakdown(newRecord, oppositeRecord);
    const percent = computeMatchPercent(breakdown);

    if (percent < MATCH_THRESHOLD) continue;

    matchCount++;
    const tagColorHex = percent >= 85 ? '0xFF4CAF50' : percent >= 70 ? '0xFF1F6DB2' : '0xFF9E9E9E';

    const newUserMatch = await Match.findOneAndUpdate(
      { userId, sourceId: recordId, matchedId: oppositeRecord._id },
      {
        $set: {
          userId,
          sourceId: recordId,
          sourceModel: 'Listing',
          matchedId: oppositeRecord._id,
          matchedModel: 'Listing',
          matchPercent: `${percent}% MATCH`,
          barPercent: percent / 100,
          matchText: `Matches your ${newRecord.classification}:\n"${newRecord.displayTitle || newRecord.configuration + ' ' + newRecord.subType}"`,
          tag: `${percent}% match`,
          tagColorHex,
          showInterestedButton: true,
          scoreBreakdown: breakdown,
          snapshot: oppositeRecord,
        },
      },
      { upsert: true, new: true }
    );

    const reciprocalMatch = await Match.findOneAndUpdate(
      { userId: oppositeRecord.userId, sourceId: oppositeRecord._id, matchedId: recordId },
      {
        $set: {
          userId: oppositeRecord.userId,
          sourceId: oppositeRecord._id,
          sourceModel: 'Listing',
          matchedId: recordId,
          matchedModel: 'Listing',
          matchPercent: `${percent}% MATCH`,
          barPercent: percent / 100,
          matchText: `Matches your ${oppositeRecord.classification}:\n"${oppositeRecord.displayTitle || oppositeRecord.configuration + ' ' + oppositeRecord.subType}"`,
          tag: `${percent}% match`,
          tagColorHex,
          showInterestedButton: true,
          scoreBreakdown: buildScoreBreakdown(oppositeRecord, newRecord),
          snapshot: newRecord,
        },
      },
      { upsert: true, new: true }
    );

    if (newRecord.classification === 'requirement' && oppositeRecord.classification === 'availability') {
      await notifyBrokerOnWhatsApp(reciprocalMatch, oppositeRecord, newRecord, userId);
    } else if (newRecord.classification === 'availability' && oppositeRecord.classification === 'requirement') {
      await notifyBrokerOnWhatsApp(newUserMatch, newRecord, oppositeRecord, oppositeRecord.userId);
    }
  }

  logger.info(`runRealtimeMatching: complete for listingId=${recordId} — ${matchCount} matches created/updated`, { label: 'matching.service' });
}

/**
 * Backfill matches for all existing Listings belonging to the current user.
 */
async function backfillUserMatches(userId) {
  logger.info(`backfillUserMatches: starting for userId=${userId}`, { label: 'matching.service' });

  const listings = await Listing.find({ userId }).lean();
  logger.info(`backfillUserMatches: found ${listings.length} listings`, { label: 'matching.service' });

  for (const listing of listings) {
    await runRealtimeMatching(listing._id, 'Listing', userId);
  }

  logger.info(`backfillUserMatches: complete — processed ${listings.length} listings for userId=${userId}`, { label: 'matching.service' });
  return { processed: listings.length };
}

function normalizePhone(phone) {
  if (!phone) return '';
  return phone
    .replace(/[\s\-\(\)\+]/g, '')
    .replace(/^91(\d{10})$/, '$1')
    .trim();
}

async function findMatches(userId, query, userPhone = '') {
  const { page, limit, skip } = parsePagination(query || {});

  const normalizedPhone = normalizePhone(userPhone);

  // If the user has a phone, only return matches whose source listing
  // has a contactPhone matching the user's phone (i.e. listings that
  // appear on the user's "My Listings" page).
  if (normalizedPhone) {
    const phoneRegex = new RegExp(normalizedPhone, 'i');

    // Get IDs of source listings that belong to this user AND have the
    // user's phone as contactPhone — mirroring the "My Listings" filter.
    const validSourceIds = await Listing.distinct('_id', {
      userId,
      contactPhone: phoneRegex,
    });

    const filter = { userId, sourceId: { $in: validSourceIds } };

    const [docs, total] = await Promise.all([
      Match.find(filter).sort({ barPercent: -1 }).skip(skip).limit(limit).lean(),
      Match.countDocuments(filter),
    ]);
    return buildPageResponse(docs, total, page, limit);
  }

  // Fallback: no phone on user — return all matches for the user
  const [docs, total] = await Promise.all([
    Match.find({ userId }).sort({ barPercent: -1 }).skip(skip).limit(limit).lean(),
    Match.countDocuments({ userId }),
  ]);
  return buildPageResponse(docs, total, page, limit);
}

async function findMatchById(id, userId) {
  const doc = await Match.findOne({ _id: id, userId }).lean();
  if (!doc) throw new ApiError(404, 'Match not found');
  return doc;
}

async function updateInterested(id, userId, interestedSelected) {
  const doc = await Match.findOneAndUpdate(
    { _id: id, userId },
    { $set: { interestedSelected } },
    { new: true }
  ).lean();
  if (!doc) throw new ApiError(404, 'Match not found');
  return doc;
}

/**
 * Get match statistics for a user
 * Returns total matches and counts by matchedModel type
 * Filters by user's phone to only count matches tied to listings
 * that appear on the user's "My Listings" page.
 */
async function getMatchStats(userId, userPhone = '') {
  const normalizedPhone = normalizePhone(userPhone);

  let filter = { userId };

  if (normalizedPhone) {
    const phoneRegex = new RegExp(normalizedPhone, 'i');
    const validSourceIds = await Listing.distinct('_id', {
      userId,
      contactPhone: phoneRegex,
    });
    filter = { userId, sourceId: { $in: validSourceIds } };
  }

  const [total, availabilityMatches, requirementMatches, unviewed] = await Promise.all([
    Match.countDocuments(filter),
    Match.countDocuments({ ...filter, matchedModel: 'Listing', sourceModel: 'Listing' }),
    Match.countDocuments({ ...filter, matchedModel: 'Listing' }),
    Match.countDocuments({ ...filter, viewed: { $ne: true } }),
  ]);
  
  return {
    total,
    availabilityMatches,
    requirementMatches,
    unviewed,
  };
}

/**
 * Mark a match as viewed
 * Updates the viewed status to true for a specific match
 */
async function markMatchAsViewed(matchId, userId) {
  const doc = await Match.findOneAndUpdate(
    { _id: matchId, userId },
    { $set: { viewed: true } },
    { new: true }
  ).lean();
  if (!doc) throw new ApiError(404, 'Match not found');
  return doc;
}

module.exports = { computeMatches, findMatches, findMatchById, updateInterested, getMatchStats, buildScoreBreakdown, computeMatchPercent, runRealtimeMatching, backfillUserMatches, markMatchAsViewed };
