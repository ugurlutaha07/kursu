// Eğitim filtresi. Ağ erişimi yok; yalnızca başlık, tür ve YouTube'un verdiği kategoriye bakar.
// Karar sırası: kullanıcının kendi seçimi > YouTube'un kurs etiketi > kategori + başlık.

// Sondaki * "bu harflerle başlayan sözcük" demektir.
const STRONG = [
  'ders', 'dersi', 'dersleri', 'dersler', 'konu anlatimi*', 'konu ozeti', 'soru cozum*', 'kurs', 'kursu', 'kurslari', 'tyt', 'ayt', 'yks', 'lgs', 'kpss', 'ales', 'yds', 'yokdil', 'egitim seti', 'egitimi',
  'lesson*', 'tutorial*', 'course*', 'lecture*', 'bootcamp', 'masterclass', 'full course', 'exam prep', 'gcse', 'ielts', 'toefl', 'mcat', 'ap calculus', 'problem set', 'study guide',
  'unterricht', 'vorlesung*', 'lernvideo', 'nachhilfe', 'kurs*', 'cours', 'tuto', 'tutoriel*', 'lecon*', 'curso*', 'clase*', 'leccion*', 'tutoriales', 'aula*', 'videoaula*', 'licao', 'lezione', 'lezioni', 'corso', 'lekcja', 'lekcje', 'pelajaran', 'belajar', 'bai giang', 'bai hoc',
  'урок*', 'лекци*', 'курс', 'курсы', 'обучение', 'درس', 'دروس', 'شرح', 'دورة', 'محاضرة', 'पाठ', 'कोर्स', 'ट्यूटोरियल', '講座', '授業', '講義', '入門', '解説', '강의', '강좌', '수업', '教程', '课程', '課程', '讲解', '教學', '教学', 'บทเรียน',
];
const WEAK = [
  'nasil', 'nedir', 'neden', 'niye', 'nicin', 'ogren*', 'egitim*', 'rehber*', 'anlatim*', 'matemati*', 'fizik*', 'kimya*', 'biyoloji*', 'tarih', 'tarihi', 'cografya', 'edebiyat*', 'geometri*', 'ingilizce*', 'programlama*', 'yazilim*', 'belgesel*', 'deney*', 'kara deli*', 'karadeli*', 'uzay*', 'evren*', 'gezegen*', 'astronom*', 'atom*', 'felsefe*', 'psikoloji*', 'ekonomi*',
  'how', 'why', 'what is', 'what are', 'learn*', 'explain*', 'guide', 'basics', 'beginner*', 'introduction', 'intro to', 'math*', 'physics', 'chemistry', 'biology', 'history of', 'algebra', 'calculus', 'geometry', 'grammar', 'programming', 'coding', 'documentary', 'science', 'theory', 'fundamentals', 'step by step',
  'wie', 'warum', 'erklart', 'lernen', 'grundlagen', 'comment', 'pourquoi', 'apprendre', 'expliqu*', 'como', 'por que', 'aprend*', 'explica*', 'imparare', 'spiegaz*', 'jak', 'cara', 'как', 'почему', 'что такое', 'كيف', 'تعلم', 'कैसे', 'सीखें', '使い方', '勉強', '学ぶ', '방법', '배우기', '数学', '數學', '物理', '化学', '微积分', '微積分', '如何', '学习', '學習', '怎么',
];
// Ders gibi görünse de öğretmeyen türler: Eğitim kategorisinde bile elenir.
const HARD_NO = [
  'ders calisma muzi*', 'calisma muzi*', 'odaklanma muzi*', 'study music', 'focus music', 'music for study*', 'music to study*', 'lofi', 'lo-fi', 'lo fi', 'asmr', 'white noise', 'benimle ders calis*', 'benimle calis*', 'study with me', 'prank*', 'gameplay', "let's play", 'montage', 'official video', 'official music video', 'official audio', 'lyrics', 'sarki sozleri', 'karaoke',
];
const SOFT_NO = [
  'saka', 'sakasi', 'sakalar*', 'komik*', 'eglenceli anlar', 'caps', 'tepki', 'tepkisi', 'tepki videosu', 'vlog*', 'skec*', 'parodi*', 'fragman*', 'dizi', 'bolum fragmani', 'kutu acilimi', 'cekilis*', 'magazin', 'mac ozeti', 'ders verdi', 'hayat dersi',
  'funny', 'meme*', 'reaction', 'reacts', 'reacting', 'unboxing', 'giveaway', 'trailer', 'parody', 'comedy', 'highlights', 'drama', 'gossip', 'haul', 'remix', 'mukbang', 'vine*', 'fails', 'tier list', 'speedrun', 'leaked', 'rumor*', 'taught a lesson',
  'lustig*', 'drole*', 'gracios*', 'engracad*', 'divertente', 'приколы', 'реакция', 'трейлер', 'مضحك', '搞笑', '웃긴', '実況', '切り抜き',
];

