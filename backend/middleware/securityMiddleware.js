
const { db } = require('../config/cloud');

const {
    rateLimit
} = require('express-rate-limit');


// =====================================
// GENERAL API RATE LIMIT
// =====================================

const apiLimiter = rateLimit({

    windowMs: 15 * 60 * 1000,

    limit: 300,

    standardHeaders: 'draft-8',

    legacyHeaders: false,

    message: {
        success: false,
        message: 'Too many requests. Try again later.'
    }
});


// =====================================
// OCR RATE LIMIT
// =====================================

const ocrLimiter = rateLimit({

    windowMs: 60 * 1000,

    limit: 5,

    standardHeaders: 'draft-8',

    legacyHeaders: false,

    keyGenerator: (req) => req.user.uid,

    message: {
        success: false,

        message:
            'Too many scan requests. ' +
            'Please try again after one minute.'
    }
});


// =====================================
// IMAGE UPLOAD RATE LIMIT
// =====================================

const uploadLimiter = rateLimit({

    windowMs: 60 * 1000,

    limit: 10,

    standardHeaders: 'draft-8',

    legacyHeaders: false,

    keyGenerator: (req) => req.user.uid,

    message: {
        success: false,

        message:
            'Too many image uploads. ' +
            'Please try again later.'
    }
});


// =====================================
// VERIFY ACTIVE USER ACCOUNT
// =====================================

async function requireActiveAccount(req, res, next) {

    try {

        const uid = req.user.uid;

        const userDoc = await db
            .collection('users')
            .doc(uid)
            .get();

        if (!userDoc.exists) {
            return res.status(403).json({

                success: false,

                message: 'User profile not found'
            });
        }

        const userData = userDoc.data();

        if (userData.status !== 'active') {
            return res.status(403).json({

                success: false,

                message: 'Your account is not active'
            });
        }

        next();

    } catch (error) {

        console.error(
            'Account status verification error:',
            error.message
        );

        return res.status(500).json({

            success: false,

            message: 'Unable to verify account status'
        });
    }
}


module.exports = {

    apiLimiter,

    ocrLimiter,

    uploadLimiter,

    requireActiveAccount
};
