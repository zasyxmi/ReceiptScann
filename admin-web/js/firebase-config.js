
import { FIREBASE_CONFIG } from './config.js';
let session;
export function firebaseSession() {
  if (!session) session = initialize();
  return session;
}
async function initialize() {
  if (['apiKey', 'authDomain', 'projectId', 'appId'].some(k => !FIREBASE_CONFIG[k])) {
    throw new Error('Firebase Web configuration is missing. Follow admin-web/README.md.');
  }
  if (FIREBASE_CONFIG.projectId !== 'receiptscan-13a34') throw new Error('Use the receiptscan-13a34 Web configuration.');
  const [{initializeApp}, sdk] = await Promise.all([
    import('https://www.gstatic.com/firebasejs/13.4.0/firebase-app.js'),
    import('https://www.gstatic.com/firebasejs/13.4.0/firebase-auth.js')
  ]);
  const auth = sdk.getAuth(initializeApp(FIREBASE_CONFIG));
  await sdk.setPersistence(auth, sdk.browserSessionPersistence);
  await auth.authStateReady();
  return {auth, sdk};
}
