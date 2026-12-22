// iPhone için web sürümü. Tarayıcı, YouTube'un sayfalarını başka bir siteden okumaya izin vermez; bu yüzden hazır katalogda arar
// ve videoyu YouTube'un gömülü oynatıcısıyla açar. Kayıt yalnızca bu cihazda durur.
'use strict';
globalThis.localCache = {get(k) { try { return JSON.parse(localStorage.getItem(k)); } catch { return null; } }, set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch {} }};
{
  const D = document, IOS = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1), ANDROID = /Android/.test(navigator.userAgent);
  const TR = () => D.documentElement.lang !== 'en', INSTALLED = matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
  /** Katalog, YouTube istemcisinin yerine geçer; arayüz aradaki farkı bilmez. */
  class Catalog {
    constructor() { this.offline = true; this.loaded = {}; }
    async data(lang) {
      this.loaded[lang] ||= fetch(`katalog-${lang}.json`).then(r => { if (!r.ok) throw 0; return r.json(); }).then(o => {
        const subs = {}, all = new Map(); const add = i => { if (!all.has(i.id)) all.set(i.id, i); return all.get(i.id); };
        for (const [k, s] of Object.entries(o.subs)) subs[k] = {v: s.v.map(([id, title, channel, channelID, seconds, views]) => add({kind: 'video', id, title, channel, channelID, seconds, views, age: '', coverID: id, count: 0, isCourse: false})), l: s.l.map(([id, title, channel, channelID, count, coverID, c]) => add({kind: 'list', id, title, channel, channelID, seconds: 0, views: 0, age: '', coverID, count, isCourse: !!c}))};
        return {subs, all: [...all.values()]};
      }).catch(() => { delete this.loaded[lang]; throw Object.assign(new Error('network'), {code: 'network'}); });
      return this.loaded[lang];
    }
    async feed(kind, a, lang) {
      const d = await this.data(lang), of = t => CORE.topics.find(x => x.id === t).subs.map(s => d.subs[s.id]).filter(Boolean), sub = d.subs[a] || {v: [], l: []};
      const weave = p => Array.from({length: 4}, (_, k) => p.map(x => x[k]).filter(Boolean)).flat();
      switch (kind) {
        case 'popular': return {items: sub.v}; case 'lists': return {items: sub.l};
        case 'topicPopular': return {items: weave(of(a).map(s => s.v)).sort((x, y) => y.views - x.views)}; case 'topicLists': return {items: weave(of(a).map(s => s.l))};
        case 'channel': return {title: a.name, items: d.all.filter(i => i.channelID === a.id)}; case 'channels': { const ids = new Set(a.split(',')); return {items: d.all.filter(i => ids.has(i.channelID))}; }
        default: return {items: []};
      }
    }
    async search(q, scope, lang) {
      const d = await this.data(lang), ws = CORE.norm(q).split(/\s+/).filter(Boolean), near = w => w.length > 5 ? w.slice(0, -1) : w, hit = new Map();
      for (const i of d.all) { const t = CORE.norm(i.title), c = CORE.norm(i.channel); let n = 0; for (const w of ws) n += t.includes(near(w)) ? 3 : c.includes(near(w)) ? 2 : 0; if (n) hit.set(i, n / ws.length); }
      for (const t of CORE.topics) for (const s of t.subs) { const name = CORE.norm(`${s.tr} ${s.en} ${s.qtr}`); if (d.subs[s.id] && ws.every(w => name.includes(near(w)))) for (const i of [...d.subs[s.id].v, ...d.subs[s.id].l]) hit.set(i, (hit.get(i) || 0) + 2); }
      const all = ws.length > 1 ? [...hit].filter(([, n]) => n >= 1.5) : [...hit]; return {items: all.sort((a, b) => b[1] - a[1] || b[0].views - a[0].views).slice(0, 60).map(x => x[0])};
    }
    /** Yapıştırılan bağlantının adı YouTube'un herkese açık oEmbed adresinden gelir. */
    async video(id) { const r = await fetch('https://www.youtube.com/oembed?format=json&url=' + encodeURIComponent('https://www.youtube.com/watch?v=' + id)).catch(() => null); if (!r?.ok) throw Object.assign(new Error('format'), {code: 'format'}); const o = await r.json(); return {category: null, item: {kind: 'video', id, title: o.title, channel: o.author_name, channelID: '', seconds: 0, views: 0, age: '', coverID: id, count: 0, isCourse: false}}; }
    async category() { return null; }
  }
  /* YouTube'un gömülü oynatıcısı */
  let on = () => {}, yp, box, timer, rate = 1, api;
  const loadApi = () => api ||= new Promise((yes, no) => { globalThis.onYouTubeIframeAPIReady = yes; const s = D.createElement('script'); s.src = 'https://www.youtube.com/iframe_api'; s.onerror = () => { api = null; no(); }; D.head.append(s); });
  const tell = tick => { if (!yp?.getPlayerState) return; const s = yp.getPlayerState(), v = yp.getVideoData?.() || {}; on({id: v.video_id || '', title: v.title, ad: false, t: yp.getCurrentTime() || 0, d: yp.getDuration() || 0, paused: s !== 1 && s !== 3, ended: s === 0, rate: yp.getPlaybackRate?.(), tick: tick && s === 1}); };
  const player = {
    on: f => { on = f; }, close() { clearInterval(timer); yp?.destroy?.(); yp = null; if (box) box.hidden = true; if (box) box.innerHTML = ''; },
    async open(o) {
      player.close(); rate = o.rate; box ||= D.body.appendChild(Object.assign(D.createElement('div'), {id: 'embed'})); const el = box.appendChild(D.createElement('div'));
      try { await loadApi(); } catch { return on({error: TR() ? 'İnternet bağlantını kontrol et.' : 'Check your internet connection.'}); } if (!el.isConnected) return;
      yp = new YT.Player(el, {width: '100%', height: '100%', ...(o.list ? {} : {videoId: o.id}), playerVars: {playsinline: 1, autoplay: 1, rel: 0, hl: o.lang, start: Math.floor(o.t) || undefined, origin: location.origin, ...(o.list ? {listType: 'playlist', list: o.list} : {})},
        events: {onReady: () => { yp.getIframe().referrerPolicy = 'strict-origin-when-cross-origin'; on({t: 0, d: 0}); }, onStateChange: e => { if (e.data === 1 && rate !== 1 && yp.getPlaybackRate() !== rate) yp.setPlaybackRate(rate); tell(false); }, onPlaybackRateChange: () => tell(false),
          onError: e => on({blocked: 'EMBED', reason: [101, 150].includes(e.data) ? (TR() ? "Videonun sahibi yalnızca YouTube'da izlenmesine izin veriyor." : 'The owner only allows this video on YouTube.') : e.data === 100 ? (TR() ? 'Video kaldırılmış ya da gizli.' : 'The video was removed or is private.') : (TR() ? 'YouTube videoyu burada açmadı.' : 'YouTube did not open the video here.')})}});
      timer = setInterval(() => tell(true), 1000);
    },
    rect(r) { if (!box) return; box.hidden = !r; if (r) Object.assign(box.style, {left: r.x + 'px', top: r.y + 'px', width: r.w + 'px', height: r.h + 'px'}); },
    cmd(c, x) { if (!yp?.getPlayerState) return; const t = yp.getCurrentTime(); if (c === 'toggle') yp.getPlayerState() === 1 ? yp.pauseVideo() : yp.playVideo(); else if (c === 'pause') yp.pauseVideo(); else if (c === 'seek') yp.seekTo(x, true); else if (c === 'skip') yp.seekTo(Math.max(0, t + x), true); else if (c === 'rate') { rate = x; yp.setPlaybackRate(x); } },
  };
  const icon = '<svg class="i" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M8 9h-1a2 2 0 0 0 -2 2v8a2 2 0 0 0 2 2h10a2 2 0 0 0 2 -2v-8a2 2 0 0 0 -2 -2h-1"/><path d="M12 14v-11M9 6l3 -3l3 3"/></svg>';
  globalThis.HOST = {
    os: ANDROID ? 'android' : 'ios', version: '2.2.0', cache: localCache, client: async () => new Catalog(), player,
    async start() { navigator.storage?.persist?.(); if ('serviceWorker' in navigator && location.protocol === 'https:' || location.hostname === 'localhost') navigator.serviceWorker?.register('sw.js').catch(() => {}); return {library: localStorage.getItem('kitaplik'), lang: /^tr/i.test(navigator.language) ? 'tr' : 'en'}; },
    save(s) { try { localStorage.setItem('kitaplik', s); } catch {} }, external: u => { open(u, '_blank', 'noopener'); }, copy: s => navigator.clipboard.writeText(s),
    async exportText(name, body, type) { const f = new File([body], name, {type}); if (navigator.canShare?.({files: [f]})) { try { await navigator.share({files: [f]}); } catch {} return; } const a = D.createElement('a'); a.href = URL.createObjectURL(f); a.download = name; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 1e4); },
    importText: () => new Promise(yes => { const i = Object.assign(D.createElement('input'), {type: 'file', accept: '.json,application/json'}); i.onchange = async () => yes(i.files[0] ? await i.files[0].text() : null); i.oncancel = () => yes(null); i.click(); }),
    installHint: () => INSTALLED || !IOS || localCache.get('ipucu') ? '' : `<div class="hintbox">${icon}<div class="grow"><b>${TR() ? 'Ana ekrana ekle' : 'Add to Home Screen'}</b><p>${TR() ? 'Sağ alttaki •••, sonra Paylaş, sonra "Ana Ekrana Ekle". Kürsü uygulama gibi açılır.' : 'Tap •••, then Share, then "Add to Home Screen". Kürsü will open like an app.'}</p></div><button class="ib" data-act="hideHint" aria-label="${TR() ? 'Kapat' : 'Close'}">×</button></div>`,
  };
}
