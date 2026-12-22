// Kürsü arayüzü. Windows, Linux, Android ve web sürümleri bu dosyayı paylaşır; görünümü style.css platforma göre değiştirir.
'use strict';
const {judge, signals, norm, parseLink, popular, YouTube, Library, urlOf, clock, findSub, topics} = CORE;
const host = globalThis.HOST;                              // host-desktop.js, host-android.js ya da host-web.js
const OS = host.os, PHONE = OS === 'android' || OS === 'ios';
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const h = s => String(s ?? '').replace(/[&<>"']/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'}[c]));
let lib, client, signedIn = false;
const lang = () => lib.preferences.language === 'en' ? 'en' : 'tr';
const L = (tr, en) => lang() === 'en' ? en : tr;
const icon = (n, cls = '') => n.startsWith('t:') ? `<svg class="i ${cls}" viewBox="0 0 24 24" aria-hidden="true"><text x="12" y="18" text-anchor="middle" font-size="17" font-weight="600" fill="currentColor">${n.slice(2)}</text></svg>`
  : `<svg class="i ${cls}" viewBox="0 0 24 24" aria-hidden="true" ${n.endsWith('-filled') ? 'fill="currentColor"' : 'fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"'}>${ICONS[n] || ''}</svg>`;
const nameOf = x => lang() === 'en' ? x.en : x.tr, queryOf = s => lang() === 'en' ? s.qen : s.qtr, subsOf = t => t.subs.filter(queryOf);
const short = n => new Intl.NumberFormat(lang(), {notation: 'compact', maximumSignificantDigits: 3}).format(n);
const viewText = n => n > 0 ? L(`${short(n)} izlenme`, `${short(n)} views`) : '';
const span = s => { const m = Math.max(1, Math.round(s / 60)), k = Math.floor(m / 60); return k ? L(`${k} sa ${m % 60} dk`, `${k} h ${m % 60} min`) : L(`${m} dk`, `${m} min`); };

/* ---------- Kayıt ---------- */
let saveTimer;
const saveNow = () => { clearTimeout(saveTimer); saveTimer = 0; host.save(JSON.stringify(lib)); };
const save = () => { saveTimer ||= setTimeout(saveNow, 1000); };
addEventListener('pagehide', saveNow); document.addEventListener('visibilitychange', () => { if (document.hidden && lib) { player.keep(); saveNow(); } });

/* ---------- Listeler ---------- */
const feeds = new Map(), items = new Map();
const seenItem = i => { items.set(i.id, i); return i; };
class Feed {
  constructor(kind, arg) { Object.assign(this, {key: kind + '|' + (arg.id || arg), kind, arg, rows: [], phase: 'idle', title: '', next: null, busy: false}); }
  get passed() { return this.rows.filter(r => r.verdict?.passes).map(r => r.item); }
  get rejected() { return this.rows.filter(r => r.verdict && !r.verdict.passes); }
  get checking() { return this.rows.filter(r => !r.verdict).length; }
  load(force) {
    if (!force && this.phase !== 'idle' && this.phase !== 'failed') return this;
    const c = !force && this.cached(); if (c) { this.rows = c.map(item => ({item, verdict: {passes: true}})); this.phase = 'ready'; return this; }
    this.rows = []; this.phase = 'loading'; this.run(() => this.fetch()); return this;
  }
  async more() { if (!this.next || this.busy) return; this.busy = true; this.changed(); await this.run(() => client.more(this.next)); this.busy = false; this.changed(); }
  async run(job) {
    try {
      const p = await job(), rules = lib.rules(), seen = new Set(this.rows.map(r => r.item.id)); if (p.title) this.title = p.title; this.next = p.next || null;
      for (const i of p.items) if (!seen.has(i.id)) { seen.add(i.id); this.rows.push({item: seenItem(i), verdict: this.kind === 'list' ? {passes: true} : this.first(i, rules)}); }
      this.phase = 'ready'; this.changed(); await this.check(); this.keep();
    } catch (e) {
      this.error = e.code || 'network'; if (!e.code) console.error(e);
      if (!this.rows.length) this.phase = 'failed'; else { for (const r of this.rows) r.verdict ||= judge(r.item, null, lib.rules()); if (this.error === 'network') toast(problem(this.error)[0]); }
    }
    this.changed();
  }
  /** Konu listeleri zaten öğretici aramalardan gelir; yalnızca açıkça uymayanlar elenir. */
  first(i, rules) {
    const v = judge(i, undefined, rules); if (v || rules.strict) return v;
    if (signals(i.title).soft) return {passes: false, reason: 'title'};
    return ['search', 'channel', 'channels'].includes(this.kind) && !client.offline ? null : {passes: true};
  }
  async fetch() {
    const g = lang(), a = this.arg, c = client, each = async (list, job) => { const r = await Promise.allSettled(list.map(job)); if (r.every(x => x.status === 'rejected')) throw r[0].reason; return r.map(x => x.value?.items || []); };
    const weave = (parts, n) => ({items: Array.from({length: n}, (_, k) => parts.map(p => p[k]).filter(Boolean)).flat()});
    if (c.offline && this.kind !== 'search') return c.feed(this.kind, a, g);
    const s = findSub(a)?.sub, t = topics.find(x => x.id === a), q = s && queryOf(s);
    switch (this.kind) {
      case 'search': return c.search(a, 'all', g);
      case 'popular': { const [x, y] = await Promise.all([c.search(q, 'videos', g), c.search(q, 'popular', g)]); return {items: popular(x.items, y.items, q), next: x.next}; }
      case 'lists': return c.search(q, 'lists', g);
      case 'year': return c.search(q, 'year', g);
      case 'topicPopular': { const l = subsOf(t).slice(0, 6), p = await each(l, x => c.search(queryOf(x), 'videos', g)); return {items: p.flatMap((x, k) => popular(x, [], queryOf(l[k])).slice(0, 4)).sort((x, y) => y.views - x.views)}; }
      case 'topicLists': return weave(await each(subsOf(t).slice(0, 6), x => c.search(queryOf(x), 'lists', g)), 3);
      case 'channel': return c.channel(a, g);
      case 'channels': return weave(await each(lib.channels.slice(0, 12), x => c.channel(x, g)), 4);
      case 'list': return c.playlist(a, g);
    }
  }
  /** Belirsiz kalanlar için kanal başına bir soru, sayfa başına en çok 12. Video açılırken beklenir. */
  async check() {
    const open = this.rows.filter(r => !r.verdict); if (!open.length) return;
    const groups = new Map(); for (const r of open) { const k = r.item.kind === 'list' ? r.item.id : r.item.channelID || r.item.id; groups.has(k) ? groups.get(k).push(r) : groups.set(k, [r]); }
    const q = [...groups.values()], settle = (rows, c) => { const rules = lib.rules(); for (const r of rows) r.verdict ||= judge(r.item, c, rules); };
    q.splice(12).forEach(rows => settle(rows, null));
    await Promise.all(Array.from({length: 4}, async () => {
      while (q.length) { while (player.loading) await new Promise(r => setTimeout(r, 250)); const rows = q.shift(); if (!rows) break; const i = rows[0].item; settle(rows, await client.category(i.coverID, i.kind === 'list' ? '' : i.channelID)); this.changed(400); }
    }));
  }
  apply() { const rules = lib.rules(); if (this.kind === 'list') return; for (const r of this.rows) { const v = judge(r.item, undefined, rules); if (v && ['hidden', 'blocked', 'allowed', 'trusted'].includes(v.reason)) r.verdict = v; } this.changed(); }
  changed(wait = 0) { if (this.timer) return; this.timer = setTimeout(() => { this.timer = 0; paintFeed(this); }, wait); }
  get cacheKey() { return ['popular', 'lists', 'year', 'topicPopular', 'topicLists'].includes(this.kind) && !client.offline ? `konu-${lang()}-${lib.preferences.strict ? 'siki' : 'dengeli'}-${this.kind}-${this.arg}` : ''; }
  cached() { const c = this.cacheKey && host.cache.get(this.cacheKey); if (!c || Date.now() - c.at > 864e5) return null; const r = lib.rules(), l = c.items.filter(i => !r.hidden.has(i.id) && !r.blocked.has(i.channelID)); return l.length ? l.map(seenItem) : null; }
  keep() { if (this.cacheKey && this.passed.length) host.cache.set(this.cacheKey, {at: Date.now(), items: this.passed}); }
}
const feed = (kind, arg) => { const k = kind + '|' + (arg.id || arg); if (!feeds.has(k)) { if (feeds.size > 60) feeds.clear(); feeds.set(k, new Feed(kind, arg)); } return feeds.get(k).load(); };
const rulesChanged = () => { save(); feeds.forEach(f => f.apply()); };
const problem = code => ({
  network: [L("YouTube'a ulaşılamadı", 'Could not reach YouTube'), L('İnternet bağlantını kontrol edip yeniden dene.', 'Check your internet connection and try again.')],
  consent: [L('YouTube çerez seçimini soruyor', 'YouTube is asking about cookies'), L("YouTube'un kendi sayfasında bir kez seçim yapman gerekiyor.", "You need to choose once on YouTube's own page.")],
  verify: [L('YouTube doğrulama istiyor', 'YouTube wants a verification'), L("YouTube'un kendi sayfasında doğrulamayı tamamla.", "Complete it on YouTube's own page.")],
  format: [L('Bu sayfa okunamadı', 'This page could not be read'), L('İçerik kaldırılmış olabilir ya da YouTube sayfa düzenini değiştirmiş olabilir.', 'It may have been removed, or YouTube may have changed its layout.')],
}[code] || ['', '']);

/* ---------- Parçalar ---------- */
const act = (a, x = '') => `data-act="${a}"${x !== '' ? ` data-x="${h(x)}"` : ''}`;
const button = (a, x, label, ic, cls = '') => `<button class="btn ${cls}" ${act(a, x)}>${ic ? icon(ic) : ''}<span>${h(label)}</span></button>`;
const iconButton = (a, x, label, ic, cls = '') => `<button class="ib ${cls}" ${act(a, x)} aria-label="${h(label)}" title="${h(label)}">${icon(ic)}</button>`;
function cover(i) {
  const tag = i.kind === 'list' ? (i.count ? L(`${i.count} video`, `${i.count} videos`) : L('Liste', 'Playlist')) : i.seconds ? clock(i.seconds) : '', f = lib.fraction(i.id);
  return `<span class="cover ${i.kind}">${i.coverID ? `<img src="https://i.ytimg.com/vi/${h(i.coverID)}/hqdefault.jpg" alt="" loading="lazy" decoding="async" draggable="false">` : ''}${tag ? `<b class="tag">${i.kind === 'list' ? icon('playlist') : ''}${h(tag)}</b>` : ''}${f ? `<i class="bar"><i style="width:${Math.round(f * 100)}%"></i></i>` : ''}</span>`;
}
function card(i, note, queue = '') {
  seenItem(i); const on = lib.has('liked', i.id);
  return `<article class="card" data-item="${h(i.id)}"><button class="open" ${act('open', i.id)} data-queue="${h(queue)}">${lib.preferences.covers ? cover(i) : ''}<span class="t">${h(i.title)}</span><span class="s">${h([i.channel, note ?? viewText(i.views)].filter(Boolean).join(' · '))}</span></button>
  <button class="like ${on ? 'on' : ''}" ${act('like', i.id)} aria-pressed="${on}" aria-label="${L('Beğen', 'Like')}">${icon(on ? 'heart-filled' : 'heart')}</button><button class="dots" ${act('menu', i.id)} aria-label="${L('Diğer', 'More')}">${icon('dots-vertical')}</button></article>`;
}
const ghosts = n => Array.from({length: n}, () => '<div class="card ghost" aria-hidden="true"><span class="cover"></span><span class="t"></span><span class="s"></span></div>').join('');
const grid = (l, queue, note) => `<div class="grid ${lib.preferences.covers ? '' : 'plain'}">${l.map(i => card(i, note?.(i), queue)).join('')}</div>`;
const shelf = (title, l, link = '', note) => `<section class="shelf"><header><h2>${h(title)}</h2>${link}</header><div class="row">${l.map(i => card(i, note?.(i))).join('')}</div></section>`;
const more = (a, x, label) => `<button class="link" ${act(a, x)}>${h(label)}</button>`;
const empty = (ic, title, text, buttons = '') => `<div class="empty">${icon(ic)}<h2>${h(title)}</h2><p>${h(text)}</p>${buttons ? `<div class="btns">${buttons}</div>` : ''}</div>`;
const holder = (f, mode, opt = {}) => `<div data-feed="${h(f.key)}" data-mode="${mode}" data-opt="${h(JSON.stringify(opt))}">${feedBody(f, mode, opt)}</div>`;
function feedBody(f, mode, o) {
  const wait = !f.passed.length && (f.phase !== 'ready' || f.checking > 0);
  if (mode === 'shelf') return f.phase === 'failed' || (!wait && !f.passed.length) ? '' : wait ? `<section class="shelf"><header><h2>${h(o.title)}</h2></header><div class="row">${ghosts(6)}</div></section>` : shelf(o.title, f.passed.slice(0, o.limit || 14), o.sub ? more('sub', o.sub, L('Konuyu aç', 'Open Topic')) : '');
  if (f.phase === 'failed') { const [t, x] = problem(f.error); return empty('wifi-off', t, x, (['consent', 'verify'].includes(f.error) ? button('site', 'check', L('YouTube sayfasını aç', 'Open YouTube Page'), '', 'main') : '') + button('retry', f.key, L('Yeniden dene', 'Try Again'))); }
  if (wait) return `<div class="grid">${ghosts(8)}</div>`;
  const l = f.passed.filter(i => (!o.kind || i.kind === o.kind) && (!o.len || i.kind === 'video' && (o.len === 's' ? i.seconds < 600 : o.len === 'm' ? i.seconds >= 600 && i.seconds < 2400 : i.seconds >= 2400)));
  const tail = f.next ? `<div class="mid">${button('more', f.key, f.busy ? L('Yükleniyor', 'Loading') : L('Daha fazla göster', 'Show More'))}</div>` : '';
  if (!l.length) return empty('filter', L('Burada eğitim içeriği çıkmadı', 'No educational results here'), client.offline ? L('Bu sürüm hazır listede arar. Başka sözcüklerle dene ya da YouTube\'da ara.', 'This version searches a ready-made list. Try other words, or search on YouTube.') : L('Başka sözcüklerle ara ya da süreyi ve türü değiştir.', 'Try other words, or change the type and length.'), client.offline && f.kind === 'search' ? button('external', 'https://www.youtube.com/results?search_query=' + encodeURIComponent(f.arg), L("YouTube'da ara", 'Search on YouTube'), 'external-link') : '') + tail;
  const out = f.kind === 'search' && f.rejected.length ? `<details class="out"><summary>${L(`${f.rejected.length} sonuç eğitim içeriği sayılmadı`, `${f.rejected.length} results were not counted as educational`)}</summary>${f.rejected.map(r => `<div class="line"><span class="grow">${h(r.item.title)}<small>${h(r.item.channel)}</small></span>${button('allow', r.item.id, L('Yine de göster', 'Show Anyway'))}</div>`).join('')}</details>` : '';
  return grid(l, f.kind === 'list' || f.kind === 'popular' ? f.key : '') + tail + out;
}
function paintFeed(f) {
  for (const el of $$('[data-feed]')) if (el.dataset.feed === f.key) { const row = $('.row', el), x = row?.scrollLeft, open = $('.out', el)?.open; el.innerHTML = feedBody(f, el.dataset.mode, JSON.parse(el.dataset.opt)); if (x) $('.row', el)?.scrollTo(x, 0); if (open && $('.out', el)) $('.out', el).open = true; }
  if (f.kind === 'list' && here().v === 'list' && here().item.id === f.arg && f.title && !here().item.title) { here().item.title = f.title; render(); }
  if (player.queueKey === f.key) paintSide();
}

/* ---------- Sayfalar ---------- */
const fill = c => { const n = parseInt(c.slice(1), 16), k = v => Math.round((n >> v & 255) * .84); return `rgb(${k(16)},${k(8)},${k(0)})`; };
const SECTIONS = () => [
  [L('Öğrendiklerim', 'My Learning'), [['progress', L('Devam edenler', 'In Progress'), 'player-play'], ['reviews', L('Tekrar', 'Review'), 'refresh'], ['notes', L('Notlar', 'Notes'), 'notes'], ['finished', L('Bitenler', 'Finished'), 'circle-check']]],
  [L('Kitaplık', 'Library'), [['liked', L('Beğeniler', 'Liked'), 'heart'], ['later', L('Sonra izle', 'Watch Later'), 'bookmark'], ['lists', L('Listelerim', 'My Playlists'), 'playlist'], ['channels', L('Kanallar', 'Channels'), 'users']]],
];
const tiles = () => topics.map(t => `<button class="tile" style="--c:${fill(t.color)}" ${act('topic', t.id)}><strong>${h(nameOf(t))}</strong><span>${h(subsOf(t).slice(0, PHONE ? 3 : 4).map(nameOf).join(', '))}</span>${icon(t.icon, 'big')}</button>`).join('')
  + `<button class="tile light" ${act('go', 'interests')}><strong>${L('İlgi alanların', 'Your Interests')}</strong><span>${lib.topics.length ? L(`${lib.topics.length} konu takipte`, `Following ${lib.topics.length} topics`) : L('Seç, bu sayfa sana göre dolsun', 'Pick some and this page fills with them')}</span>${icon('star', 'big')}</button><button class="tile light" ${act('surprise')}><strong>${L('Şaşırt beni', 'Surprise Me')}</strong><span>${L('Rastgele bir konu aç', 'Open a random topic')}</span>${icon('arrows-shuffle', 'big')}</button>`;
/** Takip edilen konular; hiç yoksa her gün değişen üç öneri */
function shelves() {
  const mine = lib.topics.map(findSub).filter(x => x && queryOf(x.sub)); if (mine.length) return mine.map(x => x.sub);
  const day = Math.floor(Date.now() / 864e5); return [0, 1, 2].map(k => { const l = subsOf(topics[(day + k * 4) % topics.length]); return l[Math.floor(day / 3) % l.length]; });
}
const head = (title, right = '') => `<header class="head"><h1>${h(title)}</h1>${right ? `<div class="btns">${right}</div>` : ''}</header>`;
const seg = (name, value, opts) => `<div class="seg" role="tablist">${opts.map(([v, t]) => `<button role="tab" aria-selected="${v === value}" ${act('seg', name + ':' + v)}>${h(t)}</button>`).join('')}</div>`;
const left = i => { const p = lib.progress[i.id]; return p ? L(`${span(p.duration - p.time)} kaldı`, `${span(p.duration - p.time)} left`) : ''; };
const PAGES = {
  explore() {
    const go = lib.inProgress(), due = lib.dueReviews(), week = lib.week();
    return head(L('Ne öğrenmek istiyorsun?', 'What do you want to learn?'), week >= 60 ? `<span class="dim">${L(`Bu hafta ${span(week)} izledin`, `${span(week)} watched this week`)}</span>` : '')
      + (host.installHint?.() || '')
      + (go.length ? shelf(L('Kaldığın yerden', 'Pick Up Where You Left Off'), go.slice(0, 8).map(p => p.item), more('go', 'progress', L('Tümü', 'See All')), left) : '')
      + (due.length ? shelf(L('Bugün tekrar', 'Review Today'), due.slice(0, 8).map(r => r.item), more('go', 'reviews', L('Tümü', 'See All'))) : '')
      + `<div class="tiles">${tiles()}</div>` + shelves().map(s => holder(feed('lists', s.id), 'shelf', {title: L(`${nameOf(s)}: oynatma listeleri`, `${nameOf(s)}: playlists`), sub: s.id})).join('')
      + `<footer class="foot">${L('Kürsü ücretsiz ve açık kaynaktır. © 2026 Taha Uğurlu, MIT lisansı.', 'Kürsü is free and open source. © 2026 Taha Uğurlu, MIT License.')}</footer>`;
  },
  topic({id}) {
    const t = topics.find(x => x.id === id);
    return `<header class="banner" style="--c:${fill(t.color)}"><h1>${h(nameOf(t))}</h1>${icon(t.icon, 'big')}</header><div class="subs">${subsOf(t).map(s => `<button ${act('sub', s.id)} style="--c:${t.color}">${icon(s.icon)}<span>${h(nameOf(s))}</span>${lib.topics.includes(s.id) ? icon('star', 'mini') : ''}</button>`).join('')}</div>`
      + holder(feed('topicPopular', id), 'shelf', {title: L('En çok izlenenler', 'Most Watched'), limit: 24}) + holder(feed('topicLists', id), 'shelf', {title: L('Oynatma listeleri', 'Playlists'), limit: 18});
  },
  sub(r) {
    const {topic: t, sub: s} = findSub(r.id), on = lib.topics.includes(s.id), tab = r.tab || 'popular';
    return `<header class="head sub"><span class="chip" style="--c:${fill(t.color)}">${icon(s.icon)}</span><div class="grow"><h1>${h(nameOf(s))}</h1><span class="dim">${h(nameOf(t))}</span></div>${button('follow', s.id, on ? L('Takipte', 'Following') : L('Takip et', 'Follow'), on ? 'check' : 'star')}</header>`
      + seg('tab', tab, [['popular', L('En çok izlenen', 'Most Watched')], ['lists', L('Oynatma listeleri', 'Playlists')], ...(client.offline ? [] : [['year', L('Bu yıl', 'This Year')]])]) + holder(feed(tab, s.id), 'grid');
  },
  search(r) {
    if (!r.q) return head(L('Ara', 'Search')) + searchBox() + (lib.searches.length ? `<div class="group">${lib.searches.map(q => `<button class="line" ${act('find', q)}>${icon('history')}<span class="grow">${h(q)}</span></button>`).join('')}</div><div class="mid">${button('clearSearches', '', L('Geçmişi temizle', 'Clear History'))}</div>` : `<p class="dim pad">${L('Bir konu yaz ya da YouTube bağlantısı yapıştır.', 'Type a topic, or paste a YouTube link.')}</p>`);
    return (PHONE ? searchBox(r.q) : head(r.q)) + `<div class="bar2">${seg('kind', r.kind || '', [['', L('Tümü', 'All')], ['video', L('Videolar', 'Videos')], ['list', L('Listeler', 'Playlists')]])}${r.kind === 'list' ? '' : seg('len', r.len || '', [['', L('Her süre', 'Any length')], ['s', L('10 dk altı', '< 10 min')], ['m', L('10-40 dk', '10-40 min')], ['l', L('40 dk üstü', '> 40 min')]])}</div>`
      + holder(feed('search', r.q), 'grid', {kind: r.kind, len: r.kind === 'list' ? '' : r.len});
  },
  list({item: i}) {
    const f = feed('list', i.id), on = lib.has('lists', i.id); if (!i.title && f.title) i.title = f.title; const full = {...i, coverID: i.coverID || f.passed[0]?.id || '', count: i.count || f.passed.length}; seenItem(full);
    return `<header class="head"><div class="grow"><h1>${h(i.title || L('Oynatma listesi', 'Playlist'))}</h1><span class="dim">${h(i.channel)}</span></div><div class="btns">${client.offline ? '' : button('playList', f.key, L('Başlat', 'Start'), 'player-play-filled', 'main')}${button('later', i.id, on ? L('Listelerimde', 'In My Playlists') : L('Listelerime ekle', 'Add to My Playlists'), on ? 'check' : 'plus')}${iconButton('menu', i.id, L('Diğer', 'More'), 'dots-vertical')}</div></header>` + holder(f, 'grid');
  },
  channel({channel: c}) {
    const on = lib.has('channels', c.id);
    return head(c.name, button('followChannel', '', on ? L('Takipte', 'Following') : L('Takip et', 'Follow'), on ? 'check' : 'plus')) + holder(feed('channel', c), 'grid');
  },
  progress() { const l = lib.inProgress(); return head(L('Devam edenler', 'In Progress')) + (l.length ? grid(l.map(p => p.item), '', left) : empty('player-play', L('Yarım kalan video yok', 'Nothing in progress'), L('Yarım bıraktığın videolar burada kaldığı yerden devam eder.', 'Videos you leave halfway continue from here.'))); },
  finished() { const l = lib.finished(); return head(L('Bitenler', 'Finished')) + (l.length ? grid(l.map(p => p.item)) : empty('circle-check', L('Biten video yok', 'Nothing finished yet'), L('Sonuna kadar izlediğin videolar burada toplanır.', 'Videos you watch to the end are collected here.'))); },
  reviews() {
    const l = Object.values(lib.reviews).sort((a, b) => a.due - b.due), due = new Set(lib.dueReviews().map(r => r.item.id));
    return head(L('Tekrar', 'Review')) + (l.length ? `<div class="group">${l.map(r => { seenItem(r.item); return `<div class="line"><button class="grow open" ${act('open', r.item.id)}>${h(r.item.title)}<small>${due.has(r.item.id) ? L('Bugün', 'Today') : Library.date(r.due).toLocaleDateString(lang(), {day: 'numeric', month: 'long'})}</small></button>${due.has(r.item.id) ? button('reviewed', r.item.id, L('Tekrar ettim', 'Reviewed'), 'check') : ''}${iconButton('unreview', r.item.id, L('Tekrardan çıkar', 'Remove'), 'x')}</div>`; }).join('')}</div>` : empty('refresh', L('Tekrar edilecek video yok', 'Nothing to review'), L('Biten bir videoda "Tekrara ekle" dersen 1, 7 ve 30 gün sonra burada görünür.', 'Choose "Add to Review" on a finished video and it comes back after 1, 7 and 30 days.')));
  },
  notes() {
    const l = Object.values(lib.notebooks).sort((a, b) => Math.max(...b.notes.map(n => n.at)) - Math.max(...a.notes.map(n => n.at)));
    return head(L('Notlar', 'Notes')) + (l.length ? l.map(n => { seenItem(n.item); return `<section class="group"><div class="line top"><button class="grow open" ${act('open', n.item.id)}><b>${h(n.item.title)}</b><small>${h(n.item.channel)}</small></button>${iconButton('exportNotes', n.item.id, L('Dışa aktar', 'Export'), 'download')}</div>${n.notes.map(x => noteLine(x, n.item.id)).join('')}</section>`; }).join('') : empty('notes', L('Not yok', 'No notes'), L('Video izlerken aldığın notlar dakikasıyla burada durur.', 'Notes you take while watching are kept here with their time.')));
  },
  liked: () => head(L('Beğeniler', 'Liked')) + (lib.liked.length ? grid(lib.liked) : empty('heart', L('Beğenilen video yok', 'Nothing liked yet'), L('Kalbe bastığın videolar ve listeler burada toplanır.', 'Videos and playlists you like are collected here.'))),
  later: () => head(L('Sonra izle', 'Watch Later')) + (lib.later.length ? grid(lib.later) : empty('bookmark', L('Kayıtlı video yok', 'Nothing saved'), L('Sonraya bıraktığın videolar burada bekler.', 'Videos you save for later wait here.'))),
  lists: () => head(L('Listelerim', 'My Playlists')) + (lib.lists.length ? grid(lib.lists) : empty('playlist', L('Liste yok', 'No playlists'), L('Beğendiğin oynatma listelerini ekle, buradan izle.', 'Add playlists you like and watch them from here.'))),
  channels: () => head(L('Kanallar', 'Channels')) + (lib.channels.length ? `<div class="pills">${lib.channels.map(c => `<button class="btn" data-act="channel" data-x="${h(c.id)}" data-name="${h(c.name)}">${h(c.name)}</button>`).join('')}</div>` + holder(feed('channels', lib.channels.map(c => c.id).join()), 'grid') : empty('users', L('Takip edilen kanal yok', 'No channels followed'), L('Bir kanalı takip edersen yeni videoları burada görünür.', 'New videos from channels you follow appear here.'))),
  collection({id}) { const c = lib.collections.find(x => x.id === id); return !c ? '' : head(c.name, iconButton('renameCollection', id, L('Yeniden adlandır', 'Rename'), 'pencil') + iconButton('deleteCollection', id, L('Sil', 'Delete'), 'trash')) + (c.items.length ? grid(c.items) : empty('folder', L('Koleksiyon boş', 'This collection is empty'), L('Bir videonun menüsünden "Koleksiyona ekle"yi seç.', 'Choose "Add to Collection" from a video\'s menu.'))); },
  library() {
    const n = {progress: lib.inProgress().length, reviews: lib.dueReviews().length, notes: Object.keys(lib.notebooks).length, finished: lib.finished().length, liked: lib.liked.length, later: lib.later.length, lists: lib.lists.length, channels: lib.channels.length};
    return head(L('Kitaplık', 'Library'), iconButton('go', 'settings', L('Ayarlar', 'Settings'), 'settings')) + SECTIONS().map(([t, l]) => `<h3>${h(t)}</h3><div class="group">${l.map(([v, name, ic]) => `<button class="line" ${act('go', v)}>${icon(ic)}<span class="grow">${h(name)}</span><small>${n[v] || ''}</small>${icon('chevron-right', 'chev')}</button>`).join('')}</div>`).join('')
      + `<h3>${L('Koleksiyonlar', 'Collections')}</h3><div class="group">${lib.collections.map(c => `<button class="line" ${act('collection', c.id)}>${icon('folder')}<span class="grow">${h(c.name)}</span><small>${c.items.length || ''}</small>${icon('chevron-right', 'chev')}</button>`).join('')}<button class="line" ${act('newCollection')}>${icon('plus')}<span class="grow">${L('Yeni koleksiyon', 'New Collection')}</span></button></div>`;
  },
  interests: () => head(L('Neler ilgini çekiyor?', 'What Interests You?')) + topics.map(t => `<h3>${h(nameOf(t))}</h3><div class="picks" style="--c:${fill(t.color)}">${subsOf(t).map(s => `<button aria-pressed="${lib.topics.includes(s.id)}" ${act('pick', s.id)}>${icon(lib.topics.includes(s.id) ? 'check' : s.icon)}<span>${h(nameOf(s))}</span></button>`).join('')}</div>`).join(''),
  settings() {
    const p = lib.preferences, row = (t, s, c) => `<div class="line"><span class="grow">${h(t)}${s ? `<small>${h(s)}</small>` : ''}</span>${c}</div>`, sw = (k, on = p[k]) => `<button class="switch" role="switch" aria-checked="${!!on}" ${act('flip', k)}><i></i></button>`;
    const people = (key, title, none) => `<h3>${h(title)}</h3><div class="group">${lib[key].length ? lib[key].map(c => row(c.name || c.title, '', iconButton('drop', key + ':' + c.id, L('Kaldır', 'Remove'), 'x'))).join('') : `<p class="line dim">${h(none)}</p>`}</div>`;
    return head(L('Ayarlar', 'Settings')) + (host.account ? `<h3>${L('Hesap', 'Account')}</h3><div class="group">${row(signedIn ? L('Hesap bağlı', 'Signed In') : L('YouTube hesabın', 'Your YouTube account'), L("Giriş Google'ın kendi sayfasında yapılır. Premium'un varsa videolar reklamsız oynar.", "You sign in on Google's own page. With Premium, videos play without ads."), signedIn ? (host.signOut ? button('signOut', '', L('Çıkış yap', 'Sign Out')) : '') : button('site', 'login', L('Giriş yap', 'Sign In'), '', 'main'))}${row(L('Videoları YouTube\'da aç', 'Open videos on YouTube'), L('Google bu uygulamadan girişi kabul etmezse bunu kullan.', 'Use this if Google does not accept signing in here.'), sw('inBrowser'))}</div>` : `<h3>${L('İzleme', 'Watching')}</h3><div class="group">${row(L("Videoları YouTube uygulamasında aç", 'Open videos in the YouTube app'), L("Premium'un varsa reklamsız izlemenin yolu budur.", 'This is the way to watch without ads if you have Premium.'), sw('inBrowser'))}</div>`)
      + `<h3>${L('Görünüm', 'Appearance')}</h3><div class="group">${row(L('Dil', 'Language'), '', seg('language', lang(), [['tr', 'Türkçe'], ['en', 'English']]))}${row(L('Tema', 'Theme'), '', seg('theme', p.theme, [['system', L('Sistem', 'System')], ['light', L('Açık', 'Light')], ['dark', L('Koyu', 'Dark')]]))}${row(L('Kapak resimleri', 'Thumbnails'), L('Kapatırsan yalnızca başlıklar görünür.', 'Turn off to see titles only.'), sw('covers'))}</div>`
      + `<h3>${L('Süzgeç', 'Filter')}</h3><div class="group">${row(L('Sıkı süzgeç', 'Strict filter'), L('Yalnızca Eğitim kategorisi ve açıkça ders olan bilim videoları gösterilir.', 'Shows only the Education category and science videos that are clearly lessons.'), sw('strict'))}</div>`
      + (host.guard ? `<h3>YouTube</h3><div class="group">${row(L('Ana sayfa ve Shorts yerine Kürsü açılsın', 'Open Kürsü instead of the home page and Shorts'), L("youtube.com'a girdiğinde öneri akışı yerine burası gelir. Video bağlantıları eskisi gibi açılır.", 'When you go to youtube.com you land here instead of the feed. Links to videos open as usual.'), `<button class="switch" role="switch" aria-checked="${host.guard.on}" ${act('guard')}><i></i></button>`)}</div>` : '')
      + people('trusted', L('Her zaman izin verilen kanallar', 'Always allowed channels'), L('Kanal yok', 'No channels')) + people('blocked', L('Gizlenen kanallar', 'Hidden channels'), L('Kanal yok', 'No channels')) + people('hidden', L('Gizlenen videolar', 'Hidden videos'), L('Video yok', 'No videos'))
      + `<h3>${L('Yedek', 'Backup')}</h3><div class="group">${row(L('Kitaplığını taşı', 'Move your library'), L('Yedek dosyası Mac, Windows, Linux, Android ve iPhone sürümlerinde açılır.', 'A backup opens in the Mac, Windows, Linux, Android and iPhone versions.'), `<div class="btns">${button('export', '', L('Yedekle', 'Back Up'), 'download')}${button('import', '', L('Yükle', 'Restore'), 'upload')}</div>`)}</div>${PHONE ? `<div class="group"><button class="line" ${act('go', 'about')}>${icon('info-circle')}<span class="grow">${L('Kürsü hakkında', 'About Kürsü')}</span>${icon('chevron-right', 'chev')}</button></div>` : ''}`;
  },
  about() {
    const part = (t, x) => `<h3>${h(t)}</h3><p>${h(x)}</p>`;
    return `<div class="about"><header><img src="icon.png" alt="" width="76" height="76"><div><h1>Kürsü</h1><span class="dim">${L('Sürüm', 'Version')} ${h(host.version)}<br>${L('Taha Uğurlu tarafından yapıldı', 'Made by Taha Uğurlu')}</span></div></header>`
      + part(L('Neden ücretsiz?', 'Why is it free?'), L('Videolar onları hazırlayanlara ait, yayınlayan da YouTube. Kürsü yalnızca aralarından öğretici olanları bulup sade bir ekranda gösterir. Satılacak bir şey yok: ücret, abonelik ya da uygulamanın kendi reklamı yok.', 'The videos belong to the people who made them, and YouTube publishes them. Kürsü only finds the ones that teach and shows them on a calm screen. There is nothing to sell: no price, no subscription, no ads of its own.'))
      + part(L('Açık kaynak', 'Open source'), L('Kodun tamamı açık. MIT lisansı sayesinde herkes inceleyebilir, değiştirebilir ve paylaşabilir. Tek koşul, telif satırının ve lisans metninin korunması.', 'All of the code is open. Under the MIT License anyone may read, change and share it, as long as the copyright line and license text are kept.'))
      + part(L('Verilerin', 'Your data'), L("Arada sunucu yok. Kitaplığın, notların ve ayarların yalnızca sende durur. İstekler doğrudan YouTube'a gider.", 'There is no server in between. Your library, notes and settings stay with you. Requests go straight to YouTube.'))
      + part(L('Reklamlar', 'Ads'), L("YouTube'un video reklamlarına dokunulmaz, çünkü videoları hazırlayanlar bu gelirle üretiyor. Reklamsız izlemenin yolu Premium.", "YouTube's video ads are left alone, because they pay the people who make the videos. Premium is the way to watch without them."))
      + `<details><summary>${L('MIT lisansının metni', 'Text of the MIT License')}</summary><pre>${h(LICENSE)}</pre></details><p class="dim">${L("Simgeler: Tabler Icons, MIT lisansı. Kürsü bağımsız bir projedir; YouTube veya Google ile bağlantılı değildir. YouTube, Google LLC'nin ticari markasıdır.", 'Icons: Tabler Icons, MIT License. Kürsü is an independent project, not affiliated with YouTube or Google. YouTube is a trademark of Google LLC.')}</p><div class="btns">${button('external', 'https://github.com/ugurlutaha07/kursu', L('Kaynak kod', 'Source Code'), 'external-link')}${button('external', 'https://www.youtube.com/t/terms', L('YouTube şartları', 'YouTube Terms'), 'external-link')}</div></div>`;
  },
  watch() {
    const i = player.item; if (!i) return empty('player-play', L('Açık video yok', 'No video open'), '');
    return `<div class="watch"><div class="stage"><div class="screen" id="screen"></div><div class="under">${under(i)}</div></div><aside class="side" id="side">${side()}</aside></div>`;
  },
};
const LICENSE = `MIT License\n\nCopyright (c) 2026 Taha Uğurlu\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.`;
const searchBox = (q = '') => `<form class="search" role="search"><label>${icon('search')}<input type="search" name="q" value="${h(q)}" placeholder="${L('Ne öğrenmek istersen yaz', 'Type what you want to learn')}" aria-label="${L('Ara', 'Search')}" autocomplete="off" enterkeyhint="search"></label></form>`;

/* ---------- İzleme ---------- */
const rateName = r => r.toLocaleString(lang()) + '×';
function under(i) {
  const liked = lib.has('liked', i.id), later = lib.has('later', i.id);
  return `<h1>${h(i.title)}</h1><div class="under-row">${i.channelID ? `<button class="link plain" data-act="channel" data-x="${h(i.channelID)}" data-name="${h(i.channel)}">${h(i.channel)}</button>` : `<span class="dim">${h(i.channel)}</span>`}<div class="btns">${button('rateMenu', '', rateName(lib.preferences.rate))}${button('like', i.id, L('Beğen', 'Like'), liked ? 'heart-filled' : 'heart', liked ? 'on' : '')}${iconButton('later', i.id, L('Sonra izle', 'Watch Later'), later ? 'bookmark-filled' : 'bookmark', later ? 'on' : '')}${iconButton('collect', i.id, L('Koleksiyona ekle', 'Add to Collection'), 'folder-plus')}${iconButton('menu', i.id, L('Diğer', 'More'), 'dots-vertical')}</div></div>${host.account && !signedIn ? `<p class="dim hint">${L("Premium'un varsa giriş yap, reklamsız izle.", 'Have Premium? Sign in to watch without ads.')} ${more('site', 'login', L('Giriş yap', 'Sign In'))}</p>` : ''}`;
}
const noteLine = (n, id) => `<div class="line note"><button class="time" ${act('jump', id + ':' + n.time)}>${clock(n.time)}</button><span class="grow">${h(n.text)}</span>${iconButton('dropNote', id + ':' + n.id, L('Sil', 'Delete'), 'trash')}</div>`;
let sideTab = 'notes';
function side() {
  const q = player.queue, i = player.item, tab = q ? sideTab : 'notes';
  const tabs = q ? seg('side', tab, [['videos', L('Videolar', 'Videos')], ['notes', L('Notlar', 'Notes')]]) : '';
  if (tab === 'videos') return tabs + `<ol class="queue">${q.map((x, k) => `<li><button ${act('playIn', x.id)} aria-current="${x.id === i.id}"><i>${lib.progress[x.id]?.done ? icon('check') : k + 1}</i><span>${h(x.title)}<small>${x.seconds ? clock(x.seconds) : ''}</small></span></button></li>`).join('')}</ol>`;
  const notes = lib.notebooks[i.id]?.notes || [];
  return tabs + `<div class="notes">${notes.length ? notes.map(n => noteLine(n, i.id)).join('') : `<div class="none"><b>${L('Bu videoda not yok', 'No Notes for This Video')}</b><p class="dim">${L('Notun, yazmaya başladığın dakikayla kaydedilir. Dakikaya basınca video oraya gider.', 'A note is saved with the minute you started writing it. Press the time to jump back.')}</p></div>`}</div><form class="write"><textarea name="note" rows="${PHONE ? 2 : 3}" placeholder="${L('Bu ana not yaz', 'Write a note for this moment')}" aria-label="${L('Not', 'Note')}"></textarea><button class="btn main">${L('Not ekle', 'Add Note')}</button></form>`;
}
const paintSide = () => { const s = $('#side'); if (!s) return; const t = $('textarea', s)?.value, y = $('.queue,.notes', s)?.scrollTop, had = document.activeElement?.name === 'note'; s.innerHTML = side(); const x = $('textarea', s); if (x && t) x.value = t; if (x && had) x.focus(); if (y) $('.queue,.notes', s).scrollTop = y; };
const player = {
  item: null, queue: null, queueKey: '', time: 0, duration: 0, paused: true, ended: false, loading: false, error: '', refused: false, started: false, moment: null, lastKeep: 0, watched: 0,
  play(i, {queue, key = '', at} = {}) {
    this.keep(); if (lib.preferences.inBrowser) return host.external(urlOf(i));
    if (queue) { this.queue = queue; this.queueKey = key; sideTab = 'videos'; } else if (!this.queue?.some(x => x.id === i.id)) { this.queue = null; this.queueKey = ''; sideTab = 'notes'; }
    const p = lib.progress[i.id], t = at ?? (p && !p.done ? p.time : 0), same = this.item?.id === i.id && this.started && !this.ended && !this.error;
    if (here().v !== 'watch') go({v: 'watch'}, true);
    if (same) { if (at !== undefined) this.cmd('seek', t); if (this.paused) this.cmd('toggle'); render(); return; }
    Object.assign(this, {item: i, time: t, duration: i.seconds, paused: false, ended: false, error: '', refused: false, loading: true, started: false, moment: null});
    render(); host.player.open({id: i.id, list: i.kind === 'list' ? i.id : '', t, rate: lib.preferences.rate, lang: lang()}); place();
  },
  cmd(c, x) { host.player.cmd(c, x); },
  next() { const k = this.queue?.findIndex(x => x.id === this.item?.id); return k >= 0 ? this.queue[k + 1] : null; },
  keep() { if (this.watched) { lib.addWatched(this.watched); this.watched = 0; } if (this.item?.kind === 'video' && this.started && this.duration > 0 && this.time > 0) { lib.record(this.item, this.time, this.duration, this.ended); this.lastKeep = Date.now(); save(); } },
  close() { this.keep(); host.player.close(); this.item = this.queue = null; this.loading = false; this.started = false; if (here().v === 'watch') history.back(); else render(); },
  receive(m) {
    if (!this.item) return;
    if (m.blocked || m.error) { const again = this.error; this.loading = false; this.paused = true; this.refused = !!m.blocked; this.error = m.reason || m.error || ' '; if (!again) { if (['UNPLAYABLE', 'LOGIN_REQUIRED'].includes(m.blocked)) client.rest?.(); cards(); } return; }
    if (m.id && m.id !== this.item.id && !m.ad && this.item.kind === 'video') return;
    if (this.loading) { this.loading = false; this.error = ''; cards(); }
    if (m.ad || !(m.d > 0)) return;
    if (m.title && this.item.kind === 'list') $('.under h1') && ($('.under h1').textContent = m.title);
    this.started = true; const was = this.paused; this.paused = !!m.paused; this.duration = m.d; if (this.ended && m.t < m.d - 5 && !m.paused) { this.ended = false; cards(); }
    if (this.ended) return; this.time = m.t; if (!m.paused && m.tick) this.watched++;
    if (m.rate && m.rate !== lib.preferences.rate) { lib.preferences.rate = m.rate; save(); const b = $('[data-act=rateMenu] span'); if (b) b.textContent = rateName(m.rate); }
    if (m.ended && this.item.kind === 'video') { this.ended = true; this.paused = true; this.time = m.d; this.keep(); cards(); paintSide(); } else if (Date.now() - this.lastKeep > 15000 && !m.paused) this.keep();
    if (was !== this.paused) paintMini();
  },
};
/** Oynatıcı ayrı bir katmandır; ekrandaki yerini buradan öğrenir. */
let covered = false;
function place() {
  const s = $('#screen') || $('#mini-screen'), show = s && player.item && !player.ended && !player.error && !covered; if (!show) return host.player.rect(null);
  const r = s.getBoundingClientRect(); host.player.rect({x: r.left, y: r.top, w: r.width, h: r.height, r: s.id === 'mini-screen' ? 8 : 0});
}
function cards() {
  place(); const s = $('#screen'), i = player.item; if (!s || !i) return; const n = player.next();
  if (player.ended) s.innerHTML = `<div class="over"><h2>${L('Video bitti', 'Finished')}</h2>${n ? `<p>${h(n.title)}</p>${button('playIn', n.id, L('Sonraki video', 'Next Video'), 'player-play-filled', 'main')}` : ''}<div class="btns">${button('again', '', L('Baştan izle', 'Watch Again'))}${lib.reviews[i.id] ? '' : button('review', i.id, L('Tekrara ekle', 'Add to Review'))}</div></div>`;
  else if (player.error) s.innerHTML = `<div class="over"><h2>${player.refused ? L('YouTube bu videoyu açmadı', 'YouTube did not open this video') : L('Video oynatılamadı', 'The video could not be played')}</h2><p>${h(player.error)}</p>${player.refused && host.account && !signedIn ? `<p>${L('YouTube, giriş yapmadan izlemeyi bir süreliğine sınırlayabiliyor. Hesabınla giriş yap ya da biraz sonra yeniden dene.', 'YouTube sometimes limits watching without an account for a while. Sign in, or try again later.')}</p>` : ''}<div class="btns">${player.refused && host.account && !signedIn ? button('site', 'login', L('Giriş yap', 'Sign In'), '', 'main') : ''}${button('retryVideo', '', L('Yeniden dene', 'Try Again'))}${button('external', urlOf(i), L("YouTube'da aç", 'Open on YouTube'), 'external-link')}</div></div>`;
  else s.innerHTML = player.loading ? '<div class="over"><span class="spin"></span></div>' : '';
}
function paintMini() {
  const m = $('#mini'), i = player.item, show = i && here().v !== 'watch' && here().v !== 'site'; m.hidden = !show; if (!show) { m.innerHTML = ''; return; }
  const btn = iconButton('miniPlay', '', player.paused ? L('Oynat', 'Play') : L('Duraklat', 'Pause'), player.paused ? 'player-play-filled' : 'player-pause-filled'), text = `<button class="open grow" ${act('go', 'watch')}><b>${h(i.title)}</b><small>${h(i.channel)}</small></button>`;
  if (PHONE) m.innerHTML = `${cover(i)}${text}${btn}${iconButton('closePlayer', '', L('Kapat', 'Close'), 'x')}`;
  else { if (!$('#mini-screen')) m.innerHTML = '<div id="mini-screen"></div><div class="mini-row"></div>'; $('.mini-row', m).innerHTML = text + btn + iconButton('closePlayer', '', L('Kapat', 'Close'), 'x'); }
}

/* ---------- Gezinme ---------- */
let stack = [{v: 'explore', root: 'explore'}], at = 0;
const here = () => stack[at];
const ROOTS = new Set(['explore', 'search', 'library', 'settings', ...(PHONE ? [] : ['about']), 'progress', 'reviews', 'notes', 'finished', 'liked', 'later', 'lists', 'channels', 'collection']);
const PHONE_ROOT = {explore: 'explore', search: 'search', settings: 'library'};
function go(r, silent) {
  const cur = here(); if (cur.v === r.v && JSON.stringify({...cur, y: 0, root: 0}) === JSON.stringify({...r, y: 0, root: 0})) return;
  cur.y = main().scrollTop; const root = ROOTS.has(r.v) && !(r.v === 'search' && r.q) ? (PHONE ? PHONE_ROOT[r.v] || 'library' : r.v + (r.id || '')) : r.v === 'search' && PHONE ? 'search' : cur.root;
  if (cur.v === 'watch' && r.v !== 'watch' && PHONE && player.started && !player.paused) player.cmd('pause');
  stack = [...stack.slice(0, at + 1), {...r, root}]; at++; history.pushState({at}, ''); if (!silent) render();
}
addEventListener('popstate', e => {
  closeMenu(); if (dialogOpen()) { $('dialog').close(); history.pushState({at}, ''); return; }
  const was = here(); was.y = main().scrollTop; at = Math.min(e.state?.at ?? 0, stack.length - 1);
  if (was.v === 'site') { host.player.close(); refreshAccount(); }
  if (was.v === 'watch' && here().v !== 'watch' && PHONE && player.started && !player.paused) player.cmd('pause');
  render();
});
/** Android'in geri tuşu. false dönerse uygulama arka plana iner. */
globalThis.kursuBack = () => { if ($('.menu')) { closeMenu(); return true; } if (dialogOpen()) { $('dialog').close(); return true; } if (at > 0) { history.back(); return true; } return false; };
const main = () => $('#main'), dialogOpen = () => !!$('dialog[open]');
PAGES.site = () => `<div class="site"><div class="bar2"><b class="grow">${L("YouTube'un kendi sayfası", "YouTube's own page")}</b>${button('siteDone', '', L('Kapat', 'Close'))}</div><p class="dim">${L('Şifren yalnızca Google\'ın sayfasına gider; Kürsü onu görmez. Google bu pencereden girişi kabul etmezse "Videoları YouTube\'da aç" ayarını kullan.', 'Your password goes only to Google\'s page; Kürsü never sees it. If Google does not accept signing in here, use the "Open videos on YouTube" setting.')}</p><div class="screen" id="site-screen"></div></div>`;
function render() {
  const r = here(), m = main(), same = m.dataset.v === at + r.v, rows = same ? $$('.row', m).map(x => x.scrollLeft) : [], y = same ? m.scrollTop : r.y || 0, note = $('.write textarea')?.value;
  document.documentElement.lang = lang(); document.title = r.v === 'watch' && player.item ? player.item.title : 'Kürsü';
  document.body.dataset.v = r.v; m.dataset.v = at + r.v; m.innerHTML = `<div class="page p-${r.v}">${PAGES[r.v](r)}</div>`; m.scrollTop = y;
  $$('.row', m).forEach((x, k) => { if (rows[k]) x.scrollLeft = rows[k]; }); if (note && $('.write textarea')) $('.write textarea').value = note;
  paintNav(); paintMini(); if (r.v === 'watch') cards(); if (r.v === 'site') placeSite(); else place(); if (r.v === 'watch') $('[aria-current=true]', m)?.scrollIntoView({block: 'nearest'});
}
const placeSite = () => { const b = $('#site-screen').getBoundingClientRect(); host.player.rect({x: b.left, y: b.top, w: b.width, h: b.height, r: 0}); };
function paintNav() {
  const root = here().root, n = $('#nav'), item = (v, name, ic, a = act('go', v)) => `<button ${a} ${root === v ? 'aria-current="page"' : ''}>${icon(ic)}<span>${h(name)}</span></button>`;
  $('#back').hidden = PHONE ? ROOTS.has(here().v) && here().root === here().v || at === 0 : false; $('#back').disabled = at === 0; $('#back').setAttribute('aria-label', L('Geri', 'Back'));
  if (PHONE) { n.innerHTML = item('explore', L('Keşfet', 'Explore'), 'layout-grid') + item('search', L('Ara', 'Search'), 'search') + item('library', L('Kitaplık', 'Library'), 'books'); return; }
  const y = $('.list', n)?.scrollTop || 0;
  n.innerHTML = `<div class="list">${item('explore', L('Keşfet', 'Explore'), 'layout-grid')}${SECTIONS().map(([t, l]) => `<h6>${h(t)}</h6>${l.map(x => item(...x)).join('')}`).join('')}<h6>${L('Koleksiyonlar', 'Collections')}</h6>${lib.collections.map(c => item('collection' + c.id, c.name, 'folder', act('collection', c.id))).join('')}<button ${act('newCollection')}>${icon('plus')}<span>${L('Yeni koleksiyon', 'New Collection')}</span></button></div><div class="end">${signedIn ? item('settings', L('Hesap bağlı', 'Signed In'), 'user-circle') : `<button ${act('site', 'login')}>${icon('user-circle')}<span>${L("YouTube'a giriş yap", 'Sign In to YouTube')}</span></button>`}${item('settings', L('Ayarlar', 'Settings'), 'settings')}${item('about', L('Hakkında', 'About'), 'info-circle')}</div>`;
  if (signedIn) $('.end button', n).remove(); $('.list', n).scrollTop = y;
  const q = $('#top .search input'); if (q && document.activeElement !== q) { q.value = here().v === 'search' ? here().q || '' : ''; q.placeholder = L('Ne öğrenmek istersen yaz', 'Type what you want to learn'); }
}

/* ---------- Menü, bildirim, pencere ---------- */
function toast(text, undo) {
  const t = $('#toast'); clearTimeout(toast.timer); t.innerHTML = `<span>${h(text)}</span>${undo ? `<button class="link">${undo.label || L('Geri al', 'Undo')}</button>` : ''}`; t.classList.add('show');
  if (undo) $('button', t).onclick = () => { t.classList.remove('show'); undo.run(); }; toast.timer = setTimeout(() => t.classList.remove('show'), undo ? 6000 : 2600);
}
const closeMenu = () => { const m = $('.menu-wrap'); if (m) { m.remove(); if (covered && !dialogOpen()) { covered = false; place(); } } };
function menu(anchor, entries) {
  closeMenu(); const w = document.createElement('div'); w.className = 'menu-wrap';
  w.innerHTML = `<div class="menu" role="menu">${entries.map((e, k) => e === '-' ? '<hr>' : `<button role="menuitem" data-k="${k}">${e.icon ? icon(e.icon) : ''}<span>${h(e.label)}</span>${e.on ? icon('check', 'end') : ''}</button>`).join('')}</div>`; document.body.append(w);
  const m = $('.menu', w);
  if (!PHONE) {
    const a = anchor.getBoundingClientRect ? anchor.getBoundingClientRect() : {left: anchor.x, right: anchor.x, bottom: anchor.y, top: anchor.y}, below = innerHeight - a.bottom - 12;
    m.style.left = Math.max(8, Math.min(a.left, innerWidth - m.offsetWidth - 8)) + 'px';
    if (m.offsetHeight > below && a.top > below) m.style.top = Math.max(8, a.top - m.offsetHeight - 4) + 'px'; else { m.style.top = a.bottom + 4 + 'px'; m.style.maxHeight = below + 'px'; }
  }
  const s = $('#screen') || $('#mini-screen'); if (s && player.item) { const b = m.getBoundingClientRect(), r = s.getBoundingClientRect(); if (PHONE || b.left < r.right && b.right > r.left && b.top < r.bottom && b.bottom > r.top) { covered = true; place(); } }
  w.onclick = e => { const b = e.target.closest('[data-k]'); closeMenu(); if (b) entries[b.dataset.k].run(); }; w.oncontextmenu = e => { e.preventDefault(); closeMenu(); }; $('button', m)?.focus({preventScroll: true});
}
function askName(title, value, done) {
  const d = $('dialog'); covered = true; place();
  d.innerHTML = `<form method="dialog"><h2>${h(title)}</h2><input name="name" value="${h(value)}" maxlength="60" aria-label="${h(title)}" autocomplete="off"><div class="btns"><button class="btn" value="no" formnovalidate>${L('Vazgeç', 'Cancel')}</button><button class="btn main" value="ok">${L('Tamam', 'OK')}</button></div></form>`;
  d.returnValue = ''; d.onclose = () => { covered = false; place(); const n = $('input', d).value.trim(); if (d.returnValue === 'ok' && n) done(n); }; d.showModal(); $('input', d).select();
  $('input', d).onkeydown = e => { if (e.key === 'Enter') { e.preventDefault(); d.close('ok'); } };
}
const collectMenu = (a, i) => menu(a, [...lib.collections.map(c => ({label: c.name, icon: 'folder', on: c.items.some(x => x.id === i.id), run() { if (c.items.some(x => x.id === i.id)) return toast(L(`Zaten ${c.name} içinde`, `Already in ${c.name}`)); c.items.push(i); save(); toast(L(`${c.name} koleksiyonuna eklendi`, `Added to ${c.name}`)); }})), ...(lib.collections.length ? ['-'] : []), {label: L('Yeni koleksiyon', 'New Collection'), icon: 'plus', run: () => newCollection([i])}]);
const newCollection = (l = []) => askName(L('Yeni koleksiyon', 'New Collection'), '', n => { const c = lib.addCollection(n, l); save(); if (l.length) { toast(L(`${n} koleksiyonuna eklendi`, `Added to ${n}`)); paintNav(); } else go({v: 'collection', id: c.id}); });
function itemMenu(a, i) {
  const c = i.channelID && {id: i.channelID, name: i.channel}, p = lib.progress[i.id], later = lib.has(i.kind === 'list' ? 'lists' : 'later', i.id), key = here();
  menu(a, [
    {label: lib.has('liked', i.id) ? L('Beğeniyi kaldır', 'Remove Like') : L('Beğen', 'Like'), icon: 'heart', run: () => A.like(i.id)},
    {label: later ? L('Kayıttan çıkar', 'Remove from Saved') : i.kind === 'list' ? L('Listelerime ekle', 'Add to My Playlists') : L('Sonra izle', 'Watch Later'), icon: 'bookmark', run: () => A.later(i.id)},
    ...(i.kind === 'video' ? [{label: L('Koleksiyona ekle', 'Add to Collection'), icon: 'folder-plus', run: () => collectMenu(a, i)}] : []),
    ...(key.v === 'collection' ? [{label: L('Bu koleksiyondan çıkar', 'Remove from This Collection'), icon: 'x', run() { const k = lib.collections.find(x => x.id === key.id); k.items = k.items.filter(x => x.id !== i.id); save(); render(); }}] : []),
    ...(p ? [{label: L('İzleme kaydını sil', 'Clear Watch Progress'), icon: 'history', run() { delete lib.progress[i.id]; save(); render(); toast(L('Kayıt silindi', 'Progress cleared'), {run() { lib.progress[i.id] = p; save(); render(); }}); }}] : []), '-',
    ...(c ? [{label: L('Kanala git', 'Go to Channel'), icon: 'users', run: () => go({v: 'channel', channel: c})}, {label: L('Bu kanala her zaman izin ver', 'Always Allow This Channel'), icon: 'shield-check', run() { lib.blocked = lib.blocked.filter(x => x.id !== c.id); if (!lib.has('trusted', c.id)) lib.trusted.push(c); rulesChanged(); toast(L('Kanala her zaman izin verilecek', 'Channel will always be allowed')); }},
      {label: L('Bu kanalı gizle', 'Hide This Channel'), icon: 'eye-off', run() { const old = [lib.trusted, lib.channels, lib.blocked]; lib.trusted = lib.trusted.filter(x => x.id !== c.id); lib.channels = lib.channels.filter(x => x.id !== c.id); lib.blocked = [...lib.blocked, c]; rulesChanged(); toast(L(`${c.name} gizlendi`, `${c.name} hidden`), {run() { [lib.trusted, lib.channels, lib.blocked] = old; save(); feeds.clear(); render(); }}); }}] : []),
    {label: L('Bunu gösterme', "Don't Show This"), icon: 'circle-x', run() { lib.hidden.push(i); rulesChanged(); toast(L('Bir daha gösterilmeyecek', 'It will not be shown again'), {run() { lib.hidden = lib.hidden.filter(x => x.id !== i.id); save(); feeds.clear(); render(); }}); }}, '-',
    {label: L('Bağlantıyı kopyala', 'Copy Link'), icon: 'link', async run() { await host.copy(urlOf(i)); toast(L('Bağlantı kopyalandı', 'Link copied')); }}, {label: L("YouTube'da aç", 'Open on YouTube'), icon: 'external-link', run: () => host.external(urlOf(i))},
  ]);
}

/* ---------- Eylemler ---------- */
const applyTheme = () => { document.documentElement.dataset.theme = lib.preferences.theme; host.theme?.(lib.preferences.theme); };
async function refreshAccount() { if (!host.account) return; const on = await host.account(); if (on !== signedIn) { signedIn = on; if (here().v === 'site') { history.back(); } if (on) toast(L('Hesap bağlandı', 'Signed in')); render(); } }
async function search(q) {
  q = q.trim().slice(0, 300); if (!q) return; const l = parseLink(q);
  if (l?.kind === 'list') return go({v: 'list', item: {kind: 'list', id: l.id, title: '', channel: '', channelID: '', seconds: 0, views: 0, age: '', coverID: '', count: 0, isCourse: false}});
  if (l) {                                                  // yapıştırılan bağlantı da aynı süzgeçten geçer
    try { const {item, category} = await client.video(l.id, lang()), v = judge(item, category, lib.rules()); if (v?.passes) player.play(seenItem(item)); else toast(L('Bu video eğitim içeriği görünmüyor', 'This video does not look educational'), {label: L('Yine de aç', 'Open Anyway'), run() { lib.allowed.push(item.id); save(); player.play(seenItem(item)); }}); } catch (e) { toast(problem(e.code || 'network')[0]); } return;
  }
  const s = topics.flatMap(subsOf).find(x => norm(nameOf(x)) === norm(q)); if (s) return go({v: 'sub', id: s.id});
  lib.addSearch(q); save(); if (here().v === 'search' && here().q) { Object.assign(here(), {q, kind: '', len: '', y: 0}); main().scrollTop = 0; render(); } else go({v: 'search', q});
}
const flash = (x, on) => toast(on ? x[0] : x[1]);
const A = {
  go: v => v === 'watch' ? (go({v}), PHONE && player.paused && player.started && player.cmd('toggle')) : go({v}), topic: id => go({v: 'topic', id}), sub: id => go({v: 'sub', id}), collection: id => go({v: 'collection', id}), back: () => history.back(),
  channel: (id, el) => go({v: 'channel', channel: {id, name: el.dataset.name}}), find: search,
  open(id, el) { const i = items.get(id); if (!i) return; if (i.kind === 'list' && !client.offline) return go({v: 'list', item: {...i}}); const f = feeds.get(el?.dataset.queue); player.play(i, f && f.kind === 'list' ? {queue: f.passed, key: f.key} : {}); },
  playIn: id => player.play(player.queue?.find(x => x.id === id) || items.get(id)), playList(key) { const f = feeds.get(key), l = f?.passed || []; if (l.length) player.play(l.find(i => !lib.progress[i.id]?.done) || l[0], {queue: l, key}); },
  like(id) { const i = items.get(id) || player.item; flash([L('Beğenilenlere eklendi', 'Added to Liked'), L('Beğeni kaldırıldı', 'Like removed')], lib.toggle('liked', i)); save(); render(); },
  later(id) { const i = items.get(id) || player.item; flash(i.kind === 'list' ? [L('Listelerine eklendi', 'Added to your playlists'), L('Kaldırıldı', 'Removed')] : [L('Sonra izlenecek', 'Added to Watch Later'), L('Kaldırıldı', 'Removed')], lib.toggle(i.kind === 'list' ? 'lists' : 'later', i)); save(); render(); },
  menu: (id, el) => itemMenu(el, items.get(id) || player.item), collect: (id, el) => collectMenu(el, player.item), more: key => feeds.get(key)?.more(), retry: key => { feeds.get(key)?.load(true); render(); },
  allow(id) { lib.allowed.push(id); rulesChanged(); },
  surprise() { const l = topics.flatMap(subsOf); go({v: 'sub', id: l[Math.floor(Math.random() * l.length)].id}); },
  follow(id) { const k = lib.topics.indexOf(id); k < 0 ? lib.topics.push(id) : lib.topics.splice(k, 1); save(); render(); if (k < 0) toast(L("Keşfet'te görünecek", 'It will appear in Explore')); },
  pick(id) { const k = lib.topics.indexOf(id); k < 0 ? lib.topics.push(id) : lib.topics.splice(k, 1); save(); render(); },
  followChannel() { const c = here().channel; if (lib.has('channels', c.id)) lib.channels = lib.channels.filter(x => x.id !== c.id); else lib.channels.push(c); save(); render(); },
  newCollection: () => newCollection(), renameCollection(id) { const c = lib.collections.find(x => x.id === id); askName(L('Yeniden adlandır', 'Rename'), c.name, n => { c.name = n; save(); render(); }); },
  deleteCollection(id) { const k = lib.collections.findIndex(x => x.id === id), [c] = lib.collections.splice(k, 1); save(); go({v: PHONE ? 'library' : 'explore'}); toast(L(`${c.name} silindi`, `${c.name} deleted`), {run() { lib.collections.splice(k, 0, c); save(); render(); }}); },
  reviewed(id) { lib.reviewed(id); save(); render(); }, unreview(id) { delete lib.reviews[id]; save(); render(); }, review(id) { lib.startReview(player.item); save(); cards(); toast(L('1, 7 ve 30 gün sonra hatırlatılacak', 'It will come back after 1, 7 and 30 days')); },
  seg(x) {
    const [n, v] = [x.slice(0, x.indexOf(':')), x.slice(x.indexOf(':') + 1)];
    if (n === 'side') { sideTab = v; return paintSide(); } if (n === 'language' || n === 'theme') { lib.preferences[n] = v; save(); applyTheme(); if (n === 'language') feeds.clear(); return render(); }
    here()[n] = v; render();
  },
  flip(k) { lib.preferences[k] = !lib.preferences[k]; save(); if (k === 'strict') feeds.clear(); render(); },
  drop(x) { const k = x.indexOf(':'), key = x.slice(0, k); lib[key] = lib[key].filter(c => c.id !== x.slice(k + 1)); feeds.clear(); save(); render(); },
  jump(x) { const k = x.lastIndexOf(':'), id = x.slice(0, k), t = +x.slice(k + 1); if (player.item?.id === id && here().v === 'watch' && player.started && !player.ended) player.cmd('seek', t); else player.play(items.get(id) || player.item, {at: t}); },
  dropNote(x) { const k = x.indexOf(':'), id = x.slice(0, k), old = structuredClone(lib.notebooks[id]); lib.removeNote(id, x.slice(k + 1)); save(); const p = () => here().v === 'watch' ? paintSide() : render(); p(); toast(L('Not silindi', 'Note deleted'), {run() { lib.notebooks[id] = old; save(); p(); }}); },
  exportNotes(id) { const n = lib.notebooks[id]; host.exportText(n.item.title.replace(/[\\/:*?"<>|]/g, ' ').slice(0, 80).trim() + '.md', Library.markdown(n), 'text/markdown'); },
  rateMenu: (x, el) => menu(el, [.5, .75, 1, 1.25, 1.5, 1.75, 2].map(r => ({label: rateName(r), on: lib.preferences.rate === r, run() { lib.preferences.rate = r; save(); player.cmd('rate', r); el.querySelector('span').textContent = rateName(r); }}))),
  again: () => { player.ended = false; player.started = false; player.play(player.item, {at: 0}); }, retryVideo: () => player.play(player.item, {at: player.time}), miniPlay: () => PHONE ? A.go('watch') : player.cmd('toggle'), closePlayer: () => player.close(),
  site(kind) { if (here().v === 'site') return; if (host.siteTab) return host.siteTab(kind, lang()); player.keep(); player.item = null; player.queue = null; go({v: 'site'}); host.site(kind); placeSite(); }, siteDone: () => history.back(), async signOut() { await host.signOut(); signedIn = false; render(); toast(L('Çıkış yapıldı', 'Signed out')); },
  external: u => host.external(u), clearSearches() { lib.searches = []; save(); render(); },
  export() { saveNow(); host.exportText(L('Kürsü yedeği.json', 'Kursu backup.json'), JSON.stringify(lib), 'application/json'); },
  async import() { const s = await host.importText(); if (s == null) return; const n = Library.parse(s); if (!n) return toast(L('Bu dosya bir Kürsü yedeği değil', 'This file is not a Kürsü backup')); const old = lib; lib = n; feeds.clear(); applyTheme(); save(); render(); toast(L('Kitaplık yedekten yüklendi', 'Library restored'), {run() { lib = old; feeds.clear(); applyTheme(); save(); render(); }}); },
  async guard() { await host.guard.set(!host.guard.on); render(); },
  hideHint() { host.cache.set('ipucu', 1); render(); },
};
document.addEventListener('click', e => { const b = e.target.closest('[data-act]'); if (b && !b.disabled) A[b.dataset.act]?.(b.dataset.x || '', b); });
document.addEventListener('contextmenu', e => { const c = e.target.closest('[data-item]'); if (c) { e.preventDefault(); if (!PHONE) itemMenu({x: e.clientX, y: e.clientY}, items.get(c.dataset.item)); else itemMenu(c, items.get(c.dataset.item)); } });
document.addEventListener('submit', e => { const f = e.target; if (f.classList.contains('search')) { e.preventDefault(); const q = f.q.value; f.q.blur(); search(q); } else if (f.classList.contains('write')) { e.preventDefault(); const t = f.note.value.trim(); if (!t) return; lib.addNote(player.item, player.moment ?? player.time, t); player.moment = null; f.note.value = ''; save(); paintSide(); $('.write textarea')?.focus(); } });
document.addEventListener('input', e => { if (e.target.name === 'note') { if (!e.target.value) player.moment = null; else player.moment ??= player.time; } });
document.addEventListener('error', e => { if (e.target.tagName === 'IMG') e.target.remove(); }, true);
const focusSearch = () => PHONE ? go({v: 'search'}) : $('#top .search input')?.select();
document.addEventListener('keydown', e => {
  const typing = /^(INPUT|TEXTAREA)$/.test(e.target.tagName), mod = e.ctrlKey || e.metaKey;
  if (e.key === 'Escape' && $('.menu')) return closeMenu();
  if ($('.menu') && /^Arrow(Up|Down)$/.test(e.key)) { const l = $$('.menu button'), k = l.indexOf(document.activeElement); e.preventDefault(); return l[(k + (e.key === 'ArrowDown' ? 1 : -1) + l.length) % l.length].focus(); }
  if (e.target.name === 'note' && e.key === 'Enter' && !e.shiftKey && !PHONE) { e.preventDefault(); return e.target.form.requestSubmit(); }
  if (mod && 'kf'.includes(e.key.toLowerCase())) { e.preventDefault(); return focusSearch(); } if (e.altKey && e.key === 'ArrowLeft') { e.preventDefault(); return history.back(); }
  if (typing || mod || e.altKey || here().v !== 'watch') return; key(e.key, e);
});
function key(k, e) {                                       // izleme ekranı kısayolları; oynatıcı odaktayken de gelir
  if (k === 'search') return focusSearch(); if (k === ' ' && e?.target.closest?.('button')) return;
  if (k === ' ' || k === 'k') { e?.preventDefault(); player.cmd('toggle'); } else if (k === 'ArrowLeft' || k === 'j') player.cmd('skip', -10); else if (k === 'ArrowRight' || k === 'l') player.cmd('skip', 10);
  else if (k.toLowerCase() === 'n') { e?.preventDefault(); sideTab = 'notes'; paintSide(); $('.write textarea')?.focus(); } else if (k === 'Escape') history.back();
}
addEventListener('resize', () => here().v === 'site' ? placeSite() : place());

async function start() {
  const boot = await host.start(); document.body.dataset.os = OS; document.body.dataset.form = PHONE ? 'phone' : 'desktop';
  lib = boot.library ? Library.parse(boot.library) || new Library({}, boot.lang) : new Library({}, boot.lang); if (host.version === undefined) host.version = boot.version;
  client = host.client ? await host.client() : new YouTube(host.request, host.cache);
  host.player.on(m => player.receive(m)); host.onKey?.(key); host.onSite?.(refreshAccount); if (host.account) signedIn = await host.account();
  if (!PHONE) $('#top .search').outerHTML = searchBox(); else $('#top .search').remove();
  applyTheme(); history.replaceState({at: 0}, ''); render(); document.body.classList.add('ready');
  if (!lib.preferences.welcomed) { lib.preferences.welcomed = true; save(); }
}
start();
