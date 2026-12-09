
const { visionClient } = require('../config/cloud');

// Extract text from receipt image
async function extractReceiptText(imageBuffer) {

    if (
        !Buffer.isBuffer(imageBuffer) ||
        imageBuffer.length === 0
    ) {
        throw new Error('Invalid receipt image');
    }

    // Process image using Google Cloud Vision
    const [result] =
        await visionClient.documentTextDetection({
            image: {
                content: imageBuffer
            }
        });

    // Check Cloud Vision API errors
    if (result.error && result.error.code) {
        throw new Error(
            result.error.message ||
            'Cloud Vision OCR failed'
        );
    }

    // Extract complete receipt text
    const rawText =
        result.fullTextAnnotation?.text?.trim() || '';

    // Separate text into lines
    const lines = rawText
        .split(/\r?\n/)
        .map(line => line.trim())
        .filter(line => line.length > 0);

    return {
        detected: rawText.length > 0,
        rawText: rawText,
        lines: lines,
        totalLines: lines.length,
        totalCharacters: rawText.length
    };
}

module.exports = {
    extractReceiptText
};
