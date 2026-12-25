const express = require('express');
const { search, filters } = require('../controllers/search.controller');
const verifyJWT = require('../middleware/auth');

const router = express.Router();
router.use(verifyJWT);

router.get('/filters', filters);
router.get('/', search);

module.exports = router;
