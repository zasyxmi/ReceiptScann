
const { bucket } = require('../config/cloud');
const { randomUUID } = require('node:crypto');

// Supported image extensions
const extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp'
};


// =====================================
// UPLOAD RECEIPT IMAGE
// =====================================

async function uploadReceiptImage(uid, file) {

    if (!uid || !file || !file.buffer) {
        throw new Error('Invalid image upload data');
    }

    const extension = extensions[file.mimetype];

    if (!extension) {
        throw new Error('Unsupported image format');
    }

    // Generate unique filename
    const imageId = randomUUID();

    const imagePath =
        `receipts/${uid}/${imageId}.${extension}`;

    const fileRef = bucket.file(imagePath);

    // Upload image to Cloud Storage
    await fileRef.save(file.buffer, {
        resumable: false,

        metadata: {
            contentType: file.mimetype,

            cacheControl: 'private, no-store',

            metadata: {
                userId: uid,
                imageId: imageId
            }
        },

        preconditionOpts: {
            ifGenerationMatch: 0
        }
    });

    return {
        imageId: imageId,
        imagePath: imagePath,
        mimeType: file.mimetype,
        size: file.buffer.length
    };
}


// =====================================
// DELETE RECEIPT IMAGE
// =====================================

async function deleteReceiptImage(uid, imagePath) {

    if (
        !uid ||
        typeof imagePath !== 'string' ||
        !imagePath.startsWith(`receipts/${uid}/`)
    ) {
        throw new Error('Invalid image ownership');
    }

    await bucket.file(imagePath).delete({
        ignoreNotFound: true
    });

    return true;
}


// Export storage functions

module.exports = {
    uploadReceiptImage,
    deleteReceiptImage
};
