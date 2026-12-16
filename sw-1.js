// ERP service worker — Design Wail Elzain
const CACHE='erp-wail-27e01611';
const ASSETS=['./','./index.html','./manifest.json','./config.js','./icon-192.png','./icon-512.png','./icon-maskable-512.png','./apple-touch-icon.png'];
const LIB=/^https:\/\/(cdn\.jsdelivr\.net|unpkg\.com)\/(npm\/)?@supabase\/supabase-js/;
self.addEventListener('install',e=>{e.waitUntil(caches.open(CACHE).then(c=>Promise.all(ASSETS.map(a=>c.add(a).catch(()=>null)))).then(()=>self.skipWaiting()));});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==CACHE&&k!=='erp-lib').map(k=>caches.delete(k)))).then(()=>self.clients.claim()));});
self.addEventListener('fetch',e=>{
  const r=e.request; if(r.method!=='GET') return;
  const u=new URL(r.url);
  if(LIB.test(r.url)){e.respondWith(caches.open('erp-lib').then(c=>c.match(r).then(m=>m||fetch(r).then(res=>{if(res&&(res.ok||res.type==='opaque'))c.put(r,res.clone());return res;}))));return;}
  if(u.origin!==location.origin) return;
  if(u.pathname.endsWith('/config.js')){e.respondWith(fetch(r,{cache:'no-store'}).then(res=>{if(res.ok){const c=res.clone();caches.open(CACHE).then(x=>x.put('./config.js',c));}return res;}).catch(()=>caches.match('./config.js',{ignoreSearch:true})));return;}
  if(r.mode==='navigate'){e.respondWith(fetch(r).then(res=>{if(res.ok){const c=res.clone();caches.open(CACHE).then(x=>x.put('./index.html',c));}return res;}).catch(()=>caches.match('./index.html').then(m=>m||caches.match('./'))));return;}
  e.respondWith(caches.match(r).then(m=>{const f=fetch(r).then(res=>{if(res&&res.ok){const c=res.clone();caches.open(CACHE).then(x=>x.put(r,c));}return res;}).catch(()=>m);return m||f;}));
});
