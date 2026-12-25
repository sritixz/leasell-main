const express = require('express');
const router = express.Router();
const premiumListingsController = require('../controllers/premiumListings.controller');
const verifyJWT = require('../middleware/auth');
const jwt = require('jsonwebtoken');
const ApiError = require('../utils/apiError');

// Admin verification middleware
const verifyAdmin = (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader?.startsWith('Bearer ')) {
      return next(new ApiError(401, 'No token provided'));
    }
    
    const token = authHeader.split(' ')[1];
    
    try {
      const decoded = jwt.verify(token, process.env.JWT_SECRET);
      if (decoded.role !== 'admin') {
        return next(new ApiError(403, 'Forbidden'));
      }
      next();
    } catch (err) {
      if (err.name === 'TokenExpiredError') {
        return next(new ApiError(401, 'Token has expired. Please log in again.'));
      }
      if (err.name === 'JsonWebTokenError') {
        return next(new ApiError(401, 'Invalid token. Please log in again.'));
      }
      return next(new ApiError(401, 'Authentication failed'));
    }
  } catch (err) {
    return next(new ApiError(500, 'Internal server error'));
  }
};

// User routes (authenticated) - Define specific routes first
router.get(
  '/my-listings',
  verifyJWT,
  premiumListingsController.getMyPremiumListings
);

// Feed route — active sponsored listings for ALL authenticated users (no plan restriction)
router.get(
  '/feed',
  verifyJWT,
  premiumListingsController.getFeedListings
);

router.post(
  '/:listingId/impression',
  verifyJWT,
  premiumListingsController.trackImpression
);

router.post(
  '/:listingId/click',
  verifyJWT,
  premiumListingsController.trackClick
);

// Admin routes - Define general routes after specific ones
router.get(
  '/',
  verifyAdmin,
  premiumListingsController.getAllPremiumListings
);

router.post(
  '/',
  verifyAdmin,
  premiumListingsController.createPremiumListing
);

router.get(
  '/:id',
  verifyAdmin,
  premiumListingsController.getPremiumListing
);

router.put(
  '/:id',
  verifyAdmin,
  premiumListingsController.updatePremiumListing
);

router.delete(
  '/:id',
  verifyAdmin,
  premiumListingsController.deletePremiumListing
);

module.exports = router;
