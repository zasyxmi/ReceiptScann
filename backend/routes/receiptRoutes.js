
const express = require('express');

const {
    verifyToken,
    requireVerifiedEmail
} = require('../middleware/authMiddleware');

const {
    uploadReceiptImage
} = require('../middleware/uploadMiddleware');

const {
    requireActiveAccount,
    ocrLimiter,
    uploadLimiter
} = require('../middleware/securityMiddleware');

const {
    scanReceipt
} = require('../controllers/ocrController');

const {
    createScannedReceipt
} = require('../controllers/scannedReceiptController');

const {
    createReceipt
} = require('../controllers/receiptController');

const {
    getReceipts,
    getReceiptById,
    getReceiptImage
} = require('../controllers/receiptReadController');

const {
    updateReceipt
} = require('../controllers/receiptUpdateController');

const {
    deleteReceipt
} = require('../controllers/receiptDeleteController');

const router = express.Router();


// =====================================
// SECURITY PROTECTION
// =====================================

router.use(verifyToken);

router.use(requireVerifiedEmail);

router.use(requireActiveAccount);


// =====================================
// RECEIPT OCR SCANNER
// =====================================

router.post(
    '/scan',
    ocrLimiter,
    uploadReceiptImage,
    scanReceipt
);


// =====================================
// CREATE SCANNED RECEIPT
// =====================================

router.post(
    '/scanned',
    uploadLimiter,
    uploadReceiptImage,
    createScannedReceipt
);


// =====================================
// RECEIPT MANAGEMENT
// =====================================

// Create manual receipt
router.post('/', createReceipt);

// Get all receipts
router.get('/', getReceipts);

// Get original receipt image
router.get('/:id/image', getReceiptImage);

// Get single receipt details
router.get('/:id', getReceiptById);

// Update receipt
router.put('/:id', updateReceipt);

// Delete receipt
router.delete('/:id', deleteReceipt);


module.exports = router;
