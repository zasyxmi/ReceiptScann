
const express = require('express');
const { db } = require('../config/cloud');
const { verifyToken, requireVerifiedEmail, requireAdmin } = require('../middleware/authMiddleware');
const { requireActiveAccount } = require('../middleware/securityMiddleware');
const { createAdminController } = require('../controllers/adminController');
const router = express.Router();
const controller = createAdminController(db);
router.use(verifyToken, requireVerifiedEmail, requireActiveAccount, requireAdmin);
router.get('/me', controller.me);
router.get('/stats', controller.stats);
router.get('/users', controller.list);
router.patch('/users/:uid/status', controller.status);
module.exports = router;
