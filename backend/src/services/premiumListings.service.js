const PremiumListing = require('../models/PremiumListing');
const ApiError = require('../utils/apiError');
const logger = require('../utils/logger');

class PremiumListingsService {
  async getListingsForUser(userId) {
    logger.debug(`getListingsForUser: userId=${userId}`, { label: 'premiumListings.service' });
    return this.getFeedListings();
  }

  async getFeedListings() {
    try {
      logger.debug('getFeedListings: fetching active premium listings', { label: 'premiumListings.service' });
      const now = new Date();
      const listings = await PremiumListing.find({
        isActive: true,
        startDate: { $lte: now },
        $or: [{ endDate: null }, { endDate: { $gte: now } }],
      }).sort({ displayOrder: 1, createdAt: -1 });
      logger.debug(`getFeedListings: returned ${listings.length} active listings`, { label: 'premiumListings.service' });
      return listings;
    } catch (error) {
      logger.error(`getFeedListings error: ${error.message}`, { label: 'premiumListings.service' });
      throw new ApiError(500, `Error fetching premium listings: ${error.message}`);
    }
  }

  async createListing(listingData) {
    try {
      logger.info('createListing: creating new premium listing', { label: 'premiumListings.service' });
      const listing = new PremiumListing(listingData);
      await listing.save();
      logger.info(`createListing: created ${listing._id}`, { label: 'premiumListings.service' });
      return listing;
    } catch (error) {
      logger.error(`createListing error: ${error.message}`, { label: 'premiumListings.service' });
      throw new ApiError(500, `Error creating premium listing: ${error.message}`);
    }
  }

  async getAllListings(filters = {}) {
    try {
      logger.debug(`getAllListings: filters=${JSON.stringify(filters)}`, { label: 'premiumListings.service' });
      const query = {};
      if (filters.isActive !== undefined) query.isActive = filters.isActive === 'true';
      if (filters.category) query.category = filters.category;
      if (filters.sponsorType) query.sponsorType = filters.sponsorType;

      const listings = await PremiumListing.find(query).sort({ displayOrder: 1, createdAt: -1 });
      logger.debug(`getAllListings: returned ${listings.length}`, { label: 'premiumListings.service' });
      return listings;
    } catch (error) {
      logger.error(`getAllListings error: ${error.message}`, { label: 'premiumListings.service' });
      throw new ApiError(500, `Error fetching listings: ${error.message}`);
    }
  }

  async getListingById(listingId) {
    try {
      logger.debug(`getListingById: id=${listingId}`, { label: 'premiumListings.service' });
      const listing = await PremiumListing.findById(listingId);
      if (!listing) {
        logger.warn(`getListingById: not found id=${listingId}`, { label: 'premiumListings.service' });
        throw new ApiError(404, 'Premium listing not found');
      }
      return listing;
    } catch (error) {
      if (error instanceof ApiError) throw error;
      logger.error(`getListingById error: ${error.message}`, { label: 'premiumListings.service' });
      throw new ApiError(500, `Error fetching listing: ${error.message}`);
    }
  }

  async updateListing(listingId, updateData) {
    try {
      logger.info(`updateListing: id=${listingId}`, { label: 'premiumListings.service' });
      const listing = await PremiumListing.findByIdAndUpdate(
        listingId,
        { $set: updateData },
        { new: true, runValidators: true }
      );
      if (!listing) {
        logger.warn(`updateListing: not found id=${listingId}`, { label: 'premiumListings.service' });
        throw new ApiError(404, 'Premium listing not found');
      }
      logger.info(`updateListing: updated ${listingId}`, { label: 'premiumListings.service' });
      return listing;
    } catch (error) {
      if (error instanceof ApiError) throw error;
      logger.error(`updateListing error: ${error.message}`, { label: 'premiumListings.service' });
      throw new ApiError(500, `Error updating listing: ${error.message}`);
    }
  }

  async deleteListing(listingId) {
    try {
      logger.info(`deleteListing: id=${listingId}`, { label: 'premiumListings.service' });
      const listing = await PremiumListing.findByIdAndDelete(listingId);
      if (!listing) {
        logger.warn(`deleteListing: not found id=${listingId}`, { label: 'premiumListings.service' });
        throw new ApiError(404, 'Premium listing not found');
      }
      logger.info(`deleteListing: deleted ${listingId}`, { label: 'premiumListings.service' });
      return listing;
    } catch (error) {
      if (error instanceof ApiError) throw error;
      logger.error(`deleteListing error: ${error.message}`, { label: 'premiumListings.service' });
      throw new ApiError(500, `Error deleting listing: ${error.message}`);
    }
  }

  async trackImpression(listingId) {
    try {
      await PremiumListing.findByIdAndUpdate(listingId, { $inc: { impressions: 1 } });
      logger.debug(`trackImpression: listingId=${listingId}`, { label: 'premiumListings.service' });
    } catch (error) {
      logger.error(`trackImpression error: ${error.message}`, { label: 'premiumListings.service' });
    }
  }

  async trackClick(listingId) {
    try {
      await PremiumListing.findByIdAndUpdate(listingId, { $inc: { clicks: 1 } });
      logger.debug(`trackClick: listingId=${listingId}`, { label: 'premiumListings.service' });
    } catch (error) {
      logger.error(`trackClick error: ${error.message}`, { label: 'premiumListings.service' });
    }
  }
}

module.exports = new PremiumListingsService();
