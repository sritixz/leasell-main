const express = require('express');
const { getListings, getListingById, createListing, updateListing, deleteListing, getListingStats, getListingQuota, getRecommended } = require('../controllers/listings.controller');
const { parseChat, parseWhatsAppZip, parseWhatsAppZipAsync, getJobStatus, retryJob, upload } = require('../controllers/parse.controller');
const verifyJWT = require('../middleware/auth');
const validate = require('../middleware/validate');
const { listingSchema, updateListingSchema } = require('../validators/listing.schema');

const router = express.Router();
router.use(verifyJWT);

router.get('/stats', getListingStats);
router.get('/quota', getListingQuota);
router.get('/recommended', getRecommended);
router.get('/', getListings);
router.post('/parse-chat', parseChat);
// IMPORTANT: Async route MUST come before sync route to avoid Express matching issues
router.post('/parse-whatsapp-zip-async', upload.single('file'), parseWhatsAppZipAsync);
router.post('/parse-whatsapp-zip', upload.single('file'), parseWhatsAppZip);
router.get('/import-job/:jobId', getJobStatus);
router.post('/import-job/:jobId/retry', retryJob);
router.post('/', validate(listingSchema), createListing);
router.get('/:id', getListingById);
router.put('/:id', validate(updateListingSchema), updateListing);
router.delete('/:id', deleteListing);

module.exports = router;
