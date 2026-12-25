const { PutObjectCommand, DeleteObjectCommand } = require('@aws-sdk/client-s3');
const { getSignedUrl } = require('@aws-sdk/s3-request-presigner');
const s3Client = require('../config/s3');
const logger = require('../utils/logger');

const BUCKET = process.env.S3_BUCKET_NAME;
const REGION = process.env.AWS_REGION || 'ap-south-1';
const EXPIRY = parseInt(process.env.S3_PRESIGN_EXPIRY_SECONDS) || 900;

async function generatePresignedPutUrl(key, contentType) {
  logger.debug(`generatePresignedPutUrl: key=${key} type=${contentType} expiry=${EXPIRY}s`, { label: 'upload.service' });
  const command = new PutObjectCommand({ Bucket: BUCKET, Key: key, ContentType: contentType });
  const url = await getSignedUrl(s3Client, command, { expiresIn: EXPIRY });
  return url;
}

async function deleteS3Object(key) {
  logger.info(`deleteS3Object: key=${key}`, { label: 'upload.service' });
  const command = new DeleteObjectCommand({ Bucket: BUCKET, Key: key });
  await s3Client.send(command);
  logger.info(`deleteS3Object: deleted ${key}`, { label: 'upload.service' });
}

function buildPublicUrl(key) {
  return `https://${BUCKET}.s3.${REGION}.amazonaws.com/${key}`;
}

module.exports = { generatePresignedPutUrl, deleteS3Object, buildPublicUrl };
