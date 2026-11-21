import {socialPage} from "./social-page.mjs";
const utf = new TextEncoder();
const hex = bytes => Array.from(new Uint8Array(bytes), x => x.toString(16).padStart(2,"0")).join("");
const random = () => hex(crypto.getRandomValues(new Uint8Array(32)));
const digest = async text => hex(await crypto.subtle.digest("SHA-256",utf.encode(text)));
async function verifier(password,salt) {
  const key=await crypto.subtle.importKey("raw",utf.encode(password),"PBKDF2",false,["deriveBits"]);
  return hex(await crypto.subtle.deriveBits({name:"PBKDF2",hash:"SHA-256",iterations:100000,salt:utf.encode(salt)},key,256));
}
export const hasLink = value => /(?:[a-z][a-z0-9+.-]*:\/|www\.|(?:[\p{L}\d-]+\.)+[\p{L}]{2,63}\b|(?:\d{1,3}\.){3}\d{1,3}|@|\[[\da-f:]+\])/iu.test(value.normalize("NFKC").replace(/[。｡]/g,".").replace(/\p{Cf}/gu,""));
const json=(value,status=200,extra={})=>Response.json(value,{status,headers:{"Cache-Control":"no-store",...extra}});
const fail=(message,status=400)=>json({error:message},status);
const cookie=(token,age)=>({"Set-Cookie":"__Host-fiveindo="+token+"; Path=/; Max-Age="+age+"; Secure; HttpOnly; SameSite=Strict"});
export async function social(req,env,parse) {
  const url=new URL(req.url), route=url.pathname, method=req.method;
  if(route==="/social" && method==="GET") return socialPage();
  const db=env.DB;
  if(!db) return fail("Social belum dikonfigurasi.",503);
  if(method==="POST" && req.headers.get("Origin")!==url.origin) return fail("Asal permintaan ditolak.",403);
  const token=req.headers.get("Cookie")?.match(/(?:^|;\s*)__Host-fiveindo=([a-f0-9]{64})(?:;|$)/)?.[1];
  const hash=token ? await digest(token) : "";
  const me=hash && await db.prepare("SELECT u.id,u.name FROM social_session s JOIN social_user u ON u.id=s.uid WHERE hash=? AND expires>unixepoch()").bind(hash).first();
  if(route==="/social/auth" && method==="POST"){
    const data=(await parse(req,1024))?.value;
    if(!data || !["login","register"].includes(data.mode) || typeof data.name!=="string" || !/^[A-Za-z0-9_]{3,24}$/.test(data.name??"") || typeof data.password!=="string" || data.password.length<12 || data.password.length>128) return fail("Gunakan username 3–24 karakter dan kata sandi 12–128 karakter.");
    const window=Math.floor(Date.now()/600000);
    const bucket=window+"-"+await digest(req.headers.get("CF-Connecting-IP")||"local");
    await db.prepare("DELETE FROM social_auth_limit WHERE bucket<?").bind(String(window)+"-").run();
    const limit=await db.prepare("INSERT INTO social_auth_limit VALUES (?,1) ON CONFLICT(bucket) DO UPDATE SET attempts=attempts+1 RETURNING attempts").bind(bucket).first();
    if(limit.attempts>20) return fail("Coba lagi dalam 10 menit.",429);
    let user=await db.prepare("SELECT * FROM social_user WHERE name=?").bind(data.name).first();
    const salt=user?.salt || random(), check=await verifier(data.password,salt);
    if(data.mode==="register"){
      if(user) return fail("Username sudah digunakan.",409);
      user=await db.prepare("INSERT INTO social_user(name,salt,verifier) VALUES(?,?,?) ON CONFLICT DO NOTHING RETURNING id").bind(data.name,salt,check).first();
      if(!user) return fail("Username sudah digunakan.",409);
    } else if(!user || user.verifier!==check) return fail("Username atau kata sandi salah.",401);
    const session=random();
    await db.batch([db.prepare("DELETE FROM social_session WHERE expires<=unixepoch()"),db.prepare("INSERT INTO social_session VALUES(?,?,unixepoch()+2592000)").bind(await digest(session),user.id)]);
    return json({ok:true},200,cookie(session,2592000));
  }
  if(!me) return fail("Masuk untuk membuka Social.",401);
  const id=me.id;
  if(route==="/social/logout" && method==="POST"){await db.prepare("DELETE FROM social_session WHERE hash=?").bind(hash).run();return json({},200,cookie("",0));}
  if(route==="/social/revoke" && method==="POST"){
    await db.prepare("DELETE FROM social_session WHERE uid=? AND hash<>?").bind(id,hash).run();
    return json({ok:true});
  }
  if(route==="/social/account" && method==="POST"){
    const data=(await parse(req,1024))?.value;
    const row=await db.prepare("SELECT salt,verifier FROM social_user WHERE id=?").bind(id).first();
    if(typeof data?.password!=="string" || data.password.length>128 || await verifier(data.password,row.salt)!==row.verifier) return fail("Kata sandi salah.",403);
    await db.prepare("DELETE FROM social_user WHERE id=?").bind(id).run();
    return json({},200,cookie("",0));
  }
  if(route==="/social/avatar" && method==="GET"){
    const avatar=await db.prepare("SELECT avatar FROM social_user WHERE id=?").bind(Number(url.searchParams.get("id"))).first("avatar");
    return avatar ? new Response(new Uint8Array(avatar),{headers:{"Content-Type":"image/jpeg","Cache-Control":"private,no-store","X-Content-Type-Options":"nosniff"}}) : fail("Avatar belum diatur.",404);
  }
  if(route==="/social/edit" && method==="POST"){
    const data=(await parse(req,160000))?.value;
    if(typeof data?.display!=="string" || data.display.trim().length>40 || typeof data.name!=="string" || !/^[A-Za-z0-9_]{3,24}$/.test(data.name)) return fail("Periksa nama dan username.");
    let avatar=null;
    if(data.image){
      if(typeof data.image!=="string" || !/^\/9j\/[A-Za-z0-9+/=]+$/.test(data.image)) return fail("Pilih foto JPEG.");
      try{avatar=Uint8Array.from(atob(data.image),c=>c.charCodeAt(0)).buffer;}catch{return fail("Foto tidak valid.");}
    }
    const updated=await db.prepare("UPDATE OR IGNORE social_user SET name=?,display=?,avatar=coalesce(?,avatar) WHERE id=?").bind(data.name,data.display.trim(),avatar,id).run();
    if((updated.meta?.changes??updated.changes)===0) return fail("Username sudah digunakan.",409);
    return json({ok:true});
  }
  if(route==="/social/profile" && method==="GET"){
    const target=Number(url.searchParams.get("id")||id);
    const profile=await db.prepare("SELECT id,name,display, avatar IS NOT NULL AS hasAvatar,joined,(SELECT count(*) FROM social_follow WHERE target=u.id) followers,(SELECT count(*) FROM social_follow WHERE uid=u.id) following,(SELECT count(*) FROM social_post WHERE uid=u.id AND clip IS NOT NULL) clips,EXISTS(SELECT 1 FROM social_follow WHERE target=u.id AND uid=?) followed FROM social_user u WHERE id=?").bind(id,target).first();
    return profile ? json({me,profile}) : fail("Profil tidak ditemukan.",404);
  }
  if(route==="/social/feed" && method==="GET"){
    const tab=url.searchParams.get("tab");
    if(tab==="Welcome") return json({me,rows:(await db.prepare("SELECT id uid,name,joined created FROM social_user ORDER BY joined DESC,id DESC LIMIT 80").all()).results});
    const {results}=await db.prepare("SELECT p.id,p.uid,u.name,p.body,p.created,p.parent,q.body quoted,v.name quotedName,(SELECT count(*) FROM social_reaction WHERE post=p.id AND emoji='❤️') hearts,(SELECT count(*) FROM social_reaction WHERE post=p.id AND emoji='🔥') fires,EXISTS(SELECT 1 FROM social_reaction WHERE post=p.id AND uid=? AND emoji='❤️') myHeart,EXISTS(SELECT 1 FROM social_reaction WHERE post=p.id AND uid=? AND emoji='🔥') myFire FROM social_post p JOIN social_user u ON u.id=p.uid LEFT JOIN social_post q ON q.id=p.parent LEFT JOIN social_user v ON v.id=q.uid WHERE (p.clip IS NOT NULL)=? ORDER BY p.id DESC LIMIT 80").bind(id,id,tab==="Media"?1:0).all();
    return json({me,rows:results});
  }
  if(route==="/social/clip" && method==="GET"){
    const clip=await db.prepare("SELECT clip FROM social_post WHERE id=?").bind(Number(url.searchParams.get("id"))).first("clip");
    if(!clip) return fail("Klip tidak ditemukan.",404);
    const bytes=new Uint8Array(clip), headers={"Content-Type":"video/mp4","Cache-Control":"private, no-store","Accept-Ranges":"bytes","X-Content-Type-Options":"nosniff"};
    const range=req.headers.get("Range");
    if(!range) return new Response(bytes,{headers});
    const m=/^bytes=(\d+)-(\d*)$/.exec(range);
    const a=m?Number(m[1]):-1,b=m&&m[2]?Math.min(Number(m[2]),bytes.length-1):bytes.length-1;
    if(a<0||a>b) return new Response(null,{status:416,headers:{"Content-Range":"bytes */"+bytes.length}});
    return new Response(bytes.slice(a,b+1),{status:206,headers:{...headers,"Content-Range":"bytes "+a+"-"+b+"/"+bytes.length}});
  }
  if(method!=="POST") return fail("Halaman tidak ditemukan.",404);
  if(route==="/social/post" || route==="/social/media"){
    let body="",parent=null,clip=null;
    if(route.endsWith("/post")){
      const data=(await parse(req,8192))?.value;
      body=typeof data?.body==="string"?data.body.trim():"";
      if(!body || body.length>800 || hasLink(body)) return fail("Kirim teks hingga 800 karakter tanpa tautan.");
      parent=data.parent??null;
      if(parent!==null && (!Number.isSafeInteger(parent)|| !await db.prepare("SELECT id FROM social_post WHERE id=? AND clip IS NULL").bind(parent).first())) return fail("Pesan asal sudah tidak tersedia.");
    } else {
      const size=Number(req.headers.get("Content-Length"));
      if(!size || size>1800000 || req.headers.get("Content-Type")!=="video/mp4") return fail("Pilih klip MP4 maksimal 1,8 MB.");
      clip=await req.arrayBuffer();
      if(clip.byteLength!==size || size<24 || new TextDecoder().decode(clip.slice(4,8))!=="ftyp") return fail("Berkas MP4 tidak valid.");
    }
    try{await db.prepare("INSERT INTO social_post(uid,body,parent,clip) VALUES(?,?,?,?)").bind(id,body,parent,clip).run();}
    catch(e){if(String(e).includes("social_cooldown")||String(e.cause).includes("social_cooldown")) return fail("Tunggu 5 detik sebelum mengirim lagi.",429);throw e;}
    return json({ok:true});
  }
  const data=(await parse(req,1024))?.value;
  if(!data || !Number.isSafeInteger(data.id)) return fail("ID tidak valid.");
  if(route==="/social/delete") await db.prepare("DELETE FROM social_post WHERE uid=? AND id=?").bind(id,data.id).run();
  else if(route==="/social/react" && ["❤️","🔥"].includes(data.emoji)){
    const query=data.remove?"DELETE FROM social_reaction WHERE uid=? AND post=? AND emoji=?":"INSERT OR IGNORE INTO social_reaction(uid,post,emoji) SELECT ?,?,? WHERE EXISTS(SELECT 1 FROM social_post WHERE id=?)";
    await db.prepare(query).bind(...(data.remove?[id,data.id,data.emoji]:[id,data.id,data.emoji,data.id])).run();
  } else if(route==="/social/follow" && data.id!==id){
    const q=data.remove?"DELETE FROM social_follow WHERE uid=? AND target=?":"INSERT OR IGNORE INTO social_follow SELECT ?,id FROM social_user WHERE id=?";
    await db.prepare(q).bind(id,data.id).run();
  } else return fail("Tindakan tidak tersedia.");
  return json({ok:true});
}
