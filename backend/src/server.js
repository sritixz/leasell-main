require('dotenv').config({ path: require('path').resolve(__dirname, '../.env') });
const connectDB = require('./config/db');
const app = require('./app');
const { startFilterCacheRefresh } = require('./services/search.service');
const logger = require('./utils/logger');

const PORT = process.env.NODE_ENV === 'production' ? 3001 : (process.env.PORT || 3000);
const HOST = process.env.HOST || '0.0.0.0';

(async () => {
  try {
    logger.info('Starting Leasell backend server...', { label: 'server' });
    await connectDB();
    logger.info('MongoDB connected', { label: 'server' });

    startFilterCacheRefresh();
    logger.info('Search filter cache refresh started', { label: 'server' });

    app.listen(PORT, HOST, () => {
      logger.info(`Listening on http://${HOST}:${PORT}`, { label: 'server' });
    });
  } catch (err) {
    logger.error('Failed to start server', { label: 'server', error: err.message, stack: err.stack });
    process.exit(1);
  }
})();
