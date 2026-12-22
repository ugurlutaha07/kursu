// Arayüzün Chrome, Edge ve Brave'deki karşılığı. YouTube hesabı tarayıcıdaki oturumdur; ayrıca giriş gerekmez.
'use strict';
globalThis.localCache = {get(k) { try { return JSON.parse(localStorage.getItem(k)); } catch { return null; } }, set(k, v) { localStorage.setItem(k, JSON.stringify(v)); }};
{
  const HOME = 'https://www.youtube.com', P = navigator.userAgentData?.platform || navigator.platform, GUARD = 10;
  let frame, on = () => {}, onKey = () => {}, onSite = () => {}, signed = !!localCache.get('hesap');
  const box = () => frame ||= document.body.appendChild(Object.assign(document.createElement('iframe'), {id: 'embed', allow: 'autoplay; fullscreen; picture-in-picture; encrypted-media', hidden: true}));
  addEventListener('message', e => { if (!frame || e.source !== frame.contentWindow || e.origin !== HOME) return; if (e.data?.kursu) on(e.data.kursu); else if (e.data?.kursuKey) { focus(); onKey(e.data.kursuKey); } });
  document.addEventListener('visibilitychange', () => { if (!document.hidden) onSite(); });
  globalThis.HOST = {
    os: /mac/i.test(P) ? 'mac' : /win/i.test(P) ? 'win' : 'linux', version: chrome.runtime.getManifest().version, cache: localCache,
    async start() { const r = await chrome.declarativeNetRequest.getDynamicRules(); HOST.guard.on = r.some(x => x.id === GUARD); return {library: localStorage.getItem('kitaplik'), lang: /^tr/i.test(navigator.language) ? 'tr' : 'en'}; },
    save: s => localStorage.setItem('kitaplik', s),
    async request(path, o = {}) {
      const stop = new AbortController(), r = await fetch(HOME + path, {method: o.method || 'GET', body: o.body, credentials: 'include', headers: {'Accept-Language': (o.lang || document.documentElement.lang) === 'en' ? 'en-US,en;q=0.9' : 'tr-TR,tr;q=0.9,en;q=0.6', ...(o.method === 'POST' ? {'Content-Type': 'application/json'} : {})}, signal: AbortSignal.any([stop.signal, AbortSignal.timeout(20000)])});
      if (!o.until) { const text = await r.text(), m = /"LOGGED_IN":(true|false)/.exec(text); if (m && (m[1] === 'true') !== signed) { signed = m[1] === 'true'; localCache.set('hesap', signed); onSite(); } return {status: r.status, url: r.url, text}; }
      const read = r.body.getReader(), dec = new TextDecoder(); let tail = '';
      for (;;) { const {done, value} = await read.read(); if (done) return {status: r.status, url: r.url, text: ''}; tail += dec.decode(value, {stream: true}); const k = tail.indexOf(o.until); if (k >= 0 && tail.indexOf('"', k + o.until.length) > 0) { stop.abort(); return {status: r.status, url: r.url, text: tail.slice(k, k + 200)}; } tail = tail.slice(-200); }
    },
    player: {
      on: f => { on = f; },
      open(o) { const f = box(), n = f.cloneNode(); n.name = 'kursu:' + JSON.stringify({id: o.id, rate: o.rate || 1}); n.src = `${HOME}/watch?v=${o.id}&hl=${o.lang}${o.t > 5 ? '&t=' + Math.floor(o.t) + 's' : ''}`; f.replaceWith(n); frame = n; },
      close() { frame?.remove(); frame = null; }, rect(r) { if (!frame) return; frame.hidden = !r; if (r) Object.assign(frame.style, {left: r.x + 'px', top: r.y + 'px', width: r.w + 'px', height: r.h + 'px', borderRadius: (r.r || 0) + 'px'}); },
      cmd(c, x) { frame?.contentWindow.postMessage({kursu: c, x}, HOME); },
    },
    account: async () => signed, onSite: f => { onSite = f; }, onKey: f => { onKey = f; },
    siteTab: (kind, lang) => chrome.tabs.create({url: kind === 'login' ? `https://accounts.google.com/ServiceLogin?service=youtube&hl=${lang}&continue=${encodeURIComponent(HOME + '/signin?action_handle_signin=true&app=desktop&next=%2F')}` : HOME + '/results?search_query=ders'}),
    /** İsteğe bağlı: YouTube'un ana sayfası, akışları ve Shorts yerine Kürsü açılır. */
    guard: {on: false, async set(v) { await chrome.declarativeNetRequest.updateDynamicRules({removeRuleIds: [GUARD], addRules: v ? [{id: GUARD, action: {type: 'redirect', redirect: {extensionPath: '/index.html'}}, condition: {regexFilter: '^https://www\\.youtube\\.com/(\\?.*|feed/(trending|explore|recommended).*|shorts.*)?$', resourceTypes: ['main_frame']}}] : []}); HOST.guard.on = v; }},
    external: u => chrome.tabs.create({url: u}), copy: s => navigator.clipboard.writeText(s),
    async exportText(name, body, type) { const a = Object.assign(document.createElement('a'), {href: URL.createObjectURL(new Blob([body], {type})), download: name}); a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 1e4); },
    importText: () => new Promise(yes => { const i = Object.assign(document.createElement('input'), {type: 'file', accept: '.json,application/json'}); i.onchange = async () => yes(i.files[0] ? await i.files[0].text() : null); i.oncancel = () => yes(null); i.click(); }),
  };
}
