const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const userSchema = new mongoose.Schema(
  {
    email: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      lowercase: true,
    },
    password: {
      type: String,
      required: true,
    },
    // Profile fields (filled during registration)
    fullName: { type: String, default: '' },
    phone: { type: String, default: '' },
    rera: { type: String, default: '' },
    secondaryPhone: { type: String, default: '' },
    address: { type: String, default: '' },
    website: { type: String, default: '' },
    avatarUrl: { type: String, default: '' },
    isProfileComplete: { type: Boolean, default: false },
    role: {
      type: String,
      enum: ['user', 'admin'],
      default: 'user',
    },
    zipFiles: [
      {
        fileName: { type: String, required: true },
        s3Key: { type: String, required: true },
        uploadedAt: { type: Date, default: Date.now },
        size: { type: Number, default: 0 }, // in bytes
      },
    ],
  },
  { timestamps: true }
);

// Hash password before saving if it has been modified
userSchema.pre('save', async function (next) {
  if (!this.isModified('password')) return next();

  try {
    const salt = await bcrypt.genSalt(10);
    this.password = await bcrypt.hash(this.password, salt);
    next();
  } catch (error) {
    next(error);
  }
});

// Compare entered password with stored hashed password
userSchema.methods.comparePassword = async function (candidatePassword) {
  return await bcrypt.compare(candidatePassword, this.password);
};

module.exports = mongoose.model('User', userSchema);
