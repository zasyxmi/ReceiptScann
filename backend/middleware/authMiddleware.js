
const { auth, db } = require('../config/cloud');

// Verify Firebase ID token
async function verifyToken(req, res, next) {

    const authHeader = req.headers.authorization;

    const match = authHeader?.match(/^Bearer (\S+)$/i);

    // Check whether token exists
    if (!match) {
        return res.status(401).json({
            success: false,
            message: 'Authentication token required'
        });
    }

    const token = match[1];

    try {

        // Verify token and check account status
        const decodedToken = await auth.verifyIdToken(
            token,
            true
        );

        // Store authenticated user information
        req.user = {
            uid: decodedToken.uid,
            email: decodedToken.email || null,
            emailVerified:
                decodedToken.email_verified === true,
            role: decodedToken.admin === true
                ? 'admin'
                : 'user'
        };

        next();

    } catch (error) {

        console.error(
            'Authentication error:',
            error.code
        );

        return res.status(401).json({
            success: false,
            message: 'Invalid or expired authentication token'
        });
    }
}

// Administrator authorization
async function requireAdmin(req, res, next) {
    if (!req.user) return res.status(401).json({success: false, message: 'Authentication required'});
    try {
        const doc = await db.collection('users').doc(req.user.uid).get();
        const profile = doc.exists ? doc.data() : null;
        if (!req.user.emailVerified || !profile || profile.status !== 'active' || profile.role !== 'admin') {
            return res.status(403).json({success: false, message: 'Active administrator access required'});
        }
        req.adminProfile = {...profile, uid: req.user.uid};
        req.user.role = 'admin';
        next();
    } catch (_) {
        return res.status(500).json({success: false, message: 'Unable to verify administrator access'});
    }
}

// Email verification middleware
function requireVerifiedEmail(req, res, next) {

    if (!req.user || !req.user.emailVerified) {

        return res.status(403).json({
            success: false,
            message: 'Please verify your email address'
        });
    }

    next();
}

module.exports = {
    verifyToken,
    requireAdmin,
    requireVerifiedEmail
};
