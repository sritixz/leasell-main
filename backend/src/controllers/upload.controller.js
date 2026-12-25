const asyncHandler = require('../utils/asyncHandler');
const uploadService = require('../services/upload.service');
const ApiError = require('../utils/apiError');
const User = require('../models/User');
const logger = require('../utils/logger');

const getPresignedUrl = asyncHandler(async (req, res) => {
  const { fileName, contentType } = req.body;
  if (!fileName || !contentType) throw new ApiError(400, 'fileName and contentType are required');
  logger.info(`getPresignedUrl: userId=${req.user._id} file=${fileName}`, { label: 'upload.controller' });
  const key = `uploads/${req.user._id}/${Date.now()}-${fileName}`;
  const url = await uploadService.generatePresignedPutUrl(key, contentType);
  const publicUrl = uploadService.buildPublicUrl(key);
  logger.debug(`Presigned URL generated: key=${key}`, { label: 'upload.controller' });
  res.json({ status: 'ok', data: { url, key, publicUrl } });
});

const getAvatarPresignedUrl = asyncHandler(async (req, res) => {
  const { contentType } = req.body;
  if (!contentType) throw new ApiError(400, 'contentType is required');
  logger.info(`getAvatarPresignedUrl: userId=${req.user._id}`, { label: 'upload.controller' });
  const ext = contentType.split('/')[1] || 'jpg';
  const key = `avatars/${req.user._id}/avatar.${ext}`;
  const url = await uploadService.generatePresignedPutUrl(key, contentType);
  const publicUrl = uploadService.buildPublicUrl(key);
  logger.debug(`Avatar presigned URL generated: key=${key}`, { label: 'upload.controller' });
  res.json({ status: 'ok', data: { url, key, publicUrl } });
});

const deleteFile = asyncHandler(async (req, res) => {
  const key = decodeURIComponent(req.params.fileKey);
  logger.info(`deleteFile: userId=${req.user._id} key=${key}`, { label: 'upload.controller' });
  await uploadService.deleteS3Object(key);
  logger.info(`File deleted from S3: ${key}`, { label: 'upload.controller' });
  res.json({ status: 'ok', message: 'File deleted' });
});

const registerZipFile = asyncHandler(async (req, res) => {
  const { fileName, s3Key, size } = req.body;
  if (!fileName || !s3Key) throw new ApiError(400, 'fileName and s3Key are required');
  logger.info(`registerZipFile: userId=${req.user._id} file=${fileName}`, { label: 'upload.controller' });

  const user = await User.findById(req.user._id);
  if (!user) throw new ApiError(404, 'User not found');

  user.zipFiles = user.zipFiles || [];
  user.zipFiles.push({ fileName, s3Key, size: size || 0, uploadedAt: new Date() });
  await user.save();

  logger.info(`ZIP file registered for userId=${req.user._id}: ${fileName}`, { label: 'upload.controller' });
  res.json({ status: 'ok', data: { zipFile: user.zipFiles[user.zipFiles.length - 1] } });
});

module.exports = { getPresignedUrl, getAvatarPresignedUrl, deleteFile, registerZipFile };
