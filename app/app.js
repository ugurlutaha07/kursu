/* Kürsü arayüzü. Durum tek nesnede durur (S), her ekran bir işlevdir. */
const $ = (q, r = document) => r.querySelector(q), main = $('#main'), rail = $('#rail');
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => '&#' + c.charCodeAt(0) + ';');
const clock = s => { s = Math.max(0, Math.floor(s || 0)); const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, x = String(s % 60).padStart(2, '0'); return h ? `${h}:${String(m).padStart(2, '0')}:${x}` : `${m}:${x}`; };
const ICON = {
  home: '<circle cx="8.5" cy="8.5" r="5.5"/><path d="m13 13 4.5 4.5"/>', library: '<path d="M4 3.5h3v13H4zM8.5 3.5h3v13h-3zM13.2 4.6l2.9-.8 3 12.4-2.9.8z" transform="translate(-1.2)"/>', notes: '<path d="M4.5 3.5h11v9l-4 4h-7zM15.5 12.5h-4v4M7.5 7.5h5M7.5 10.5h3"/>',
  settings: '<path d="M3 6h7M14 6h3M3 14h3M10 14h7"/><circle cx="12" cy="6" r="2"/><circle cx="8" cy="14" r="2"/>', back: '<path d="M12 4.5 6.5 10l5.5 5.5"/>', save: '<path d="M5.5 3.5h9v13L10 13l-4.5 3.5z"/>', x: '<path d="m5.5 5.5 9 9M14.5 5.5l-9 9"/>', side: '<path d="M3.5 4.5h13v11h-13zM12.5 4.5v11"/>', out: '<path d="M8 4.5H4.5v11h11V12M11 4.5h4.5V9M15.5 4.5 9 11"/>', person: '<circle cx="10" cy="7" r="3"/><path d="M4.5 16.5c.6-3 2.7-4.5 5.5-4.5s4.9 1.5 5.5 4.5"/>', list: '<path d="M3.5 5.5h13M3.5 10h13M3.5 14.5h8"/>',
};
const icon = (n, s = 20) => `<svg width="${s}" height="${s}" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${ICON[n]}</svg>`;

let S, T, info, screen = 'home', R = null, W = null, site = null, prevScreen = 'home', signedIn = false;
const blank = () => ({v: 1, prefs: {lang: /^tr/i.test(info.locale) ? 'tr' : 'en', theme: 'system', strict: false, covers: true, rate: 1}, saved: [], hist: {}, notes: {}, allowed: [], trusted: [], blocked: []});
const save = () => kursu.save(S);
const isSaved = id => S.saved.some(x => x.id === id);
const slim = i => ({kind: i.kind, id: i.id, title: i.title, channel: i.channel, channelId: i.channelId, seconds: i.seconds || 0, cover: i.cover, count: i.count, course: i.course});
const RULES = () => ({allowed: S.allowed, trusted: S.trusted.map(c => c.id), blocked: S.blocked.map(c => c.id)});

let toastT, undo;
function toast(msg, back) { undo = back; $('#toast').innerHTML = esc(msg) + (back ? `<button data-do="undo">${T.undo}</button>` : ''); $('#toast').className = 'on'; clearTimeout(toastT); toastT = setTimeout(() => { $('#toast').className = ''; }, back ? 6000 : 2600); }

