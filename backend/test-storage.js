
const fs = require('node:fs');
const path = require('node:path');

const {
    uploadReceiptImage,
    deleteReceiptImage
} = require('./services/storageService');

async function testStorage() {

    console.log('=================================');
    console.log(' RECEIPTSCAN CLOUD STORAGE TEST');
    console.log('=================================');

    const testUserId = 'storage-test-user';

    let uploadedImage = null;

    try {

        const imageArgument = process.argv[2];

        if (!imageArgument) {
            throw new Error('Please provide an image path');
        }

        const imagePath = path.resolve(imageArgument);

        const extension = path.extname(imagePath)
            .toLowerCase();

        const mimeTypes = {
            '.jpg': 'image/jpeg',
            '.jpeg': 'image/jpeg',
            '.png': 'image/png',
            '.webp': 'image/webp'
        };

        const mimeType = mimeTypes[extension];

        if (!mimeType) {
            throw new Error('Unsupported image format');
        }

        const buffer = fs.readFileSync(imagePath);

        if (buffer.length > 5 * 1024 * 1024) {
            throw new Error('Image exceeds 5 MB');
        }

        console.log('\nUploading receipt image...');

        uploadedImage = await uploadReceiptImage(
            testUserId,
            {
                buffer: buffer,
                mimetype: mimeType
            }
        );

        console.log('[PASS] Cloud Storage Upload');

        console.log('Image ID:', uploadedImage.imageId);

        console.log('Storage Path:', uploadedImage.imagePath);

        console.log('Image Size:', uploadedImage.size, 'bytes');

        console.log('\nDeleting temporary image...');

        await deleteReceiptImage(
            testUserId,
            uploadedImage.imagePath
        );

        console.log('[PASS] Cloud Storage Delete');

        console.log('\n=================================');
        console.log(' Storage Test Completed');
        console.log('=================================');

    } catch (error) {

        console.error('[FAIL]', error.message);

        if (uploadedImage) {
            console.error(
                'Check temporary file:',
                uploadedImage.imagePath
            );
        }

        process.exitCode = 1;
    }
}

testStorage();
