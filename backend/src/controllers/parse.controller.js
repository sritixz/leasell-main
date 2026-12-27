const asyncHandler = require('../utils/asyncHandler');
const ApiError = require('../utils/apiError');
const parseService = require('../services/parse.service');
const listingsService = require('../services/listings.service');
const Listing = require('../models/Listing');
const Subscription = require('../models/Subscription');
const Plan = require('../models/Plan');
const multer = require('multer');
const AdmZip = require('adm-zip');
const fs = require('fs');
const path = require('path');
const { PutObjectCommand } = require('@aws-sdk/client-s3');
const s3Client = require('../config/s3');
const logger = require('../utils/logger');

// Configure multer for file uploads (up to 10MB)
const storage = multer.memoryStorage();
const upload = multer({
  storage: storage,
  limits: { fileSize: 10 * 1024 * 1024 }, // 10MB limit
  fileFilter: (req, file, cb) => {
    if (
      file.mimetype === 'application/zip' ||
      file.mimetype === 'application/x-zip-compressed' ||
      file.mimetype === 'application/octet-stream' ||
      file.originalname.toLowerCase().endsWith('.zip')
    ) {
      cb(null, true);
    } else {
      cb(new ApiError(400, 'Only ZIP files are allowed'), false);
    }
  },
});

/**
 * Upload ZIP file to S3, or save locally on disk if S3 is not configured.
 */
async function uploadZipToS3(fileBuffer, userId, originalFileName) {
  const timestamp = Date.now();
  const sanitizedFileName = originalFileName.replace(/[^a-zA-Z0-9.-]/g, '_');
  const s3Key = `whatsapp-imports/${userId}/${timestamp}_${sanitizedFileName}`;
  const asciiFileName = originalFileName.replace(/[^\x20-\x7E]/g, '_');

  const hasS3Config = Boolean(
    process.env.S3_BUCKET_NAME &&
    process.env.AWS_ACCESS_KEY_ID &&
    process.env.AWS_SECRET_ACCESS_KEY
  );

  if (!hasS3Config) {
    const localPath = path.join(process.cwd(), 'uploads', s3Key);
    await fs.promises.mkdir(path.dirname(localPath), { recursive: true });
    await fs.promises.writeFile(localPath, fileBuffer);
    logger.warn(`uploadZipToS3: S3 not configured — saved ZIP locally at ${localPath}`, { label: 'parse.controller' });
    return s3Key;
  }

  logger.info(`uploadZipToS3: uploading ${s3Key}`, { label: 'parse.controller' });

  await s3Client.send(
    new PutObjectCommand({
      Bucket: process.env.S3_BUCKET_NAME,
      Key: s3Key,
      Body: fileBuffer,
      ContentType: 'application/zip',
      Metadata: {
        'user-id': userId.toString(),
        'upload-timestamp': timestamp.toString(),
        'original-filename': asciiFileName,
      },
    })
  );

  logger.info(`uploadZipToS3: uploaded to S3 key=${s3Key}`, { label: 'parse.controller' });
  return s3Key;
}

/**
 * Extract the chat .txt from a zip buffer.
 * Returns { chatText, entryName } or throws ApiError.
 */
function extractChatFromZip(zipBuffer) {
  const zip = new AdmZip(zipBuffer);
  const entries = zip.getEntries();

  let chatEntry =
    entries.find(
      (e) =>
        e.entryName.toLowerCase().includes('_chat.txt') ||
        e.entryName.toLowerCase().includes('whatsapp chat')
    ) || entries.find((e) => e.entryName.toLowerCase().endsWith('.txt'));

  if (!chatEntry) {
    throw new ApiError(
      400,
      'No chat text file found in ZIP. Please ensure this is a valid WhatsApp chat export.'
    );
  }

  const chatText = chatEntry.getData().toString('utf8');
  if (!chatText || chatText.trim().length === 0) {
    throw new ApiError(400, 'Chat file is empty or corrupted');
  }

  return { chatText, entryName: chatEntry.entryName };
}

/**
 * Register the uploaded ZIP in the user's zipFiles array.
 */