/* ---------- Ortak parçalar ---------- */
const btn = (act, label, cls = '', arg = '', ic = '') => `<button class="btn ${cls}" data-do="${act}" data-arg="${esc(arg)}">${ic ? icon(ic, 17) : ''}${esc(label)}</button>`;
const empty = (h, p, extra = '') => `<div class="empty"><h2>${esc(h)}</h2><p class="muted">${esc(p)}</p>${extra}</div>`;
const progress = id => { const h = S.hist[id]; return h && h.d ? Math.min(100, h.done ? 100 : h.t / h.d * 100) : 0; };
function cover(i) {
  const v = i.kind === 'list' ? i.cover : i.id, p = progress(i.id), tag = i.kind === 'list' ? (i.count ? T.count(i.count) : i.course ? T.course : T.list) : i.seconds ? clock(i.seconds) : '';
  return `<span class="cover${i.kind === 'list' ? ' stack' : ''}">${v && S.prefs.covers ? `<img src="https://i.ytimg.com/vi/${esc(v)}/hqdefault.jpg" alt="" loading="lazy" draggable="false">` : ''}${tag ? `<span class="tag">${esc(tag)}</span>` : ''}${p ? `<span class="bar"><i style="width:${p}%"></i></span>` : ''}</span>`;
}
function row(i, extra = '') {
  const sub = [i.channel, i.kind === 'list' ? (i.course ? T.course : T.list) : '', !S.prefs.covers && i.kind === 'list' && i.count ? T.count(i.count) : '', !S.prefs.covers && i.seconds ? clock(i.seconds) : '', ...(i.meta || [])].filter(Boolean).join(' · ');
  return `<li class="row"><button class="hit" data-do="open" data-arg="${esc(i.id)}">${S.prefs.covers ? cover(i) : ''}<span class="txt"><span class="title">${esc(i.title)}</span><span class="muted small">${esc(sub)}</span>${i.snippet ? `<span class="snippet">${esc(i.snippet)}</span>` : ''}</span></button>
  <span class="acts">${extra || `<button class="ib${isSaved(i.id) ? ' on' : ''}" data-do="save" data-arg="${esc(i.id)}" aria-pressed="${isSaved(i.id)}" title="${isSaved(i.id) ? T.unsave : T.save}">${icon('save', 18)}</button>`}</span></li>`;
}
const card = i => { const h = S.hist[i.id]; return `<button class="card" data-do="open" data-arg="${esc(i.id)}">${cover(i)}<span class="title">${esc(i.title)}</span><span class="muted small">${esc(h && !h.done && h.d ? T.left(clock(h.d - h.t)) : i.channel)}</span></button>`; };
const inProgress = () => Object.values(S.hist).filter(h => !h.done && h.t > 20).sort((a, b) => b.at - a.at);
function find(id) { return R?.items.find(x => x.id === id) || R?.course?.items.find(x => x.id === id) || S.saved.find(x => x.id === id) || S.hist[id]?.item || S.notes[id]?.item; }

