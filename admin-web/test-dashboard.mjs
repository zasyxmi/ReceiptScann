
import assert from 'node:assert/strict';
import fs from 'node:fs';
const moduleUrl = source => 'data:text/javascript;base64,'+Buffer.from(source).toString('base64');
const view = await import(moduleUrl(fs.readFileSync(new URL('./js/user-view.js',import.meta.url),'utf8')));
class Element {
 constructor(){this.textContent='';this.value='';this.hidden=false;this.disabled=false;this.open=false;this.dataset={};this.children=[];this.events={};this.attributes={};}
 addEventListener(name,fn){this.events[name]=fn;}
 append(node){this.children.push(node);}
 replaceChildren(){this.children=[];}
 setAttribute(k,v){this.attributes[k]=v;}
 removeAttribute(k){delete this.attributes[k];}
 focus(){}
 showModal(){this.open=true;}
 close(){this.open=false;}
 async fire(name){return this.events[name]?.({currentTarget:this,preventDefault(){}});}
}
const html=fs.readFileSync(new URL('./dashboard.html',import.meta.url),'utf8');
const nodes=Object.fromEntries([...html.matchAll(/id="([^"]+)"/g)].map(([,id])=>[id,new Element()]));
nodes.protected.hidden=true;nodes.users.hidden=true;
const stats=['totalUsers','activeUsers','inactiveUsers','totalReceipts'].map(name=>{const e=new Element();e.dataset.stat=name;return e;});
const nav=['overview','users'].map(name=>{const e=new Element();e.dataset.section=name;return e;});
globalThis.document={getElementById:id=>{assert.ok(nodes[id],id);return nodes[id];},createElement:()=>new Element(),
 querySelectorAll:selector=>selector==='[data-stat]'?stats:nav};
const windowEvents={};let reloads=0;
globalThis.window={addEventListener:(name,fn)=>windowEvents[name]=fn};
globalThis.location={replace(){},reload(){reloads++;}};
let logoutFails=false, logoutCalls=0;
let observer, patches=0, statsCalls=0, userCalls=0, failUsers=false, failStats=false, delayed=null, delayedStats=null;
const record={uid:'normal',fullName:'<script>unsafe</script>',email:'test@example.invalid',role:'user',status:'active',createdAt:null};
globalThis.testAuth={monitorAuth:async callback=>{observer=callback;},adminLogout:async()=>{logoutCalls++;if(logoutFails)throw Error('offline');return observer(null);},authMessage:e=>e.message};
globalThis.testApi={
 getAdminProfile:async()=>({uid:'admin',role:'admin',status:'active',fullName:'Admin'}),
 getAdminStats:async()=>{statsCalls++;if(delayedStats){const wait=delayedStats;delayedStats=null;return wait;}if(failStats)throw Error('Unavailable');return{totalUsers:1,activeUsers:1,inactiveUsers:0,totalReceipts:2};},
 getUsers:async()=>{userCalls++;if(failUsers)throw Error('Unavailable');if(delayed){const wait=delayed;delayed=null;return wait;}return{users:[{...record}],scannedCount:1,nextCursor:null};},
 updateUserStatus:async(uid,status)=>{patches++;assert.equal(uid,'normal');record.status=status;return{success:true,uid,status};}
};
const source=fs.readFileSync(new URL('./js/dashboard.js',import.meta.url),'utf8')
 .replace(/import .*from '.\/auth.js';/,'const {monitorAuth,adminLogout,authMessage}=globalThis.testAuth;')
 .replace(/import .*from '.\/api.js';/,'const {getAdminProfile,getAdminStats,getUsers,updateUserStatus}=globalThis.testApi;')
 .replace(/import .*from '.\/user-view.js';/,'const {visibleUsers,registrationDate,confirmation}=globalThis.testView;');
globalThis.testView=view;
await import(moduleUrl(source));
const settle=async()=>{for(let i=0;i<15;i++)await Promise.resolve();};
await observer({uid:'admin'});await settle();
assert.equal(nodes.protected.hidden,false);
assert.equal(statsCalls,1);assert.equal(stats[0].textContent,'1');
await nav[1].fire('click');await settle();
assert.equal(userCalls,1);assert.equal(nodes['user-rows'].children[0].children[0].textContent,record.fullName);
const action=()=>nodes['user-rows'].children[0].children[5].children[0];
await action().fire('click');assert.equal(nodes['status-dialog'].open,true);assert.equal(patches,0);
await nodes['cancel-status'].fire('click');assert.equal(patches,0);
await action().fire('click');await nodes['confirm-status'].fire('click');await settle();
assert.equal(patches,1);assert.equal(record.status,'inactive');assert.equal(userCalls,2);assert.equal(statsCalls,2);
nodes['status-filter'].value='active';await nodes['status-filter'].fire('change');
assert.match(nodes['result-count'].textContent,/0 displayed/);
assert.equal(userCalls,2);
nodes.search.value='Alice';await nodes.search.fire('input');
nodes.search.value='Bob';await nodes.search.fire('input');
await new Promise(resolve=>setTimeout(resolve,440));await settle();
assert.equal(userCalls,3);

failStats=true;await nodes['refresh-stats'].fire('click');await settle();
assert.match(nodes['stats-message'].textContent,/outdated/);assert.equal(stats[0].textContent,'1');
failStats=false;failUsers=true;await nodes['refresh-users'].fire('click');await settle();
assert.match(nodes['users-message'].textContent,/outdated/);failUsers=false;
let resolveOld;delayed=new Promise(resolve=>resolveOld=resolve);
nodes.search.value='Old';await nodes.search.fire('input');
await new Promise(resolve=>setTimeout(resolve,440));await settle();
nodes.search.value='New';await nodes.search.fire('input');
await new Promise(resolve=>setTimeout(resolve,440));await settle();
resolveOld({users:[{...record,fullName:'OLD PRIVATE RESULT'}],scannedCount:1,nextCursor:null});await settle();
nodes['status-filter'].value='';await nodes['status-filter'].fire('change');
assert.notEqual(nodes['user-rows'].children[0].children[0].textContent,'OLD PRIVATE RESULT');

let resolveStaleStats;delayedStats=new Promise(resolve=>resolveStaleStats=resolve);
const oldStatsRequest=nodes['refresh-stats'].fire('click');await settle();
await action().fire('click');await nodes['confirm-status'].fire('click');await settle();
resolveStaleStats({totalUsers:9999,activeUsers:9999,inactiveUsers:0,totalReceipts:9999});
await oldStatsRequest;await settle();
assert.equal(stats[0].textContent,'1');
let finishLogoutPending;
delayed=new Promise(resolve=>finishLogoutPending=resolve);
nodes['refresh-users'].fire('click');await settle();
logoutFails=true;
const failedLogout=nodes.logout.fire('click');const duplicateLogout=nodes.logout.fire('click');
await Promise.all([failedLogout,duplicateLogout]);
assert.equal(logoutCalls,1);assert.equal(nodes.protected.hidden,true);
assert.match(nodes['auth-message'].textContent,/Unable to sign out/);
finishLogoutPending({users:[record],scannedCount:1,nextCursor:null});await settle();
assert.equal(nodes['user-rows'].children.length,0);
logoutFails=false;
await nodes.logout.fire('click');assert.equal(logoutCalls,2);assert.equal(nodes.protected.hidden,true);assert.equal(nodes['user-rows'].children.length,0);
windowEvents.pageshow({persisted:true});assert.equal(reloads,1);
assert.equal(view.registrationDate(null),'Not available');
assert.equal(view.visibleUsers([record],'active').length,1);
console.log('Mock dashboard passed: authorization, stats, safe text, confirm/cancel, PATCH refresh, local status filter, debounce, stale response, recoverable refresh, logout');
