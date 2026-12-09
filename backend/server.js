
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');

require('dotenv').config();

const {
    verifyToken,
    requireAdmin,
    requireVerifiedEmail
} = require('./middleware/authMiddleware');

const {
    apiLimiter,
    requireActiveAccount
} = require('./middleware/securityMiddleware');

// Import routes
const userRoutes = require('./routes/userRoutes');
const receiptRoutes = require('./routes/receiptRoutes');
const expenseRoutes = require('./routes/expenseRoutes');

const app = express();

const PORT = process.env.PORT || 3000;


// =====================================
// GLOBAL MIDDLEWARE
// =====================================

app.use(helmet());

const allowedOrigins = (process.env.CORS_ALLOWED_ORIGINS || '').split(',').map(s => s.trim()).filter(Boolean);
if (process.env.NODE_ENV === 'production' && allowedOrigins.some(origin => {
    try {
        const url = new URL(origin);
        return url.protocol !== 'https:' || url.origin !== origin || origin.includes('*');
    } catch {
        return true;
    }
})) {
    throw new Error('CORS_ALLOWED_ORIGINS must contain exact HTTPS origins.');
}

app.use(cors({
    origin(origin, callback) {
        if (!origin || allowedOrigins.includes(origin) ||
            (allowedOrigins.length === 0 && process.env.NODE_ENV !== 'production')) {
            return callback(null, true);
        }
        return callback(null, false);
    }
}));

// Cloud Run startup probe: process health without external API calls.
app.get('/healthz', (_req, res) => res.status(200).json({ status: 'healthy' }));

app.use('/api', apiLimiter);

app.use(express.json({
    limit: '100kb'
}));

app.disable('x-powered-by');


// =====================================
// PUBLIC API
// =====================================

app.get('/', (req, res) => {

    res.json({
        application: 'ReceiptScan',
        message: 'ReceiptScan API is running',
        status: 'success',
        version: '1.0.0'
    });
});

app.get('/api/health', (req, res) => {

    res.status(200).json({
        status: 'healthy',
        service: 'ReceiptScan Backend'
    });
});


// =====================================
// AUTHENTICATION API
// =====================================

app.get('/api/auth/me', verifyToken, (req, res) => {

    res.status(200).json({
        success: true,
        message: 'Authentication successful',
        user: req.user
    });
});

app.get(
    '/api/auth/verified',
    verifyToken,
    requireVerifiedEmail,
    (req, res) => {

        res.status(200).json({
            success: true,
            message: 'Email verification successful'
        });
    }
);


// =====================================
// USER PROFILE API
// =====================================

app.use('/api/users', userRoutes);


// =====================================
// RECEIPT API
// =====================================

app.use('/api/receipts', receiptRoutes);
app.use('/api/admin', require('./routes/adminRoutes'));


// =====================================
// EXPENSE SUMMARY API
// =====================================

app.use('/api/expenses', expenseRoutes);


// =====================================
// ADMIN API
// =====================================

app.get(
    '/api/admin/test',
    verifyToken,
    requireVerifiedEmail,
    requireActiveAccount,
    requireAdmin,
    (req, res) => {

        res.status(200).json({
            success: true,
            message: 'Administrator access granted'
        });
    }
);


// =====================================
// UNKNOWN ENDPOINT
// =====================================

app.use((req, res) => {

    res.status(404).json({
        success: false,
        message: 'API endpoint not found'
    });
});


// =====================================
// GLOBAL ERROR HANDLER
// =====================================

app.use((error, req, res, next) => {

    if (res.headersSent) {
        return next(error);
    }

    if (error.type === 'entity.too.large') {

        return res.status(413).json({
            success: false,
            message: 'Request body is too large'
        });
    }

    if (error.type === 'entity.parse.failed') {

        return res.status(400).json({
            success: false,
            message: 'Invalid JSON request'
        });
    }

    console.error(
        'Unhandled server error:',
        error.message
    );

    return res.status(500).json({
        success: false,
        message: 'Internal server error'
    });
});


// =====================================
// START SERVER
// =====================================

app.listen(PORT, '0.0.0.0', () => {

    console.log('');
    console.log('=================================');
    console.log('     RECEIPTSCAN BACKEND API');
    console.log('=================================');
    console.log(`Server running on port ${PORT}`);
    console.log(`http://localhost:${PORT}`);
    console.log('');
    console.log('Available API Modules:');
    console.log('[READY] Authentication');
    console.log('[READY] User Management');
    console.log('[READY] Receipt Management');
    console.log('[READY] Expense Analytics');
    console.log('[READY] Admin Access Test');
    console.log('');
    console.log('Security Protection:');
    console.log('[ACTIVE] HTTP Security Headers');
    console.log('[ACTIVE] API Rate Limiting');
    console.log('[ACTIVE] OCR Rate Limiting');
    console.log('[ACTIVE] Image Upload Limits');
    console.log('[ACTIVE] Account Status Protection');
    console.log('[ACTIVE] Receipt Ownership Protection');
    console.log('=================================');
});