/* ---------- Ara ---------- */
const searchBox = () => `<form class="search" data-form="search"><label class="sr" for="q">${T.search}</label>${icon('home')}<input id="q" type="text" autocomplete="off" spellcheck="false" placeholder="${T.placeholder}" value="${esc(R?.q || '')}">${R ? `<button type="button" class="ib" data-do="clear" title="${T.clear}">${icon('x', 18)}</button>` : ''}</form>`;
function home() {
  if (R?.course) return course();
  if (R) return `<div class="wrap results">${searchBox()}<div id="results">${results()}</div></div>`;
  const go = inProgress().slice(0, 3);
  return `<div class="wrap start"><div class="hello"><h1>${T.ask}</h1>${searchBox()}<div class="chips">${T.starters.map(s => `<button data-do="starter" data-arg="${esc(s)}">${esc(s)}</button>`).join('')}</div></div>
  ${go.length ? `<section><div class="head"><h2>${T.continue}</h2><button class="link" data-do="nav" data-arg="library">${T.seeAll}</button></div><div class="cards">${go.map(h => card(h.item)).join('')}</div></section>` : ''}</div>`;
}
function problem(code) { const e = T.errors[code] || T.errors.network, web = code === 'consent' || code === 'verify'; return empty(e[0], e[1], `<div class="line">${web ? btn('site', T.openSite, 'main', 'check') : ''}${btn('retry', T.retry, web ? '' : 'main')}</div>`); }
function results() {
  if (R.error) return problem(R.error);
  if (R.rejected) return empty(T.blockedLink, R.rejected.title + ' · ' + reason(R.rejected), btn('allowOpen', T.watchAnyway, '', R.rejected.id));
  if (R.loading) return `<div class="sieve" aria-hidden="true">${'<i></i>'.repeat(20)}</div><p class="muted small" role="status">${T.loading}</p><ul class="rows">${'<li class="row ghost"><span class="hit"><span class="cover"></span><span class="txt"><b></b><b></b></span></span></li>'.repeat(5)}</ul>`;
  const all = R.items, ok = all.filter(i => i.verdict?.ok), no = all.filter(i => i.verdict && !i.verdict.ok), wait = all.length - ok.length - no.length;
  const len = i => R.len === 'any' || (i.kind === 'video' && (R.len === 'short' ? i.seconds > 0 && i.seconds < 600 : R.len === 'mid' ? i.seconds >= 600 && i.seconds <= 1800 : i.seconds > 1800));
  const show = ok.filter(i => (R.kind === 'all' || i.kind === R.kind) && len(i));
  return `<div class="sieve" aria-hidden="true">${all.map(i => `<i class="${i.verdict ? (i.verdict.ok ? 'in' : 'out') : ''}"></i>`).join('')}</div>
  <div class="tools"><p class="muted small" role="status">${wait ? T.checking(wait) : T.passed(ok.length, all.length)}</p>
  <div class="seg" role="group">${[['all', T.all], ['video', T.videos], ['list', T.courses]].map(([k, l]) => `<button data-do="kind" data-arg="${k}" aria-pressed="${R.kind === k}">${l}</button>`).join('')}</div>
  <label class="sr" for="len">${T.length}</label><select id="len" data-change="len">${[['any', T.anyLength], ['short', T.short], ['mid', T.mid], ['long', T.long]].map(([k, l]) => `<option value="${k}"${R.len === k ? ' selected' : ''}>${l}</option>`).join('')}</select></div>
  ${show.length ? `<ul class="rows">${show.map(i => row(i)).join('')}</ul>` : wait ? '' : ok.length ? empty(T.noneFilter, T.noneFilterHelp) : empty(T.none, T.noneHelp)}
  <div class="foot">${R.more ? `<button class="btn" data-do="more"${R.busy ? ' disabled' : ''}>${R.busy ? T.loading : T.more}</button>` : ''}</div>
  ${no.length ? `<details class="out"${R.showOut ? ' open' : ''}><summary>${T.hidden(no.length)}</summary><p class="muted small">${T.hiddenHelp}</p><ul>${no.map(i => `<li><span><span class="t">${esc(i.title)}</span><span class="muted small">${esc(i.channel)} · ${esc(reason(i))}</span></span>${i.verdict.why === 'blocked' ? '' : `<button class="link" data-do="bring" data-arg="${esc(i.id)}">${T.bring}</button>`}</li>`).join('')}</ul></details>` : ''}`;
}
function reason(i) { const w = T.why[i.verdict?.why], c = i.verdict?.category; return typeof w === 'function' ? w(T.cats[c] || c || '') : w || ''; }
function paintResults() { const el = $('#results'); if (screen === 'home' && R && !R.course && el) { const f = document.activeElement?.id; el.innerHTML = results(); if (f === 'len') $('#len')?.focus(); } }
async function runSearch(q) {
  q = q.trim(); if (!q) return;
  R = {q, loading: true, items: [], kind: 'all', len: 'any'}; go('home'); main.scrollTop = 0; const mine = R, r = await kursu.search(q);
  if (r.stale || R !== mine) return;
  if (r.link) return r.link.kind === 'list' ? openList({kind: 'list', id: r.link.id, title: '', channel: ''}) : openLink(r.link.id, mine);
  Object.assign(R, {loading: false}, r.error ? {error: r.error} : {sid: r.sid, items: r.items, more: r.more}); paintResults();
}
async function openLink(id, mine) {
  const r = await kursu.lookup(id); if (R !== mine) return;
  R.loading = false;
  if (r.error) R.error = r.error; else if (r.item.verdict.ok) { R = null; return watch(r.item); } else R.rejected = r.item;
  paintResults();
}
async function more() {
  const box = R.course || R; if (box.busy) return; box.busy = true; box === R ? paintResults() : render(true);
  const mine = R, r = await kursu.more(box.sid); if (R !== mine || r.stale) return;
  box.busy = false; if (r.error) toast((T.errors[r.error] || T.errors.network)[0]); else { const seen = new Set(box.items.map(x => x.id)); box.items.push(...r.items.filter(x => !seen.has(x.id))); box.more = r.more; }
  box === R ? paintResults() : render(true);
}

