// Served on the same origin as the API. All user content is inserted as text.
function client(){
  const root=document.querySelector("main"), status=document.querySelector("[role=status]");
  let tab=location.hash==="#profile"?"Profil":"Chat", me=null, target=null, reply=null, cooldown=0, revision=0, busy=false;
  const node=(tag,value)=>{const n=document.createElement(tag);if(value!=null)n.textContent=value;return n;};
  const action=(title,fn)=>{const b=node("button",title);b.onclick=async()=>{try{await fn();}catch(e){status.textContent=e.message;}};return b;};
  async function api(path,body){
    const opts=body===undefined?{}:{method:"POST",headers:{"Content-Type":body instanceof File?"video/mp4":"application/json"},body:body instanceof File?body:JSON.stringify(body)};
    const r=await fetch("/social/"+path,opts),data=await r.json();
    if(!r.ok){if(r.status===401 && me){me=null;login();}throw Error(data.error||"Layanan belum tersedia.");}
    return data;
  }
  function login(){
    root.replaceChildren();const form=node("form"), name=node("input"),pass=node("input");
    name.placeholder="Username";name.autocomplete="username";pass.type="password";pass.autocomplete="current-password";pass.placeholder="Kata sandi";
    const submit=node("button","Masuk");const reg=action("Buat akun",()=>auth("register"));reg.type="button";
    form.append(node("h2","Akun 5IVEINDO"),name,pass,submit,reg);
    async function auth(mode){await api("auth",{mode,name:name.value.trim(),password:pass.value});pass.value="";status.textContent="";await show(tab);}
    form.onsubmit=async e=>{e.preventDefault();try{await auth("login");}catch(e){status.textContent=e.message;}};
    root.append(form);
  }
  async function show(next,id=null){
    const rev=++revision;tab=next;target=id;reply=null;status.textContent="";
    const result=await api(next==="Profil"?"profile"+(id?"?id="+id:""):"feed?tab="+next);
    if(rev!==revision)return;
    me=result.me;root.replaceChildren();
    const nav=node("nav");for(const key of ["Chat","Media","Welcome","Profil"]){const b=action(key,()=>show(key));b.classList.toggle("active",key===tab);nav.append(b);}root.append(nav);
    if(next==="Profil"){
      const p=result.profile, card=node("article");if(p.hasAvatar){const image=node("img");image.src="/social/avatar?id="+p.id;image.width=56;image.height=56;image.style.borderRadius="50%";card.append(image);}
      card.append(node("h2",p.display||p.name),node("small","@"+p.name+" · ID Social "+p.id));
      const stats=node("section");for(const [v,k] of [[p.followers,"Pengikut"],[p.following,"Mengikuti"],[p.clips,"Klip"]]){const cell=node("div");cell.append(node("strong",v),node("small",k));stats.append(cell);}
      card.append(stats,node("p","Waktu bermain · Menunggu data sesi game"));
      if(p.id!==me.id)card.append(action(p.followed?"Berhenti mengikuti":"Ikuti",async()=>{await api("follow",{id:p.id,remove:!!p.followed});await show("Profil",p.id);}));
      else {
        const edit=node("details");edit.append(node("summary","Edit profil Social"));
        const username=node("input"),display=node("input"),file=node("input");username.value=p.name;display.value=p.display||"";display.placeholder="Nama tampilan";file.type="file";file.accept="image/*";
        edit.append(username,display,file,action("Simpan",async()=>{
          let image=null;
          if(file.files[0]){
            const url=URL.createObjectURL(file.files[0]);
            try{const photo=new Image();photo.src=url;await photo.decode();
              const canvas=document.createElement("canvas");canvas.width=canvas.height=256;
              const side=Math.min(photo.naturalWidth,photo.naturalHeight);
              canvas.getContext("2d").drawImage(photo,(photo.naturalWidth-side)/2,(photo.naturalHeight-side)/2,side,side,0,0,256,256);
              image=canvas.toDataURL("image/jpeg",0.74).split(",")[1];
            }finally{URL.revokeObjectURL(url);}
          }
          await api("edit",{name:username.value.trim(),display:display.value.trim(),image});await show("Profil");
        }));card.append(edit);
        const account=node("details");account.append(node("summary","Keamanan akun"));
        const password=node("input");password.type="password";password.placeholder="Konfirmasi kata sandi";password.autocomplete="current-password";
        account.append(action("Keluar dari perangkat lain",async()=>{await api("revoke",{});status.textContent="Sesi perangkat lain ditutup.";}),node("p","Hapus akun beserta pesan, klip, dan koneksi pengikut secara permanen."),password,action("Hapus akun saya",async()=>{await api("account",{password:password.value});me=null;login();}));
        card.append(account);
        card.append(action("Keluar dari akun",async()=>{await api("logout",{});me=null;login();}));}
      root.append(card);return;
    }
    const list=node("div");list.id="feed";
    if(next!=="Welcome"){
      const form=node("form"), input=node("input"),quote=node("small");quote.id="reply";
      if(next==="Media"){input.type="file";input.accept="video/mp4";}else{input.maxLength=800;input.placeholder="Tulis pesan…";}
      const send=node("button",next==="Media"?"Bagikan klip":"Kirim");
      send.id="send";form.append(quote,input,send);root.append(form);
      form.onsubmit=async e=>{
        e.preventDefault();if(busy||Date.now()<cooldown)return;busy=true;tick();
        try{if(next==="Media" && (!input.files[0]||input.files[0].size>1800000))throw Error("Pilih MP4 maksimal 1,8 MB.");
          await api(next==="Media"?"media":"post",next==="Media"?input.files[0]:{body:input.value,parent:reply});
          cooldown=Date.now()+5000;input.value="";reply=null;quote.textContent="";status.textContent="";await refresh();
        }catch(e){status.textContent=e.message;}finally{busy=false;tick();}
      };
    }
    root.append(list);render(list,result.rows);
  }
  function tick(){const b=document.querySelector("#send");if(!b)return;const n=Math.max(0,Math.ceil((cooldown-Date.now())/1000));b.disabled=busy||n>0;b.textContent=n?n+" dtk":tab==="Media"?"Bagikan klip":"Kirim";}
  function render(list,rows){
    const stamp=JSON.stringify(rows);if(list.dataset.stamp===stamp)return;
    // Keep a playing clip mounted while refreshing other tabs normally.
    if([...list.querySelectorAll("video")].some(v=>!v.paused))return;
    list.dataset.stamp=stamp;list.replaceChildren();
    if(!rows.length)list.append(node("p",tab==="Media"?"Belum ada klip.":"Belum ada pesan."));
    for(const row of rows){
      const card=node("article"),head=node("header");head.append(action(row.name,()=>show("Profil",row.uid)),node("small",new Date(row.created*1000).toLocaleString("id-ID")));card.append(head);
      if(tab==="Welcome")card.append(node("p","Selamat datang di 5IVEINDO, "+row.name+"!"));
      else{
        if(row.parent)card.append(node("blockquote",(row.quotedName||"")+" · "+(row.quoted||"")));
        if(tab==="Media"){const v=node("video");v.src="/social/clip?id="+row.id;v.controls=true;v.playsInline=true;v.preload="none";card.append(v);}else card.append(node("p",row.body));
        const controls=node("footer");
        for(const [emoji,count,mine] of [["❤️",row.hearts,row.myHeart],["🔥",row.fires,row.myFire]]) controls.append(action(emoji+" "+count,async()=>{await api("react",{id:row.id,emoji,remove:!!mine});await refresh();}));
        if(tab==="Chat")controls.append(action("Balas",()=>{reply=row.id;document.querySelector("#reply").replaceChildren(action("↩ "+row.name+"  ×",()=>{reply=null;document.querySelector("#reply").replaceChildren();}));document.querySelector("form input").focus();}));
        if(row.uid===me.id)controls.append(action("Hapus",async()=>{if(card.dataset.confirmDelete==="yes"){await api("delete",{id:row.id});await refresh();}else{card.dataset.confirmDelete="yes";status.textContent="Tekan Hapus sekali lagi untuk mengonfirmasi.";}}));
        card.append(controls);
      }list.append(card);
    }
  }
  async function refresh(){const rev=revision,list=document.querySelector("#feed");if(!me||!list||tab==="Profil")return;const r=await api("feed?tab="+tab);if(rev===revision)render(list,r.rows);}
  setInterval(()=>{if(!document.hidden)refresh().catch(e=>{status.textContent=e.message;});},3500);
  setInterval(tick,250);
  show(tab).catch(e=>{login();status.textContent=e.message;});
}
export function socialPage(){
 const nonce=crypto.randomUUID();
 return new Response('<!doctype html><html lang="id"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><style>:root{font:16px system-ui;color-scheme:light dark}body{margin:0;padding:8px 14px;color:CanvasText;background:Canvas}main{max-width:820px;margin:auto}nav,header,footer,section,form{display:flex;gap:8px;align-items:center;flex-wrap:wrap}nav{position:sticky;top:0;padding:8px 0;background:Canvas;z-index:1}button,input{font:inherit;padding:8px 13px;border-radius:14px;border:1px solid #8886;background:transparent;color:inherit}button.active,form button:first-of-type{background:#a21930;color:white}article,form{padding:12px 0;border-bottom:1px solid #8885}input{min-width:0;flex:1}form small:empty{display:none}h2{margin:4px 0}footer button,header button{font-size:14px}header button{border:0;padding-left:0;font-weight:650}small{opacity:.75}p,blockquote{overflow-wrap:anywhere}blockquote{border-left:2px solid #bc3645;margin:6px 0;padding-left:8px}video{max-width:100%;max-height:45vh}section{gap:25px;margin:16px 0}section strong,section small{display:block}strong{font-size:25px}[role=status]:empty{display:none}</style><body><p role="status"></p><main></main><script nonce="'+nonce+'">('+client.toString()+')()</script></body></html>',{headers:{"Content-Type":"text/html; charset=utf-8","Cache-Control":"no-store","Content-Security-Policy":"default-src \'self\'; script-src \'nonce-"+nonce+"\'; style-src \'unsafe-inline\'; img-src \'self\' blob:; object-src \'none\'; frame-ancestors \'none\'; base-uri \'none\'" }});
}
