// Arayüzün Windows ve Linux'taki karşılığı
'use strict';
globalThis.localCache = {
  get(k) { try { return JSON.parse(localStorage.getItem(k)); } catch { return null; } },
  set(k, v) { const s = JSON.stringify(v); try { localStorage.setItem(k, s); } catch { for (const x of Object.keys(localStorage)) if (x.startsWith('konu-')) localStorage.removeItem(x); try { localStorage.setItem(k, s); } catch {} } },
};
globalThis.HOST = {
  os: KURSU.os, cache: localCache, request: (p, o) => KURSU.call('request', p, o), save: s => KURSU.save(s),
  async start() { const b = await KURSU.call('start'); if (b.mica) document.body.classList.add('mica'); return b; },
  player: {open: o => KURSU.tell('open', o), close: () => KURSU.tell('close'), rect: r => KURSU.tell('rect', r), cmd: (c, x) => KURSU.tell('cmd', c, x), on: f => KURSU.onPlayer(f)},
  site: k => KURSU.tell('siteOpen', k, document.documentElement.lang), account: () => KURSU.call('account'), signOut: () => KURSU.call('signOut'), onKey: f => KURSU.onKey(f), onSite: f => KURSU.onSite(f),
  external: u => KURSU.tell('external', u), copy: async s => KURSU.tell('copy', s), theme: t => KURSU.tell('theme', t), exportText: (n, b) => KURSU.call('exportText', n, b), importText: () => KURSU.call('importText'),
};