/* ---------- Kurs / liste ---------- */
async function openList(item) {
  const keep = R && !R.course && !R.loading && R.items.length ? R : R?.back || null;
  R = {q: keep?.q || '', items: keep?.items || [], back: keep, course: {item, items: [], loading: true}}; go('home'); main.scrollTop = 0;
  const mine = R, r = await kursu.list(item.id); if (R !== mine || r.stale) return;
  Object.assign(R.course, {loading: false}, r.error ? {error: r.error} : {sid: r.sid, items: r.items, more: r.more});
  if (r.items?.length) Object.assign(item, {title: r.title || item.title, cover: item.cover || r.items[0].id, channel: item.channel || r.items[0].channel, count: item.count || r.items.length});
  render();
}
function course() {
  const c = R.course, done = c.items.filter(i => S.hist[i.id]?.done).length, next = c.items.find(i => !S.hist[i.id]?.done);
  return `<div class="wrap"><button class="link up" data-do="leaveList">${icon('back', 17)}${T.back}</button>
  <header class="course"><div><h1>${esc(c.item.title || T.loading)}</h1><p class="muted">${esc([c.item.channel, c.item.count ? T.count(c.item.count) : ''].filter(Boolean).join(' · '))}</p></div>
  ${c.items.length ? `<div class="line">${next ? btn('open', S.hist[next.id] ? T.resume : done ? T.next : T.start, 'main', next.id) : ''}${btn('save', isSaved(c.item.id) ? T.saved : T.save, isSaved(c.item.id) ? 'on' : '', c.item.id, 'save')}</div>` : ''}</header>
  ${done ? `<div class="bar wide"><i style="width:${done / c.items.length * 100}%"></i></div>` : ''}
  ${c.error ? problem(c.error) : c.loading ? `<p class="muted">${T.loading}</p>` : `<ol class="lessons">${c.items.map((i, n) => lesson(i, n)).join('')}</ol>`}
  ${c.more ? `<div class="foot"><button class="btn" data-do="more"${c.busy ? ' disabled' : ''}>${c.busy ? T.loading : T.more}</button></div>` : ''}</div>`;
}
const lesson = (i, n, now) => { const h = S.hist[i.id]; return `<li><button data-do="open" data-arg="${esc(i.id)}"${now ? ' aria-current="true"' : ''}><span class="o${h?.done ? ' full' : h?.t > 20 ? ' half' : ''}">${n + 1}</span><span class="t">${esc(i.title)}</span><span class="muted small">${i.seconds ? clock(i.seconds) : ''}</span></button></li>`; };

