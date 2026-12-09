
const { db } = require('../config/cloud');

const {
    FieldValue
} = require('firebase-admin/firestore');

const {
    validateReceipt
} = require('../utils/receiptValidator');

const {
    uploadReceiptImage,
    deleteReceiptImage
} = require('../services/storageService');


// =====================================
// CREATE SCANNED RECEIPT
// =====================================

async function createScannedReceipt(req, res) {

    let uploadedImage = null;
    let receiptRef = null;
    let writeAttempted = false;

    try {

        const uid = req.user.uid;

        const body = req.body || {};

        // Convert multipart form data
        const data = {
            merchantName: body.merchantName,

            receiptDate: body.receiptDate,

            totalAmount: Number(body.totalAmount),

            category: body.category,

            notes: body.notes || ''
        };

        // Validate receipt information
        const validation = validateReceipt(data);

        if (
            !validation.valid ||
            Math.round(data.totalAmount * 100) < 1
        ) {
            return res.status(400).json({
                success: false,
                message: 'Invalid receipt information',
                errors: validation.errors
            });
        }

        // Validate OCR text
        const rawText = body.rawText || '';

        if (
            typeof rawText !== 'string' ||
            rawText.length > 50000
        ) {
            return res.status(400).json({
                success: false,
                message: 'Invalid receipt text'
            });
        }

        // Generate receipt document ID
        receiptRef = db.collection('receipts').doc();

        // Upload original receipt image
        uploadedImage = await uploadReceiptImage(
            uid,
            req.file
        );

        // Prepare receipt information
        const receiptData = {

            userId: uid,

            merchantName: data.merchantName.trim(),

            receiptDate: data.receiptDate,

            totalAmount:
                Math.round(data.totalAmount * 100) / 100,

            currency: 'MYR',

            category: data.category,

            items: [],

            imagePath: uploadedImage.imagePath,

            rawText: rawText,

            source: 'scan',

            notes: data.notes.trim(),

            createdAt: FieldValue.serverTimestamp(),

            updatedAt: FieldValue.serverTimestamp()
        };

        // Save receipt in Cloud Firestore
        writeAttempted = true;

        await receiptRef.set(receiptData);

        return res.status(201).json({

            success: true,

            message: 'Scanned receipt saved successfully',

            receiptId: receiptRef.id,

            imagePath: uploadedImage.imagePath
        });

    } catch (error) {

        console.error(
            'Create scanned receipt error:',
            error.message
        );

        // Clean up image if Firestore save failed
        if (uploadedImage) {

            try {

                const savedDocument = writeAttempted
                    ? await receiptRef.get()
                    : null;

                if (!savedDocument || !savedDocument.exists) {

                    await deleteReceiptImage(
                        req.user.uid,
                        uploadedImage.imagePath
                    );
                }

            } catch (cleanupError) {

                console.error(
                    'Image cleanup error:',
                    cleanupError.message
                );
            }
        }

        return res.status(500).json({

            success: false,

            message: 'Unable to save scanned receipt'
        });
    }
}

module.exports = {
    createScannedReceipt
};
