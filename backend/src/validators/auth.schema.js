// Zod schemas for auth endpoints
const { z } = require('zod');

const registerSchema = z.object({
  email: z.string().email('Invalid email address'),
  password: z.string().min(6, 'Password must be at least 6 characters long'),
});

const registerCompleteSchema = z.object({
  email: z.string().email('Invalid email address'),
  password: z.string().min(6, 'Password must be at least 6 characters long'),
  fullName: z.string().min(1, 'Full name is required'),
  phone: z.string().min(1, 'Phone number is required'),
  rera: z.string().min(1, 'RERA number is required'),
  address: z.string().min(1, 'Address is required'),
  secondaryPhone: z.string().optional().default(''),
  website: z.string().optional().default(''),
  avatarUrl: z.string().optional().default(''),
});

const loginSchema = z.object({
  email: z.string().email('Invalid email address'),
  password: z.string().min(1, 'Password is required'),
});

module.exports = { registerSchema, registerCompleteSchema, loginSchema };
