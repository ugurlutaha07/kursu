// Windows, Linux, Android ve web sürümlerinin ortak çekirdeği: süzgeç, sayfa okuyucu, YouTube istemcisi, kitaplık.
// Mac uygulamasındaki KursuCore ile aynı kuralları uygular ve aynı kayıt biçimini kullanır.
(() => {
'use strict';
const inNode = typeof module === 'object';
const words = inNode ? require('./words.js') : globalThis.WORDS;
const topics = inNode ? require('./topics.js') : globalThis.TOPICS;

/* ---------- Eğitim süzgeci ---------- */
const CATEGORY = {'Education': 'open', 'Science & Technology': 'tech'};
for (const c of ['Howto & Style', 'People & Blogs', 'Nonprofits & Activism', 'News & Politics', 'Autos & Vehicles', 'Travel & Events', 'Pets & Animals', 'Sports']) CATEGORY[c] = 'mixed';
const norm = s => String(s || '').replace(/[İI]/g, 'i').toLowerCase().replace(/ı/g, 'i').replace(/[’‘]/g, "'").normalize('NFD').replace(/[\u0300-\u036f]/g, '').normalize('NFC');
const NO_SPACES = /[\u0e00-\u0eff\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]/;     // sözcük arası boşluk kullanmayan yazılar
function compile(list) {
  return new RegExp([...new Set(list)].map(w => {
    const open = w.endsWith('*'), body = norm(open ? w.slice(0, -1) : w).replace(/[.+?^${}()|[\]\\]/g, '\\$&');
    return NO_SPACES.test(body) ? body : `(?<![\\p{L}\\p{N}])${body}${open ? '' : '(?![\\p{L}\\p{N}])'}`;
  }).join('|'), 'u');
}
const RE = {strong: compile(words.strongWords), weak: compile(words.weakWords), hard: compile(words.hardNo), soft: compile(words.softNo)};
function signals(title) {
  const t = norm(title).replace(/\bof course\b/g, ' ');
  return {strong: RE.strong.test(t), weak: RE.weak.test(t), hard: RE.hard.test(t), soft: RE.soft.test(t)};
}
/** @param category undefined: henüz sorulmadı, null: öğrenilemedi. Kategori gerekiyorsa null döner. */
function judge(item, category, rules) {
  const v = (passes, reason) => ({passes, reason});
  if (rules.allowed.has(item.id)) return v(true, 'allowed');
  if (rules.hidden.has(item.id)) return v(false, 'hidden');
  if (item.channelID && rules.blocked.has(item.channelID)) return v(false, 'blocked');
  if (item.channelID && rules.trusted.has(item.channelID)) return v(true, 'trusted');
  const s = signals(item.title);
  if (s.hard) return v(false, 'title');
  if (item.isCourse) return v(true, 'course');
  const clear = s.strong && !s.soft;
  if (category === undefined) return clear && !rules.strict ? v(true, 'title') : null;
  if (category === null) return clear || (s.weak && !s.soft && !rules.strict) ? v(true, 'title') : v(false, 'unknown');
  const kind = CATEGORY[category] || 'closed';
  if (kind === 'open') return v(true, 'category');
  if (s.soft) return v(false, 'title');
  if (rules.strict) return v(kind === 'tech' && (s.strong || s.weak), 'category');
  return v(kind === 'tech' || s.strong || (kind === 'mixed' && s.weak), 'category');
}

/* ---------- YouTube sayfalarının içindeki JSON ---------- */
const VIDEO_ID = /^[\w-]{11}$/, LIST_ID = /^[\w-]{12,64}$/;
function objectNamed(name, html) {
  let from = 0;
  for (;;) {
    const at = html.indexOf(name, from); if (at < 0) return null;
    let i = at + name.length; while (' ":=]'.includes(html[i])) i++;
    if (html[i] === '{') {
      let depth = 0, quoted = false;
      for (let k = i; k < html.length; k++) {
        const c = html[k];
        if (quoted) { if (c === '\\') k++; else if (c === '"') quoted = false; }
        else if (c === '"') quoted = true; else if (c === '{') depth++;
        else if (c === '}' && !--depth) { try { return JSON.parse(html.slice(i, k + 1)); } catch { break; } }
      }
    }
    from = at + name.length;
  }
}
const text = v => !v ? '' : typeof v === 'string' ? v : v.simpleText ?? v.content ?? (v.runs || []).map(r => r.text).join('');
function all(key, o, out = []) { if (o && typeof o === 'object') for (const k in o) { if (k === key) out.push(o[k]); else all(key, o[k], out); } return out; }
const first = (key, o) => all(key, o)[0];
const seconds = s => /^\d+(:\d\d)+$/.test(s || '') ? s.split(':').reduce((a, b) => a * 60 + +b, 0) : 0;
const channelOf = o => all('browseId', o).find(x => /^UC/.test(x)) || '';
/** "1.634.640 görüntüleme", "1,3 milyon görüntüleme", "245 B görüntüleme", "2.1M views" */
function views(s) {
  const l = String(s || '').toLowerCase(); if (!/görüntüleme|view/.test(l)) return 0;
  const m = l.match(/\d[\d.,]*/); if (!m) return 0;
  const unit = l.slice(m.index + m[0].length).trim();
  const scale = /^(milyar|mr|billion)/.test(unit) || (/^b/.test(unit) && l.includes('view')) ? 1e9 : /^(milyon|mn|million|m)/.test(unit) ? 1e6 : /^(bin|b|thousand|k)/.test(unit) ? 1e3 : 1;
  return scale === 1 ? +m[0].replace(/\D/g, '') : Math.round((parseFloat(m[0].replace(',', '.')) || 0) * scale);
}
const makeItem = o => ({kind: 'video', id: '', title: '', channel: '', channelID: '', seconds: 0, views: 0, age: '', coverID: o.id, count: 0, isCourse: false, ...o});
function fromRenderer(v) {
  if (!VIDEO_ID.test(v.videoId || '') || v.upcomingEventData) return null;
  const owner = v.ownerText || v.longBylineText || v.shortBylineText;
  return makeItem({id: v.videoId, title: text(v.title), channel: text(owner), channelID: channelOf(owner), seconds: seconds(text(v.lengthText)), views: views(text(v.viewCountText)), age: text(v.publishedTimeText)});
}
function fromLockup(l) {
  const type = l.contentType || '', id = l.contentId || '', meta = l.metadata?.lockupMetadataViewModel, title = text(meta?.title);
  if (!title) return null;
  const rows = (meta.metadata?.contentMetadataViewModel?.metadataRows || []).map(r => (r.metadataParts || []).map(p => p.accessibilityLabel || text(p.text)).filter(Boolean)).filter(r => r.length);
  const badges = all('thumbnailBadgeViewModel', l.contentImage).map(b => text(b.text));
  if (/_(PLAYLIST|COURSE|PODCAST)$/.test(type)) {
    if (!LIST_ID.test(id)) return null;
    const cover = (JSON.stringify(l.contentImage || '').match(/\/vi\/([\w-]{11})\//) || [])[1] || '';
    return makeItem({kind: 'list', id, title, channel: rows[0]?.[0] || '', channelID: channelOf(meta), coverID: cover, count: badges.map(b => +b.replace(/\D/g, '')).find(Boolean) || 0, isCourse: /_COURSE$/.test(type)});
  }
  if (!/_VIDEO$/.test(type) || !VIDEO_ID.test(id)) return null;
  const label = first('a11yLabel', meta) || '', info = rows.at(-1) || [], seen = info.find(x => views(x) > 0);
  return makeItem({id, title, channel: rows.length > 1 ? rows[0][0] : label.includes(': ') ? label.split(': ').slice(1).join(': ') : '', channelID: channelOf(meta), seconds: badges.map(seconds).find(Boolean) || 0, views: views(seen), age: info.filter(x => x !== seen).at(-1) || ''});
}
// Shorts, reklam kartı, kanal kartı ve "bunlar da ilgini çekebilir" rafları bilerek alınmaz.
const SKIP = new Set(['adSlotRenderer', 'searchPyvRenderer', 'reelShelfRenderer', 'gridShelfViewModel', 'shortsLockupViewModel', 'horizontalCardListRenderer', 'shelfRenderer', 'topbar', 'desktopTopbarRenderer']);
function parseItems(root) {
  const items = [], seen = new Set(); let token = '';
  const add = i => { if (i && !seen.has(i.id)) { seen.add(i.id); items.push(i); } };
  (function walk(o) {
    if (!o || typeof o !== 'object') return;
    for (const k in o) {
      if (SKIP.has(k)) continue;
      if (k === 'videoRenderer' || k === 'playlistVideoRenderer' || k === 'gridVideoRenderer') add(fromRenderer(o[k]));
      else if (k === 'lockupViewModel') add(fromLockup(o[k]));
      else if (k === 'continuationItemRenderer') token = first('continuationCommand', o[k])?.token || token;
      else walk(o[k]);
    }
  })(root);
  return {items, token};
}
/** Arama kutusuna yapıştırılan bağlantıyı tanır. */
function parseLink(s) {
  s = String(s).trim(); if (/\s/.test(s)) return null;
  let u; try { u = new URL(/^https?:/.test(s) ? s : 'https://' + s); } catch { return null; }
  const host = u.hostname.replace(/^(www|m|music)\./, '');
  if (!['youtube.com', 'youtu.be', 'youtube-nocookie.com'].includes(host)) return null;
  const id = host === 'youtu.be' ? u.pathname.slice(1) : u.searchParams.get('v') || (u.pathname.match(/^\/(?:embed|live|shorts)\/([\w-]{11})/) || [])[1], list = u.searchParams.get('list');
  return VIDEO_ID.test(id || '') ? {kind: 'video', id} : LIST_ID.test(list || '') ? {kind: 'list', id: list} : null;
}

/* ---------- Bir konunun "en çok izlenen" listesi ---------- */
const filler = new Set(words.filler);
const keywords = q => norm(q).split(' ').filter(w => w && !filler.has(w));
function popular(related, extra, query) {
  const ws = keywords(query), has = (t, w) => t.includes(w.length > 5 ? w.slice(0, -1) : w), seen = new Set();
  const more = extra.filter(i => { const t = norm(i.title); return ws.length && ws.every(w => has(t, w)); });
  const hits = related.filter(i => { const t = norm(i.title + ' ' + i.channel); return ws.some(w => has(t, w)); });
  return [...(hits.length >= 8 ? hits : related), ...more].filter(i => i.kind === 'video' && (!i.seconds || i.seconds >= 180) && !seen.has(i.id) && seen.add(i.id)).sort((a, b) => b.views - a.views);
}

/* ---------- YouTube istemcisi ---------- */
const SCOPE = {all: '', videos: 'EgIQAQ==', lists: 'EgIQAw==', popular: 'CAMSBBABGAI=', year: 'EgQIBRAB'};
const fault = code => Object.assign(new Error(code), {code});
class YouTube {
  /** @param request (yol, {method, body, lang, until}) => {status, url, text}. Ağ işini platform yapar.
   *  @param store {get(anahtar), set(anahtar, değer)} kategori ve istek sayacı için */
  constructor(request, store) { this.ask = request; this.store = store; this.categories = store.get('kategoriler') || {}; this.pending = new Map(); this.restUntil = 0; }
  async page(path, opt = {}) {
    let r; try { r = await this.ask(path, opt); } catch { throw fault('network'); }
    if (/^https:\/\/consent\./.test(r.url)) throw fault('consent');
    if (r.status === 429 || /google\.[a-z.]+\/sorry/.test(r.url)) throw fault('verify');
    if (r.status !== 200) throw fault('network');
    return r.text;
  }
  async read(path, lang, endpoint) {
    const html = await this.page(path, {lang}), data = objectNamed('ytInitialData', html); if (!data) throw fault('format');
    const p = parseItems(data.contents), m = data.metadata?.playlistMetadataRenderer || data.metadata?.channelMetadataRenderer;
    const context = p.token && objectNamed('INNERTUBE_CONTEXT', html);
    return {title: m?.title || '', items: p.items, next: context ? {endpoint, token: p.token, context} : null};
  }
  search(q, scope, lang) { return this.read(`/results?search_query=${encodeURIComponent(q)}&hl=${lang}${SCOPE[scope] ? '&sp=' + encodeURIComponent(SCOPE[scope]) : ''}`, lang, 'search'); }
  async playlist(id, lang) { const p = await this.read(`/playlist?list=${encodeURIComponent(id)}&hl=${lang}`, lang, 'browse'); p.items = p.items.filter(i => i.kind === 'video'); return p; }
  async channel(c, lang) {
    const p = await this.read(`/channel/${encodeURIComponent(c.id)}/videos?hl=${lang}`, lang, 'browse'); p.title ||= c.name;
    for (const i of p.items) { i.channel = p.title; i.channelID = c.id; } return p;
  }
  async more(n) {
    const o = JSON.parse(await this.page(`/youtubei/v1/${n.endpoint}?prettyPrint=false`, {method: 'POST', body: JSON.stringify({context: n.context, continuation: n.token})})), p = parseItems(o);
    return {title: '', items: p.items, next: p.token ? {...n, token: p.token} : null};
  }
  async video(id, lang) {
    const p = objectNamed('ytInitialPlayerResponse', await this.page(`/watch?v=${id}&hl=${lang}`, {lang})), v = p?.videoDetails; if (!v) throw fault('format');
    const category = first('category', p.microformat) || null; if (category) this.remember(id, category);
    return {category, item: makeItem({id, title: v.title, channel: v.author, channelID: v.channelId, seconds: +v.lengthSeconds || 0, views: +v.viewCount || 0})};
  }
  remember(key, name) {
    this.categories[key] = name; const ks = Object.keys(this.categories); if (ks.length > 6000) for (const k of ks.slice(0, 1500)) delete this.categories[k];
    clearTimeout(this.timer); this.timer = setTimeout(() => this.store.set('kategoriler', this.categories), 1500);
  }
  /** YouTube, kısa sürede çok izleme sayfası isteyen oturumda oynatmayı durdurur. Bu yüzden saatte en çok 60 soru sorulur. */
  take(now = Date.now()) {
    const used = (this.store.get('istekler') || []).filter(t => now - t < 36e5 && t <= now); if (now < this.restUntil || used.length >= 60) return false;
    this.store.set('istekler', [...used, now]); return true;
  }
  rest() { this.restUntil = Date.now() + 36e5; }
  /** Aynı kanalın videoları genelde aynı kategoridedir; kanal başına bir kez sorulur. */
  category(id, channelID) {
    const shared = channelID ? 'kanal:' + channelID : '', known = this.categories[id] || this.categories[shared]; if (known) return Promise.resolve(known);
    if (!id || !this.take()) return Promise.resolve(null);
    return this.page(`/watch?v=${id}&hl=en`, {lang: 'en', until: '"category":"'}).then(t => {
      const m = /"category":"((?:[^"\\]|\\.)+)"/.exec(t); if (!m) return null; const c = JSON.parse(`"${m[1]}"`);
      this.remember(id, c); if (shared) this.remember(shared, c); return c;
    }, e => { if (e.code === 'network') return null; throw e; });
  }
}

/* ---------- Kitaplık: Mac uygulamasıyla aynı biçim, yedekler karşılıklı açılır ---------- */
const EPOCH = 978307200;                                    // Swift tarihleri 1 Ocak 2001'den saniye olarak yazar
const REVIEW_DAYS = [1, 7, 30];
const today = (d = new Date()) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
const uuid = () => crypto.randomUUID().toUpperCase();
class Library {
  constructor(data, lang) {
    Object.assign(this, {preferences: {}, liked: [], later: [], lists: [], collections: [], progress: {}, notebooks: {}, topics: [], channels: [], allowed: [], hidden: [], trusted: [], blocked: [], reviews: {}, watched: {}, searches: []}, data);
    this.preferences = {language: lang || 'tr', theme: 'system', strict: false, covers: true, rate: 1, ...this.preferences}; this.searches ||= [];
  }
  static now() { return Date.now() / 1000 - EPOCH; }
  static date(t) { return new Date((t + EPOCH) * 1000); }
  /** Yedek dosyasını doğrular; uymuyorsa null. */
  static parse(s) {
    let o; try { o = JSON.parse(s); } catch { return null; }
    if (!o || typeof o !== 'object' || !o.preferences) return null;
    const lists = ['liked', 'later', 'lists', 'collections', 'topics', 'channels', 'allowed', 'hidden', 'trusted', 'blocked'], maps = ['progress', 'notebooks', 'reviews', 'watched'];
    if (lists.some(k => !Array.isArray(o[k])) || maps.some(k => !o[k] || typeof o[k] !== 'object' || Array.isArray(o[k]))) return null;
    return new Library(o);
  }
  rules() { const s = l => new Set(l); return {strict: this.preferences.strict, allowed: s(this.allowed), hidden: s(this.hidden.map(i => i.id)), trusted: s(this.trusted.map(c => c.id)), blocked: s(this.blocked.map(c => c.id))}; }
  addSearch(q) { this.searches = [q, ...this.searches.filter(x => x !== q)].slice(0, 12); }
  /** Sonuna 30 saniye (kısa videolarda yüzde 5) kalan video bitmiş sayılır. */
  record(item, time, duration, ended) {
    if (!(duration > 0)) return;
    const done = !!ended || duration - time < Math.min(30, duration * .05) || !!this.progress[item.id]?.done;
    this.progress[item.id] = {item: {...item, seconds: Math.floor(duration)}, time, duration, at: Library.now(), done};
  }
  sorted(f) { return Object.values(this.progress).filter(f).sort((a, b) => b.at - a.at); }
  inProgress() { return this.sorted(p => !p.done && p.time > 20); }
  finished() { return this.sorted(p => p.done); }
  fraction(id) { const p = this.progress[id]; return !p ? 0 : p.done ? 1 : p.duration > 0 ? p.time / p.duration : 0; }
  addWatched(s) { const d = today(); this.watched[d] = (this.watched[d] || 0) + s; }
  week() { let n = 0; for (let k = 0; k < 7; k++) { const d = new Date(); d.setDate(d.getDate() - k); n += this.watched[today(d)] || 0; } return n; }
  startReview(item) { this.reviews[item.id] = {item, step: 0, due: Library.now() + REVIEW_DAYS[0] * 86400}; }
  reviewed(id) { const r = this.reviews[id]; if (!r) return; if (++r.step >= REVIEW_DAYS.length) delete this.reviews[id]; else r.due = Library.now() + REVIEW_DAYS[r.step] * 86400; }
  dueReviews() { const d = today(); return Object.values(this.reviews).filter(r => today(Library.date(r.due)) <= d).sort((a, b) => a.due - b.due); }
  toggle(key, item) { const k = this[key].findIndex(x => x.id === item.id); if (k >= 0) { this[key].splice(k, 1); return false; } this[key].unshift(item); return true; }
  has(key, id) { return this[key].some(x => x.id === id); }
  addNote(item, time, text) { const n = this.notebooks[item.id] ||= {item, notes: []}; n.notes.push({id: uuid(), time: Math.floor(time), text, at: Library.now()}); n.notes.sort((a, b) => a.time - b.time); }
  removeNote(item, id) { const n = this.notebooks[item]; if (!n) return; n.notes = n.notes.filter(x => x.id !== id); if (!n.notes.length) delete this.notebooks[item]; }
  addCollection(name, items = []) { const c = {id: uuid(), name, icon: 'folder', items}; this.collections.push(c); return c; }
  static markdown(n) { return `# ${n.item.title}\n\n${n.item.channel} · ${urlOf(n.item)}\n\n` + n.notes.map(x => `- **[${clock(x.time)}](${urlOf(n.item)}&t=${x.time}s)** ${x.text.replace(/\n/g, '\n  ')}\n`).join(''); }
}
const urlOf = i => i.kind === 'list' ? `https://www.youtube.com/playlist?list=${i.id}` : `https://www.youtube.com/watch?v=${i.id}`;
const clock = s => { s = Math.max(0, Math.floor(s)); const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, p = n => String(n).padStart(2, '0'); return h ? `${h}:${p(m)}:${p(s % 60)}` : `${m}:${p(s % 60)}`; };
const findSub = id => { for (const t of topics) { const s = t.subs.find(x => x.id === id); if (s) return {topic: t, sub: s}; } return null; };

const core = {judge, signals, norm, parseItems, parseLink, objectNamed, views, seconds, popular, YouTube, Library, urlOf, clock, findSub, topics, VIDEO_ID, LIST_ID, uuid};
if (inNode) module.exports = core; else globalThis.CORE = core;
})();
