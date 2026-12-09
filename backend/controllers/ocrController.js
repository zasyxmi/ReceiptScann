
const {
    extractReceiptText
} = require('../services/ocrService');

const {
    parseReceipt
} = require('../utils/receiptParser');


// =====================================
// SCAN AND PARSE RECEIPT
// =====================================

async function scanReceipt(req, res) {

    try {

        // Step 1: Extract text using Cloud Vision
        const ocrResult = await extractReceiptText(
            req.file.buffer
        );

        if (!ocrResult.detected) {
            return res.status(422).json({
                success: false,
                message:
                    'No readable text detected. ' +
                    'Please capture a clearer image.'
            });
        }

        // Step 2: Parse extracted receipt text
        const parsedData = parseReceipt(
            ocrResult.rawText
        );

        // Step 3: Return structured data
        return res.status(200).json({

            success: true,

            message: 'Receipt scanned successfully',

            data: {

                merchantName:
                    parsedData.merchantName,

                receiptDate:
                    parsedData.receiptDate,

                totalAmount:
                    parsedData.totalAmount,

                currency:
                    parsedData.currency,

                category:
                    parsedData.category,

                missingFields:
                    parsedData.missingFields,

                requiresReview:
                    parsedData.requiresReview,

                rawText:
                    ocrResult.rawText,

                lines:
                    ocrResult.lines,

                totalLines:
                    ocrResult.totalLines,

                totalCharacters:
                    ocrResult.totalCharacters
            }
        });

    } catch (error) {

        console.error(
            'Receipt scan error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message:
                'Unable to scan receipt. Please try again.'
        });
    }
}

module.exports = {
    scanReceipt
};
