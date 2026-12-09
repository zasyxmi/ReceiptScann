
const fs = require('node:fs');

const {
    extractReceiptText
} = require('./services/ocrService');

const {
    parseReceipt
} = require('./utils/receiptParser');

async function testSmartScan() {

    try {

        const imagePath =
            process.argv[2] || 'sample-receipt.jpg';

        const buffer = fs.readFileSync(imagePath);

        if (buffer.length > 5 * 1024 * 1024) {
            throw new Error('Image exceeds 5 MB');
        }

        console.log('=================================');
        console.log(' RECEIPTSCAN SMART SCANNER TEST');
        console.log('=================================');

        console.log('\nProcessing:', imagePath);

        // Cloud Vision OCR
        const ocr = await extractReceiptText(buffer);

        if (!ocr.detected) {
            throw new Error('No readable text detected');
        }

        console.log('[PASS] Cloud Vision OCR');

        // Smart Parser
        const receipt = parseReceipt(ocr.rawText);

        console.log('[PASS] Smart Parser executed');

        console.log('\n-------- DETECTED DATA --------');

        console.log(
            'Merchant Name:', receipt.merchantName
        );

        console.log(
            'Receipt Date:', receipt.receiptDate
        );

        console.log(
            'Total Amount:',
            receipt.totalAmount === null
                ? 'Not detected'
                : `RM ${receipt.totalAmount.toFixed(2)}`
        );

        console.log(
            'Currency:', receipt.currency
        );

        console.log(
            'Category:', receipt.category
        );

        console.log(
            'Missing Fields:', receipt.missingFields
        );

        console.log(
            'Requires Review:', receipt.requiresReview
        );

        console.log('\n=================================');
        console.log(' Smart Scanner Test Completed');
        console.log('=================================');

    } catch (error) {

        console.error('[FAIL]', error.message);

        process.exitCode = 1;
    }
}

testSmartScan();