/* ---------- İzleme ---------- */
function watch(item, at) {
  const list = R?.course?.items.some(x => x.id === item.id) ? R.course : W?.list?.items.some(x => x.id === item.id) ? W.list : null, h = S.hist[item.id];
  if (screen !== 'watch') prevScreen = screen;
  const t = at ?? (h && !h.done ? h.t : 0);
  W = {item, list, tab: list && !(W && W.tab === 'notes') ? 'list' : 'notes', side: W ? W.side : true, v: {t, d: h?.d || item.seconds}, seen: 0};
  screen = 'watch'; render(); kursu.video.open({id: item.id, t, rate: S.prefs.rate}); layout();
}
function watchScreen() {
  const i = W.item, sel = [0.75, 1, 1.25, 1.5, 1.75, 2];
  return `<div class="stage"><div class="col"><div class="topline"><button class="link up" data-do="leave">${icon('back', 17)}${T.back}</button><span id="status" class="muted small" role="status"></span></div>
  <div id="slot"></div>
  <div class="under"><div><h1>${esc(i.title)}</h1><p class="muted">${esc(i.channel)}</p></div>
  <div class="line"><div class="seg" role="group" aria-label="${T.speed}">${sel.map(r => `<button data-do="rate" data-arg="${r}" aria-pressed="${S.prefs.rate === r}">${String(r).replace('.', S.prefs.lang === 'tr' ? ',' : '.')}×</button>`).join('')}</div>
  <span class="gap"></span>${btn('save', isSaved(i.id) ? T.saved : T.save, isSaved(i.id) ? 'on' : '', i.id, 'save')}
  ${i.channelId ? btn('channel', T.channelMenu, '', '', 'person') : ''}
  <button class="ib" data-do="external" title="${T.external}">${icon('out', 18)}</button><button class="ib" data-do="side" aria-pressed="${W.side}" title="${W.side ? T.focus : T.unfocus}">${icon('side', 18)}</button></div></div></div>
  ${W.side ? `<aside class="side">${side()}</aside>` : ''}</div>`;
}
function side() {
  const tabs = `<div class="tabs" role="tablist">${W.list ? `<button role="tab" data-do="tab" data-arg="list" aria-selected="${W.tab === 'list'}">${T.lesson}</button>` : ''}<button role="tab" data-do="tab" data-arg="notes" aria-selected="${W.tab === 'notes'}">${T.notes}</button></div>`;
  if (W.tab === 'list') return tabs + `<ol class="lessons scroll">${W.list.items.map((i, n) => lesson(i, n, i.id === W.item.id)).join('')}</ol>`;
  const n = S.notes[W.item.id]?.list || [];
  return tabs + `<div class="scroll">${n.length ? n.map((x, k) => `<div class="note"><button class="at" data-do="seek" data-arg="${x.t}">${clock(x.t)}</button><p>${esc(x.x)}</p><button class="ib del" data-do="delNote" data-arg="${k}" title="${T.del}">${icon('x', 15)}</button></div>`).join('') : `<p class="muted small pad">${T.noNotes}</p>`}</div>
  <form data-form="note"><label class="sr" for="note">${T.addNote}</label><textarea id="note" rows="3" placeholder="${T.noteHere(clock(W.v.t))}"></textarea><button class="btn main">${T.addNote}</button></form>`;
}
function layout() {
  const el = $('#slot') || $('#siteslot'); if (!el) return kursu.video.rect(null);
  const r = el.getBoundingClientRect(); kursu.video.rect(W?.over ? null : {x: r.x, y: r.y, w: r.width, h: r.height, r: 12});
}
function remember(v, force) {
  if (!W || !v.d || v.ad || (!v.t && !v.ended)) return;
  if (!force && Date.now() - W.seen < 8000 && !v.ended) return;
  W.seen = Date.now(); const old = S.hist[W.item.id];
  S.hist[W.item.id] = {item: {...slim(W.item), seconds: Math.round(v.d)}, t: v.t, d: v.d, at: Date.now(), done: !!(old?.done || v.ended || v.d - v.t < Math.min(30, v.d * .05))};
  save();
}
function onVideo(v) {
  if (screen !== 'watch' || !W || v.id !== W.item.id) return;
  const st = $('#status'), slot = $('#slot');
  if (v.error && !v.ready) { W.over = true; slot.innerHTML = `<div class="over"><h2>${T.videoError}</h2><p>${esc(T.errors.network[1])}</p>${btn('replay', T.retry, 'main')}</div>`; return layout(); }
  if (!v.ready) return;
  if (st) st.textContent = v.error ? v.error : v.ad ? T.ad : '';
  if (v.ad) return;
  if (!v.moved) W.v = v;
  if ((v.ended && !v.ad) && !W.over) {
    remember({...W.v, ended: true}, true); W.over = true; const k = W.list ? W.list.items.findIndex(x => x.id === W.item.id) : -1, next = k >= 0 && W.list.items[k + 1];
    slot.innerHTML = `<div class="over"><h2>${T.ended}</h2>${next ? `<p>${esc(next.title)}</p>` : ''}<div class="line">${next ? btn('open', T.next, 'main', next.id) : ''}${btn('replay', T.replay)}</div></div>`; kursu.video.cmd('pause'); layout(); if (W.tab === 'list') $('.side') && ($('.side').innerHTML = side());
    return;
  }
  remember(v); const n = $('#note'); if (n && !n.value) n.placeholder = T.noteHere(clock(v.t));
}
function leave() { if (W) { remember(W.v, true); kursu.video.close(); } W = null; go(prevScreen === 'watch' ? 'home' : prevScreen); }