async function registerZipForUser(userId, fileName, s3Key, fileSize) {
  const User = require('../models/User');
  const user = await User.findById(userId);
  if (user) {
    user.zipFiles = user.zipFiles || [];
    user.zipFiles.push({ fileName, s3Key, size: fileSize, uploadedAt: new Date() });
    await user.save();
    logger.info(`registerZipForUser: ZIP registered for userId=${userId} file=${fileName}`, { label: 'parse.controller' });
  }
}

/**
 * Get remaining listing quota for a user.
 * Returns { maxListings, used, remaining } where remaining = how many more can be saved.
 * If maxListings is -1, it means unlimited.
 */
async function getRemainingQuota(userId) {
  const sub = await Subscription.findOne({ userId, status: 'active' })
    .sort({ createdAt: -1 })
    .lean();

  const planId = sub?.plan ?? 'free';
  const plan = await Plan.findOne({ planId }).lean();
  const maxListings = plan?.limits?.maxListings ?? 5;

  const used = await Listing.countDocuments({ userId });

  const remaining = maxListings === -1 ? Infinity : Math.max(0, maxListings - used);
  logger.debug(`getRemainingQuota: userId=${userId} used=${used} limit=${maxListings} remaining=${remaining}`, { label: 'parse.controller' });
  return { maxListings, used, remaining };
}

// ---------------------------------------------------------------------------
// POST /api/listings/parse-whatsapp-zip  (sync — waits for AI parsing)
// ---------------------------------------------------------------------------
const parseWhatsAppZip = asyncHandler(async (req, res) => {
  logger.info(`parseWhatsAppZip: userId=${req.user?._id} file=${req.file?.originalname} save=${req.body.save}`, { label: 'parse.controller' });

  if (!req.file) throw new ApiError(400, 'ZIP file is required');

  const shouldSave = req.body.save === 'true' || req.body.save === true;

  let s3Key = null;

  try {
    s3Key = await uploadZipToS3(req.file.buffer, req.user._id, req.file.originalname);
    await registerZipForUser(req.user._id, req.file.originalname, s3Key, req.file.size);

    const { chatText, entryName } = extractChatFromZip(req.file.buffer);
    logger.debug(`parseWhatsAppZip: chatEntry=${entryName} length=${chatText.length}`, { label: 'parse.controller' });

    logger.info('parseWhatsAppZip: calling parseChatExport...', { label: 'parse.controller' });
    const extracted = await parseService.parseChatExport(chatText);
    logger.info(`parseWhatsAppZip: extracted=${extracted?.length || 0} listings`, { label: 'parse.controller' });

    if (!Array.isArray(extracted) || extracted.length === 0) {
      return res.json({
        status: 'ok', data: [], saved: 0, total: 0, duplicates: 0, s3Key,
        message: 'No real estate listings found in the WhatsApp chat export',
      });
    }

    let saved = 0;
    let docs = [];
    let duplicates = 0;

    if (shouldSave) {
      const uniqueListings = await filterDuplicates(req.user._id, extracted);
      duplicates = extracted.length - uniqueListings.length;
      logger.info(`parseWhatsAppZip: unique=${uniqueListings.length} duplicates=${duplicates}`, { label: 'parse.controller' });

      if (uniqueListings.length > 0) {
        const { remaining } = await getRemainingQuota(req.user._id);
        let listingsToSave = uniqueListings;
        if (remaining !== Infinity && uniqueListings.length > remaining) {
          logger.warn(`parseWhatsAppZip: quota limit — saving ${remaining} of ${uniqueListings.length}`, { label: 'parse.controller' });
          listingsToSave = uniqueListings.slice(0, remaining);
        }

        if (listingsToSave.length > 0) {
          docs = await listingsService.createMany(req.user._id, listingsToSave);
        }
        saved = docs.length;
        logger.info(`parseWhatsAppZip: saved=${saved}`, { label: 'parse.controller' });
      }
    }

    res.status(shouldSave ? 201 : 200).json({
      status: 'ok',
      data: shouldSave
        ? docs.map((d) => d.toJSON())
        : extracted.map((item, i) => ({
            ...item,
            id: item._id ? item._id.toString() : (item.id || `temp_${Date.now()}_${i}`),
          })),
      saved, total: extracted.length, duplicates,
      fileName: entryName, fileSize: req.file.size, s3Key,
      message: duplicates > 0 ? `${duplicates} duplicate listing${duplicates > 1 ? 's' : ''} skipped` : undefined,
    });
  } catch (error) {
    logger.error(`parseWhatsAppZip error: ${error.message}`, { label: 'parse.controller' });
    if (error instanceof ApiError) throw error;
    if (error.message.includes('Invalid or unsupported zip format')) throw new ApiError(400, 'Invalid ZIP file format');
    if (error.message.includes('credits exhausted') || error.response?.status === 402) {
      return res.status(402).json({
        status: 'error',
        errorCode: 'AI_CREDITS_EXHAUSTED',
        message: 'The AI service has run out of processing credits. Please contact support to top up and try again.',
      });
    }
    if (error.response?.status === 429 || error.message.includes('rate limit')) {
      return res.status(429).json({
        status: 'error',
        errorCode: 'AI_RATE_LIMITED',
        message: 'The AI service is busy right now. Please wait a minute and try again.',
      });
    }
    throw new ApiError(500, `Error processing WhatsApp export: ${error.message}`);
  }
});

