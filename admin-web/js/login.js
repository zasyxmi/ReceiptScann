
import { adminLogin, adminLogout, monitorAuth, authMessage } from './auth.js';
import { getAdminProfile } from './api.js';
const form = document.querySelector('form');
const message = document.querySelector('[role=status]');
const submit = document.querySelector('#sign-in');
const toggle = document.querySelector('#toggle-password');
toggle.addEventListener('click', () => {
 const visible = form.elements.password.type === 'password';
 form.elements.password.type = visible ? 'text' : 'password';
 toggle.textContent = visible ? 'Hide password' : 'Show password';
 toggle.setAttribute('aria-pressed', String(visible));
});
let busy = false, generation = 0;
form.addEventListener('submit', async event => {
  event.preventDefault();
  if (busy || !form.reportValidity()) return;
  busy = true; generation++; submit.disabled = true; message.textContent = 'Signing in...'; submit.textContent = 'Signing In...';
  const password = form.elements.password.value;
  form.elements.password.value = '';
  try {
    await adminLogin(form.elements.email.value, password);
    location.replace('./dashboard.html');
  } catch (error) { message.textContent = authMessage(error); }
  finally { busy = false; submit.disabled = false; submit.textContent = 'Sign In'; }
});
monitorAuth(async user => {
  const current = ++generation;
  if (!user || busy) return;
  try {
    await getAdminProfile();
    if (current === generation) location.replace('./dashboard.html');
  } catch (error) {
    if (current !== generation) return;
    message.textContent = authMessage(error);
    if ([401,403].includes(error.status)) {
      try {await adminLogout();} catch {message.textContent = 'Access denied. Sign-out failed; reload and try again.';}
    }
  }
}).catch(error => { message.textContent = authMessage(error); submit.disabled = true; });
