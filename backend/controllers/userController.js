
const { db, auth } = require('../config/cloud');
const { FieldValue } = require('firebase-admin/firestore');

// Create user profile
async function createProfile(req, res) {
    try {
        if (!req.body || typeof req.body !== 'object' || Array.isArray(req.body) ||
            Object.keys(req.body).some(key => key !== 'fullName')) {
            return res.status(400).json({success: false, message: 'Invalid profile fields'});
        }
        const uid = req.user.uid;

        const firebaseUser = await auth.getUser(uid);

        const fullName = (
            firebaseUser.displayName ||
            req.body.fullName ||
            'ReceiptScan User'
        ).trim();

        if (!fullName || fullName.length > 100) {
            return res.status(400).json({
                success: false,
                message: 'Invalid full name'
            });
        }

        const userRef = db.collection('users').doc(uid);

        const created = await db.runTransaction(
            async (transaction) => {
                const userDoc = await transaction.get(userRef);

                if (userDoc.exists) {
                    return false;
                }

                transaction.set(userRef, {
                    uid: uid,
                    fullName: fullName,
                    email: firebaseUser.email || null,
                    role: 'user',
                    status: 'active',
                    createdAt: FieldValue.serverTimestamp(),
                    updatedAt: FieldValue.serverTimestamp()
                });

                return true;
            }
        );

        return res.status(created ? 201 : 200).json({
            success: true,
            message: created
                ? 'User profile created successfully'
                : 'User profile already exists'
        });

    } catch (error) {
        console.error('Create profile error:', error.message);

        return res.status(500).json({
            success: false,
            message: 'Unable to create user profile'
        });
    }
}

// Get current user profile
async function getProfile(req, res) {
    try {
        const uid = req.user.uid;

        const userDoc = await db
            .collection('users')
            .doc(uid)
            .get();

        if (!userDoc.exists) {
            return res.status(404).json({
                success: false,
                message: 'User profile not found'
            });
        }

        return res.status(200).json({
            success: true,
            user: userDoc.data()
        });

    } catch (error) {
        console.error('Get profile error:', error.message);

        return res.status(500).json({
            success: false,
            message: 'Unable to retrieve user profile'
        });
    }
}

// Update user profile
async function updateProfile(req, res) {
    try {
        if (!req.body || typeof req.body !== 'object' || Array.isArray(req.body) ||
            Object.keys(req.body).some(key => key !== 'fullName')) {
            return res.status(400).json({success: false, message: 'Invalid profile fields'});
        }
        const uid = req.user.uid;
        const { fullName } = req.body;

        if (
            typeof fullName !== 'string' ||
            !fullName.trim() ||
            fullName.trim().length > 100
        ) {
            return res.status(400).json({
                success: false,
                message: 'Invalid full name'
            });
        }

        const userRef = db.collection('users').doc(uid);
        const userDoc = await userRef.get();

        if (!userDoc.exists) {
            return res.status(404).json({
                success: false,
                message: 'User profile not found'
            });
        }

        await auth.updateUser(uid, {
            displayName: fullName.trim()
        });

        await userRef.update({
            fullName: fullName.trim(),
            updatedAt: FieldValue.serverTimestamp()
        });

        return res.status(200).json({
            success: true,
            message: 'Profile updated successfully'
        });

    } catch (error) {
        console.error('Update profile error:', error.message);

        return res.status(500).json({
            success: false,
            message: 'Unable to update profile'
        });
    }
}

module.exports = {
    createProfile,
    getProfile,
    updateProfile
};
