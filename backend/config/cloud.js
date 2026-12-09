
require('dotenv').config();

const {
    initializeApp,
    applicationDefault,
    getApps,
    getApp
} = require('firebase-admin/app');

const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');

const vision = require('@google-cloud/vision');
const { Storage } = require('@google-cloud/storage');

const projectId = process.env.GOOGLE_CLOUD_PROJECT;
const bucketName = process.env.STORAGE_BUCKET;

// Initialize Firebase Admin
const app = getApps().length === 0
    ? initializeApp({
        credential: applicationDefault(),
        projectId: projectId,
        storageBucket: bucketName
    })
    : getApp();

// Initialize Firebase Authentication
const auth = getAuth(app);

// Initialize Cloud Firestore
const db = getFirestore(app);

// Initialize Google Cloud Storage
const storage = new Storage({
    projectId: projectId
});

const bucket = storage.bucket(bucketName);

// Initialize Cloud Vision API
const visionClient = new vision.ImageAnnotatorClient({
    projectId: projectId
});

// Export cloud services
module.exports = {
    app,
    auth,
    db,
    storage,
    bucket,
    visionClient
};
