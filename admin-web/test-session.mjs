
import assert from 'node:assert/strict';
import fs from 'node:fs';
let signouts=0, rejectLogout=false, finish;
const auth={};
const sdk={
 signOut:async()=>{signouts++;if(rejectLogout)throw Error('offline');if(finish)await finish;},
 signInWithEmailAndPassword:async()=>({user:{emailVerified:true}}),
 onAuthStateChanged:()=>()=>{}
};
let denied=false, network=false;
globalThis.sessionMock=async()=>({auth,sdk});
globalThis.profileMock=async()=>{if(network)throw Error('temporary network');if(denied)throw Object.assign(Error('denied'),{status:403});return{uid:'admin'};};
const source=fs.readFileSync(new URL('./js/auth.js',import.meta.url),'utf8')
 .replace(/import .*from '.\/firebase-config.js';/,'const firebaseSession=globalThis.sessionMock;')
 .replace(/import .*from '.\/api.js';/,'const getAdminProfile=globalThis.profileMock;');
const api=await import('data:text/javascript;base64,'+Buffer.from(source).toString('base64'));
network=true;await assert.rejects(api.adminLogin('admin@example.invalid','fake'));assert.equal(signouts,0);
network=false;denied=true;await assert.rejects(api.adminLogin('admin@example.invalid','fake'));assert.equal(signouts,1);
denied=false;assert.equal((await api.adminLogin('admin@example.invalid','fake')).uid,'admin');
let release;finish=new Promise(resolve=>release=resolve);
const first=api.adminLogout(),second=api.adminLogout();
assert.equal(first,second);release();await first;finish=null;assert.equal(signouts,2);
rejectLogout=true;await assert.rejects(api.adminLogout());rejectLogout=false;await api.adminLogout();
assert.equal(signouts,4);
assert.equal(api.authMessage(undefined),'Unable to sign in.');
console.log('Session mocks PASS: transient login error, denied login, valid login, deduplicated logout, failed logout/retry, safe error');
