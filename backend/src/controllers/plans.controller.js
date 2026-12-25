const Plan = require('../models/Plan');
const Subscription = require('../models/Subscription');
const ApiError = require('../utils/apiError');
const asyncHandler = require('../utils/asyncHandler');
const logger = require('../utils/logger');

// GET /api/admin/plans
exports.getAllPlans = asyncHandler(async (req, res) => {
  logger.debug('getAllPlans called', { label: 'plans.controller' });
  const plans = await Plan.find().sort({ sortOrder: 1, price: 1 });
  const subscriptions = await Subscription.find({ status: 'active' });

  const plansWithStats = plans.map((plan) => {
    const subscriberCount = subscriptions.filter(sub => sub.plan === plan.planId).length;
    const mrr = subscriberCount * plan.price;
    return { ...plan.toObject(), subscriberCount, mrr };
  });

  logger.debug(`getAllPlans: returned ${plans.length} plans`, { label: 'plans.controller' });
  res.json({ status: 'ok', data: plansWithStats });
});

// GET /api/admin/plans/:id
exports.getPlanById = asyncHandler(async (req, res) => {
  logger.debug(`getPlanById: id=${req.params.id}`, { label: 'plans.controller' });
  const plan = await Plan.findById(req.params.id);
  if (!plan) throw new ApiError(404, 'Plan not found');
  res.json({ status: 'ok', data: plan });
});

// POST /api/admin/plans
exports.createPlan = asyncHandler(async (req, res) => {
  const { planId, name, displayName, price, currency, billingPeriod, color, features, limits, sortOrder, razorpayPlanId } = req.body;
  logger.info(`createPlan: planId=${planId} price=${price}`, { label: 'plans.controller' });

  const existingPlan = await Plan.findOne({ planId });
  if (existingPlan) throw new ApiError(400, 'Plan ID already exists');

  const plan = await Plan.create({ planId, name, displayName, price, currency, billingPeriod, color, features: features || [], limits: limits || {}, sortOrder: sortOrder || 0, razorpayPlanId });
  logger.info(`Plan created: ${plan._id} (${planId})`, { label: 'plans.controller' });
  res.status(201).json({ status: 'ok', message: 'Plan created successfully', data: plan });
});

// PATCH /api/admin/plans/:id
exports.updatePlan = asyncHandler(async (req, res) => {
  logger.info(`updatePlan: id=${req.params.id}`, { label: 'plans.controller' });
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
  if (limits !== undefined) plan.limits = { ...plan.limits, ...limits };
  if (isActive !== undefined) plan.isActive = isActive;
  if (sortOrder !== undefined) plan.sortOrder = sortOrder;
  if (razorpayPlanId !== undefined) plan.razorpayPlanId = razorpayPlanId;

  await plan.save();
  logger.info(`Plan updated: ${req.params.id}`, { label: 'plans.controller' });
  res.json({ status: 'ok', message: 'Plan updated successfully', data: plan });
});

// DELETE /api/admin/plans/:id
exports.deletePlan = asyncHandler(async (req, res) => {
  logger.info(`deletePlan: id=${req.params.id}`, { label: 'plans.controller' });
  const plan = await Plan.findById(req.params.id);
  if (!plan) throw new ApiError(404, 'Plan not found');

  const activeSubscriptions = await Subscription.countDocuments({ plan: plan.planId, status: 'active' });
  if (activeSubscriptions > 0) {
    logger.warn(`deletePlan blocked: ${activeSubscriptions} active subscriptions on plan ${plan.planId}`, { label: 'plans.controller' });
    throw new ApiError(400, `Cannot delete plan with ${activeSubscriptions} active subscriptions`);
  }

  await Plan.findByIdAndDelete(req.params.id);
  logger.info(`Plan deleted: ${req.params.id} (${plan.planId})`, { label: 'plans.controller' });
  res.json({ status: 'ok', message: 'Plan deleted successfully' });
});

// GET /api/plans — public
exports.getPublicPlans = asyncHandler(async (req, res) => {
  logger.debug('getPublicPlans called', { label: 'plans.controller' });
  const plans = await Plan.find({ isActive: true }).sort({ sortOrder: 1, price: 1 });
  logger.debug(`getPublicPlans: returned ${plans.length} active plans`, { label: 'plans.controller' });
  res.json({ status: 'ok', data: plans });
});
