
const { db } = require('../config/cloud');

const {
    FieldValue
} = require('firebase-admin/firestore');

const {
    validateReceipt
} = require('../utils/receiptValidator');

const receipts = db.collection('receipts');


// =====================================
// CREATE RECEIPT
// =====================================

async function createReceipt(req, res) {
    try {
        const uid = req.user.uid;
        const data = req.body || {};

        const validation = validateReceipt(data);

        if (!validation.valid) {
            return res.status(400).json({
                success: false,
                message: 'Invalid receipt information',
                errors: validation.errors
            });
        }

        const receiptRef = receipts.doc();

        const receiptData = {
            userId: uid,

            merchantName: data.merchantName.trim(),

            receiptDate: data.receiptDate,

            totalAmount:
                Math.round(data.totalAmount * 100) / 100,

            currency: 'MYR',

            category: data.category,

            items: [],

            imagePath: null,

            rawText: '',

            source: 'manual',

            notes: data.notes?.trim() || '',

            createdAt: FieldValue.serverTimestamp(),

            updatedAt: FieldValue.serverTimestamp()
        };

        await receiptRef.set(receiptData);

        return res.status(201).json({
            success: true,
            message: 'Receipt created successfully',
            receiptId: receiptRef.id
        });

    } catch (error) {
        console.error(
            'Create receipt error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message: 'Unable to create receipt'
        });
    }
}


// =====================================
// GET ALL USER RECEIPTS
// =====================================

async function getReceipts(req, res) {
    try {
        const uid = req.user.uid;

        const snapshot = await receipts
            .where('userId', '==', uid)
            .get();

        const receiptList = snapshot.docs.map(doc => ({
            ...doc.data(),
            id: doc.id
        }));

        // Sort latest receipt date first
        receiptList.sort((a, b) =>
            b.receiptDate.localeCompare(a.receiptDate)
        );

        return res.status(200).json({
            success: true,
            totalReceipts: receiptList.length,
            receipts: receiptList
        });

    } catch (error) {
        console.error(
            'Get receipts error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message: 'Unable to retrieve receipts'
        });
    }
}


// =====================================
// GET SINGLE RECEIPT
// =====================================

async function getReceiptById(req, res) {
    try {
        const uid = req.user.uid;
        const receiptId = req.params.id;

        const receiptDoc = await receipts
            .doc(receiptId)
            .get();

        if (
            !receiptDoc.exists ||
            receiptDoc.data().userId !== uid
        ) {
            return res.status(404).json({
                success: false,
                message: 'Receipt not found'
            });
        }

        return res.status(200).json({
            success: true,
            receipt: {
                ...receiptDoc.data(),
                id: receiptDoc.id
            }
        });

    } catch (error) {
        console.error(
            'Get receipt error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message: 'Unable to retrieve receipt'
        });
    }
}


// =====================================
// UPDATE RECEIPT
// =====================================

async function updateReceipt(req, res) {
    try {
        const uid = req.user.uid;
        const receiptId = req.params.id;
        const data = req.body || {};

        const validation = validateReceipt(data);

        if (!validation.valid) {
            return res.status(400).json({
                success: false,
                message: 'Invalid receipt information',
                errors: validation.errors
            });
        }

        const receiptRef = receipts.doc(receiptId);

        const updated = await db.runTransaction(
            async transaction => {

                const receiptDoc =
                    await transaction.get(receiptRef);

                if (
                    !receiptDoc.exists ||
                    receiptDoc.data().userId !== uid
                ) {
                    return false;
                }

                transaction.update(receiptRef, {
                    merchantName:
                        data.merchantName.trim(),

                    receiptDate: data.receiptDate,

                    totalAmount:
                        Math.round(data.totalAmount * 100) / 100,

                    category: data.category,

                    notes: data.notes?.trim() || '',

                    updatedAt:
                        FieldValue.serverTimestamp()
                });

                return true;
            }
        );

        if (!updated) {
            return res.status(404).json({
                success: false,
                message: 'Receipt not found'
            });
        }

        return res.status(200).json({
            success: true,
            message: 'Receipt updated successfully'
        });

    } catch (error) {
        console.error(
            'Update receipt error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message: 'Unable to update receipt'
        });
    }
}


// =====================================
// DELETE RECEIPT
// =====================================

async function deleteReceipt(req, res) {
    try {
        const uid = req.user.uid;
        const receiptId = req.params.id;

        const receiptRef = receipts.doc(receiptId);

        const deleted = await db.runTransaction(
            async transaction => {

                const receiptDoc =
                    await transaction.get(receiptRef);

                if (
                    !receiptDoc.exists ||
                    receiptDoc.data().userId !== uid
                ) {
                    return false;
                }

                transaction.delete(receiptRef);

                return true;
            }
        );

        if (!deleted) {
            return res.status(404).json({
                success: false,
                message: 'Receipt not found'
            });
        }

        return res.status(200).json({
            success: true,
            message: 'Receipt deleted successfully'
        });

    } catch (error) {
        console.error(
            'Delete receipt error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message: 'Unable to delete receipt'
        });
    }
}


// Export controller functions

module.exports = {
    createReceipt,
    getReceipts,
    getReceiptById,
    updateReceipt,
    deleteReceipt
};
