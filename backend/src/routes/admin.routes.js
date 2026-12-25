const express = require('express');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const Listing = require('../models/Listing');
const Match = require('../models/Match');
const Subscription = require('../models/Subscription');
const Plan = require('../models/Plan');
const ApiError = require('../utils/apiError');
const asyncHandler = require('../utils/asyncHandler');

const router = express.Router();

// ── Admin JWT middleware ──────────────────────────────────────────────────────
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

// ── POST /api/admin/login ─────────────────────────────────────────────────────
router.post('/login', asyncHandler(async (req, res) => {
  const { email, password } = req.body;
  if (
    email !== process.env.ADMIN_EMAIL ||
    password !== process.env.ADMIN_PASSWORD
  ) {
    throw new ApiError(401, 'Invalid admin credentials');
  }
  const token = jwt.sign({ role: 'admin' }, process.env.JWT_SECRET, {
    expiresIn: '1d',
  });
  res.json({ status: 'ok', token });
}));

// ── All routes below require admin JWT ───────────────────────────────────────
router.use(verifyAdmin);

// Dashboard stats
router.get('/stats', asyncHandler(async (req, res) => {
  const [users, listings, matches] = await Promise.all([
    User.countDocuments(),
    Listing.countDocuments(),
    Match.countDocuments(),
  ]);
  res.json({ status: 'ok', data: { users, listings, matches } });
}));

// Users
router.get('/users', asyncHandler(async (req, res) => {
  const page = parseInt(req.query.page) || 1;
  const limit = parseInt(req.query.limit) || 20;
  const skip = (page - 1) * limit;
  const [users, total] = await Promise.all([
    User.find().select('-password').sort({ createdAt: -1 }).skip(skip).limit(limit),
    User.countDocuments(),
  ]);

  // Attach active subscription info to each user
  const userIds = users.map((u) => u._id);
  const subscriptions = await Subscription.find({
    userId: { $in: userIds },
    status: 'active',
  }).select('userId plan status startDate nextBillingDate amount');

  const subMap = {};
  subscriptions.forEach((s) => {
    subMap[s.userId.toString()] = s;
  });

  const data = users.map((u) => ({
    ...u.toObject(),
    subscription: subMap[u._id.toString()] || null,
  }));

  res.json({ status: 'ok', data, total, page, pages: Math.ceil(total / limit) });
}));

router.delete('/users/:id', asyncHandler(async (req, res) => {
  await User.findByIdAndDelete(req.params.id);
  res.json({ status: 'ok', message: 'User deleted' });
}));

// Assign plan to a user (creates or updates subscription)
router.post('/users/:id/assign-plan', asyncHandler(async (req, res) => {
  const { plan } = req.body;
  const validPlans = ['free', 'premium_999', 'premium_1999'];
  if (!validPlans.includes(plan)) {
    throw new ApiError(400, `Invalid plan. Must be one of: ${validPlans.join(', ')}`);
  }

  const user = await User.findById(req.params.id);
  if (!user) throw new ApiError(404, 'User not found');

  const planDetails = await Plan.findOne({ planId: plan });
  const amount = planDetails?.price || 0;

  const startDate = new Date();
  const nextBillingDate = plan === 'free' ? null : new Date(startDate.getFullYear(), startDate.getMonth() + 1, startDate.getDate());

  // Cancel any existing active subscription first
  await Subscription.updateMany(
    { userId: req.params.id, status: 'active' },
    { $set: { status: 'cancelled', cancelledAt: new Date() } }
  );

  let sub = null;
  if (plan !== 'free') {
    sub = await Subscription.create({
      userId: req.params.id,
      plan,
      status: 'active',
      amount,
      startDate,
      nextBillingDate,
    });
  }

  res.json({ status: 'ok', message: `Plan updated to ${plan}`, data: sub });
}));

// Get user zip files
router.get('/users/:id/zip-files', asyncHandler(async (req, res) => {
  const user = await User.findById(req.params.id).select('zipFiles fullName email');
  if (!user) throw new ApiError(404, 'User not found');
  res.json({ status: 'ok', data: { user: { id: user._id, fullName: user.fullName, email: user.email }, zipFiles: user.zipFiles || [] } });
}));

// Get all users with zip files
router.get('/users-zip-files', asyncHandler(async (req, res) => {
  const page = parseInt(req.query.page) || 1;
  const limit = parseInt(req.query.limit) || 20;
  const skip = (page - 1) * limit;
  
  const [data, total] = await Promise.all([
    User.find({ 'zipFiles.0': { $exists: true } })
      .select('fullName email phone rera role zipFiles createdAt')
      .sort({ createdAt: -1 })
      .skip(skip)
      .limit(limit),
    User.countDocuments({ 'zipFiles.0': { $exists: true } }),
  ]);
  
  res.json({ status: 'ok', data, total, page, pages: Math.ceil(total / limit) });
}));

