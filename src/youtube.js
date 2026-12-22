// YouTube sayfalarını okur. İstekler kullanıcının kendi bilgisayarından doğrudan YouTube'a gider; arada sunucu yok.
const HOME = 'https://www.youtube.com';
const VIDEO_ID = /^[\w-]{11}$/, LIST_ID = /^[\w-]{12,64}$/;

function jsonAfter(html, name) {
  const at = html.search(new RegExp(`${name}\\s*=\\s*\\{`));
  if (at < 0) return null;
  const from = html.indexOf('{', at);
  let depth = 0, quoted = false;
  for (let i = from; i < html.length; i++) {
    const c = html[i];
    if (quoted) { if (c === '\\') i++; else if (c === '"') quoted = false; continue; }
    if (c === '"') quoted = true;
    else if (c === '{') depth++;
    else if (c === '}' && !--depth) { try { return JSON.parse(html.slice(from, i + 1)); } catch { return null; } }
  }
  return null;
}
function walk(o, visit) {                                  // visit true dönerse o dalın içine girilmez
  if (!o || typeof o !== 'object') return;
  for (const k in o) if (!visit(k, o[k])) walk(o[k], visit);
}
function first(o, key) { let r; walk(o, (k, v) => { if (r !== undefined) return true; if (k === key) { r = v; return true; } }); return r; }
const text = x => !x ? '' : typeof x === 'string' ? x : x.simpleText ?? x.content ?? (x.runs || []).map(r => r.text).join('');
const seconds = s => /^\d+(:\d\d)+$/.test(s || '') ? s.split(':').reduce((a, b) => a * 60 + +b, 0) : 0;

