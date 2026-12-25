const express = require('express');
const { getPresignedUrl, getAvatarPresignedUrl, deleteFile, registerZipFile } = require('../controllers/upload.controller');
const verifyJWT = require('../middleware/auth');

const router = express.Router();
router.use(verifyJWT);

router.post('/presign', getPresignedUrl);
router.post('/avatar-presign', getAvatarPresignedUrl);
router.post('/register-zip', registerZipFile);
router.delete('/:fileKey(*)', deleteFile);

module.exports = router;