// Download zip file (generate presigned URL)
router.get('/download-zip/:s3Key(*)', asyncHandler(async (req, res) => {
  const { GetObjectCommand } = require('@aws-sdk/client-s3');
  const { getSignedUrl } = require('@aws-sdk/s3-request-presigner');
  const s3Client = require('../config/s3');
  
  const s3Key = decodeURIComponent(req.params.s3Key);
  const BUCKET = process.env.S3_BUCKET_NAME;
  const REGION = process.env.AWS_REGION || 'ap-south-1';
  
  const command = new GetObjectCommand({
    Bucket: BUCKET,
    Key: s3Key,
  });
  
  const url = await getSignedUrl(s3Client, command, { expiresIn: 3600 });
  res.json({ status: 'ok', data: { downloadUrl: url } });
}));

// Listings
router.get('/listings', asyncHandler(async (req, res) => {
  const page = parseInt(req.query.page) || 1;
  const limit = parseInt(req.query.limit) || 20;
  const skip = (page - 1) * limit;
  const [data, total] = await Promise.all([
    Listing.find().populate('userId', 'fullName email').sort({ createdAt: -1 }).skip(skip).limit(limit),
    Listing.countDocuments(),
  ]);
  res.json({ status: 'ok', data, total, page, pages: Math.ceil(total / limit) });
}));

router.delete('/listings/:id', asyncHandler(async (req, res) => {
  await Listing.findByIdAndDelete(req.params.id);
  res.json({ status: 'ok', message: 'Listing deleted' });
}));

// Leads — computed match results (≥65% cross-user matches shown to users as "leads")
router.get('/leads', asyncHandler(async (req, res) => {
  const page = parseInt(req.query.page) || 1;
  const limit = parseInt(req.query.limit) || 20;
  const skip = (page - 1) * limit;
  const [data, total] = await Promise.all([
    Match.find().populate('userId', 'fullName email').sort({ barPercent: -1, createdAt: -1 }).skip(skip).limit(limit),
    Match.countDocuments(),
  ]);
  res.json({ status: 'ok', data, total, page, pages: Math.ceil(total / limit) });
}));

router.delete('/leads/:id', asyncHandler(async (req, res) => {
  await Match.findByIdAndDelete(req.params.id);
  res.json({ status: 'ok', message: 'Lead deleted' });
}));

// Matches — enriched with source + matched listing details
router.get('/matches', asyncHandler(async (req, res) => {
  const page = parseInt(req.query.page) || 1;
  const limit = parseInt(req.query.limit) || 20;
  const skip = (page - 1) * limit;

  // Filter support
  const filter = {};
  if (req.query.userId) filter.userId = req.query.userId;
  if (req.query.minPercent) filter.barPercent = { $gte: parseFloat(req.query.minPercent) / 100 };
  if (req.query.interested === 'true') filter.interestedSelected = true;
  if (req.query.viewed === 'false') filter.viewed = { $ne: true };

  const [matches, total] = await Promise.all([
    Match.find(filter)
      .populate('userId', 'fullName email phone')
      .sort({ barPercent: -1, createdAt: -1 })
      .skip(skip)
      .limit(limit)
      .lean(),
    Match.countDocuments(filter),
  ]);

  // Populate source listings in bulk
  const sourceIds = [...new Set(matches.map((m) => m.sourceId?.toString()).filter(Boolean))];
  const sourceListings = await Listing.find({ _id: { $in: sourceIds } })
    .populate('userId', 'fullName email phone')
    .lean();
  const sourceMap = {};
  sourceListings.forEach((l) => { sourceMap[l._id.toString()] = l; });

  // Populate matched listings in bulk (prefer snapshot, fallback to DB)
  const matchedIds = [...new Set(matches.map((m) => m.matchedId?.toString()).filter(Boolean))];
  const matchedListings = await Listing.find({ _id: { $in: matchedIds } })
    .populate('userId', 'fullName email phone')
    .lean();
  const matchedMap = {};
  matchedListings.forEach((l) => { matchedMap[l._id.toString()] = l; });

  const data = matches.map((m) => {
    const sourceFromDb = sourceMap[m.sourceId?.toString()] || null;
    const matchedFromDb = matchedMap[m.matchedId?.toString()] || null;

    // snapshot may be {} (empty) for old records — treat that as no snapshot
    const hasSnapshot = m.snapshot && typeof m.snapshot === 'object' && Object.keys(m.snapshot).length > 0;

    return {
      ...m,
      sourceListing: sourceFromDb,
      matchedListing: matchedFromDb || (hasSnapshot ? m.snapshot : null),
    };
  });

  res.json({ status: 'ok', data, total, page, pages: Math.ceil(total / limit) });
}));

router.delete('/matches/:id', asyncHandler(async (req, res) => {
  await Match.findByIdAndDelete(req.params.id);
  res.json({ status: 'ok', message: 'Match deleted' });
}));

// ── Billing ───────────────────────────────────────────────────────────────────

