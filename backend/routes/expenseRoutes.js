
const express = require('express');

const {
    verifyToken,
    requireVerifiedEmail
} = require('../middleware/authMiddleware');

const {
    requireActiveAccount
} = require('../middleware/securityMiddleware');

const {
    getExpenseSummary
} = require('../controllers/expenseController');

const router = express.Router();

// Security protection
router.use(verifyToken);

router.use(requireVerifiedEmail);

router.use(requireActiveAccount);

// Expense summary
router.get('/summary', getExpenseSummary);

module.exports = router;
