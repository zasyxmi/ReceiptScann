
import {monitorAuth, adminLogout, authMessage} from './auth.js';
import {getAdminProfile, getAdminStats, getUsers, updateUserStatus} from './api.js';
import {visibleUsers, registrationDate, confirmation} from './user-view.js';
const $ = id => document.getElementById(id);
let session = 0, statsRequest = 0, usersRequest = 0;
let admin = null, stats = null, users = null, nextCursor = null, cursors = [null], page = 0;
let statsLoading = false, usersLoading = false, mutation = false, pendingUser = null;
let search = '', debounce, signingOut = false;
const unknown = new Set();
function clear() {
  session++; statsRequest++; usersRequest++; clearTimeout(debounce);
  admin = null; stats = null; users = null; pendingUser = null;
  statsLoading = usersLoading = mutation = false;
  search = ''; page = 0; cursors = [null]; nextCursor = null; unknown.clear();
  $('search').value = ''; $('status-filter').value = '';
  $('protected').hidden = true; $('admin-name').textContent = '—';
  $('user-rows').replaceChildren();
  document.querySelectorAll('[data-stat]').forEach(el => el.textContent = '—');
  ['stats-message','users-message','operation-message','result-count'].forEach(id => $(id).textContent = '');
  if ($('status-dialog').open) $('status-dialog').close();
}
async function unauthorized(error) {
  if (![401,403].includes(error.status)) return false;
  clear(); $('auth-message').textContent = authMessage(error);
  signingOut = true;
  try {await adminLogout(); location.replace('./index.html');}
  catch {
    $('auth-message').textContent = 'Access denied. Sign-out failed. Retry Logout; protected data has been cleared.';
    $('logout').disabled = false;
  } finally {signingOut = false;}
  return true;
}
function renderUsers() {
  const rows = $('user-rows'); rows.replaceChildren();
  const records = visibleUsers(users || [], $('status-filter').value);
  $('result-count').textContent = users === null ? '' :
    records.length + ' displayed from ' + users.length + ' search matches on page ' + (page + 1) + '. Not a global result count.';
  for (const user of records) {
    const tr = document.createElement('tr');
    for (const value of [user.fullName || 'Unnamed user', user.email || 'Not available',
      user.role === 'admin' ? 'Admin' : 'User']) {
      const td = document.createElement('td'); td.textContent = value; tr.append(td);
    }
    const status = document.createElement('td'), badge = document.createElement('span');
    badge.className = 'badge ' + user.status; badge.textContent = user.status === 'active' ? 'Active' : 'Inactive';
    status.append(badge); tr.append(status);
    const date = document.createElement('td'); date.textContent = registrationDate(user.createdAt); tr.append(date);
    const action = document.createElement('td');
    if (user.role === 'user' && user.uid !== admin?.uid) {
      const button = document.createElement('button');
      button.textContent = user.status === 'active' ? 'Deactivate' : 'Activate';
      button.className = user.status === 'active' ? 'secondary' : '';
      button.disabled = mutation || usersLoading || unknown.has(user.uid);
      button.addEventListener('click', () => openConfirmation(user));
      action.append(button);
    } else action.textContent = 'Restricted';
    tr.append(action); rows.append(tr);
  }
  if (users !== null && records.length === 0) {
    const tr = document.createElement('tr'), td = document.createElement('td'); td.colSpan = 6;
    td.textContent = search || $('status-filter').value || page > 0 ?
      'No matching users on this page. Change filters or continue to the next page.' : 'No registered users on this page.';
    tr.append(td); rows.append(tr);
  }
  $('previous-page').disabled = mutation || usersLoading || page === 0;
  $('next-page').disabled = mutation || usersLoading || !nextCursor;
  $('page-number').textContent = 'Page ' + (page + 1);
  for (const id of ['search','clear-search','status-filter']) $(id).disabled = mutation;
  $('refresh-users').disabled = mutation || usersLoading;
  $('refresh-stats').disabled = mutation || statsLoading;
}
async function loadStats() {
  if (!admin || statsLoading) return;
  statsLoading = true; $('refresh-stats').disabled = true;
  const current = session, request = ++statsRequest;
  $('stats-message').textContent = stats ? 'Refreshing statistics...' : 'Loading statistics...';
  try {
    const result = await getAdminStats();
    if (current !== session || request !== statsRequest) return;
    stats = result;
    document.querySelectorAll('[data-stat]').forEach(el => {
      el.textContent = new Intl.NumberFormat('en-MY').format(result[el.dataset.stat]);
    });
    $('stats-message').textContent = '';
  } catch (error) {
    if (current !== session || request !== statsRequest) return;
    if (await unauthorized(error)) return;
    $('stats-message').textContent = authMessage(error) + (stats ? ' Previously loaded statistics may be outdated.' : ' No statistics confirmed.');
  } finally {
    if (current === session && request === statsRequest) {
      statsLoading = false; $('refresh-stats').disabled = mutation;
    }
  }
}
async function loadUsers() {
  if (!admin) return;
  clearTimeout(debounce);
  const current = session, request = ++usersRequest;
  usersLoading = true;
  $('users-message').textContent = users ? 'Refreshing users...' : 'Loading users...';
  renderUsers();
  try {
    const result = await getUsers({search, cursor:cursors[page], limit:50});
    if (current !== session || request !== usersRequest) return;
    users = result.users; nextCursor = result.nextCursor;
    for (const user of users) unknown.delete(user.uid);
    $('users-message').textContent = 'Scanned ' + result.scannedCount + ' accounts on this page.';
  } catch (error) {
    if (current !== session || request !== usersRequest) return;
    if (await unauthorized(error)) return;
    $('users-message').textContent = authMessage(error) + (users ? ' Displayed account information may be outdated.' : '');
  } finally {
    if (current === session && request === usersRequest) {
      usersLoading = false; renderUsers();
    }
  }
}
function openConfirmation(user) {
  if (!admin || mutation || usersLoading || unknown.has(user.uid)) return;
  mutation = true; pendingUser = user; renderUsers();
  const info = confirmation(user);
  $('dialog-title').textContent = info.title;
  $('dialog-account').textContent = user.fullName || user.email || 'Selected user';
  $('dialog-description').textContent = info.message;
  $('confirm-status').className = info.status === 'inactive' ? 'danger' : '';
  $('confirm-status').disabled = false; $('cancel-status').disabled = false;
  $('status-dialog').showModal(); $('cancel-status').focus();
}
function cancelConfirmation() {
  if ($('confirm-status').disabled) return;
  $('status-dialog').close(); mutation = false; pendingUser = null; renderUsers();
}
$('cancel-status').addEventListener('click', cancelConfirmation);
$('status-dialog').addEventListener('cancel', event => {event.preventDefault(); cancelConfirmation();});
$('confirm-status').addEventListener('click', async () => {
  if (!pendingUser || $('confirm-status').disabled) return;
  const user = pendingUser, current = session, actor = admin.uid;
  const requested = confirmation(user).status;
  let reconcile = false;
  $('confirm-status').disabled = true; $('cancel-status').disabled = true;
  $('operation-message').textContent = 'Updating account status...';
  try {
    const verified = await getAdminProfile();
    if (current !== session) return;
    if (verified.uid !== actor) throw new Error('Administrator session changed. Please sign in again.');
    await updateUserStatus(user.uid, requested);
    reconcile = true;
    if (current !== session) return;
    $('operation-message').textContent = 'Account ' + (requested === 'active' ? 'activated' : 'deactivated') +
      ' successfully. Data refresh is separate from this confirmed update.';
  } catch (error) {
    if (current !== session) return;
    if (await unauthorized(error)) return;
    if (error.outcomeUnknown) {unknown.add(user.uid); reconcile = true;}
    $('operation-message').textContent = authMessage(error) +
      (error.outcomeUnknown ? ' Checking the authoritative page again; no update will be retried automatically.' : '');
  } finally {
    if (current === session) {
      $('status-dialog').close(); pendingUser = null; mutation = false;
      if (reconcile) {statsRequest++; statsLoading = false;}
      await Promise.allSettled([loadUsers(), loadStats()]);
      if (current === session) renderUsers();
    }
  }
});
$('refresh-stats').addEventListener('click', loadStats);
$('refresh-users').addEventListener('click', () => {if (!usersLoading && !mutation) loadUsers();});
$('status-filter').addEventListener('change', renderUsers);
function searchChanged() {
  const value = $('search').value.trim();
  if (value === search) return;
  search = value; clearTimeout(debounce); usersRequest++;
  users = null; nextCursor = null; page = 0; cursors = [null]; usersLoading = true;
  $('users-message').textContent = 'Applying search...'; renderUsers();
  debounce = setTimeout(loadUsers, 400);
}
$('search').addEventListener('input', searchChanged);
$('clear-search').addEventListener('click', () => {$('search').value = ''; searchChanged(); $('search').focus();});
$('next-page').addEventListener('click', () => {
  if (mutation || usersLoading || !nextCursor) return;
  cursors[++page] = nextCursor; users = null; nextCursor = null; loadUsers();
});
$('previous-page').addEventListener('click', () => {
  if (mutation || usersLoading || page === 0) return;
  page--; users = null; nextCursor = null; loadUsers();
});
document.querySelectorAll('[data-section]').forEach(button => button.addEventListener('click', () => {
  if (!admin || mutation) return;
  const usersSection = button.dataset.section === 'users';
  $('overview').hidden = usersSection; $('users').hidden = !usersSection;
  $('page-title').textContent = usersSection ? 'User Management' : 'Dashboard';
  document.querySelectorAll('nav [data-section]').forEach(nav => {
    if (nav.dataset.section === button.dataset.section) nav.setAttribute('aria-current','page');
    else nav.removeAttribute('aria-current');
  });
  if (usersSection && users === null && !usersLoading) loadUsers();
}));
$('logout').addEventListener('click', async event => {
  if (signingOut) return;
  signingOut = true;
  const button = event.currentTarget; button.disabled = true;
  clear();
  try {await adminLogout(); location.replace('./index.html');}
  catch { $('auth-message').textContent = 'Unable to sign out. Retry logout.'; button.disabled = false; }
  finally {signingOut = false;}
});
async function authorize(user) {
  if (signingOut && user) return;
  clear();
  const current = session;
  if (!user) {location.replace('./index.html');return;}
  $('auth-message').textContent = 'Verifying administrator access...';
  $('retry-auth').hidden = true;
  try {
    const profile = await getAdminProfile();
    if (current !== session) return;
    admin = profile; $('admin-name').textContent = profile.fullName || 'Administrator';
    $('protected').hidden = false; $('auth-message').textContent = '';
    loadStats();
    if (!$('users').hidden) loadUsers();
  } catch (error) {
    if (current !== session) return;
    if (await unauthorized(error)) return;
    $('auth-message').textContent = authMessage(error); $('retry-auth').hidden = false;
  }
}
let currentUser;
$('retry-auth').addEventListener('click', () => authorize(currentUser));
monitorAuth(user => {currentUser = user; authorize(user);}).catch(error => {
  clear(); $('auth-message').textContent = authMessage(error);
});
window.addEventListener('pagehide', clear);

window.addEventListener('pageshow', event => {if (event.persisted) location.reload();});