router.get('/billing/stats', asyncHandler(async (req, res) => {
  const subs = await Subscription.find();
  const active = subs.filter((s) => s.status === 'active');
  const mrr = active.reduce((a, s) => a + (s.amount || 0), 0);
  const totalRevenue = subs.reduce((a, s) => a + (s.amount || 0), 0);
  const churnCount = subs.filter((s) => s.status === 'cancelled').length;
  const churnRate = subs.length > 0 ? ((churnCount / subs.length) * 100).toFixed(1) : '0.0';
  res.json({ status: 'ok', data: { mrr, totalRevenue, activeCount: active.length, churnRate } });
}));

router.get('/billing/subscribers', asyncHandler(async (req, res) => {
  const page = parseInt(req.query.page) || 1;
  const limit = parseInt(req.query.limit) || 20;
  const skip = (page - 1) * limit;
  const [data, total] = await Promise.all([
    Subscription.find().populate('userId', 'fullName email').sort({ createdAt: -1 }).skip(skip).limit(limit),
    Subscription.countDocuments(),
  ]);
  res.json({ status: 'ok', data, total, page, pages: Math.ceil(total / limit) });
}));

router.patch('/billing/subscribers/:id', asyncHandler(async (req, res) => {
  const { action, plan } = req.body;
  const sub = await Subscription.findById(req.params.id);
  if (!sub) throw new ApiError(404, 'Subscription not found');
  if (action === 'cancel') {
    sub.status = 'cancelled';
    sub.cancelledAt = new Date();
  } else if (action === 'upgrade' || action === 'downgrade') {
    if (!plan) throw new ApiError(400, 'Plan is required');
    sub.plan = plan;
  }
  await sub.save();
  res.json({ status: 'ok', data: sub });
}));

// ── Plan Management ───────────────────────────────────────────────────────────

// GET /api/admin/plans - Get all plans with subscriber stats
router.get('/plans', asyncHandler(async (req, res) => {
  const plans = await Plan.find().sort({ sortOrder: 1, price: 1 });
  const subscriptions = await Subscription.find({ status: 'active' });
  const plansWithStats = plans.map((plan) => {
    const subscriberCount = subscriptions.filter((sub) => sub.plan === plan.planId).length;
    const mrr = subscriberCount * plan.price;
    return { ...plan.toObject(), subscriberCount, mrr };
  });
  res.json({ status: 'ok', data: plansWithStats });
}));

// GET /api/admin/plans/:id - Get single plan
router.get('/plans/:id', asyncHandler(async (req, res) => {
  const plan = await Plan.findById(req.params.id);
  if (!plan) throw new ApiError(404, 'Plan not found');
  res.json({ status: 'ok', data: plan });
}));

// POST /api/admin/plans - Create new plan
router.post('/plans', asyncHandler(async (req, res) => {
  const { planId, name, displayName, price, currency, billingPeriod, color, features, limits, sortOrder, razorpayPlanId } = req.body;
  const existingPlan = await Plan.findOne({ planId });
  if (existingPlan) throw new ApiError(400, 'Plan ID already exists');
  const plan = await Plan.create({
    planId, name, displayName, price,
    currency: currency || 'INR',
    billingPeriod: billingPeriod || 'monthly',
    color: color || '#6366f1',
    features: features || [],
    limits: limits || {},
    sortOrder: sortOrder || 0,
    razorpayPlanId: razorpayPlanId || null,
  });
  res.status(201).json({ status: 'ok', message: 'Plan created successfully', data: plan });
}));

// PATCH /api/admin/plans/:id - Update plan
router.patch('/plans/:id', asyncHandler(async (req, res) => {
  const plan = await Plan.findById(req.params.id);
  if (!plan) throw new ApiError(404, 'Plan not found');
  const { name, displayName, price, currency, billingPeriod, color, features, limits, isActive, sortOrder, razorpayPlanId } = req.body;
  if (name !== undefined) plan.name = name;
  if (displayName !== undefined) plan.displayName = displayName;
  if (price !== undefined) plan.price = price;
  if (currency !== undefined) plan.currency = currency;
  if (billingPeriod !== undefined) plan.billingPeriod = billingPeriod;
  if (color !== undefined) plan.color = color;
  if (features !== undefined) plan.features = features;
  if (limits !== undefined) plan.limits = { ...plan.limits.toObject(), ...limits };
  if (isActive !== undefined) plan.isActive = isActive;
  if (sortOrder !== undefined) plan.sortOrder = sortOrder;
  if (razorpayPlanId !== undefined) plan.razorpayPlanId = razorpayPlanId;
  await plan.save();
  res.json({ status: 'ok', message: 'Plan updated successfully', data: plan });
}));

// DELETE /api/admin/plans/:id - Delete plan
router.delete('/plans/:id', asyncHandler(async (req, res) => {
  const plan = await Plan.findById(req.params.id);
  if (!plan) throw new ApiError(404, 'Plan not found');
  const activeSubscriptions = await Subscription.countDocuments({ plan: plan.planId, status: 'active' });
  if (activeSubscriptions > 0) {
    throw new ApiError(400, `Cannot delete plan with ${activeSubscriptions} active subscriptions`);
  }
  await Plan.findByIdAndDelete(req.params.id);
  res.json({ status: 'ok', message: 'Plan deleted successfully' });
}));

module.exports = router;
