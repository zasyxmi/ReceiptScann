
import { API_BASE_URL } from './config.js';
import { firebaseSession } from './firebase-config.js';
export class AdminApiError extends Error {
  constructor(message, status = 0, outcomeUnknown = false) {
    super(message); this.status = status; this.outcomeUnknown = outcomeUnknown;
  }
}
const messages = {
  400: 'Invalid request. Check your input.',
  401: 'Your session has expired. Please sign in again.',
  403: 'Access requires a verified, active administrator account.',
  404: 'User account not found.',
  429: 'Too many requests. Wait before trying again.',
};
async function request(path, {method = 'GET', body} = {}) {
  const base = new URL(API_BASE_URL);
  if (base.username || base.password || base.search || base.hash ||
      !(base.protocol === 'https:' || (base.protocol === 'http:' && ['localhost', '127.0.0.1'].includes(base.hostname)))) {
    throw new AdminApiError('Invalid backend URL configuration. Use HTTPS outside local development.');
  }
  const {auth} = await firebaseSession();
  const user = auth.currentUser;
  if (!user) throw new AdminApiError(messages[401], 401);
  const controller = new AbortController();
  let submitted = false;
  let timer;
  const work = async () => {
    const token = await user.getIdToken();
    if (auth.currentUser !== user || controller.signal.aborted) throw new AdminApiError(messages[401], 401);
    submitted = method !== 'GET';
    const response = await fetch(new URL(base.pathname.replace(/\/$/, '') + '/api/admin/' + path, base.origin), {
      method, redirect: 'error', cache: 'no-store', credentials: 'omit',
      headers: {Authorization: 'Bearer ' + token, Accept: 'application/json',
        ...(body ? {'Content-Type': 'application/json'} : {})},
      ...(body ? {body: JSON.stringify(body)} : {}), signal: controller.signal
    });
    if (auth.currentUser !== user) throw new AdminApiError(messages[401], 401);
    if (!response.ok) throw new AdminApiError(messages[response.status] || 'Administrator service unavailable.',
      response.status, submitted && response.status >= 500);
    let json;
    try { json = await response.json(); } catch { throw new AdminApiError('Invalid server response.', 0, submitted); }
    if (auth.currentUser !== user) throw new AdminApiError(messages[401], 401);
    if (!json || json.success !== true) throw new AdminApiError('Unexpected server response.', 0, submitted);
    return json;
  };
  try {
    return await Promise.race([work(), new Promise((_, reject) => {
      timer = setTimeout(() => { controller.abort(); reject(new AdminApiError(
        submitted ? 'Update outcome is unknown. Reload user status before trying again.' : 'Request timed out. Please retry.', 0, submitted)); }, 15000);
    })]);
  } catch (error) {
    if (error instanceof AdminApiError) throw error;
    throw new AdminApiError(submitted ? 'Update outcome is unknown. Reload user status before trying again.' :
      'Unable to connect to the backend. Check your connection.', 0, submitted);
  } finally { clearTimeout(timer); }
}
export async function getAdminProfile() {
  const json = await request('me');
  if (!json.admin || json.admin.role !== 'admin' || json.admin.status !== 'active' ||
      typeof json.admin.uid !== 'string') throw new AdminApiError('Invalid administrator response.');
  return json.admin;
}
export async function getAdminStats() {
  const json = await request('stats');
  if (!json.data || ['totalUsers','activeUsers','inactiveUsers','totalReceipts'].some(k =>
    !Number.isSafeInteger(json.data[k]) || json.data[k] < 0)) throw new AdminApiError('Invalid statistics response.');
  return json.data;
}
export async function getUsers({search = '', cursor, limit = 50} = {}) {
  if (typeof search !== 'string' || search.length > 150 || !Number.isInteger(limit) || limit < 1 || limit > 100)
    throw new AdminApiError('Invalid user search.');
  const query = new URLSearchParams({limit: String(limit)});
  if (search.trim()) query.set('search', search.trim());
  if (cursor) query.set('cursor', cursor);
  const json = await request('users?' + query);
  if (!Array.isArray(json.users) || !Number.isInteger(json.scannedCount) || json.scannedCount < 0 ||
      json.scannedCount > limit || json.users.length > json.scannedCount ||
      json.users.some(user => !user || typeof user.uid !== 'string' || !user.uid ||
        typeof user.fullName !== 'string' || !(user.email === null || typeof user.email === 'string') ||
        !['user','admin'].includes(user.role) || !['active','inactive'].includes(user.status)) ||
      !(json.nextCursor === null || typeof json.nextCursor === 'string'))
    throw new AdminApiError('Invalid users response.');
  return json;
}
export async function updateUserStatus(uid, status) {
  if (typeof uid !== 'string' || !uid || uid.length > 128 || /[\/\\]/.test(uid) ||
      !['active','inactive'].includes(status)) throw new AdminApiError('Invalid account status request.');
  const json = await request('users/' + encodeURIComponent(uid) + '/status', {method: 'PATCH', body: {status}});
  if (json.uid !== uid || json.status !== status) throw new AdminApiError('Update outcome is unknown. Reload user status.', 0, true);
  return json;
}
