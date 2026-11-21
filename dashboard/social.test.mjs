import {DatabaseSync} from "node:sqlite";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import worker from "./worker.mjs";
const sql=new DatabaseSync(":memory:");
sql.exec(readFileSync(new URL("./migrations/0001_social.sql",import.meta.url),"utf8"));
const adapter={prepare(query){
 const stmt=sql.prepare(query);
 return {args:[],bind(...args){this.args=args.map(x=>x instanceof ArrayBuffer?new Uint8Array(x):x);return this;},
 run(){return stmt.run(...this.args);},all(){return {results:stmt.all(...this.args)};},
 first(k){const row=stmt.get(...this.args);return k?row?.[k]:row;}};
},batch(items){sql.exec("BEGIN");try{for(const q of items)q.run();sql.exec("COMMIT");}catch(e){sql.exec("ROLLBACK");throw e;}}};
const origin="https://social.test";
async function call(path,body,token="",extra={}){
 const opts={method:body===undefined?"GET":"POST",headers:{Origin:origin,Cookie:token,"Content-Type":"application/json",...extra}};
 if(body!==undefined)opts.body=body instanceof Uint8Array?body:JSON.stringify(body);
 return worker.fetch(new Request(origin+"/social/"+path,opts),{DB:adapter});
}
async function account(name){const r=await call("auth",{mode:"register",name,password:"example-strong-pass"});assert.equal(r.status,200);return r.headers.get("set-cookie").split(";")[0];}
const a=await account("testerA"),b=await account("testerB");
assert.equal((await call("feed?tab=Chat")).status,401);
assert.equal((await call("post",{body:"discord.gg/test"},a)).status,400);
assert.equal((await call("post",{body:"halo"},a)).status,200);
assert.equal((await call("post",{body:"lagi"},a)).status,429);
const feed=async(tab,token)=>(await (await call("feed?tab="+tab,undefined,token)).json()).rows;
const first=(await feed("Chat",b))[0];
await call("post",{body:"hai",parent:first.id},b);
assert.equal((await feed("Chat",a))[0].quoted,"halo");
await call("react",{id:first.id,emoji:"🔥"},b);
assert.equal((await feed("Chat",a))[1].fires,1);
await call("delete",{id:first.id},b);
assert.equal((await feed("Chat",a)).length,2);
await call("follow",{id:first.uid},b);
assert.equal((await (await call("profile",undefined,a)).json()).profile.followers,1);
assert.equal((await feed("Welcome",b)).length,2);
assert.equal((await call("welcome",{body:"fake"},b)).status,400);
const login=await call("auth",{mode:"login",name:"testerA",password:"example-strong-pass"});
assert.equal(login.status,200);assert.equal((await feed("Welcome",b)).length,2);
sql.exec("UPDATE social_user SET last_post=0");
const clip=new Uint8Array(32);clip.set(new TextEncoder().encode("ftyp"),4);
assert.equal((await call("media",clip,a,{"Content-Type":"video/mp4","Content-Length":"32"})).status,200);
const media=(await feed("Media",b))[0];assert.ok(media);
const range=await call("clip?id="+media.id,undefined,b,{Range:"bytes=4-7"});
assert.equal(range.status,206);assert.equal(await range.text(),"ftyp");
assert.equal((await feed("Chat",a)).length,2);
await call("delete",{id:first.id},a);
assert.equal((await feed("Chat",a))[0].parent,null);
await call("revoke",{},a);
assert.equal((await call("profile",undefined,login.headers.get("set-cookie").split(";")[0])).status,401);
await call("account",{password:"example-strong-pass"},a);
assert.equal((await call("profile",undefined,a)).status,401);
assert.equal((await feed("Media",b)).length,0);
console.log("PASS: two accounts, sessions, chat, replies, link blocking, 5s cooldown, reactions, ownership, welcome, follow, clip ranges, deletion and revocation");
