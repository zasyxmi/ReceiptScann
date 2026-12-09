
import assert from 'node:assert/strict';
import fs from 'node:fs';
const source=fs.readFileSync(new URL('./js/api.js',import.meta.url),'utf8')
 .replace(/import .*from '.\/config.js';/, "const API_BASE_URL='http://localhost:3000';")
 .replace(/import .*from '.\/firebase-config.js';/, 'const firebaseSession=globalThis.adminTestSession;');
const user={getIdToken:async()=> 'mock-token'};
globalThis.adminTestSession=async()=>({auth:{currentUser:user}});
const api=await import('data:text/javascript;base64,'+Buffer.from(source).toString('base64'));
let calls=0;
globalThis.fetch=async(url,options)=>{
 calls++;
 assert.equal(options.redirect,'error');
 assert.equal(options.cache,'no-store');
 assert.equal(options.headers.Authorization,'Bearer mock-token');
 if(String(url).includes('/status')){
  assert.equal(options.method,'PATCH');assert.deepEqual(JSON.parse(options.body),{status:'inactive'});
  return new Response(JSON.stringify({success:true,uid:'user-1',status:'inactive'}),{status:200});
 }
 assert.equal(new URL(url).origin,'http://localhost:3000');
 return new Response(JSON.stringify({success:true,data:{totalUsers:2,activeUsers:1,inactiveUsers:1,totalReceipts:3}}),{status:200});
};
assert.equal((await api.getAdminStats()).totalReceipts,3);
await api.updateUserStatus('user-1','inactive');
await assert.rejects(api.updateUserStatus('bad/id','active'));
assert.equal(calls,2);
globalThis.fetch=async()=>new Response('{}',{status:403});
await assert.rejects(api.getAdminProfile(),error=>error.status===403);
globalThis.fetch=async()=>new Response('not json',{status:200});
await assert.rejects(api.getAdminStats(),error=>error instanceof api.AdminApiError);
console.log('Admin browser API mocked scenarios passed: 5');
