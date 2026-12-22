// Ortak arayüzü iPhone sürümünün klasörüne kopyalar: node scripts/site.js
const fs = require('fs'), path = require('path'), at = (...p) => path.join(__dirname, '..', ...p), out = at('site/uygulama');
for (const f of ['style.css', 'words.js', 'topics.js', 'icons.js', 'core.js', 'app.js']) fs.copyFileSync(at('web', f), path.join(out, f));
const html = fs.readFileSync(at('web/index.html'), 'utf8').replace('<link rel="stylesheet" href="style.css">', `<meta name="description" content="YouTube'un öğreten yanı, dikkat dağıtan her şey olmadan.">
<meta name="referrer" content="strict-origin-when-cross-origin">
<meta name="apple-mobile-web-app-capable" content="yes"><meta name="mobile-web-app-capable" content="yes"><meta name="apple-mobile-web-app-title" content="Kürsü"><meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="theme-color" media="(prefers-color-scheme: light)" content="#F2F2F7"><meta name="theme-color" media="(prefers-color-scheme: dark)" content="#000000">
<link rel="manifest" href="manifest.webmanifest"><link rel="apple-touch-icon" href="apple-touch-icon.png"><link rel="icon" href="icon.png">
<link rel="stylesheet" href="style.css">
<style>@media(display-mode:standalone){html,body{height:100vh}}#embed{position:fixed;background:#000;z-index:2}#embed iframe{width:100%;height:100%;border:0;display:block}</style>`);
fs.writeFileSync(path.join(out, 'index.html'), html);