const CATEGORY = {
  'Education': 'open', 'Science & Technology': 'tech',
  'Howto & Style': 'mixed', 'People & Blogs': 'mixed', 'Nonprofits & Activism': 'mixed', 'News & Politics': 'mixed', 'Autos & Vehicles': 'mixed', 'Travel & Events': 'mixed', 'Pets & Animals': 'mixed',
};                                                         // listede olmayanlar (Müzik, Oyun, Eğlence...) kapalı sayılır

const norm = s => String(s || '').replace(/[İI]/g, 'i').toLowerCase().replace(/ı/g, 'i').replace(/[’‘]/g, "'").normalize('NFD').replace(/[\u0300-\u036f]/g, '').normalize('NFC');
const NO_SPACES = /[\u0e00-\u0eff\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]/;   // sözcük arası boşluk kullanmayan ya da ek alan yazılar
function compile(list) {
  const parts = [...new Set(list)].map(w => {
    const open = w.endsWith('*'), body = norm(open ? w.slice(0, -1) : w).replace(/[.+?^${}()|[\]\\]/g, '\\$&');
    if (NO_SPACES.test(body)) return body;
    return `(?<![\\p{L}\\p{N}])${body}${open ? '' : '(?![\\p{L}\\p{N}])'}`;
  });
  return new RegExp(parts.join('|'), 'u');
}
const RE = {strong: compile(STRONG), weak: compile(WEAK), hard: compile(HARD_NO), soft: compile(SOFT_NO)};

function signals(title) {
  const t = norm(title).replace(/\bof course\b/g, ' ');
  return {strong: RE.strong.test(t), weak: RE.weak.test(t), hard: RE.hard.test(t), soft: RE.soft.test(t)};
}

/**
 * @param item  {id, title, channelId, course}
 * @param category  YouTube kategorisi; undefined = henüz sorulmadı, null = öğrenilemedi
 * @param rules  {strict, allowed: [videoId], trusted: [channelId], blocked: [channelId]}
 * @returns {ok, why} ya da kategori gerekiyorsa null
 */
function judge(item, category, rules = {}) {
  const has = (k, v) => !!v && (rules[k] || []).includes(v);
  if (has('allowed', item.id)) return {ok: true, why: 'allowed'};
  if (has('blocked', item.channelId)) return {ok: false, why: 'blocked'};
  if (has('trusted', item.channelId)) return {ok: true, why: 'trusted'};
  const s = signals(item.title);
  if (s.hard) return {ok: false, why: 'title'};
  if (item.course) return {ok: true, why: 'course'};
  const clearTitle = s.strong && !s.soft;
  if (category === undefined) return clearTitle && !rules.strict ? {ok: true, why: 'title'} : null;
  if (category === null) return clearTitle ? {ok: true, why: 'title'} : {ok: false, why: 'unknown'};
  const kind = CATEGORY[category] || 'closed', yes = {ok: true, why: 'category', category}, no = {ok: false, why: 'category', category};
  if (kind === 'open') return yes;
  if (s.soft) return {ok: false, why: 'title'};
  if (rules.strict) return kind === 'tech' && (s.strong || s.weak) ? yes : no;
  if (kind === 'tech' || s.strong || (kind === 'mixed' && s.weak)) return yes;
  return no;
}
module.exports = {judge, signals, norm};
