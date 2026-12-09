
const fs = require('node:fs');
const path = require('node:path');

const {
    extractReceiptText
} = require('./services/ocrService');

async function testOCR() {

    console.log('=================================');
    console.log(' RECEIPTSCAN OCR SERVICE TEST');
    console.log('=================================');

    try {

        const imagePath = path.resolve(
            process.argv[2] || 'sample-receipt.jpg'
        );

        const imageBuffer = fs.readFileSync(imagePath);

        if (imageBuffer.length > 5 * 1024 * 1024) {
            throw new Error('Image exceeds 5 MB');
        }

        console.log('\nImage:', path.basename(imagePath));
        console.log('Processing receipt image...\n');

        const result =
            await extractReceiptText(imageBuffer);

        if (!result.detected) {
            throw new Error('No readable text detected');
        }

        console.log('[PASS] Cloud Vision OCR');
        console.log('[PASS] Receipt Text Extraction');

        console.log('\nTotal Lines:', result.totalLines);

        console.log(
            'Total Characters:',
            result.totalCharacters
        );

        console.log('\n-------- EXTRACTED TEXT --------\n');

        console.log(result.rawText);

        console.log('\n=================================');
        console.log(' OCR Service Test Completed');
        console.log('=================================');

    } catch (error) {

        console.error('[FAIL]', error.message);

        process.exitCode = 1;
    }
}

testOCR();
