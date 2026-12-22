const test = require('node:test'), assert = require('node:assert/strict'), {judge, signals} = require('../src/filter.js');
const v = (title, x = {}) => ({id: 'aaaaaaaaaaa', channelId: 'UC1', title, ...x});
const ok = (title, cat, rules) => judge(v(title), cat, rules)?.ok;

test('açık ders başlığı kategori sormadan geçer', () => {
  for (const t of ['C# Dersleri - 1 Saatte C# Öğren', 'TÜREV KONU ANLATIMI', 'AYT Matematik İntegral', 'Python Tutorial for Beginners', 'Curso de guitarra', 'Уроки русского языка', 'Python入門講座', '파이썬 강의', 'شرح الرياضيات', 'Vorlesung Analysis 1'])
    assert.equal(ok(t), true, t);
});
test('belirsiz başlıkta kategori istenir', () => { for (const t of ['But what is a neural network?', 'Kara delikler', '微分積分']) assert.equal(judge(v(t)), null, t); });
test('Eğitim kategorisi her dilde geçer', () => { for (const t of ['Kara delikler', '微分積分', 'Der Dreißigjährige Krieg']) assert.equal(ok(t, 'Education'), true, t); });
test('eğlence, müzik ve oyun elenir', () => {
  for (const [t, c] of [['Never Gonna Give You Up', 'Music'], ['Survivor son bölüm', 'Entertainment'], ['How to win every fight', 'Gaming'], ['Maç özeti', 'Sports']]) assert.equal(ok(t, c), false, t);
});
test('ders gibi görünen ama öğretmeyen içerik elenir', () => {
  for (const t of ['Ders Çalışma Müziği 3 saat', 'lofi beats to study', 'Study with me 4 hours', 'Benimle ders çalış']) assert.equal(ok(t, 'Education'), false, t);
  assert.equal(ok('Komik matematik dersi', 'Comedy'), false);
  assert.equal(ok('Telefon kutu açılımı', 'Science & Technology'), false);
});
test('gerçek dersi olan kapalı kategoriler geçer', () => { assert.equal(ok('Piano lesson 1', 'Music'), true); assert.equal(ok('Chess tutorial: openings', 'Gaming'), true); });
test('karışık kategoride öğretme belirtisi aranır', () => { assert.equal(ok('Ekmek nasıl yapılır', 'Howto & Style'), true); assert.equal(ok('Günlük makyajım', 'Howto & Style'), false); });
test('kategori öğrenilemezse yalnızca açık başlık geçer', () => { assert.equal(ok('Kara delikler', null), false); assert.equal(ok('Fizik dersi', null), true); });
test('sıkı mod', () => { const r = {strict: true}; assert.equal(judge(v('Fizik dersi'), undefined, r), null); assert.equal(ok('Fizik dersi', 'Education', r), true); assert.equal(ok('Piano lesson', 'Music', r), false); });
test('kullanıcının seçimi her şeyin önünde', () => {
  assert.equal(ok('x', 'Music', {allowed: ['aaaaaaaaaaa']}), true); assert.equal(ok('x', 'Music', {trusted: ['UC1']}), true); assert.equal(ok('Fizik dersi', 'Education', {blocked: ['UC1']}), false);
});
test('kurs etiketi yeterli', () => assert.equal(judge(v('Türev', {course: true})).ok, true));
test('sözcük içindeki rastlantı sayılmaz', () => { assert.equal(signals('Anderson show').strong, false); assert.equal(signals('Of course not').strong, false); assert.equal(signals('DERSİ').strong, true); assert.equal(signals('Somehow').weak, false); });
