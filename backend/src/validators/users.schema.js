// Zod schema for user profile update

const { z } = require('zod');

const updateProfileSchema = z.object({
  fullName: z.string().max(100).optional(),
  phone: z.string().max(20).optional(),
  rera: z.string().max(50).optional(),
  secondaryPhone: z.string().max(20).optional(),
  address: z.string().max(300).optional(),
  website: z.string().url('Invalid URL').max(200).optional().or(z.literal('')),
  avatarUrl: z.string().url('Invalid URL').max(500).optional().or(z.literal('')),
});

module.exports = { updateProfileSchema };
