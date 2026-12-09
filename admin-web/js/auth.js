
import { firebaseSession } from './firebase-config.js';
import { getAdminProfile } from './api.js';
export function authMessage(error) {
  if (error?.name === 'AdminApiError' || !error?.code) return error?.message || 'Unable to sign in.';
  if (['auth/invalid-credential','auth/wrong-password','auth/user-not-found','auth/invalid-email'].includes(error.code))
    return 'Email or password is incorrect.';
  if (error.code === 'auth/network-request-failed') return 'Unable to reach Firebase. Check your internet connection.';
  if (error.code === 'auth/too-many-requests') return 'Too many attempts. Please wait before trying again.';
  return 'Unable to sign in. Check your account and try again.';
}
let logoutPending;
export function adminLogout() {
  if (!logoutPending) logoutPending = (async () => {
    const {auth, sdk} = await firebaseSession();
    await sdk.signOut(auth);
  })().finally(() => {logoutPending = undefined;});
  return logoutPending;
}
export async function adminLogin(email, password) {
  const {auth, sdk} = await firebaseSession();
  try {
    const {user} = await sdk.signInWithEmailAndPassword(auth, email.trim(), password);
    if (!user.emailVerified) {
      const error = new Error('Verify your email address before signing in to the admin portal.');
      error.status = 403; throw error;
    }
    return await getAdminProfile();
  } catch (error) {
    if ([401,403].includes(error.status)) await adminLogout();
    throw error;
  }
}
export async function monitorAuth(callback) {
  const {auth, sdk} = await firebaseSession();
  return sdk.onAuthStateChanged(auth, callback);
}
