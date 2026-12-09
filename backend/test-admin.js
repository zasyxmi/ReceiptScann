
const assert = require('node:assert/strict');
const fs = require('node:fs'), vm = require('node:vm');
const {createAdminController} = require('./controllers/adminController');
let passed = 0;
const check = (a,b) => {assert.deepEqual(a,b); passed++;};
const response = () => ({code:200,status(c){this.code=c;return this;},json(body){this.body=body;return this;}});
const profiles = new Map([['actor',{role:'admin',status:'active'}],
 ['normal',{role:'user',status:'active'}],['other',{role:'admin',status:'active'}]]);
let updates=0;
const users={doc:uid=>({uid})};
const db={collection:()=>users,runTransaction:async f=>f({
 get:async ref=>({exists:profiles.has(ref.uid),data:()=>profiles.get(ref.uid)}),
 update:(ref,data)=>{updates++;profiles.set(ref.uid,{...profiles.get(ref.uid),...data});}
})};
const controller=createAdminController(db);
const sandbox={module:{exports:{}},console:{error(){}},require:()=>({
 db:{collection:()=>({doc:uid=>({get:async()=>({exists:profiles.has(uid),data:()=>profiles.get(uid)})})})},
 auth:{verifyIdToken:async token=>{if(token!=='valid')throw Error();return{uid:'actor',email_verified:true};}}
})};
vm.runInNewContext(fs.readFileSync(require.resolve('./middleware/authMiddleware'),'utf8'),sandbox);
const {verifyToken,requireAdmin}=sandbox.module.exports;
(async()=>{
 let res=response();
 await verifyToken({headers:{}},res,()=>assert.fail());check(res.code,401);
 res=response();await verifyToken({headers:{authorization:'Bearer bad'}},res,()=>assert.fail());check(res.code,401);
 for(const [uid,verified,expected] of [['normal',true,403],['actor',false,403],['actor',true,200]]){
  res=response();let allowed=false;
  await requireAdmin({user:{uid,emailVerified:verified,role:'admin'}},res,()=>allowed=true);
  check(res.code,expected);check(allowed,expected===200);
 }
 profiles.get('actor').status='inactive';
 res=response();await requireAdmin({user:{uid:'actor',emailVerified:true}},res,()=>assert.fail());check(res.code,403);
 profiles.get('actor').status='active';
 for(const [uid,body,expected] of [
  ['normal',{status:'inactive'},200],['normal',{status:'inactive'},200],
  ['normal',{status:'active',role:'admin'},400],['normal',{status:'bad'},400],
  ['missing',{status:'inactive'},404],['actor',{status:'inactive'},403],
  ['other',{status:'inactive'},403],['bad/id',{status:'inactive'},400]]){
  res=response();await controller.status({user:{uid:'actor'},params:{uid},body},res);check(res.code,expected);
 }
 check(updates,1);
 profiles.get('actor').status='inactive';
 res=response();await controller.status({user:{uid:'actor'},params:{uid:'normal'},body:{status:'active'}},res);check(res.code,403);
 check(profiles.get('normal').role,'user');

 const query = {
  where(){return this;}, orderBy(){return this;}, limit(n){check(n,2);return this;},
  startAfter(cursor){check(cursor,'cursor-id');return this;},
  get:async()=>({docs:[
    {id:'u1',data:()=>({fullName:'Alice',email:'alice@example.invalid',role:'user',status:'active',secret:'omit'})},
    {id:'u2',data:()=>({fullName:'Bob',email:'bob@example.invalid',role:'user',status:'inactive'})}
  ]})
 };
 const listing=createAdminController({collection:()=>query});
 res=response();await listing.list({query:{search:'ALICE',cursor:'cursor-id',limit:'2'}},res);
 check(res.body.users.length,1);check(res.body.nextCursor,'u2');check(res.body.users[0].secret,undefined);
 res=response();await listing.list({query:{limit:'1000'}},res);check(res.code,400);
 let created;
 const userSandbox={module:{exports:{}},console:{error(){}},require:name=>
  name.includes('cloud') ? {auth:{getUser:async()=>({displayName:'Test',email:'test@example.invalid'})},
    db:{collection:()=>({doc:()=>({})}),runTransaction:async f=>f({
      get:async()=>({exists:false}),set:(ref,data)=>created=data})}} :
    {FieldValue:{serverTimestamp:()=>0}}};
 vm.runInNewContext(fs.readFileSync(require.resolve('./controllers/userController'),'utf8'),userSandbox);
 const profileController=userSandbox.module.exports;
 res=response();await profileController.createProfile({user:{uid:'new',role:'admin'},body:{fullName:'Test'}},res);
 check(res.code,201);check(created.role,'user');check(created.status,'active');
 res=response();await profileController.createProfile({user:{uid:'new'},body:{fullName:'Test',role:'admin'}},res);
 check(res.code,400);
 res=response();await profileController.updateProfile({user:{uid:'new'},body:{fullName:'Test',status:'active'}},res);
 check(res.code,400);
 const counts = [];
 const countQuery = (name, filters=[]) => ({
   where:(key, op, value)=>countQuery(name,[...filters,[key,value]]),
   count:()=>({get:async()=>{
     counts.push([name,filters]);
     return {data:()=>({count:name==='receipts'?3:filters.some(([key])=>key==='status')?1:2})};
   }})
 });
 const statsController=createAdminController({collection:name=>countQuery(name)});
 res=response();await statsController.stats({},res);
 check(res.body.data,{totalUsers:2,activeUsers:1,inactiveUsers:1,totalReceipts:3});
 check(counts.filter(([name])=>name==='users').every(([,filters])=>filters.some(([key,value])=>key==='role'&&value==='user')),true);
 check(counts.length,4);
 console.log('Admin mock assertions passed: '+passed);
})().catch(error=>{console.error(error);process.exitCode=1;});
