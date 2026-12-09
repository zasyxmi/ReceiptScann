
const multer = require('multer');

// Allowed image formats
const allowedTypes = [
    'image/jpeg',
    'image/png',
    'image/webp'
];

// Configure temporary memory storage
const storage = multer.memoryStorage();

// Configure file upload
const upload = multer({

    storage: storage,

    limits: {
        fileSize: 5 * 1024 * 1024,
        files: 1,
        fields: 10,
        parts: 11
    },

    fileFilter: (req, file, callback) => {

        if (allowedTypes.includes(file.mimetype)) {
            callback(null, true);
        } else {
            const error = new Error(
                'Only JPEG, PNG and WEBP images are allowed'
            );

            error.code = 'INVALID_FILE_TYPE';

            callback(error);
        }
    }
});

// Check actual image file signature
function detectImageType(buffer) {

    if (buffer.length < 12) {
        return null;
    }

    // JPEG
    if (
        buffer[0] === 0xFF &&
        buffer[1] === 0xD8 &&
        buffer[2] === 0xFF
    ) {
        return 'image/jpeg';
    }

    // PNG
    const pngSignature = Buffer.from([
        0x89, 0x50, 0x4E, 0x47,
        0x0D, 0x0A, 0x1A, 0x0A
    ]);

    if (buffer.subarray(0, 8).equals(pngSignature)) {
        return 'image/png';
    }

    // WEBP
    if (
        buffer.toString('ascii', 0, 4) === 'RIFF' &&
        buffer.toString('ascii', 8, 12) === 'WEBP'
    ) {
        return 'image/webp';
    }

    return null;
}

// Receipt image upload middleware
function uploadReceiptImage(req, res, next) {

    upload.single('image')(req, res, (error) => {

        // Handle file upload errors
        if (error) {

            if (error.code === 'LIMIT_FILE_SIZE') {
                return res.status(413).json({
                    success: false,
                    message: 'Image must not exceed 5 MB'
                });
            }

            if (error.code === 'INVALID_FILE_TYPE') {
                return res.status(415).json({
                    success: false,
                    message: error.message
                });
            }

            return res.status(400).json({
                success: false,
                message: 'Invalid image upload'
            });
        }

        // Check whether an image was uploaded
        if (!req.file) {
            return res.status(400).json({
                success: false,
                message: 'Receipt image is required'
            });
        }

        // Verify actual file content
        const detectedType = detectImageType(
            req.file.buffer
        );

        if (
            !detectedType ||
            detectedType !== req.file.mimetype
        ) {
            return res.status(415).json({
                success: false,
                message: 'Invalid image content'
            });
        }

        // Continue to controller
        next();
    });
}

module.exports = {
    uploadReceiptImage
};