function fromRenderer(v) {
  if (!VIDEO_ID.test(v.videoId || '') || v.upcomingEventData) return null;
  const owner = v.ownerText || v.longBylineText || v.shortBylineText;
  return {kind: 'video', id: v.videoId, title: text(v.title), channel: text(owner), channelId: owner?.runs?.[0]?.navigationEndpoint?.browseEndpoint?.browseId || '',
    seconds: seconds(text(v.lengthText)), meta: [text(v.viewCountText), text(v.publishedTimeText)].filter(Boolean), snippet: text(v.detailedMetadataSnippets?.[0]?.snippetText)};
}
function fromLockup(l) {
  const type = l.contentType || '', m = l.metadata?.lockupMetadataViewModel, title = text(m?.title);
  if (!m || !title) return null;
  const rows = m.metadata?.contentMetadataViewModel?.metadataRows || [], channelId = [first(l.metadata, 'browseId')].find(x => /^UC/.test(x || '')) || '';
  const badge = text(first(l.contentImage, 'thumbnailBadgeViewModel')?.text);
  if (/_(PLAYLIST|COURSE|PODCAST)$/.test(type)) {
    const cover = (JSON.stringify(l.contentImage || '').match(/\/vi\/([\w-]{11})\//) || [])[1] || '';
    if (!LIST_ID.test(l.contentId || '')) return null;
    return {kind: 'list', id: l.contentId, title, channel: text(rows[0]?.metadataParts?.[0]?.text), channelId, cover, count: parseInt((badge.match(/\d[\d.,]*/) || ['0'])[0].replace(/\D/g, '')) || 0, course: /_COURSE$/.test(type), meta: [], snippet: ''};
  }
  if (!/_VIDEO$/.test(type) || !VIDEO_ID.test(l.contentId || '')) return null;
  const parts = rows.map(r => (r.metadataParts || []).map(p => p.accessibilityLabel || text(p.text)).filter(Boolean)).filter(r => r.length);
  const byline = parts.length > 1 ? parts[0][0] : '';
  return {kind: 'video', id: l.contentId, title, channel: byline || (first(l.metadata, 'a11yLabel') || '').replace(/^[^:]*:\s*/, ''), channelId, seconds: seconds(badge), meta: parts.at(-1) || [], snippet: ''};
}
// Shorts, reklam kartı, kanal ve "bunlar da ilgini çekebilir" rafları bilerek alınmaz.
const SKIP = /^(adSlotRenderer|searchPyvRenderer|reelShelfRenderer|gridShelfViewModel|shortsLockupViewModel|horizontalCardListRenderer|shelfRenderer|topbar|desktopTopbarRenderer)$/;
function parseItems(data) {
  const items = [], seen = new Set(); let token = '';
  walk(data, (k, v) => {
    if (SKIP.test(k)) return true;
    const it = k === 'videoRenderer' || k === 'playlistVideoRenderer' ? fromRenderer(v) : k === 'lockupViewModel' ? fromLockup(v) : undefined;
    if (it !== undefined) { if (it && !seen.has(it.id)) { seen.add(it.id); items.push(it); } return true; }
    if (k === 'continuationItemRenderer') { token = first(v, 'token') || token; return true; }
  });
  return {items, token};
}

/** Arama kutusuna yapıştırılan bağlantıyı tanır. */
function parseLink(s) {
  let u; try { u = new URL(/^https?:/.test(s) ? s : 'https://' + s); } catch { return null; }
  const host = u.hostname.replace(/^(www|m|music)\./, '');
  if (!['youtube.com', 'youtu.be', 'youtube-nocookie.com'].includes(host)) return null;
  const list = u.searchParams.get('list'), id = host === 'youtu.be' ? u.pathname.slice(1) : u.searchParams.get('v') || (u.pathname.match(/^\/(?:embed|live|shorts)\/([\w-]{11})/) || [])[1];
  if (VIDEO_ID.test(id || '')) return {kind: 'video', id};
  return LIST_ID.test(list || '') ? {kind: 'list', id: list} : null;
}

class YouTube {
  /** @param fetch  YouTube oturumunun fetch'i  @param cache  {get(id), set(id, kategori)} */
  constructor({fetch, cache, lang = () => 'tr'}) { Object.assign(this, {fetch, cache, lang, pending: new Map()}); }
  async page(path, opt = {}) {
    const r = await this.fetch(HOME + path, {signal: AbortSignal.timeout(20000), ...opt, headers: {'Accept-Language': this.lang() === 'tr' ? 'tr-TR,tr;q=0.9,en;q=0.6' : 'en-US,en;q=0.9', ...opt.headers}});
    if (/^https:\/\/consent\./.test(r.url)) throw Object.assign(new Error('consent'), {code: 'consent'});
    if (r.status === 429 || /google\.com\/sorry/.test(r.url)) throw Object.assign(new Error('verify'), {code: 'verify'});
    if (!r.ok) throw Object.assign(new Error('HTTP ' + r.status), {code: 'http'});
    return r;
  }
  async read(path) {
    const html = await (await this.page(path)).text(), data = jsonAfter(html, 'ytInitialData');
    if (!data) throw Object.assign(new Error('format'), {code: 'format'});
    return {html, data, context: contextOf(html)};
  }
  async search(q) {
    const {data, context} = await this.read(`/results?search_query=${encodeURIComponent(q)}&hl=${this.lang()}`);
    return {...parseItems(data.contents), context};
  }
  async list(id) {
    const {data, context} = await this.read(`/playlist?list=${encodeURIComponent(id)}&hl=${this.lang()}`), p = parseItems(data.contents);
    return {title: data.metadata?.playlistMetadataRenderer?.title || '', items: p.items.filter(x => x.kind === 'video'), token: p.token, context};
  }
  async more(kind, token, context) {
    const r = await this.page(`/youtubei/v1/${kind === 'list' ? 'browse' : 'search'}?prettyPrint=false`, {method: 'POST', headers: {'Content-Type': 'application/json', Origin: HOME}, body: JSON.stringify({context, continuation: token})});
    return parseItems(await r.json());
  }
  /** Videonun kategorisi. Sayfanın tamamı beklenmez, bilgi görülünce indirme kesilir. */
  category(id) {
    const known = this.cache.get(id);
    if (known) return Promise.resolve(known);
    if (!this.pending.has(id)) this.pending.set(id, this.askCategory(id).catch(e => { if (e.code === 'verify' || e.code === 'consent') throw e; return null; }).finally(() => this.pending.delete(id)));
    return this.pending.get(id);
  }
  async askCategory(id) {
    const stop = new AbortController(), r = await this.page(`/watch?v=${id}&hl=en`, {signal: AbortSignal.any([stop.signal, AbortSignal.timeout(15000)])});
    const dec = new TextDecoder(); let tail = '';
    for await (const chunk of r.body) {
      tail += dec.decode(chunk, {stream: true});
      const m = /"category":"((?:[^"\\]|\\.)+)"/.exec(tail);
      if (m) { stop.abort(); const c = JSON.parse(`"${m[1]}"`); this.cache.set(id, c); return c; }
      tail = tail.slice(-200);
    }
    return null;
  }
  async video(id) {
    const p = jsonAfter(await (await this.page(`/watch?v=${id}&hl=${this.lang()}`)).text(), 'ytInitialPlayerResponse'), v = p?.videoDetails;
    if (!v) return null;
    const category = p.microformat?.playerMicroformatRenderer?.category;
    if (category) this.cache.set(id, category);
    return {kind: 'video', id, title: v.title, channel: v.author, channelId: v.channelId, seconds: +v.lengthSeconds || 0, meta: [], snippet: ''};
  }
}
function contextOf(html) { const at = html.indexOf('"INNERTUBE_CONTEXT":'); return at < 0 ? null : jsonAfter('x=' + html.slice(at + 20), 'x'); }

/** En çok n işi aynı anda yürütür. */
async function pool(list, n, work) { const q = [...list]; await Promise.all(Array.from({length: n}, async () => { while (q.length) await work(q.shift()); })); }
module.exports = {YouTube, parseItems, parseLink, jsonAfter, pool, VIDEO_ID, LIST_ID};
