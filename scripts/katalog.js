// iPhone (web) sürümünün hazır kataloğunu yeniler: node scripts/katalog.js
// Her konu için iki arama yapar, sonuçları aynı süzgeçten geçirir. İstekler aralıklıdır; YouTube itiraz ederse durur, kaldığı yerden sürer.
const fs = require('fs'), path = require('path'), C = require('../web/core.js');
const OUT = path.join(__dirname, '../site/uygulama'), PAUSE = 1300, MAX_AGE = 20 * 864e5, wait = ms => new Promise(r => setTimeout(r, ms));
const jar = new Map(), UA = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36';
const mem = {}, yt = new C.YouTube(async (p, o) => {
  const r = await fetch('https://www.youtube.com' + p, {headers: {'User-Agent': UA, 'Accept-Language': o.lang === 'tr' ? 'tr-TR,tr;q=0.9' : 'en-US,en;q=0.9', Cookie: [...jar].map(x => x.join('=')).join('; ')}, signal: AbortSignal.timeout(20000)});
  for (const c of r.headers.getSetCookie()) { const [k, ...v] = c.split(';')[0].split('='); jar.set(k, v.join('=')); }
  return {status: r.status, url: r.url, text: await r.text()};
}, {get: k => mem[k], set: (k, v) => { mem[k] = v; }});
const rules = {strict: false, allowed: new Set(), hidden: new Set(), trusted: new Set(), blocked: new Set()};
const fits = i => { const v = C.judge(i, undefined, rules); return v ? v.passes : !C.signals(i.title).soft; };
const pack = i => i.kind === 'list' ? [i.id, i.title, i.channel, i.channelID, i.count, i.coverID, i.isCourse ? 1 : 0] : [i.id, i.title, i.channel, i.channelID, i.seconds, i.views];
(async () => {
  const jobs = []; let n = 0;
  for (const lang of ['tr', 'en']) {
    const file = path.join(OUT, `katalog-${lang}.json`); let old = {}; try { old = JSON.parse(fs.readFileSync(file)); } catch {}
    const out = Date.now() - (old.at || 0) < MAX_AGE ? old : {at: Date.now(), subs: {}}; out.subs ||= {};
    for (const s of C.topics.flatMap(t => t.subs)) { const q = lang === 'tr' ? s.qtr : s.qen; if (q && !out.subs[s.id]) jobs.push({lang, file, out, s, q}); }
  }
  for (const {lang, file, out, s, q} of jobs) {
    const v = await yt.search(q, 'videos', lang); await wait(PAUSE); const l = await yt.search(q, 'lists', lang); await wait(PAUSE);
    out.subs[s.id] = {v: C.popular(v.items, [], q).filter(fits).slice(0, 20).map(pack), l: l.items.filter(i => i.kind === 'list' && fits(i)).slice(0, 14).map(pack)};
    fs.writeFileSync(file, JSON.stringify(out)); if (++n % 40 === 0) console.log(`${n}/${jobs.length}`, s.id, lang);
  }
  console.log('bitti', n);
})().catch(e => { console.error('durdu:', e.code || e.message); process.exit(1); });
