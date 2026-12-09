
const {
    auth,
    db,
    bucket,
    visionClient
} = require('./config/cloud');

async function testCloudServices() {

    console.log('\n=================================');
    console.log(' RECEIPTSCAN CLOUD SERVICES TEST');
    console.log('=================================\n');

    // Test Firebase Authentication
    try {
        await auth.listUsers(1);
        console.log('[PASS] Firebase Authentication');
    } catch (error) {
        console.log('[FAIL] Firebase Authentication');
        console.log(error.message);
    }

    // Test Cloud Firestore
    try {
        await db.collection('receipts').limit(1).get();
        console.log('[PASS] Cloud Firestore');
    } catch (error) {
        console.log('[FAIL] Cloud Firestore');
        console.log(error.message);
    }

    // Test Cloud Storage
    try {
        await bucket.getMetadata();
        console.log('[PASS] Cloud Storage');
    } catch (error) {
        console.log('[FAIL] Cloud Storage');
        console.log(error.message);
    }

    // Test Cloud Vision API
    try {
        await visionClient.initialize();
        console.log('[READY] Cloud Vision Client');
        console.log('        Actual OCR test pending');
    } catch (error) {
        console.log('[FAIL] Cloud Vision Client');
        console.log(error.message);
    }

    console.log('\n=================================');
    console.log(' Cloud Services Test Completed');
    console.log('=================================\n');

    await visionClient.close();
}

testCloudServices().catch(console.error);
