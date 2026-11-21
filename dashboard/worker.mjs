import {social} from "./social.mjs";
const UUID = /^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/i;
const encode = new TextEncoder();
const noCache = {"cache-control":"no-store","x-content-type-options":"nosniff"};

function json(value, status = 200) {
  return Response.json(value, {status,headers:noCache});
}

async function parse(request, max) {
  if (!request.body || !/^application\/json(?:\s*;|$)/i.test(request.headers.get("content-type") || "")) return null;
  const reader = request.body.getReader();
  let total = 0;
  const decoder = new TextDecoder("utf-8", {fatal:true});
  let raw = "";
  try {
    while (true) {
      const {done,value} = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > max) {
        await reader.cancel();
        return null;
      }
      raw += decoder.decode(value, {stream:true});
    }
    raw += decoder.decode();
    const value = JSON.parse(raw);
    return value && typeof value === "object" && !Array.isArray(value) ? {raw,value} : null;
  } catch {
    return null;
  } finally {
    reader.releaseLock();
  }
}

async function register(request, db) {
  const parsed = await parse(request, 1024);
  const install = parsed?.value?.installId;
  if (typeof install !== "string" || !UUID.test(install)) return json({error:"invalid_install"},400);
  const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", encode.encode(install.toLowerCase())));
  const code = "5I-"+Array.from(hash.slice(0,12), b => b.toString(16).padStart(2,"0")).join("").toUpperCase();
  await db.prepare("INSERT OR IGNORE INTO whitelist(code) VALUES (?)").bind(code).run();
  return json({code});
}

async function acceptDonation(request, env) {
  const secret = env.BAGIBAGI_WEBHOOK_TOKEN;
  if (!secret) return json({error:"webhook_not_configured"},503);
  const signature = request.headers.get("x-bagibagi-signature") || "";
  if (!/^[\da-f]{64}$/i.test(signature)) return json({error:"invalid_signature"},401);
  const parsed = await parse(request, 32768);
  if (!parsed) return json({error:"invalid_payload"},400);

  const key = await crypto.subtle.importKey("raw",encode.encode(secret),{name:"HMAC",hash:"SHA-256"},false,["verify"]);
  const bytes = Uint8Array.from(signature.match(/../g),part=>parseInt(part,16));
  const verify = body => crypto.subtle.verify("HMAC",key,bytes,encode.encode(body));
  if (!await verify(parsed.raw) && !await verify(JSON.stringify(parsed.value))) return json({error:"invalid_signature"},401);

  const row = parsed.value;
  const codes = typeof row.message === "string" ? row.message.match(/\b5I-[A-F0-9]{24}\b/gi) : null;
  const distinct = [...new Set((codes || []).map(value=>value.toUpperCase()))];
  if (distinct.length !== 1) return json({attributed:false});
  if (typeof row.transaction_id !== "string" || !/^bagibagi-[A-Za-z0-9-]{8,64}$/.test(row.transaction_id) ||
      !Number.isSafeInteger(row.amount) || row.amount < 1 || row.amount > 10000000000) {
    return json({error:"invalid_transaction"},400);
  }
  const result = await env.DB.prepare(
    "INSERT OR IGNORE INTO donation(transaction_id, code, amount) SELECT ?, code, ? FROM whitelist WHERE code = ?"
  ).bind(row.transaction_id,row.amount,distinct[0]).run();
  return json({attributed:result.meta.changes === 1});
}

async function metrics(env) {
  if (!env.DB) return {count:null,total:null};
  const row = await env.DB.prepare(
    "SELECT (SELECT COUNT(*) FROM whitelist) AS devices, (SELECT COALESCE(SUM(amount),0) FROM donation) AS total"
  ).first();
  return {count:row.devices,total:env.BAGIBAGI_WEBHOOK_TOKEN ? row.total : null};
}

function dashboard({count,total}) {
  const fmt = new Intl.NumberFormat("id-ID");
  return new Response(`<!doctype html><html lang="id"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>5IVEINDO Whitelist</title><style>
:root{color-scheme:light dark;font:16px/1.5 system-ui;color:#142031;background:#f4f5f7}*{box-sizing:border-box}body{margin:0}main{max-width:820px;margin:auto;padding:clamp(24px,7vw,70px) 20px}h1{font-size:clamp(28px,5vw,42px);letter-spacing:-.04em;margin:0 0 28px}section{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,255px),1fr));gap:12px}article{background:white;border:1px solid #d8dce3;border-radius:8px;padding:20px}h2{font-size:16px;margin:0 0 12px}strong{display:block;font-size:clamp(25px,5vw,40px);line-height:1.18}p{font-size:14px;color:#536072;margin:11px 0 0}@media(prefers-color-scheme:dark){:root{background:#14191f;color:#eef1f4}article{background:#1e252d;border-color:#3f4853}p{color:#b3bfce}}
</style><main><h1>5IVEINDO Whitelist</h1><section><article><h2>Perangkat menekan Whitelist</h2><strong>${count===null?"—":fmt.format(count)}</strong><p>${count===null?"Pencatatan belum tersambung.":"Satu hitungan per pemasangan aplikasi. Akses tetap dikonfirmasi admin."}</p></article><article><h2>Total donasi dari alur Whitelist</h2><strong>${total===null?"—":fmt.format(total)+" koin"}</strong><p>${total===null?"Webhook Bagibagi belum tersambung.":"Transaksi terverifikasi dengan kode Whitelist."}</p></article></section></main></html>`,
    {headers:{...noCache,"content-type":"text/html; charset=utf-8","content-security-policy":"default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'"}});
}

export default {
  async fetch(request, env) {
    const {pathname}=new URL(request.url);
    try {
      if (pathname === "/social" || pathname.startsWith("/social/")) return await social(request,env,parse);
      if (pathname === "/" && request.method === "GET") return dashboard(await metrics(env));
      if (!env.DB) return json({error:"database_not_configured"},503);
      if (pathname === "/api/whitelist" && request.method === "POST") return await register(request, env.DB);
      if (pathname === "/webhooks/bagibagi" && request.method === "POST") return await acceptDonation(request, env);
      if (pathname === "/api/totals" && request.method === "GET") return json(await metrics(env));
      return json({error:"not_found"},404);
    } catch (error) {
      console.error("5IVEINDO request failed",pathname,error.name);
      return pathname === "/" ? dashboard({count:null,total:null}) : json({error:"temporarily_unavailable"},503);
    }
  }
};
