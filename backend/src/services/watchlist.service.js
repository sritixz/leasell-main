const Watchlist = require('../models/Watchlist');
const Listing = require('../models/Listing');
const Match = require('../models/Match');
const User = require('../models/User');
const ApiError = require('../utils/apiError');

class WatchlistService {
  /**
   * Add an entry to user's watchlist
   */
  async addToWatchlist(userId, { entryId, entryModel, source }) {
    // Validate entry exists and get snapshot data
    let entry;
    let snapshot = {};

    if (entryModel === 'Listing') {
      entry = await Listing.findById(entryId).populate('userId', 'fullName phone email');
      if (!entry) throw new ApiError(404, 'Listing not found');

      snapshot = {
        displayTitle: entry.displayTitle,
        displayPrice: entry.displayPrice,
        location: entry.location,
        propertyType: entry.propertyType,
        dealType: entry.dealType,
        configuration: entry.configuration,
        classification: entry.classification,
        budgetMin: entry.budgetMin,
        budgetMax: entry.budgetMax,
        size: entry.size,
        sizeUnit: entry.sizeUnit,
        bedrooms: entry.bedrooms,
        authorId: entry.userId._id,
        // Use the listing's own contact details (parsed from WhatsApp / manual entry),
        // not the account owner who imported it.
        authorName: entry.contactName || 'No contact name',
        authorPhone: entry.contactPhone || '',
        authorEmail: entry.contactEmail || '',
        imageKeys: entry.imageKeys || [],
        description: entry.description || '',
      };
    } else if (entryModel === 'Match') {
      entry = await Match.findById(entryId);
      if (!entry) throw new ApiError(404, 'Match not found');
      
      // Get the matched entry details
      const matchedEntry = await this._getMatchedEntry(entry);
      if (!matchedEntry) throw new ApiError(404, 'Matched entry not found');

      const author = await User.findById(matchedEntry.userId).select('fullName phone email');

      snapshot = {
        displayTitle: matchedEntry.displayTitle,
        displayPrice: matchedEntry.displayPrice,
        location: matchedEntry.location,
        propertyType: matchedEntry.propertyType,
        dealType: matchedEntry.dealType,
        configuration: matchedEntry.configuration,
        classification: matchedEntry.classification,
        budgetMin: matchedEntry.budgetMin,
        budgetMax: matchedEntry.budgetMax,
        size: matchedEntry.size,
        sizeUnit: matchedEntry.sizeUnit,
        bedrooms: matchedEntry.bedrooms,
        authorId: matchedEntry.userId,
        authorName: matchedEntry.contactName || 'No contact name',
        authorPhone: matchedEntry.contactPhone || '',
        authorEmail: matchedEntry.contactEmail || '',
        matchPercent: entry.matchPercent || '',
        imageKeys: matchedEntry.imageKeys || [],
      };
    } else {
      throw new ApiError(400, 'Invalid entry model');
    }

    // Check if already in watchlist
    const existing = await Watchlist.findOne({ userId, entryId, entryModel });
    if (existing) {
      throw new ApiError(400, 'Entry already in watchlist');
    }

    // Create watchlist entry
    const watchlistEntry = await Watchlist.create({
      userId,
      entryId,
      entryModel,
      source,
      snapshot,
    });

    return watchlistEntry;
  }

  /**
   * Get matched entry from Match document
   */
  async _getMatchedEntry(match) {
    if (match.matchedModel === 'Listing') {
      return await Listing.findById(match.matchedId);
    }
    return null;
  }

  /**
   * Remove entry from watchlist
   */
  async removeFromWatchlist(userId, watchlistId) {
    const entry = await Watchlist.findOne({ _id: watchlistId, userId });
    if (!entry) {
      throw new ApiError(404, 'Watchlist entry not found');
    }

    await Watchlist.deleteOne({ _id: watchlistId });
    return { message: 'Removed from watchlist' };
  }

  /**
   * Get user's watchlist with pagination and filters
   */
  async getWatchlist(userId, { page = 1, limit = 20, source, classification, dealType, propertyType }) {
    const query = { userId };

    // Apply filters
    if (source) query.source = source;
    if (classification) query['snapshot.classification'] = classification;
    if (dealType) query['snapshot.dealType'] = dealType;
    if (propertyType) query['snapshot.propertyType'] = propertyType;

    const skip = (page - 1) * limit;

    const [entries, total] = await Promise.all([
      Watchlist.find(query)
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit)
        .lean(),
      Watchlist.countDocuments(query),
    ]);