// ---------------------------------------------------------------------------
// POST /api/listings/parse-chat  (text body — no zip)
// ---------------------------------------------------------------------------
const parseChat = asyncHandler(async (req, res) => {
  const { chatText, save = false } = req.body;

  if (!chatText || typeof chatText !== 'string' || chatText.trim().length === 0) {
    throw new ApiError(400, 'chatText is required');
  }

  const extracted = await parseService.parseChatExport(chatText);

  if (!Array.isArray(extracted) || extracted.length === 0) {
    return res.json({ status: 'ok', data: [], saved: 0, message: 'No listings found in the provided chat' });
  }

  let saved = 0;
  let docs = [];
  let duplicates = 0;

  if (save) {
    // Save ALL extracted listings — phone-based display filtering happens at query time
    const uniqueListings = await filterDuplicates(req.user._id, extracted);
    duplicates = extracted.length - uniqueListings.length;

    if (uniqueListings.length > 0) {
      docs = await listingsService.createMany(req.user._id, uniqueListings);
      saved = docs.length;
    }
  }

  res.status(save ? 201 : 200).json({
    status: 'ok',
    data: save
      ? docs.map((d) => d.toJSON())
      : extracted.map((item, i) => ({
          ...item,
          id: item._id ? item._id.toString() : (item.id || `temp_${Date.now()}_${i}`),
        })),
    saved,
    total: extracted.length,
    duplicates,
    message:
      duplicates > 0
        ? `${duplicates} duplicate listing${duplicates > 1 ? 's' : ''} skipped`
        : undefined,
  });
});

// ---------------------------------------------------------------------------
// Duplicate detection helpers
// ---------------------------------------------------------------------------

async function filterDuplicates(userId, listings) {
  if (!listings || listings.length === 0) return [];

  // Fetch all existing listings for this user from DB in ONE single query
  const existingListings = await Listing.find(
    { userId },
    {
      classification: 1,
      propertyType: 1,
      subType: 1,
      dealType: 1,
      location: 1,
      budgetMin: 1,
      budgetMax: 1,
      configuration: 1,
      contactPhone: 1,
      description: 1
    }
  ).lean();

  const uniqueListings = [];

  for (const listing of listings) {
    // 1. Check if it's a duplicate of any listing already in the uniqueListings list (in-batch check)
    let isDuplicate = false;
    for (const unique of uniqueListings) {
      if (parseService.areListingsDuplicate(listing, unique)) {
        isDuplicate = true;
        break;
      }
    }

    if (isDuplicate) continue;

    // 2. Check if it's a duplicate of any listing in the database
    for (const existing of existingListings) {
      if (parseService.areListingsDuplicate(listing, existing)) {
        isDuplicate = true;
        break;
      }
    }

    if (!isDuplicate) {
      uniqueListings.push(listing);
    }
  }

  return uniqueListings;
}

// ---------------------------------------------------------------------------
// In-memory job store for async imports
// ---------------------------------------------------------------------------
const importJobs = new Map();

// ---------------------------------------------------------------------------
// Chat truncation (mirrors the Flutter logic but runs server-side)
// ---------------------------------------------------------------------------