/* ---------- Kitaplık, notlar, ayarlar ---------- */
function library() {
  const go = inProgress(), done = Object.values(S.hist).filter(h => h.done).sort((a, b) => b.at - a.at).slice(0, 60);
  const rm = (act, id) => `<button class="ib" data-do="${act}" data-arg="${esc(id)}" title="${T.remove}">${icon('x', 17)}</button>`;
  const sec = (h, l) => l.length ? `<section><h2>${h}</h2><ul class="rows tight">${l.join('')}</ul></section>` : '';
  const body = sec(T.inProgress, go.map(h => row({...h.item, meta: [T.left(clock(h.d - h.t))]}, rm('forget', h.item.id)))) + sec(T.savedTitle, S.saved.map(i => row(i, rm('save', i.id)))) + sec(T.finished, done.map(h => row(h.item, rm('forget', h.item.id))));
  return `<div class="wrap"><h1>${T.library}</h1>${body || empty(T.libraryEmpty, T.libraryEmptyHelp, btn('nav', T.goSearch, 'main', 'home'))}</div>`;
}
function notesScreen() {
  const l = Object.values(S.notes).filter(n => n.list.length).sort((a, b) => Math.max(...b.list.map(x => x.at)) - Math.max(...a.list.map(x => x.at)));
  return `<div class="wrap"><h1>${T.notes}</h1>${l.length ? l.map(n => `<section class="paper"><div class="head"><div><h2>${esc(n.item.title)}</h2><p class="muted small">${esc(n.item.channel)}</p></div><button class="link" data-do="export" data-arg="${esc(n.item.id)}">${T.exportNotes}</button></div>${n.list.map(x => `<div class="note"><button class="at" data-do="openAt" data-arg="${esc(n.item.id)}|${x.t}">${clock(x.t)}</button><p>${esc(x.x)}</p></div>`).join('')}</section>`).join('') : empty(T.notesEmpty, T.notesEmptyHelp, btn('nav', T.goSearch, 'main', 'home'))}</div>`;
}
function settings() {
  const p = S.prefs, seg = (k, opts) => `<div class="seg" role="group">${opts.map(([v, l]) => `<button data-do="pref" data-arg="${k}|${v}" aria-pressed="${String(p[k]) === v}">${l}</button>`).join('')}</div>`;
  const set = (h, help, ctl) => `<div class="set"><div><h3>${h}</h3>${help ? `<p class="muted small">${esc(help)}</p>` : ''}</div>${ctl}</div>`;
  const ch = [...S.trusted.map(c => ({...c, k: 'trusted'})), ...S.blocked.map(c => ({...c, k: 'blocked'}))];
  return `<div class="wrap narrow"><h1>${T.settings}</h1>
  <section class="paper">${set(T.filter, p.strict ? T.strictHelp : T.balancedHelp, seg('strict', [['false', T.balanced], ['true', T.strict]]))}
  ${set(T.channels, ch.length ? '' : T.noChannels, '')}${ch.map(c => `<div class="chan"><span>${esc(c.name)}</span><span class="muted small">${c.k === 'trusted' ? T.allowedTag : T.blockedTag}</span><button class="link" data-do="forgetChannel" data-arg="${c.k}|${esc(c.id)}">${T.remove}</button></div>`).join('')}</section>
  <section class="paper">${set(T.theme, '', seg('theme', [['system', T.system], ['light', T.light], ['dark', T.dark]]))}${set(T.covers, T.coversHelp, `<button class="switch" role="switch" aria-checked="${p.covers}" aria-label="${T.covers}" data-do="covers"></button>`)}${set(T.language, '', seg('lang', [['tr', 'Türkçe'], ['en', 'English']]))}</section>
  <section class="paper">${set(T.account, signedIn ? T.accountIn : T.accountOut, signedIn ? btn('signOut', T.signOut) : btn('site', T.signIn, '', 'login'))}</section>
  <p class="muted small">${esc(T.about(info.version))}</p></div>`;
}
const siteScreen = () => `<div class="sitebox"><div class="line"><p class="muted small" id="host">${esc(site.host ? T.siteNote(site.host) : T.loading)}</p><span class="gap"></span>${btn('siteDone', T.done, 'main')}</div><div id="siteslot"></div></div>`;

/* ---------- Çizim ve olaylar ---------- */
function render(keep) {
  const y = main.scrollTop; T = STRINGS[S.prefs.lang]; document.documentElement.lang = S.prefs.lang;
  document.body.className = [screen === 'watch' ? 'watching' : '', info.platform === 'darwin' ? 'mac' : ''].join(' ');
  rail.innerHTML = `<div class="brand"><svg width="26" height="26" viewBox="0 0 26 26" aria-hidden="true">${[0, 1, 2].flatMap(r => [0, 1, 2].map(c => r === 1 && c === 1 ? '' : `<circle cx="${4 + c * 9}" cy="${4 + r * 9}" r="2.7" fill="none" stroke="var(--pink-mid)" stroke-width="1.4"/>`)).join('')}<path d="M9.8 8.7v8.6l7.2-4.3z" fill="var(--ink)" stroke="var(--ink)" stroke-width="1.4" stroke-linejoin="round"/></svg><span>Kürsü</span></div>` + ['home', 'library', 'notes', 'settings'].map(k => `<button class="nav" data-do="nav" data-arg="${k}"${(screen === 'watch' || screen === 'site' ? '' : screen) === k ? ' aria-current="page"' : ''}>${icon(k)}<span>${T[k]}</span></button>`).join('');
  main.innerHTML = {home, library, notes: notesScreen, settings, watch: watchScreen, site: siteScreen}[screen]();
  if (keep) main.scrollTop = y;
  layout();
}
function go(to) { if (to !== 'watch' && screen === 'watch' && W) { remember(W.v, true); kursu.video.close(); W = null; } if (screen === 'site' && to !== 'site') { kursu.video.close(); site = null; } const same = screen === to; screen = to; render(same); if (!same) main.scrollTop = 0; }
function drop(list, id) { const k = list.findIndex(x => (x.id || x) === id); if (k >= 0) list.splice(k, 1); return k >= 0; }
function rejudge() { const r = RULES(); for (const i of [...(R?.items || []), ...(R?.back?.items || [])]) if (r.blocked.includes(i.channelId)) i.verdict = {ok: false, why: 'blocked'}; else if (r.trusted.includes(i.channelId)) i.verdict = {ok: true, why: 'trusted'}; }

