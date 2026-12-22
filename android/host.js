// Arayüzün Android'deki karşılığı. KursuApp nesnesini MainActivity sağlar.
'use strict';
globalThis.localCache = {
  get(k) { try { return JSON.parse(localStorage.getItem(k)); } catch { return null; } },
  set(k, v) { const s = JSON.stringify(v); try { localStorage.setItem(k, s); } catch { for (const x of Object.keys(localStorage)) if (x.startsWith('konu-')) localStorage.removeItem(x); try { localStorage.setItem(k, s); } catch {} } },
};
{
  const wait = new Map(); let n = 0, onPlayer = () => {}, onSite = () => {};
  const ask = f => new Promise((yes, no) => { const id = ++n; wait.set(id, [yes, no]); f(id); });
  // Java tarafı yanıtları buradan verir
  globalThis.kursuAnswer = (id, ok, value) => { const w = wait.get(id); wait.delete(id); w?.[ok ? 0 : 1](ok ? value : new Error(value)); };
  globalThis.kursuPlayer = m => onPlayer(m); globalThis.kursuSite = () => onSite();
  globalThis.kursuInsets = (top, bottom) => { const s = document.documentElement.style; s.setProperty('--sat', top + 'px'); s.setProperty('--sab', bottom + 'px'); dispatchEvent(new Event('resize')); };
  globalThis.HOST = {
    os: 'android', cache: localCache, request: (p, o = {}) => ask(id => KursuApp.request(id, p, o.method === 'POST' ? o.body : null, o.lang || document.documentElement.lang, o.until || null)), save: s => KursuApp.save(s),
    async start() { if (!CSS.supports('color', 'light-dark(#fff,#000)')) { KursuApp.tooOld(); await new Promise(() => {}); } return JSON.parse(KursuApp.start()); },
    player: {open: o => KursuApp.open(o.id, o.t || 0, o.rate || 1, o.lang), close: () => KursuApp.close(), rect: r => r ? KursuApp.rect(r.x, r.y, r.w, r.h) : KursuApp.rect(0, 0, 0, 0), cmd: (c, x) => KursuApp.cmd(c, +x || 0), on: f => { onPlayer = f; }},
    site: k => KursuApp.site(k, document.documentElement.lang), account: async () => KursuApp.account(), signOut: async () => KursuApp.signOut(), onSite: f => { onSite = f; }, theme: t => KursuApp.theme(t),
    external: u => KursuApp.external(u), copy: async s => KursuApp.copy(s), exportText: (name, body, type) => ask(id => KursuApp.exportText(id, name, body, type)), importText: () => ask(id => KursuApp.importText(id)),
  };
}
