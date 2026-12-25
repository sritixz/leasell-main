require('dotenv').config();
const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const mongoose = require('mongoose');
const { rateLimiter } = require('./middleware/rateLimiter');
const errorHandler = require('./middleware/errorHandler');
const logger = require('./utils/logger');

const authRoutes = require('./routes/auth.routes');
const usersRoutes = require('./routes/users.routes');
const listingsRoutes = require('./routes/listings.routes');
const matchesRoutes = require('./routes/matches.routes');
const uploadRoutes = require('./routes/upload.routes');
const searchRoutes = require('./routes/search.routes');
const adminRoutes = require('./routes/admin.routes');
const billingRoutes = require('./routes/billing.routes');
const watchlistRoutes = require('./routes/watchlist.routes');
const premiumListingsRoutes = require('./routes/premiumListings.routes');
const plansRoutes = require('./routes/plans.routes');
const brotherhoodRoutes = require('./routes/brokerhood.routes');

const app = express();

const defaultCorsOrigins = ['https://admin.leasell.in', 'http://admin.leasell.in'];
const corsOrigins = process.env.CORS_ORIGINS
  ? process.env.CORS_ORIGINS.split(',').map((o) => o.trim()).filter(Boolean)
  : defaultCorsOrigins;

app.set('trust proxy', 1);
app.use(helmet());
app.use(cors({
  origin: corsOrigins,
  credentials: true,
}));
app.use(express.json({ limit: '50mb' }));
app.use(express.urlencoded({ limit: '50mb', extended: true }));
app.use(rateLimiter);

// ── HTTP request/response logger ────────────────────────────────────────────
app.use((req, res, next) => {
  const start = Date.now();
  const { method, url } = req;
  logger.info(`→ ${method} ${url}`, { label: 'http', userId: req.user?._id });
  res.on('finish', () => {
    const ms = Date.now() - start;
    const level = res.statusCode >= 500 ? 'error' : res.statusCode >= 400 ? 'warn' : 'info';
    logger[level](`← ${method} ${url} ${res.statusCode} (${ms}ms)`, { label: 'http' });
  });
  next();
});

app.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    uptime: process.uptime(),
    db: mongoose.connection.readyState === 1 ? 'connected' : 'disconnected',
  });
});

app.use('/api/auth', authRoutes);
app.use('/api/users', usersRoutes);
app.use('/api/listings', listingsRoutes);
app.use('/api/matches', matchesRoutes);
app.use('/api/upload', uploadRoutes);
app.use('/api/search', searchRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/billing', billingRoutes);
app.use('/api/watchlist', watchlistRoutes);
app.use('/api/premium-listings', premiumListingsRoutes);
app.use('/api', plansRoutes);
app.use('/api/brokerhood', brotherhoodRoutes);

app.use(errorHandler);

module.exports = app;
