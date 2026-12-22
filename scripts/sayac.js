// GitHub sayfasındaki indirme rozetinin verisi. Sitedeki sayaçla aynı hesap: yayın günü yapılan 18 deneme indirmesi düşülür.
const { writeFileSync } = require('fs');
const { join } = require('path');
(async () => {
  let n = null;
  try {
    const headers = process.env.GH_TOKEN ? { authorization: 'Bearer ' + process.env.GH_TOKEN } : {};
    const r = await fetch('https://api.github.com/repos/ugurlutaha07/kursu/releases?per_page=100', { headers, signal: AbortSignal.timeout(20000) });
    if (r.ok) n = Math.max(0, (await r.json()).flatMap(x => x.assets).reduce((a, x) => a + x.download_count, 0) - 18);
  } catch {}
  for (const [file, label, lang] of [['indirme-tr', 'indirme', 'tr'], ['indirme-en', 'downloads', 'en']])
    writeFileSync(join(__dirname, '../site', file + '.json'), JSON.stringify({ schemaVersion: 1, label, message: n === null ? '…' : n.toLocaleString(lang), color: 'C2315A', cacheSeconds: 3600 }));
  console.log('indirme', n);
})();
