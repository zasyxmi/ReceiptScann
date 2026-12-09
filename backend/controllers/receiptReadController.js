
const { db, bucket } = require('../config/cloud');

const {
    categories
} = require('../utils/receiptValidator');

const receipts = db.collection('receipts');


// =====================================
// GET ALL USER RECEIPTS
// =====================================

async function getReceipts(req, res) {

    try {

        const uid = req.user.uid;

        const {
            search = '',
            category = '',
            month = '',
            sort = 'latest'
        } = req.query;

        // Validate query parameters
        if (
            typeof search !== 'string' ||
            typeof category !== 'string' ||
            typeof month !== 'string' ||
            typeof sort !== 'string' ||
            search.length > 150
        ) {
            return res.status(400).json({
                success: false,
                message: 'Invalid query parameters'
            });
        }

        // Validate category
        if (category && !categories.includes(category)) {
            return res.status(400).json({
                success: false,
                message: 'Invalid category'
            });
        }

        // Validate month format
        if (
            month &&
            !/^\d{4}-(0[1-9]|1[0-2])$/.test(month)
        ) {
            return res.status(400).json({
                success: false,
                message: 'Month must use YYYY-MM format'
            });
        }

        // Validate sorting
        if (!['latest', 'oldest'].includes(sort)) {
            return res.status(400).json({
                success: false,
                message: 'Invalid sorting option'
            });
        }

        // Retrieve receipts owned by current user
        let query = receipts.where(
            'userId', '==', uid
        );

        // Filter category
        if (category) {
            query = query.where(
                'category', '==', category
            );
        }

        const snapshot = await query.get();

        let receiptList = snapshot.docs.map(doc => ({
            ...doc.data(),
            id: doc.id
        }));

        // Search merchant name
        if (search.trim()) {

            const keyword =
                search.trim().toLowerCase();

            receiptList = receiptList.filter(receipt =>
                receipt.merchantName
                    .toLowerCase()
                    .includes(keyword)
            );
        }

        // Filter receipt month
        if (month) {

            receiptList = receiptList.filter(receipt =>
                receipt.receiptDate.startsWith(month)
            );
        }

        // Sort by receipt date
        receiptList.sort((a, b) => {

            if (sort === 'oldest') {
                return a.receiptDate.localeCompare(
                    b.receiptDate
                );
            }

            return b.receiptDate.localeCompare(
                a.receiptDate
            );
        });

        // Prepare receipt history response
        const results = receiptList.map(receipt => {

            const { rawText, ...summary } = receipt;

            return {
                ...summary,

                hasImage: Boolean(receipt.imagePath),

                imageEndpoint: receipt.imagePath
                    ? `/api/receipts/${receipt.id}/image`
                    : null
            };
        });

        return res.status(200).json({

            success: true,

            totalReceipts: results.length,

            receipts: results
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
// GET SINGLE RECEIPT DETAILS
// =====================================

async function getReceiptById(req, res) {

    try {

        const uid = req.user.uid;

        const receiptId = req.params.id;

        const receiptDoc = await receipts
            .doc(receiptId)
            .get();

        // Verify receipt ownership
        if (
            !receiptDoc.exists ||
            receiptDoc.data().userId !== uid
        ) {
            return res.status(404).json({
                success: false,
                message: 'Receipt not found'
            });
        }

        const data = receiptDoc.data();

        return res.status(200).json({

            success: true,

            receipt: {

                ...data,

                id: receiptDoc.id,

                hasImage: Boolean(data.imagePath),

                imageEndpoint: data.imagePath
                    ? `/api/receipts/${receiptDoc.id}/image`
                    : null
            }
        });

    } catch (error) {

        console.error(
            'Get receipt details error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message: 'Unable to retrieve receipt'
        });
    }
}


// =====================================
// GET ORIGINAL RECEIPT IMAGE
// =====================================

async function getReceiptImage(req, res) {

    try {

        const uid = req.user.uid;

        const receiptId = req.params.id;

        const receiptDoc = await receipts
            .doc(receiptId)
            .get();

        // Verify receipt ownership
        if (
            !receiptDoc.exists ||
            receiptDoc.data().userId !== uid
        ) {
            return res.status(404).json({
                success: false,
                message: 'Receipt not found'
            });
        }

        const receipt = receiptDoc.data();

        // Manual receipts may not have an image
        if (!receipt.imagePath) {
            return res.status(404).json({
                success: false,
                message: 'Receipt image not available'
            });
        }

        // Verify storage path ownership
        if (
            typeof receipt.imagePath !== 'string' ||
            !receipt.imagePath.startsWith(
                `receipts/${uid}/`
            )
        ) {
            return res.status(403).json({
                success: false,
                message: 'Image access denied'
            });
        }

        const fileRef = bucket.file(
            receipt.imagePath
        );

        // Check file existence
        const [exists] = await fileRef.exists();

        if (!exists) {
            return res.status(404).json({
                success: false,
                message: 'Receipt image not found'
            });
        }

        // Get image metadata
        const [metadata] =
            await fileRef.getMetadata();

        const allowedTypes = [
            'image/jpeg',
            'image/png',
            'image/webp'
        ];

        if (
            !allowedTypes.includes(metadata.contentType)
        ) {
            return res.status(415).json({
                success: false,
                message: 'Unsupported image format'
            });
        }

        // Enforce maximum image size
        if (
            !Number.isFinite(Number(metadata.size)) ||
            Number(metadata.size) > 5 * 1024 * 1024
        ) {
            return res.status(413).json({
                success: false,
                message: 'Receipt image is too large'
            });
        }

        // Download private image
        const [buffer] = await fileRef.download();

        // Return image securely
        res.setHeader(
            'Content-Type',
            metadata.contentType
        );

        res.setHeader(
            'Cache-Control',
            'private, no-store'
        );

        res.setHeader(
            'X-Content-Type-Options',
            'nosniff'
        );

        return res.status(200).send(buffer);

    } catch (error) {

        console.error(
            'Get receipt image error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message: 'Unable to retrieve receipt image'
        });
    }
}


// Export controller functions

module.exports = {
    getReceipts,
    getReceiptById,
    getReceiptImage
};
