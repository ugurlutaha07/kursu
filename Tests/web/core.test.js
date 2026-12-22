// node --test Tests/web/core.test.js
const test = require('node:test'), ok = require('node:assert/strict'), {readFileSync} = require('node:fs'), path = require('node:path');
const C = require('../../web/core.js'), {Library} = C;
const rules = o => ({strict: false, allowed: new Set(o?.allowed), hidden: new Set(o?.hidden), trusted: new Set(o?.trusted), blocked: new Set(o?.blocked), ...(o?.strict ? {strict: true} : {})});
const j = (title, category, r, isCourse = false) => C.judge({id: 'aaaaaaaaaaa', title, channelID: 'UC1', isCourse}, category, rules(r))?.passes;
const a = {kind: 'video', id: 'aaaaaaaaaaa', title: 'A', channel: 'K', channelID: 'UC1', seconds: 100, views: 0, age: '', coverID: 'aaaaaaaaaaa', count: 0, isCourse: false};

test('süzgeç, Mac sürümüyle aynı kararları verir', () => {
  for (const t of ['TYT Matematik Konu Anlatımı', 'Python tutorial for beginners', 'Урок 5', '微积分教程']) ok.equal(j(t), true, t);
  ok.equal(j('Kara delikler'), undefined); ok.equal(j('Kara delikler', 'Education'), true);
  ok.equal(j('Piano lesson 1', 'Music'), true); ok.equal(j('Yeni şarkı', 'Music'), false); ok.equal(j('Ekmek nasıl yapılır', 'Howto & Style'), true);
  ok.equal(j('Study with me 2 hours', 'Education'), false); ok.equal(j('Ders çalışma müziği', 'Education'), false);
  ok.equal(j('Kara delikler', null), true); ok.equal(j('Tatil günlüğüm', null), false); ok.equal(j('Türev', undefined, {}, true), true);
  ok.equal(j('Fizik dersi', undefined, {strict: true}), undefined); ok.equal(j('Fizik dersi', 'Education', {strict: true}), true); ok.equal(j('Piano lesson', 'Music', {strict: true}), false);
  ok.equal(j('x', 'Music', {trusted: ['UC1']}), true); ok.equal(j('Fizik dersi', undefined, {blocked: ['UC1']}), false); ok.equal(j('Fizik dersi', undefined, {hidden: [a.id]}), false); ok.equal(j('x', 'Music', {allowed: [a.id]}), true);
  ok.equal(C.signals('Anderson show').strong, false); ok.equal(C.signals('Of course not').strong, false); ok.equal(C.signals('DERSİ').strong, true); ok.equal(C.signals('Somehow').weak, false);
});
test('sayfa okuyucu', () => {
  const video = {videoRenderer: {videoId: a.id, title: {runs: [{text: 'T'}]}, ownerText: {runs: [{text: 'K', navigationEndpoint: {browseEndpoint: {browseId: 'UCx'}}}]}, lengthText: {simpleText: '1:02:03'}, viewCountText: {simpleText: '1.634.640 görüntüleme'}}};
  const list = {lockupViewModel: {contentType: 'LOCKUP_CONTENT_TYPE_COURSE', contentId: 'PLaaaaaaaaaaaaaaaa', contentImage: {thumbnailBadgeViewModel: {text: '1.033 ders'}, u: 'https://i.ytimg.com/vi/bbbbbbbbbbb/hq.jpg'}, metadata: {lockupMetadataViewModel: {title: {content: 'Kurs'}, metadata: {contentMetadataViewModel: {metadataRows: [{metadataParts: [{text: {content: 'Hoca'}}]}]}}}}}};
  const r = C.parseItems([video, video, {reelShelfRenderer: {x: {videoRenderer: {videoId: 'ccccccccccc'}}}}, list, {continuationItemRenderer: {continuationCommand: {token: 'T'}}}]);
  ok.deepEqual(r.items.map(i => i.id), [a.id, 'PLaaaaaaaaaaaaaaaa']); ok.equal(r.token, 'T'); ok.equal(r.items[0].seconds, 3723); ok.equal(r.items[0].views, 1634640); ok.equal(r.items[0].channelID, 'UCx');
  ok.ok(r.items[1].isCourse); ok.equal(r.items[1].count, 1033); ok.equal(r.items[1].coverID, 'bbbbbbbbbbb'); ok.equal(r.items[1].channel, 'Hoca');
  ok.deepEqual(C.objectNamed('ytInitialData', 'window["ytInitialData"];var ytInitialData = {"a":"};\\"{"};x'), {a: '};"{'});
  for (const [s, n] of [['1,3 milyon görüntüleme', 13e5], ['245 B görüntüleme', 245e3], ['2.1M views', 21e5], ['1.2B views', 12e8], ['3 yıl önce', 0]]) ok.equal(C.views(s), n, s);
});
test('yapıştırılan bağlantı', () => {
  ok.equal(C.parseLink('https://youtu.be/aaaaaaaaaaa?t=3').id, a.id); ok.equal(C.parseLink('youtube.com/watch?v=aaaaaaaaaaa&list=PLaaaaaaaaaaaa').kind, 'video'); ok.equal(C.parseLink('https://m.youtube.com/playlist?list=PLaaaaaaaaaaaa').kind, 'list');
  for (const s of ['türev', 'https://ornek.com/watch?v=aaaaaaaaaaa', 'https://youtube.com.kotu.net/watch?v=aaaaaaaaaaa']) ok.equal(C.parseLink(s), null, s);
});
test('kitaplık: izleme, tekrar, not, yedek', () => {
  const l = new Library({}, 'tr'); l.record(a, 100, 1000); ok.equal(l.fraction(a.id), .1); ok.equal(l.inProgress().length, 1); l.record(a, 980, 1000); ok.equal(l.finished().length, 1); l.record(a, 10, 1000); ok.ok(l.progress[a.id].done); l.record(a, 5, 0); ok.equal(l.progress[a.id].time, 10);
  l.startReview(a); ok.equal(l.dueReviews().length, 0); l.reviews[a.id].due -= 86400; ok.equal(l.dueReviews().length, 1); l.reviewed(a.id); l.reviewed(a.id); l.reviewed(a.id); ok.deepEqual(l.reviews, {});
  l.addNote(a, 200, 'ikinci'); l.addNote(a, 90.7, 'ilk'); ok.deepEqual(l.notebooks[a.id].notes.map(n => n.text), ['ilk', 'ikinci']); ok.match(Library.markdown(l.notebooks[a.id]), /\[1:30\]\(https:\/\/www\.youtube\.com\/watch\?v=aaaaaaaaaaa&t=90s\)/);
  l.toggle('liked', a); l.addCollection('Sınav', [a]); l.addWatched(60); ok.equal(l.week(), 60); ok.equal(JSON.stringify(Library.parse(JSON.stringify(l))), JSON.stringify(l));
  for (const s of ['', '{}', '[]', 'null', '{"preferences":{}}', '{"preferences":{},"liked":5}']) ok.equal(Library.parse(s), null, s);
});
test('istek payı: saatte en çok 60, dinlenmede hiç; kanal bir kez sorulur', async () => {
  const mem = {}, store = {get: k => mem[k], set: (k, v) => { mem[k] = v; }}; let n = 0;
  const y = new C.YouTube(async () => (n++, {status: 200, url: '', text: '"category":"Science \\u0026 Technology"'}), store);
  ok.equal(await y.category('aaaaaaaaaaa', 'UC1'), 'Science & Technology'); ok.equal(await y.category('bbbbbbbbbbb', 'UC1'), 'Science & Technology'); ok.equal(n, 1);
  for (let k = 0; k < 80; k++) await y.category('v' + String(k).padStart(10, '0'), 'UC' + (k + 5)); ok.equal(n, 60); mem.istekler = []; y.rest(); ok.equal(await y.category('zzzzzzzzzzz', 'UCz'), null); ok.equal(n, 60); clearTimeout(y.timer);
  for (const [r, code] of [[{status: 429, url: ''}, 'verify'], [{status: 200, url: 'https://consent.youtube.com/m'}, 'consent'], [{status: 500, url: ''}, 'network'], [{status: 200, url: '', text: 'x'}, 'format']]) await ok.rejects(new C.YouTube(async () => r, store).search('x', 'all', 'tr'), {code});
});
test('konular ve simgeler tam', () => {
  require('../../web/icons.js'); ok.equal(C.topics.length, 18); for (const t of C.topics) for (const x of [t, ...t.subs]) ok.ok(x.icon.startsWith('t:') || ICONS[x.icon], x.icon);
  const app = readFileSync(path.join(__dirname, '../../web/app.js'), 'utf8'); for (const m of app.matchAll(/icon\('([a-z0-9-]+)'/g)) ok.ok(ICONS[m[1]], m[1]);
  const src = readFileSync(path.join(__dirname, '../../Sources/KursuCore/Topics.swift'), 'utf8'); ok.equal([...src.matchAll(/^\s+s\("/gm)].length, C.topics.flatMap(t => t.subs).length, 'scripts/ortak.py çalıştır');
});
