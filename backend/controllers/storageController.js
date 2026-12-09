
const {
    uploadReceiptImage,
    deleteReceiptImage
} = require('../services/storageService');


// =====================================
// TEST CLOUD STORAGE UPLOAD
// =====================================

async function testStorageUpload(req, res) {

    let uploadedImage = null;

    try {

        const uid = req.user.uid;

        // Upload validated image
        uploadedImage = await uploadReceiptImage(
            uid,
            req.file
        );

        // Remove temporary test image
        await deleteReceiptImage(
            uid,
            uploadedImage.imagePath
        );

        return res.status(200).json({
            success: true,

            message:
                'Cloud Storage upload and cleanup successful',

            image: uploadedImage,

            temporaryFileDeleted: true
        });

    } catch (error) {

        console.error(
            'Storage upload error:',
            error.message
        );

        return res.status(500).json({
            success: false,
            message: 'Cloud Storage operation failed'
        });
    }
}

module.exports = {
    testStorageUpload
};
