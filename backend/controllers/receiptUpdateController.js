
const { db } = require('../config/cloud');

const {
    FieldValue
} = require('firebase-admin/firestore');

const {
    validateUpdateFields
} = require('../utils/receiptValidator');


// =====================================
// UPDATE EXISTING RECEIPT
// =====================================

async function updateReceipt(req, res) {

    try {

        const uid = req.user.uid;

        const receiptId = req.params.id;

        const data = req.body || {};

        // Validate editable fields
        const validation =
            validateUpdateFields(data);

        if (!validation.valid) {
            return res.status(400).json({

                success: false,

                message: 'Invalid receipt information',

                errors: validation.errors
            });
        }

        const receiptRef = db
            .collection('receipts')
            .doc(receiptId);

        // Update receipt using Firestore transaction
        const updated = await db.runTransaction(
            async transaction => {

                const receiptDoc =
                    await transaction.get(receiptRef);

                // Check receipt existence and ownership
                if (
                    !receiptDoc.exists ||
                    receiptDoc.data().userId !== uid
                ) {
                    return false;
                }

                const updatedData = {

                    merchantName:
                        data.merchantName.trim(),

                    receiptDate:
                        data.receiptDate,

                    totalAmount:
                        Math.round(
                            data.totalAmount * 100
                        ) / 100,

                    category:
                        data.category,

                    updatedAt:
                        FieldValue.serverTimestamp()
                };

                // Preserve existing notes if omitted
                if (data.notes !== undefined) {
                    updatedData.notes =
                        data.notes.trim();
                }

                // Update editable fields only
                transaction.update(
                    receiptRef,
                    updatedData
                );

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

            message: 'Receipt updated successfully',

            receiptId: receiptId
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


module.exports = {
    updateReceipt
};
