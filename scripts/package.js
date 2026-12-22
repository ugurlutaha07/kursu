// Bulunulan sistem için paket üretir: node scripts/package.js [platform] [mimari]
const {execFileSync} = require('child_process'), path = require('path');
const root = path.join(__dirname, '..'), platform = process.argv[2] || process.platform, arch = process.argv[3] || process.arch;
(async () => {
  const {packager} = await import('@electron/packager');
  const [out] = await packager({dir: root, out: path.join(root, 'dist'), overwrite: true, platform, arch, name: 'Kürsü', executableName: platform === 'linux' ? 'kursu' : undefined, appBundleId: 'io.github.ugurlutaha07.kursu', appCategoryType: 'public.app-category.education', icon: path.join(root, 'build/icon'), extendInfo: {CFBundleLocalizations: ['tr', 'en']},
    ignore: [/^\/(dist|docs|test|scripts|\.github|\.git)($|\/)/, /^\/build\/(?!icon\.png)/, /^\/README/, /^\/\.gitignore/]});
  if (platform === 'darwin' && process.platform === 'darwin') execFileSync('codesign', ['--force', '--deep', '--sign', '-', path.join(out, 'Kürsü.app')]);
  console.log(out);
})().catch(e => { console.error(e); process.exit(1); });
