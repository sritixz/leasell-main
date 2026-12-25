const { createLogger, format, transports } = require('winston');
const path = require('path');

const { combine, timestamp, errors, printf, colorize, json } = format;

// Human-readable format for console output
const consoleFormat = combine(
  colorize({ all: true }),
  timestamp({ format: 'HH:mm:ss' }),
  errors({ stack: true }),
  printf(({ level, message, timestamp: ts, label, stack, ...meta }) => {
    const prefix = label ? `[${label}] ` : '';
    const extra = Object.keys(meta).length ? ` ${JSON.stringify(meta)}` : '';
    return `${ts} ${level}: ${prefix}${message}${stack ? `\n${stack}` : ''}${extra}`;
  })
);

// JSON format for file logs
const fileFormat = combine(timestamp(), errors({ stack: true }), json());

const logger = createLogger({
  level: process.env.LOG_LEVEL || (process.env.NODE_ENV === 'production' ? 'info' : 'debug'),
  transports: [
    new transports.Console({ format: consoleFormat }),
    new transports.File({
      filename: path.join(process.cwd(), 'logs', 'error.log'),
      level: 'error',
      format: fileFormat,
      maxsize: 5 * 1024 * 1024,  // 5 MB
      maxFiles: 5,
    }),
    new transports.File({
      filename: path.join(process.cwd(), 'logs', 'combined.log'),
      format: fileFormat,
      maxsize: 10 * 1024 * 1024, // 10 MB
      maxFiles: 10,
    }),
  ],
});

/**
 * Return a child logger pre-tagged with a label (module/service name).
 * Usage: const log = require('./logger').child('listings.service');
 */
logger.child = (label) =>
  logger.child({ label }); // Winston's built-in child() supports this

module.exports = logger;