const DO = {
  nav: k => { if (k === 'home' && screen === 'home') { R = null; } go(k); if (k === 'home' && !R) $('#q')?.focus(); if (k === 'settings') kursu.account().then(x => { if (x !== signedIn) { signedIn = x; if (screen === 'settings') render(true); } }); },
  starter: runSearch, clear: () => { R = null; render(); $('#q').focus(); }, more, retry: () => R?.course ? openList(R.course.item) : R ? runSearch(R.q) : render(),
  kind: k => { R.kind = k; paintResults(); }, bring: id => { S.allowed.push(id); save(); R.items.find(x => x.id === id).verdict = {ok: true, why: 'allowed'}; paintResults(); },
  allowOpen: id => { const i = R.rejected; S.allowed.push(id); save(); R = null; watch(i); },
  open: id => { const i = find(id) || W?.list?.items.find(x => x.id === id); if (!i) return; if (W) remember(W.v, true); i.kind === 'list' ? openList(slim(i)) : watch(i); },
  openAt: a => { const [id, t] = a.split('|'); watch(S.notes[id].item, +t); },
  leaveList: () => { R = R.back; render(); },
  save: id => { const i = W?.item.id === id ? W.item : R?.course?.item.id === id ? R.course.item : find(id); if (!drop(S.saved, id)) { S.saved.unshift(slim(i)); toast(T.saved); } save(); if (screen === 'watch') { const b = $('.under [data-do=save]'); b.outerHTML = btn('save', isSaved(id) ? T.saved : T.save, isSaved(id) ? 'on' : '', id, 'save'); } else if (screen === 'home' && !R?.course) paintResults(); else render(true); },
  forget: id => { const h = S.hist[id]; delete S.hist[id]; save(); render(true); toast(T.remove, () => { S.hist[id] = h; save(); render(true); }); },
  leave, side: () => { const n = $('#note')?.value; W.side = !W.side; render(); if (n && $('#note')) $('#note').value = n; }, tab: k => { W.tab = k; $('.side').innerHTML = side(); },
  rate: r => { S.prefs.rate = +r; save(); kursu.video.cmd('rate', +r); document.querySelectorAll('[data-do=rate]').forEach(b => b.setAttribute('aria-pressed', b.dataset.arg === r)); },
  seek: t => { if (W.over) return watch(W.item, +t); kursu.video.cmd('seek', +t); }, replay: () => watch(W.item, 0), external: () => kursu.external(W.item.id),
  delNote: k => { const l = S.notes[W.item.id].list, [x] = l.splice(+k, 1), id = W.item.id, redo = () => { if (W?.item.id === id && W.tab === 'notes' && $('.side')) $('.side').innerHTML = side(); }; save(); redo(); toast(T.del, () => { (S.notes[id].list).push(x); S.notes[id].list.sort((a, b) => a.t - b.t); save(); redo(); }); },
  channel: async () => { const k = await kursu.menu([{id: 'trust', label: T.trust}, {id: 'hide', label: T.hide}]); if (k && W) DO[k](); },
  trust: () => { const i = W.item; drop(S.blocked, i.channelId); drop(S.trusted, i.channelId); S.trusted.push({id: i.channelId, name: i.channel}); save(); rejudge(); toast(T.trusted); },
  hide: () => { const i = W.item; drop(S.trusted, i.channelId); drop(S.blocked, i.channelId); S.blocked.push({id: i.channelId, name: i.channel}); save(); rejudge(); leave(); toast(T.hiddenToast, () => { drop(S.blocked, i.channelId); save(); if (R && !R.course) runSearch(R.q); }); },
  forgetChannel: a => { const [k, id] = a.split('|'); drop(S[k], id); save(); render(true); },
  pref: a => { const [k, v] = a.split('|'); S.prefs[k] = v === 'true' ? true : v === 'false' ? false : v; save(); render(true); }, covers: () => { S.prefs.covers = !S.prefs.covers; save(); render(true); },
  site: k => { site = {kind: k, from: screen, host: ''}; screen = 'site'; render(); kursu.site(k); layout(); },
  siteDone: async () => { const from = site; signedIn = await kursu.account(); go(from.kind === 'login' ? 'settings' : 'home'); if (from.kind === 'check' && R) DO.retry(); },
  signOut: async () => { await kursu.signOut(); signedIn = false; render(true); toast(T.signedOut); },
  export: async id => { const n = S.notes[id], body = `# ${n.item.title}\n\n${n.item.channel} · https://www.youtube.com/watch?v=${id}\n\n${n.list.map(x => `- **[${clock(x.t)}](https://www.youtube.com/watch?v=${id}&t=${Math.floor(x.t)}s)** ${x.x.replace(/\n/g, '\n  ')}`).join('\n')}\n`; if (await kursu.exportNotes(n.item.title, body)) toast(T.exported); },
  undo: () => { const f = undo; undo = null; $('#toast').className = ''; f && f(); },
};
document.addEventListener('click', e => { const b = e.target.closest('[data-do]'); if (b && DO[b.dataset.do]) DO[b.dataset.do](b.dataset.arg); });
document.addEventListener('submit', e => {
  e.preventDefault();
  if (e.target.dataset.form === 'search') return runSearch($('#q').value);
  const x = $('#note').value.trim(); if (!x) return;
  const n = S.notes[W.item.id] ||= {item: slim(W.item), list: []}; n.list.push({t: Math.floor(W.v.t), x, at: Date.now()}); n.list.sort((a, b) => a.t - b.t); save(); $('.side').innerHTML = side(); $('#note').focus();
});
document.addEventListener('change', e => { if (e.target.dataset.change === 'len') { R.len = e.target.value; paintResults(); } });
document.addEventListener('toggle', e => { if (e.target.matches?.('.out') && R) R.showOut = e.target.open; }, true);
function key(k) {
  if (k === 'search') { if (screen !== 'home' || R?.course) { if (R?.course) R = R.back; go('home'); } const q = $('#q'); q.focus(); q.select(); }
  else if (k === 'n' && screen === 'watch') { if (!W.side || W.tab !== 'notes') { W.side = true; W.tab = 'notes'; render(); } $('#note').focus(); }
  else if (k === 'escape') { if (screen === 'watch') leave(); else if (screen === 'home' && R?.course) DO.leaveList(); }
}
document.addEventListener('keydown', e => {
  const typing = e.target.matches('input,textarea,select');
  if (typing) { if (e.key === 'Enter' && !e.shiftKey && e.target.id === 'note') { e.preventDefault(); e.target.form.requestSubmit(); } if (e.key === 'Escape') { e.target.blur(); } return; }
  if (e.metaKey || e.ctrlKey || e.altKey) return;
  const k = e.key.toLowerCase();
  if (k === 'n' && screen === 'watch') { e.preventDefault(); key('n'); }
  else if (k === 'escape') key('escape');
  else if (k === '/' && screen !== 'watch') { e.preventDefault(); key('search'); }
  else if (screen === 'watch' && k === ' ' && !e.target.matches('button,summary')) { e.preventDefault(); kursu.video.cmd('toggle'); }
  else if (screen === 'watch' && (k === 'arrowleft' || k === 'arrowright')) { e.preventDefault(); kursu.video.cmd('skip', k === 'arrowleft' ? -10 : 10); }
});
addEventListener('resize', layout);
addEventListener('beforeunload', () => { if (W) remember(W.v, true); kursu.saveNow(S); });
kursu.onVideo(onVideo); kursu.onKey(key);
kursu.onSite(x => { if (x.host && site) { site.host = x.host; const h = $('#host'); if (h) h.textContent = T.siteNote(x.host); } if (x.need && R && screen === 'home') { R.error = x.need; paintResults(); } });
let paintT; kursu.onVerdict(({sid, id, verdict}) => { const box = R?.sid === sid ? R : R?.back?.sid === sid ? R.back : null, i = box?.items.find(x => x.id === id); if (!i) return; i.verdict = verdict; clearTimeout(paintT); paintT = setTimeout(paintResults, 120); });
kursu.init().then(x => { info = x; const b = blank(); S = x.state ? {...b, ...x.state, prefs: {...b.prefs, ...x.state.prefs}} : b; if (!x.state) save(); render(); $('#q').focus(); });