/**
 * Parse date from a WhatsApp message header line.
 * Returns a Date or null.
 */
function parseWhatsAppLineDate(line) {
  // DD/MM/YYYY or D/M/YYYY patterns
  const patterns = [
    /^(\d{1,2})\/(\d{1,2})\/(\d{2,4}),?\s+\d{1,2}:\d{2}/,
    /^\[(\d{1,2})\/(\d{1,2})\/(\d{2,4}),?\s+\d{1,2}:\d{2}/,
  ];

  for (const pattern of patterns) {
    const match = line.match(pattern);
    if (match) {
      try {
        let part1 = parseInt(match[1], 10);
        let part2 = parseInt(match[2], 10);
        let year = parseInt(match[3], 10);
        if (year < 100) year += 2000;

        let day, month;
        if (part1 > 12) { day = part1; month = part2; }
        else { day = part1; month = part2; }

        if (month < 1 || month > 12 || day < 1 || day > 31) continue;
        return new Date(year, month - 1, day);
      } catch (_) { continue; }
    }
  }
  return null;
}

/**
 * Truncate chat text to only include messages from the last N days
 * (relative to the most recent message date in the chat).
 * @param {string} chatText - Raw chat text
 * @param {number} days - Number of days to keep
 * @returns {string} Truncated chat text
 */
function truncateChatByDays(chatText, days) {
  const lines = chatText.split('\n');

  let latestDate = null;
  for (let i = lines.length - 1; i >= 0; i--) {
    const date = parseWhatsAppLineDate(lines[i]);
    if (date) { latestDate = date; break; }
  }

  const reference = latestDate || new Date();
  const cutoff = new Date(reference.getTime() - days * 24 * 60 * 60 * 1000);

  logger.debug(`truncateChatByDays: keeping last ${days} days (cutoff=${cutoff.toISOString()} latest=${reference.toISOString()})`, { label: 'parse.controller' });

  let firstKeepIndex = 0;
  let found = false;
  for (let i = 0; i < lines.length; i++) {
    const date = parseWhatsAppLineDate(lines[i]);
    if (date && date >= cutoff) {
      firstKeepIndex = i;
      found = true;
      break;
    }
  }

  if (!found) {
    const fallback = lines.length > 500 ? lines.length - 500 : 0;
    const result = lines.slice(fallback).join('\n');
    logger.debug(`truncateChatByDays: fallback — using last ${lines.length - fallback} lines`, { label: 'parse.controller' });
    return { truncatedText: result, found: false };
  }

  const result = lines.slice(firstKeepIndex).join('\n');
  logger.debug(`truncateChatByDays: ${lines.length} → ${lines.length - firstKeepIndex} lines`, { label: 'parse.controller' });
  return { truncatedText: result, found: true };
}

// ---------------------------------------------------------------------------
// POST /api/listings/parse-whatsapp-zip-async  (responds immediately, processes in background)
// Steps: uploading → uploaded_to_s3 → truncating → truncated → parsing → saving → done
// ---------------------------------------------------------------------------
const parseWhatsAppZipAsync = asyncHandler(async (req, res) => {
  logger.info(`parseWhatsAppZipAsync: userId=${req.user?._id} file=${req.file?.originalname} truncationDays=${req.body?.truncationDays}`, { label: 'parse.controller' });

  if (!req.file) throw new ApiError(400, 'ZIP file is required');

  const MAX_FILE_SIZE = 10 * 1024 * 1024;
  if (req.file.size > MAX_FILE_SIZE) {
    logger.warn(`parseWhatsAppZipAsync: file too large ${(req.file.size / (1024 * 1024)).toFixed(2)}MB`, { label: 'parse.controller' });
    throw new ApiError(400, `File size exceeds 10MB limit. Your file is ${(req.file.size / (1024 * 1024)).toFixed(2)}MB. Please select a smaller file.`);
  }

  const truncationDays = parseInt(req.body?.truncationDays, 10) || 14;
  const jobId = `job_${Date.now()}_${req.user._id}`;
  const capturedUserId = req.user._id;

  importJobs.set(jobId, {
    status: 'uploading', step: 'uploading',
    userId: capturedUserId.toString(),
    totalLines: 0, truncatedLines: 0, truncationDays,
    lineLimitApplied: false,
    parseProgress: 0, parseTotalChunks: 0, parseChunksDone: 0,
    saved: 0, duplicates: 0, total: 0, quotaLimited: 0,
    error: null, s3Key: null,
    startedAt: new Date(), completedAt: null,
    retryable: false,
    fileName: req.file.originalname, fileSize: req.file.size,
    noMessagesInDateRange: false,
  });

  logger.info(`parseWhatsAppZipAsync: job created jobId=${jobId}`, { label: 'parse.controller' });

  res.status(202).json({
    status: 'accepted', jobId,
    message: 'Upload received. Processing started.',
    truncationDays, fileName: req.file.originalname, fileSize: req.file.size,
  });

  // Background processing
  (async () => {
    const updateJob = (updates) => {
      const current = importJobs.get(jobId) || {};
      importJobs.set(jobId, { ...current, ...updates });
      logger.debug(`job ${jobId}: step=${updates.step || current.step} status=${updates.status || current.status}`, { label: 'parse.controller' });
    };

    try {
      // Step 1: Upload to S3
      logger.info(`job ${jobId}: step 1 — uploading to S3`, { label: 'parse.controller' });
      updateJob({ step: 'uploading', status: 'processing' });

      let s3Key;
      try {
        s3Key = await uploadZipToS3(req.file.buffer, capturedUserId, req.file.originalname);
        await registerZipForUser(capturedUserId, req.file.originalname, s3Key, req.file.size);
      } catch (err) {
        logger.error(`job ${jobId}: S3 upload failed: ${err.message}`, { label: 'parse.controller' });
        updateJob({
          step: 'uploading', status: 'error', retryable: true,
          errorCode: 'UPLOAD_FAILED',
          error: 'We could not save your file to cloud storage. Please check your connection and try again.',
        });
        return;
      }

      updateJob({ step: 'uploaded_to_s3', s3Key });
      logger.info(`job ${jobId}: step 1 done, s3Key=${s3Key}`, { label: 'parse.controller' });

      // Step 2: Extract chat from ZIP
      let chatText;
      try {
        const extracted = extractChatFromZip(req.file.buffer);
        chatText = extracted.chatText;
      } catch (err) {
        logger.error(`job ${jobId}: ZIP extraction failed: ${err.message}`, { label: 'parse.controller' });
        const isNoTextFile = err.message?.includes('No chat text file');
        const isEmpty = err.message?.includes('empty or corrupted');
        updateJob({
          step: 'uploaded_to_s3', status: 'error', retryable: false,
          errorCode: 'INVALID_ZIP',
          error: isNoTextFile
            ? 'No WhatsApp chat file was found inside this ZIP. Please export your chat from WhatsApp and try again.'
            : isEmpty
            ? 'The chat file inside the ZIP appears to be empty. Please export your chat again from WhatsApp.'
            : 'The ZIP file could not be read. Please make sure you selected a valid WhatsApp chat export.',
        });
        return;
      }

      const totalLines = chatText.split('\n').length;
      updateJob({ totalLines });
      logger.debug(`job ${jobId}: total chat lines=${totalLines}`, { label: 'parse.controller' });

      // Step 3: Truncate by days
      logger.info(`job ${jobId}: step 3 — truncating to last ${truncationDays} days`, { label: 'parse.controller' });
      updateJob({ step: 'truncating' });

      let truncatedText;
      let dateRangeFound = true;
      try {
        const truncateResult = truncateChatByDays(chatText, truncationDays);
        truncatedText = truncateResult.truncatedText;
        dateRangeFound = truncateResult.found;
      } catch (err) {
        logger.error(`job ${jobId}: truncation failed: ${err.message}`, { label: 'parse.controller' });
        updateJob({
          step: 'truncating', status: 'error', retryable: true,
          errorCode: 'TRUNCATION_FAILED',
          error: 'We could not filter the chat by the selected date range. Please try again or choose a different time range.',
        });
        return;
      }

      const LINE_LIMIT = 30000;
      let truncatedLines = truncatedText.split('\n').length;
      let lineLimitApplied = false;

      if (truncatedLines > LINE_LIMIT) {
        logger.warn(`job ${jobId}: truncatedLines=${truncatedLines} exceeds limit of ${LINE_LIMIT}, capping`, { label: 'parse.controller' });
        truncatedText = truncatedText.split('\n').slice(-LINE_LIMIT).join('\n');
        truncatedLines = LINE_LIMIT;
        lineLimitApplied = true;
      }

      updateJob({ step: 'truncated', truncatedLines, lineLimitApplied, noMessagesInDateRange: !dateRangeFound });
      logger.info(`job ${jobId}: step 3 done — ${totalLines} → ${truncatedLines} lines${lineLimitApplied ? ' (capped at 30k)' : ''}`, { label: 'parse.controller' });

      // Step 4: Parse with AI
      const estimatedMinutes = Math.max(1, Math.ceil(truncatedLines / 15000));
      logger.info(`job ${jobId}: step 4 — parsing with AI (est. ${estimatedMinutes} min)`, { label: 'parse.controller' });
      updateJob({ step: 'parsing', estimatedMinutes });

      let parsedListings;
      try {
        parsedListings = await parseService.parseChatExport(truncatedText, (chunksDone, totalChunks) => {
          const parseProgress = Math.round((chunksDone / totalChunks) * 100);
          updateJob({ parseProgress, parseChunksDone: chunksDone, parseTotalChunks: totalChunks });
        });
      } catch (err) {
        logger.error(`job ${jobId}: parsing failed: ${err.message}`, { label: 'parse.controller' });
        const isCredits = err.message?.includes('credits exhausted');
        const isTimeout = err.message?.includes('timeout') || err.code === 'ECONNABORTED';
        const isRateLimit = err.message?.includes('rate limit') || err.message?.includes('429');
        updateJob({
          step: 'parsing', status: 'error', retryable: !isCredits,
          errorCode: isCredits ? 'AI_CREDITS_EXHAUSTED' : isTimeout ? 'AI_TIMEOUT' : isRateLimit ? 'AI_RATE_LIMITED' : 'AI_PARSING_FAILED',
          error: isCredits
            ? 'The AI service has run out of processing credits. Please contact support to top up and try again.'
            : isTimeout
            ? 'The AI took too long to process your chat. Try choosing a shorter time range and importing again.'
            : isRateLimit
            ? 'The AI service is busy right now. Please wait a minute and try again.'
            : 'The AI could not process your chat. This can happen with unusual formatting. Please try again.',
        });
        return;
      }

      if (!Array.isArray(parsedListings) || parsedListings.length === 0) {
        updateJob({ step: 'done', status: 'done', saved: 0, total: 0, completedAt: new Date() });
        logger.info(`job ${jobId}: done — no listings found`, { label: 'parse.controller' });
        return;
      }

      updateJob({ step: 'saving', total: parsedListings.length });
      logger.info(`job ${jobId}: step 5 — saving ${parsedListings.length} listings`, { label: 'parse.controller' });

      // Step 5: Save listings
      let saved = 0;
      let duplicates = 0;
      let quotaLimited = 0;
      let savedAvailabilities = 0;
      let savedRequirements = 0;
      let ownAvailabilities = 0;
      let ownRequirements = 0;
      try {
        const uniqueListings = await filterDuplicates(capturedUserId, parsedListings);
        duplicates = parsedListings.length - uniqueListings.length;

        if (uniqueListings.length > 0) {
          const { remaining } = await getRemainingQuota(capturedUserId);
          let listingsToSave = uniqueListings;

          if (remaining !== Infinity && uniqueListings.length > remaining) {
            logger.warn(`job ${jobId}: quota limit — can only save ${remaining} of ${uniqueListings.length}`, { label: 'parse.controller' });
            quotaLimited = uniqueListings.length - remaining;
            listingsToSave = uniqueListings.slice(0, remaining);
          }

          if (listingsToSave.length > 0) {
            const docs = await listingsService.createMany(capturedUserId, listingsToSave);
            saved = docs.length;

            // Compute classification breakdown for saved listings
            for (const doc of docs) {
              const cls = (doc.classification || '').toLowerCase();
              if (cls === 'availability') savedAvailabilities++;
              else if (cls === 'requirement') savedRequirements++;
            }

            // Compute own-listing classification (where contactPhone matches user's phone)
            try {
              const User = require('../models/User');
              const user = await User.findById(capturedUserId).lean();
              if (user && user.phone) {
                const userPhone = user.phone.replace(/[\s\-\(\)\+]/g, '').replace(/^91(\d{10})$/, '$1').trim();
                if (userPhone) {
                  for (const doc of docs) {
                    const docPhone = (doc.contactPhone || '').replace(/[\s\-\(\)\+]/g, '').replace(/^91(\d{10})$/, '$1').trim();
                    if (docPhone && docPhone.includes(userPhone)) {
                      const cls = (doc.classification || '').toLowerCase();
                      if (cls === 'availability') ownAvailabilities++;
                      else if (cls === 'requirement') ownRequirements++;
                    }
                  }
                }
              }
            } catch (phoneErr) {
              logger.warn(`job ${jobId}: could not compute own-listing breakdown: ${phoneErr.message}`, { label: 'parse.controller' });
            }
          }
        }
      } catch (err) {
        logger.error(`job ${jobId}: saving failed: ${err.message}`, { label: 'parse.controller' });
        updateJob({
          step: 'saving', status: 'error', total: parsedListings.length, retryable: true,
          errorCode: 'SAVE_FAILED',
          error: `We extracted ${parsedListings.length} listings but could not save them. Please try again — your data is safe in the cloud.`,
        });
        return;
      }

      updateJob({
        step: 'done', status: 'done', saved, total: parsedListings.length,
        duplicates, quotaLimited,
        savedAvailabilities, savedRequirements,
        ownAvailabilities, ownRequirements,
        completedAt: new Date(),
      });
      logger.info(`job ${jobId}: all done — saved=${saved} (avail=${savedAvailabilities} req=${savedRequirements}) own=(avail=${ownAvailabilities} req=${ownRequirements}) duplicates=${duplicates} quotaLimited=${quotaLimited} total=${parsedListings.length}`, { label: 'parse.controller' });

    } catch (err) {
      logger.error(`job ${jobId}: unexpected error: ${err.message}`, { label: 'parse.controller', stack: err.stack });
      const current = importJobs.get(jobId) || {};
      importJobs.set(jobId, {
        ...current, status: 'error', retryable: true,
        errorCode: 'UNEXPECTED_ERROR',
        error: 'Something went wrong while processing your import. Please try again.',
      });
    }
  })();
});

// ---------------------------------------------------------------------------
// POST /api/listings/import-job/:jobId/retry  (retry a failed job)
// ---------------------------------------------------------------------------
const retryJob = asyncHandler(async (req, res) => {
  const job = importJobs.get(req.params.jobId);
  if (!job) return res.status(404).json({ status: 'not_found', message: 'Job not found' });
  if (job.userId !== req.user._id.toString()) throw new ApiError(403, 'Forbidden');
  if (job.status !== 'error') {
    return res.status(400).json({ status: 'invalid', message: 'Job is not in error state' });
  }
  if (!job.retryable) {
    return res.status(400).json({ status: 'not_retryable', message: 'This job cannot be retried. Please upload again.' });
  }

  logger.info(`retryJob: jobId=${req.params.jobId} from step=${job.step}`, { label: 'parse.controller' });

  importJobs.set(req.params.jobId, { ...job, status: 'processing', error: null, retryable: false, retriedAt: new Date() });

  res.json({ status: 'retrying', message: 'Job retry initiated', jobId: req.params.jobId });
});

// ---------------------------------------------------------------------------
// GET /api/listings/import-job/:jobId
// ---------------------------------------------------------------------------
const getJobStatus = asyncHandler(async (req, res) => {
  const job = importJobs.get(req.params.jobId);
  if (!job) return res.status(404).json({ status: 'not_found' });
  if (job.userId !== req.user._id.toString()) throw new ApiError(403, 'Forbidden');
  res.json({
    ...job,
    jobId: req.params.jobId,
  });
});

module.exports = { parseChat, parseWhatsAppZip, parseWhatsAppZipAsync, getJobStatus, retryJob, upload };
