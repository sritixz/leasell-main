const express = require('express');
const Razorpay = require('razorpay');
const crypto = require('crypto');
const asyncHandler = require('../utils/asyncHandler');
const ApiError = require('../utils/apiError');
const verifyJWT = require('../middleware/auth');
const Subscription = require('../models/Subscription');

const router = express.Router();

const PLANS = [
  {
    id: 'free',
    name: 'Free',
    price: 0,
    color: '#64748b',
    features: ['5 listings', '10 leads', 'Basic search'],
  },
  {
    id: 'premium_999',
    name: 'Premium Basic',
    price: 999,
    color: '#6366f1',
    features: ['50 listings', '100 leads', 'AI matching', 'Priority support'],
  },
  {
    id: 'premium_1999',
    name: 'Premium Pro',
    price: 1999,
    color: '#f59e0b',
    features: [
      'Unlimited listings',
      'Unlimited leads',
      'AI matching',
      'Analytics',
      'Dedicated support',
    ],
  },
];

// GET /api/billing/plans — public
router.get('/plans', (req, res) => {
  res.json({ status: 'ok', data: PLANS });
});

// GET /api/billing/subscription — current user's active subscription
router.get(
  '/subscription',
  verifyJWT,
  asyncHandler(async (req, res) => {
    const sub = await Subscription.findOne({
      userId: req.user._id,
      status: 'active',
    }).sort({ createdAt: -1 });

    if (!sub) {
      return res.json({
        status: 'ok',
        data: { plan: 'free', status: 'active', nextBillingDate: null },
      });
    }
    res.json({ status: 'ok', data: sub });
  })
);

// POST /api/billing/create-order — create Razorpay order
router.post(
  '/create-order',
  verifyJWT,
  asyncHandler(async (req, res) => {
    const { planId } = req.body;
    const plan = PLANS.find((p) => p.id === planId);
    if (!plan) throw new ApiError(400, 'Invalid plan');
    if (plan.price === 0) throw new ApiError(400, 'Free plan does not require payment');

    const razorpay = new Razorpay({
      key_id: process.env.RAZORPAY_KEY_ID,
      key_secret: process.env.RAZORPAY_KEY_SECRET,
    });

    let order;
    try {
      order = await razorpay.orders.create({
        amount: plan.price * 100, // paise
        currency: 'INR',
        receipt: `r${Date.now()}`, // short, well under 40 chars
        notes: { planId, userId: req.user._id.toString() },
      });
    } catch (rzpErr) {
      console.error('Razorpay order creation failed:', rzpErr);
      throw new ApiError(502, rzpErr?.error?.description || 'Payment gateway error');
    }

    res.json({ status: 'ok', data: { orderId: order.id, amount: order.amount, currency: order.currency, planId } });
  })
);

// POST /api/billing/verify-payment — verify signature and activate subscription
router.post(
  '/verify-payment',
  verifyJWT,
  asyncHandler(async (req, res) => {
    const { razorpay_order_id, razorpay_payment_id, razorpay_signature, planId } = req.body;

    const expectedSignature = crypto
      .createHmac('sha256', process.env.RAZORPAY_KEY_SECRET)
      .update(`${razorpay_order_id}|${razorpay_payment_id}`)
      .digest('hex');

    if (expectedSignature !== razorpay_signature) {
      throw new ApiError(400, 'Payment verification failed');
    }

    const plan = PLANS.find((p) => p.id === planId);
    if (!plan) throw new ApiError(400, 'Invalid plan');

    // Cancel any existing active subscription
    await Subscription.updateMany(
      { userId: req.user._id, status: 'active' },
      { status: 'cancelled', cancelledAt: new Date() }
    );

    const nextBillingDate = new Date();
    nextBillingDate.setMonth(nextBillingDate.getMonth() + 1);

    const sub = await Subscription.create({
      userId: req.user._id,
      plan: planId,
      status: 'active',
      razorpayOrderId: razorpay_order_id,
      razorpayPaymentId: razorpay_payment_id,
      amount: plan.price,
      startDate: new Date(),
      nextBillingDate,
    });

    res.json({ status: 'ok', data: sub });
  })
);

module.exports = router;
