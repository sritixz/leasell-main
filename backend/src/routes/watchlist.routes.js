const express = require('express');
const router = express.Router();
const watchlistController = require('../controllers/watchlist.controller');
const verifyJWT = require('../middleware/auth');
const validate = require('../middleware/validate');
const { body, param, query } = require('express-validator');
const { validationResult } = require('express-validator');

// express-validator result checker (replaces the Zod-based validate middleware)
const checkValidation = (req, res, next) => {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({
      status: 'error',
      message: 'Validation failed',
      errors: errors.array().map((e) => ({ field: e.path, message: e.msg })),
    });
  }
  next();
};

// Validation schemas
const addToWatchlistValidation = [
  body('entryId').isMongoId().withMessage('Invalid entry ID'),
  body('entryModel').isIn(['Listing', 'Match']).withMessage('Invalid entry model'),
  body('source').isIn(['feed', 'matches', 'listings', 'advertising']).withMessage('Invalid source'),
];

const removeFromWatchlistValidation = [
  param('id').isMongoId().withMessage('Invalid watchlist ID'),
];

const checkWatchlistValidation = [
  param('entryId').isMongoId().withMessage('Invalid entry ID'),
  param('entryModel').isIn(['Listing', 'Match']).withMessage('Invalid entry model'),
];

const getWatchlistValidation = [
  query('page').optional().isInt({ min: 1 }).withMessage('Page must be a positive integer'),
  query('limit').optional().isInt({ min: 1, max: 100 }).withMessage('Limit must be between 1 and 100'),
  query('source').optional().isIn(['feed', 'matches', 'listings', 'advertising']).withMessage('Invalid source'),
  query('classification').optional().isIn(['availability', 'requirement']).withMessage('Invalid classification'),
];

const bulkCheckValidation = [
  body('entries').isArray({ min: 1 }).withMessage('Entries must be a non-empty array'),
  body('entries.*.entryId').isMongoId().withMessage('Invalid entry ID'),
  body('entries.*.entryModel').isIn(['Listing', 'Match']).withMessage('Invalid entry model'),
];

// Routes
router.post('/', verifyJWT, addToWatchlistValidation, checkValidation, watchlistController.addToWatchlist);
router.delete('/:id', verifyJWT, removeFromWatchlistValidation, checkValidation, watchlistController.removeFromWatchlist);
router.get('/', verifyJWT, getWatchlistValidation, checkValidation, watchlistController.getWatchlist);
router.get('/count', verifyJWT, watchlistController.getWatchlistCount);
router.get('/interests', verifyJWT, watchlistController.getUserInterests);
router.get('/check/:entryId/:entryModel', verifyJWT, checkWatchlistValidation, checkValidation, watchlistController.checkWatchlist);
router.post('/bulk-check', verifyJWT, bulkCheckValidation, checkValidation, watchlistController.bulkCheckWatchlist);

module.exports = router;
