
const { db } = require('../config/cloud');

const {
    deleteReceiptImage
} = require('../services/storageService');


// =====================================
// DELETE RECEIPT
// =====================================

async function deleteReceipt(req, res) {

    try {

        const uid = req.user.uid;

        const receiptId = req.params.id;

        const receiptRef = db
            .collection('receipts')
            .doc(receiptId);

        // Retrieve receipt information
        const receiptDoc = await receiptRef.get();

        // Check existence and ownership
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

        let imageDeleted = false;

        // Delete image for scanned receipts
        if (receipt.imagePath) {

            // Verify image ownership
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

            await deleteReceiptImage(
                uid,
                receipt.imagePath
            );

            imageDeleted = true;
        }

        // Delete Firestore document
        const deleted = await db.runTransaction(
            async transaction => {

                const currentDoc =
                    await transaction.get(receiptRef);

                if (
                    !currentDoc.exists ||
                    currentDoc.data().userId !== uid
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

            message: 'Receipt deleted successfully',

            receiptId: receiptId,

            imageDeleted: imageDeleted
        });

    } catch (error) {

        console.error(
            'Delete receipt error:',
            error.message
        );

        return res.status(500).json({

            success: false,

            message:
                'Unable to delete receipt. Please try again.'
        });
    }
}


module.exports = {
    deleteReceipt
};