    return {
      entries,
      pagination: {
        page,
        limit,
        total,
        pages: Math.ceil(total / limit),
      },
    };
  }

  /**
   * Check if entry is in watchlist
   */
  async isInWatchlist(userId, entryId, entryModel) {
    const entry = await Watchlist.findOne({ userId, entryId, entryModel });
    return !!entry;
  }

  /**
   * Get watchlist count
   */
  async getWatchlistCount(userId) {
    return await Watchlist.countDocuments({ userId });
  }

  /**
   * Get user's interest profile based on watchlist
   * This helps the system learn user preferences
   */
  async getUserInterestProfile(userId) {
    const watchlistEntries = await Watchlist.find({ userId }).lean();

    if (watchlistEntries.length === 0) {
      return null;
    }

    // Aggregate interests
    const interests = {
      locations: {},
      propertyTypes: {},
      dealTypes: {},
      classifications: {},
      budgetRanges: [],
      configurations: {},
    };

    watchlistEntries.forEach((entry) => {
      const { snapshot } = entry;

      // Count locations
      if (snapshot.location) {
        interests.locations[snapshot.location] = (interests.locations[snapshot.location] || 0) + 1;
      }

      // Count property types
      if (snapshot.propertyType) {
        interests.propertyTypes[snapshot.propertyType] = (interests.propertyTypes[snapshot.propertyType] || 0) + 1;
      }

      // Count deal types
      if (snapshot.dealType) {
        interests.dealTypes[snapshot.dealType] = (interests.dealTypes[snapshot.dealType] || 0) + 1;
      }

      // Count classifications
      if (snapshot.classification) {
        interests.classifications[snapshot.classification] = (interests.classifications[snapshot.classification] || 0) + 1;
      }

      // Collect budget ranges
      if (snapshot.budgetMin) {
        interests.budgetRanges.push({
          min: snapshot.budgetMin,
          max: snapshot.budgetMax || snapshot.budgetMin,
        });
      }

      // Count configurations
      if (snapshot.configuration) {
        interests.configurations[snapshot.configuration] = (interests.configurations[snapshot.configuration] || 0) + 1;
      }
    });

    // Sort by frequency
    const sortByFrequency = (obj) => {
      return Object.entries(obj)
        .sort(([, a], [, b]) => b - a)
        .map(([key, count]) => ({ value: key, count }));
    };

    return {
      topLocations: sortByFrequency(interests.locations).slice(0, 5),
      topPropertyTypes: sortByFrequency(interests.propertyTypes).slice(0, 5),
      topDealTypes: sortByFrequency(interests.dealTypes).slice(0, 3),
      topClassifications: sortByFrequency(interests.classifications).slice(0, 2),
      topConfigurations: sortByFrequency(interests.configurations).slice(0, 5),
      budgetRange: this._calculateBudgetRange(interests.budgetRanges),
      totalSaved: watchlistEntries.length,
    };
  }

  /**
   * Calculate average budget range from saved entries
   */
  _calculateBudgetRange(budgetRanges) {
    if (budgetRanges.length === 0) return null;

    const avgMin = budgetRanges.reduce((sum, range) => sum + range.min, 0) / budgetRanges.length;
    const avgMax = budgetRanges.reduce((sum, range) => sum + range.max, 0) / budgetRanges.length;

    return {
      min: Math.floor(avgMin),
      max: Math.floor(avgMax),
    };
  }

  /**
   * Bulk check if entries are in watchlist
   */
  async bulkCheckWatchlist(userId, entries) {
    const entryIds = entries.map((e) => e.entryId);
    const watchlistEntries = await Watchlist.find({
      userId,
      entryId: { $in: entryIds },
    }).select('entryId entryModel');

    const watchlistMap = {};
    watchlistEntries.forEach((entry) => {
      const key = `${entry.entryId}_${entry.entryModel}`;
      watchlistMap[key] = true;
    });

    return entries.map((entry) => {
      const key = `${entry.entryId}_${entry.entryModel}`;
      return {
        ...entry,
        isInWatchlist: !!watchlistMap[key],
      };
    });
  }
}

module.exports = new WatchlistService();
