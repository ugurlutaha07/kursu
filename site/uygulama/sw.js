// Arayüzü saklar; internet yavaşken de hemen açılır. Videolar ve kapaklar saklanmaz.
const NAME = 'kursu-2.2.0', FILES = ['./', 'style.css', 'words.js', 'topics.js', 'icons.js', 'core.js', 'host.js', 'app.js', 'icon.png'];
addEventListener('install', e => e.waitUntil(caches.open(NAME).then(c => c.addAll(FILES)).then(() => skipWaiting())));
addEventListener('activate', e => e.waitUntil(caches.keys().then(l => Promise.all(l.filter(k => k !== NAME).map(k => caches.delete(k)))).then(() => clients.claim())));
addEventListener('fetch', e => {
  const u = new URL(e.request.url); if (e.request.method !== 'GET' || u.origin !== location.origin) return;
  // Önce ağ: yeni sürüm hemen gelir; ağ yoksa saklanan kopya
  e.respondWith(fetch(e.request).then(r => { if (r.ok) { const c = r.clone(); caches.open(NAME).then(x => x.put(e.request, c)); } return r; }).catch(() => caches.match(e.request, {ignoreSearch: true}).then(r => r || Response.error())));
});
