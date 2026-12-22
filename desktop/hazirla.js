// Ortak arayüzü app klasörüne toplar. "npm start" ve paketleme öncesinde kendiliğinden çalışır.
const fs = require('fs'), path = require('path'), at = (...p) => path.join(__dirname, ...p);
fs.rmSync(at('app'), {recursive: true, force: true}); fs.mkdirSync(at('app'));
for (const f of fs.readdirSync(at('../web'))) fs.copyFileSync(at('../web', f), at('app', f));
fs.copyFileSync(at('host.js'), at('app/host.js')); fs.copyFileSync(at('../build/icon-win.png'), at('icon.png')); fs.copyFileSync(at('../build/icon-win.png'), at('app/icon.png'));
