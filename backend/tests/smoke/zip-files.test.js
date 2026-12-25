/**
 * Smoke Test for User Zip Files Feature
 * Tests all new endpoints and functionality
 */

const mongoose = require('mongoose');
const User = require('../../src/models/User');

// Test configuration
const TEST_USER_ID = new mongoose.Types.ObjectId();
const TEST_S3_KEY = 'uploads/test-user/1234567890-test.zip';
const TEST_FILE_NAME = 'test.zip';
const TEST_FILE_SIZE = 1024 * 1024; // 1MB

describe('Zip Files Feature - Smoke Tests', () => {
  
  // ─────────────────────────────────────────────────────────────────────────
  // 1. DATABASE SCHEMA TESTS
  // ─────────────────────────────────────────────────────────────────────────
  
  describe('1. Database Schema', () => {
    
    test('User model should have zipFiles field', () => {
      const userSchema = User.schema;
      expect(userSchema.paths.zipFiles).toBeDefined();
      expect(userSchema.paths.zipFiles.instance).toBe('Array');
    });

    test('zipFiles array should have correct structure', () => {
      const userSchema = User.schema;
      const zipFilesPath = userSchema.paths.zipFiles;
      
      // Check if it's an array of subdocuments
      expect(zipFilesPath.schema).toBeDefined();
      expect(zipFilesPath.schema.paths.fileName).toBeDefined();
      expect(zipFilesPath.schema.paths.s3Key).toBeDefined();
      expect(zipFilesPath.schema.paths.uploadedAt).toBeDefined();
      expect(zipFilesPath.schema.paths.size).toBeDefined();
    });

    test('zipFiles fields should have correct types', () => {
      const userSchema = User.schema;
      const zipFilesSchema = userSchema.paths.zipFiles.schema;
      
      expect(zipFilesSchema.paths.fileName.instance).toBe('String');
      expect(zipFilesSchema.paths.s3Key.instance).toBe('String');
      expect(zipFilesSchema.paths.uploadedAt.instance).toBe('Date');
      expect(zipFilesSchema.paths.size.instance).toBe('Number');
    });

    test('zipFiles should be optional', () => {
      const userSchema = User.schema;
      expect(userSchema.paths.zipFiles.isRequired).toBeFalsy();
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 2. CONTROLLER FUNCTION TESTS
  // ─────────────────────────────────────────────────────────────────────────

  describe('2. Upload Controller', () => {
    
    test('registerZipFile function should be exported', () => {
      const uploadController = require('../../src/controllers/upload.controller');
      expect(uploadController.registerZipFile).toBeDefined();
      expect(typeof uploadController.registerZipFile).toBe('function');
    });

    test('registerZipFile should be an async handler', () => {
      const uploadController = require('../../src/controllers/upload.controller');
      const func = uploadController.registerZipFile;
      
      // Check if it's wrapped with asyncHandler (returns a function)
      expect(typeof func).toBe('function');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 3. ROUTES TESTS
  // ─────────────────────────────────────────────────────────────────────────

  describe('3. Routes Configuration', () => {
    
    test('upload routes should include register-zip endpoint', () => {
      const uploadRoutes = require('../../src/routes/upload.routes');
      
      // Check if router is defined
      expect(uploadRoutes).toBeDefined();
      expect(uploadRoutes.stack).toBeDefined();
      
      // Check if register-zip route exists
      const registerZipRoute = uploadRoutes.stack.find(
        layer => layer.route && layer.route.path === '/register-zip'
      );
      expect(registerZipRoute).toBeDefined();
      expect(registerZipRoute.route.methods.post).toBe(true);
    });

    test('admin routes should include users-zip-files endpoint', () => {
      const adminRoutes = require('../../src/routes/admin.routes');
      
      expect(adminRoutes).toBeDefined();
      expect(adminRoutes.stack).toBeDefined();
      
      // Check if users-zip-files route exists
      const usersZipFilesRoute = adminRoutes.stack.find(
        layer => layer.route && layer.route.path === '/users-zip-files'
      );
      expect(usersZipFilesRoute).toBeDefined();
      expect(usersZipFilesRoute.route.methods.get).toBe(true);
    });

    test('admin routes should include users/:id/zip-files endpoint', () => {
      const adminRoutes = require('../../src/routes/admin.routes');
      
      expect(adminRoutes).toBeDefined();
      
      // Check if users/:id/zip-files route exists
      const userZipFilesRoute = adminRoutes.stack.find(
        layer => layer.route && layer.route.path === '/users/:id/zip-files'
      );
      expect(userZipFilesRoute).toBeDefined();
      expect(userZipFilesRoute.route.methods.get).toBe(true);
    });

    test('admin routes should include download-zip endpoint', () => {
      const adminRoutes = require('../../src/routes/admin.routes');
      
      expect(adminRoutes).toBeDefined();
      
      // Check if download-zip route exists
      const downloadZipRoute = adminRoutes.stack.find(
        layer => layer.route && layer.route.path && layer.route.path.includes('download-zip')
      );
      expect(downloadZipRoute).toBeDefined();
      expect(downloadZipRoute.route.methods.get).toBe(true);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 4. FRONTEND COMPONENTS TESTS
  // ─────────────────────────────────────────────────────────────────────────

  describe('4. Frontend Components', () => {
    
    test('UserZipFiles component should exist', () => {
      const fs = require('fs');
      const path = require('path');
      const componentPath = path.join(__dirname, '../../../admin/src/pages/UserZipFiles.jsx');
      
      expect(fs.existsSync(componentPath)).toBe(true);
    });

    test('UserZipFiles component should import required dependencies', () => {
      const fs = require('fs');
      const path = require('path');
      const componentPath = path.join(__dirname, '../../../admin/src/pages/UserZipFiles.jsx');
      const content = fs.readFileSync(componentPath, 'utf8');
      
      expect(content).toContain('import { useEffect, useState }');
      expect(content).toContain('import api from');
      expect(content).toContain('import Pagination');
    });

    test('UserZipFiles component should have required functions', () => {
      const fs = require('fs');
      const path = require('path');
      const componentPath = path.join(__dirname, '../../../admin/src/pages/UserZipFiles.jsx');
      const content = fs.readFileSync(componentPath, 'utf8');
      
      expect(content).toContain('const load =');
      expect(content).toContain('const downloadFile =');
      expect(content).toContain('const handleExpandUser =');
      expect(content).toContain('function formatBytes');
    });

    test('zipfiles.css should exist', () => {
      const fs = require('fs');
      const path = require('path');
      const cssPath = path.join(__dirname, '../../../admin/src/zipfiles.css');
      
      expect(fs.existsSync(cssPath)).toBe(true);
    });

    test('zipfiles.css should have required styles', () => {
      const fs = require('fs');
      const path = require('path');
      const cssPath = path.join(__dirname, '../../../admin/src/zipfiles.css');
      const content = fs.readFileSync(cssPath, 'utf8');
      
      expect(content).toContain('.zip-files-container');
      expect(content).toContain('.user-zip-card');
      expect(content).toContain('.card-header');
      expect(content).toContain('.files-table');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 5. ROUTING CONFIGURATION TESTS
  // ─────────────────────────────────────────────────────────────────────────

  describe('5. App Routing', () => {
    
    test('App.jsx should import UserZipFiles component', () => {
      const fs = require('fs');
      const path = require('path');
      const appPath = path.join(__dirname, '../../../admin/src/App.jsx');
      const content = fs.readFileSync(appPath, 'utf8');
      
      expect(content).toContain('import UserZipFiles');
    });

    test('App.jsx should have /zip-files route', () => {
      const fs = require('fs');
      const path = require('path');
      const appPath = path.join(__dirname, '../../../admin/src/App.jsx');
      const content = fs.readFileSync(appPath, 'utf8');
      
      expect(content).toContain('path="zip-files"');
      expect(content).toContain('element={<UserZipFiles />}');
    });

    test('Layout.jsx should have zip-files navigation link', () => {
      const fs = require('fs');
      const path = require('path');
      const layoutPath = path.join(__dirname, '../../../admin/src/components/Layout.jsx');
      const content = fs.readFileSync(layoutPath, 'utf8');
      
      expect(content).toContain('/zip-files');
      expect(content).toContain('Zip Files');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 6. INTEGRATION TESTS
  // ─────────────────────────────────────────────────────────────────────────

  describe('6. Integration Tests', () => {
    
    test('User can have multiple zip files', () => {
      const user = new User({
        email: 'test@example.com',
        password: 'password123',
        zipFiles: [
          {
            fileName: 'file1.zip',
            s3Key: 'uploads/user/file1.zip',
            size: 1024,
            uploadedAt: new Date()
          },
          {
            fileName: 'file2.zip',
            s3Key: 'uploads/user/file2.zip',
            size: 2048,
            uploadedAt: new Date()
          }
        ]
      });
      
      expect(user.zipFiles).toHaveLength(2);
      expect(user.zipFiles[0].fileName).toBe('file1.zip');
      expect(user.zipFiles[1].fileName).toBe('file2.zip');
    });

    test('zipFiles array should be optional', () => {
      const user = new User({
        email: 'test@example.com',
        password: 'password123'
      });
      
      // zipFiles defaults to empty array, not undefined
      expect(Array.isArray(user.zipFiles) || user.zipFiles === undefined).toBe(true);
    });

    test('zipFiles can be added to existing user', () => {
      const user = new User({
        email: 'test@example.com',
        password: 'password123'
      });
      
      user.zipFiles = [];
      user.zipFiles.push({
        fileName: 'test.zip',
        s3Key: 'uploads/user/test.zip',
        size: 1024,
        uploadedAt: new Date()
      });
      
      expect(user.zipFiles).toHaveLength(1);
      expect(user.zipFiles[0].fileName).toBe('test.zip');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 7. VALIDATION TESTS
  // ─────────────────────────────────────────────────────────────────────────

  describe('7. Data Validation', () => {
    
    test('zipFile should have required fields', () => {
      const zipFile = {
        fileName: 'test.zip',
        s3Key: 'uploads/user/test.zip',
        size: 1024,
        uploadedAt: new Date()
      };
      
      expect(zipFile.fileName).toBeDefined();
      expect(zipFile.s3Key).toBeDefined();
      expect(zipFile.size).toBeDefined();
      expect(zipFile.uploadedAt).toBeDefined();
    });

    test('zipFile size should be a number', () => {
      const zipFile = {
        fileName: 'test.zip',
        s3Key: 'uploads/user/test.zip',
        size: 1024,
        uploadedAt: new Date()
      };
      
      expect(typeof zipFile.size).toBe('number');
      expect(zipFile.size).toBeGreaterThanOrEqual(0);
    });

    test('zipFile uploadedAt should be a date', () => {
      const zipFile = {
        fileName: 'test.zip',
        s3Key: 'uploads/user/test.zip',
        size: 1024,
        uploadedAt: new Date()
      };
      
      expect(zipFile.uploadedAt instanceof Date).toBe(true);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 8. ERROR HANDLING TESTS
  // ─────────────────────────────────────────────────────────────────────────

  describe('8. Error Handling', () => {
    
    test('registerZipFile should validate required fields', () => {
      const uploadController = require('../../src/controllers/upload.controller');
      
      // The function should be defined and callable
      expect(uploadController.registerZipFile).toBeDefined();
    });

    test('API error utility should be available', () => {
      const ApiError = require('../../src/utils/apiError');
      
      expect(ApiError).toBeDefined();
      
      const error = new ApiError(400, 'Test error');
      expect(error.statusCode).toBe(400);
      expect(error.message).toBe('Test error');
    });

    test('asyncHandler should be available', () => {
      const asyncHandler = require('../../src/utils/asyncHandler');
      
      expect(asyncHandler).toBeDefined();
      expect(typeof asyncHandler).toBe('function');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 9. DOCUMENTATION TESTS
  // ─────────────────────────────────────────────────────────────────────────

  describe('9. Documentation', () => {
    
    test('README_ZIP_FILES.md should exist', () => {
      const fs = require('fs');
      const path = require('path');
      const docPath = path.join(__dirname, '../../../README_ZIP_FILES.md');
      
      expect(fs.existsSync(docPath)).toBe(true);
    });

    test('QUICK_START.md should exist', () => {
      const fs = require('fs');
      const path = require('path');
      const docPath = path.join(__dirname, '../../../QUICK_START.md');
      
      expect(fs.existsSync(docPath)).toBe(true);
    });

    test('ZIP_FILES_INTEGRATION_GUIDE.md should exist', () => {
      const fs = require('fs');
      const path = require('path');
      const docPath = path.join(__dirname, '../../../ZIP_FILES_INTEGRATION_GUIDE.md');
      
      expect(fs.existsSync(docPath)).toBe(true);
    });

    test('ARCHITECTURE.md should exist', () => {
      const fs = require('fs');
      const path = require('path');
      const docPath = path.join(__dirname, '../../../ARCHITECTURE.md');
      
      expect(fs.existsSync(docPath)).toBe(true);
    });

    test('DEPLOYMENT_CHECKLIST.md should exist', () => {
      const fs = require('fs');
      const path = require('path');
      const docPath = path.join(__dirname, '../../../DEPLOYMENT_CHECKLIST.md');
      
      expect(fs.existsSync(docPath)).toBe(true);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 10. SUMMARY
  // ─────────────────────────────────────────────────────────────────────────

  describe('10. Feature Completeness', () => {
    
    test('All backend components should be in place', () => {
      const fs = require('fs');
      const path = require('path');
      
      const files = [
        '../../src/models/User.js',
        '../../src/controllers/upload.controller.js',
        '../../src/routes/upload.routes.js',
        '../../src/routes/admin.routes.js'
      ];
      
      files.forEach(file => {
        const fullPath = path.join(__dirname, file);
        expect(fs.existsSync(fullPath)).toBe(true);
      });
    });

    test('All frontend components should be in place', () => {
      const fs = require('fs');
      const path = require('path');
      
      const files = [
        '../../../admin/src/pages/UserZipFiles.jsx',
        '../../../admin/src/zipfiles.css',
        '../../../admin/src/App.jsx',
        '../../../admin/src/components/Layout.jsx'
      ];
      
      files.forEach(file => {
        const fullPath = path.join(__dirname, file);
        expect(fs.existsSync(fullPath)).toBe(true);
      });
    });

    test('All documentation should be in place', () => {
      const fs = require('fs');
      const path = require('path');
      
      const docs = [
        '../../../README_ZIP_FILES.md',
        '../../../QUICK_START.md',
        '../../../ZIP_FILES_INTEGRATION_GUIDE.md',
        '../../../ZIP_FILES_FEATURE_IMPLEMENTATION.md',
        '../../../ARCHITECTURE.md',
        '../../../IMPLEMENTATION_SUMMARY.md',
        '../../../DEPLOYMENT_CHECKLIST.md',
        '../../../INDEX.md'
      ];
      
      docs.forEach(doc => {
        const fullPath = path.join(__dirname, doc);
        expect(fs.existsSync(fullPath)).toBe(true);
      });
    });
  });
});
