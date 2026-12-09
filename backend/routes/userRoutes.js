
const express = require('express');

const {
    verifyToken
} = require('../middleware/authMiddleware');

const {
    createProfile,
    getProfile,
    updateProfile
} = require('../controllers/userController');

const { requireActiveAccount } = require('../middleware/securityMiddleware');
const router = express.Router();

// Create user profile
router.post('/profile', verifyToken, createProfile);

// Get current user profile
router.get('/profile', verifyToken, requireActiveAccount, getProfile);

// Update current user profile
router.put('/profile', verifyToken, requireActiveAccount, updateProfile);

module.exports = router;
