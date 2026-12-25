// Zod request body/query validation middleware factory

/**
 * Returns Express middleware that validates req.body against the given Zod schema.
 * On failure, responds 400 with { status, message, errors }.
 * @param {import('zod').ZodSchema} schema
 * @returns {Function} Express middleware
 */
const validate = (schema) => (req, res, next) => {
  const result = schema.safeParse(req.body);
  if (!result.success) {
    const errors = result.error.errors.map((e) => ({
      field: e.path.join('.'),
      message: e.message,
    }));
    return res.status(400).json({ status: 'error', message: 'Validation failed', errors });
  }
  req.body = result.data;
  return next();
};

module.exports = validate;
