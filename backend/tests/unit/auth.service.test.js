// Unit tests for auth.service (registerUser, registerUserComplete, loginUser, issueJWT)

process.env.JWT_SECRET = 'test-secret';
process.env.JWT_EXPIRES_IN = '7d';

// Mock the User model
jest.mock('../../src/models/User');

const jwt = require('jsonwebtoken');
const User = require('../../src/models/User');
const ApiError = require('../../src/utils/apiError');

let authService;
beforeAll(() => {
  authService = require('../../src/services/auth.service');
});

afterEach(() => {
  jest.clearAllMocks();
});

// ─── registerUser ────────────────────────────────────────────────────────────

describe('registerUser', () => {
  it('throws ApiError with status 400 when user email already exists', async () => {
    User.findOne.mockResolvedValue({ email: 'dup@example.com' });

    await expect(
      authService.registerUser({ email: 'dup@example.com', password: 'password123' })
    ).rejects.toMatchObject({
      statusCode: 400,
      message: 'User with this email already exists',
    });

    expect(User.findOne).toHaveBeenCalledWith({ email: 'dup@example.com' });
  });

  it('creates and returns a new user when email is unique', async () => {
    const mockUser = { _id: 'mongo-id-123', email: 'new@example.com' };
    User.findOne.mockResolvedValue(null);
    User.create.mockResolvedValue(mockUser);

    const result = await authService.registerUser({ email: 'new@example.com', password: 'password123' });

    expect(result).toEqual(mockUser);
    expect(User.create).toHaveBeenCalledWith({ email: 'new@example.com', password: 'password123' });
  });
});

// ─── registerUserComplete ─────────────────────────────────────────────────────

describe('registerUserComplete', () => {
  it('throws ApiError with status 400 when email already exists during complete registration', async () => {
    User.findOne.mockResolvedValue({ email: 'dup@example.com' });

    await expect(
      authService.registerUserComplete({ email: 'dup@example.com', password: 'password' })
    ).rejects.toMatchObject({
      statusCode: 400,
      message: 'User with this email already exists',
    });
  });

  it('creates complete profile and returns user', async () => {
    const mockUser = { _id: 'mongo-id-456', email: 'complete@example.com' };
    User.findOne.mockResolvedValue(null);
    User.create.mockResolvedValue(mockUser);

    const data = {
      email: 'complete@example.com',
      password: 'password123',
      fullName: 'John Doe',
      phone: '1234567890',
    };

    const result = await authService.registerUserComplete(data);

    expect(result).toEqual(mockUser);
    expect(User.create).toHaveBeenCalledWith(
      expect.objectContaining({
        email: 'complete@example.com',
        fullName: 'John Doe',
        phone: '1234567890',
        isProfileComplete: true,
      })
    );
  });
});

// ─── loginUser ───────────────────────────────────────────────────────────────

describe('loginUser', () => {
  it('throws ApiError with status 401 when user is not found', async () => {
    User.findOne.mockResolvedValue(null);

    await expect(
      authService.loginUser({ email: 'notfound@example.com', password: 'password' })
    ).rejects.toMatchObject({
      statusCode: 401,
      message: 'Invalid email or password',
    });
  });

  it('throws ApiError with status 401 when password comparison fails', async () => {
    const mockUser = {
      email: 'user@example.com',
      comparePassword: jest.fn().mockResolvedValue(false),
    };
    User.findOne.mockResolvedValue(mockUser);

    await expect(
      authService.loginUser({ email: 'user@example.com', password: 'wrongpassword' })
    ).rejects.toMatchObject({
      statusCode: 401,
      message: 'Invalid email or password',
    });

    expect(mockUser.comparePassword).toHaveBeenCalledWith('wrongpassword');
  });

  it('returns user when password is correct', async () => {
    const mockUser = {
      email: 'user@example.com',
      comparePassword: jest.fn().mockResolvedValue(true),
    };
    User.findOne.mockResolvedValue(mockUser);

    const result = await authService.loginUser({ email: 'user@example.com', password: 'correct' });

    expect(result).toEqual(mockUser);
    expect(mockUser.comparePassword).toHaveBeenCalledWith('correct');
  });
});

// ─── issueJWT ─────────────────────────────────────────────────────────────────

describe('issueJWT', () => {
  it('returns a token that decodes to the correct sub', () => {
    const userId = 'mongo-id-xyz';
    const token = authService.issueJWT(userId);
    const decoded = jwt.verify(token, 'test-secret');

    expect(decoded.sub).toBe(userId);
  });
});
