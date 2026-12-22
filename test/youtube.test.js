const test = require('node:test'), assert = require('node:assert/strict'), {YouTube, parseItems, parseLink, jsonAfter, pool} = require('../src/youtube.js');
const renderer = (id, title) => ({videoRenderer: {videoId: id, title: {runs: [{text: title}]}, ownerText: {runs: [{text: 'Kanal', navigationEndpoint: {browseEndpoint: {browseId: 'UCx'}}}]}, lengthText: {simpleText: '1:02:03'}, viewCountText: {simpleText: '5 görüntüleme'}}});
const lockup = (type, id, title) => ({lockupViewModel: {contentType: 'LOCKUP_CONTENT_TYPE_' + type, contentId: id, contentImage: {u: 'https://i.ytimg.com/vi/bbbbbbbbbbb/a.jpg', o: [{thumbnailBadgeViewModel: {text: type === 'VIDEO' ? '27:51' : '1.033 video'}}]}, metadata: {lockupMetadataViewModel: {title: {content: title}, metadata: {contentMetadataViewModel: {metadataRows: [{metadataParts: [{text: {content: 'Hoca'}}]}]}}}}}});
const data = {a: [renderer('aaaaaaaaaaa', 'Ders 1'), {adSlotRenderer: renderer('ccccccccccc', 'Reklam')}, {gridShelfViewModel: [renderer('ddddddddddd', 'Short')]}, lockup('COURSE', 'PLaaaaaaaaaaaaaaaa', 'Türev'), lockup('VIDEO', 'eeeeeeeeeee', 'Ders 2'), renderer('aaaaaaaaaaa', 'Ders 1'), {continuationItemRenderer: {x: {token: 'T'}}}]};
const body = s => ({ok: true, status: 200, url: 'https://www.youtube.com/', text: async () => s, body: (async function * () { const b = new TextEncoder().encode(s); for (let i = 0; i < b.length; i += 7) yield b.slice(i, i + 7); })()});
const cache = () => { const m = new Map(); return {get: k => m.get(k), set: (k, x) => m.set(k, x)}; };

test('sonuçlar okunur; reklam, Shorts ve yinelenenler alınmaz', () => {
  const {items, token} = parseItems(data);
  assert.deepEqual(items.map(x => x.id), ['aaaaaaaaaaa', 'PLaaaaaaaaaaaaaaaa', 'eeeeeeeeeee']);
  assert.equal(items[0].seconds, 3723); assert.equal(items[0].channelId, 'UCx');
  assert.equal(items[1].course, true); assert.equal(items[1].count, 1033); assert.equal(items[1].cover, 'bbbbbbbbbbb'); assert.equal(items[2].seconds, 1671); assert.equal(token, 'T');
});
test('sayfa içindeki JSON, metindeki ayraçlara takılmaz', () => assert.deepEqual(jsonAfter('<script>var ytInitialData = {"a":"};</script>\\"{"};</script>', 'ytInitialData'), {a: '};</script>"{'}));
test('bağlantılar', () => {
  assert.deepEqual(parseLink('https://youtu.be/aaaaaaaaaaa?t=3'), {kind: 'video', id: 'aaaaaaaaaaa'});
  assert.deepEqual(parseLink('youtube.com/watch?v=aaaaaaaaaaa&list=PLaaaaaaaaaaaa'), {kind: 'video', id: 'aaaaaaaaaaa'});
  assert.deepEqual(parseLink('https://www.youtube.com/playlist?list=PLaaaaaaaaaaaa'), {kind: 'list', id: 'PLaaaaaaaaaaaa'});
  for (const s of ['türev', 'https://ornek.com/watch?v=aaaaaaaaaaa', 'https://youtube.com.kotu.net/watch?v=aaaaaaaaaaa']) assert.equal(parseLink(s), null, s);
});
test('kategori parça parça gelse de okunur ve bir kez sorulur', async () => {
  let n = 0; const y = new YouTube({cache: cache(), fetch: async () => (n++, body('x'.repeat(500) + '"category":"Science \\u0026 Technology","x":1'))});
  assert.deepEqual(await Promise.all([y.category('aaaaaaaaaaa'), y.category('aaaaaaaaaaa')]), ['Science & Technology', 'Science & Technology']);
  await y.category('aaaaaaaaaaa'); assert.equal(n, 1);
});
test('arama', async () => { const y = new YouTube({cache: cache(), fetch: async () => body(`ytcfg.set({"INNERTUBE_CONTEXT":{"client":{"hl":"tr"}},"b":1});var ytInitialData = ${JSON.stringify({contents: data})};`)}); const r = await y.search('c#'); assert.equal(r.items.length, 3); assert.deepEqual(r.context, {client: {hl: 'tr'}}); });
test('onay ve doğrulama sayfaları ayrı bildirilir', async () => {
  const y = u => new YouTube({cache: cache(), fetch: async () => ({...body(''), ...u})});
  await assert.rejects(y({url: 'https://consent.youtube.com/m'}).search('a'), {code: 'consent'}); await assert.rejects(y({status: 429, ok: false}).category('aaaaaaaaaaa'), {code: 'verify'});
  assert.equal(await y({status: 500, ok: false}).category('aaaaaaaaaaa'), null);
});
test('eşzamanlılık sınırı', async () => { let now = 0, max = 0; await pool([1, 2, 3, 4, 5, 6], 2, async () => { max = Math.max(max, ++now); await new Promise(r => setTimeout(r, 2)); now--; }); assert.equal(max, 2); });
