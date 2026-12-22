// Kürsü'nün Windows ve Linux kabuğu. Arayüz ../web klasöründen gelir; burada pencere, ağ, dosya ve oynatıcı katmanı var.
const {app, BrowserWindow, WebContentsView, ipcMain, shell, nativeTheme, Menu, dialog, session, clipboard} = require('electron');
const fs = require('fs'), os = require('os'), path = require('path');
app.setPath('userData', process.env.KURSU_DATA || path.join(app.getPath('appData'), 'Kursu'));   // KURSU_DATA: denemeler gerçek kayda dokunmasın
const TEST = !!process.env.KURSU_DATA, OS = process.env.KURSU_OS || (process.platform === 'win32' ? 'win' : 'linux');
app.setName('Kürsü'); app.setAppUserModelId('io.github.ugurlutaha07.kursu');
// Not alırken pencere arkada kalınca video durmasın
for (const f of ['disable-backgrounding-occluded-windows', 'disable-renderer-backgrounding', 'disable-background-media-suspend']) app.commandLine.appendSwitch(f);
app.commandLine.appendSwitch('disable-features', 'CalculateNativeWinOcclusion,MacWebContentsOcclusion');
if (!app.requestSingleInstanceLock()) app.exit();

const U = f => path.join(app.getPath('userData'), f), read = (f, d) => { try { return fs.readFileSync(f, 'utf8'); } catch { return d; } };
const write = (f, s) => { fs.mkdirSync(path.dirname(f), {recursive: true}); fs.writeFileSync(f + '.tmp', s); fs.renameSync(f + '.tmp', f); };
const MICA = process.platform === 'win32' && +os.release().split('.')[2] >= 22621;    // Windows 11 22H2 ve sonrası
const HOME = 'https://www.youtube.com', VIDEO = /^[\w-]{11}$/;
const ALLOWED = /^https:\/\/([\w-]+\.)*(youtube\.com|google\.com|google\.[a-z]{2,3}|google\.com?\.[a-z]{2}|youtube-nocookie\.com)\//;
let win, view, yt, rect = null, full = false, mode = null, lang = 'tr';
const ours = e => win && e.sender === win.webContents, send = (c, x) => win && !win.isDestroyed() && win.webContents.send(c, x);

/* Ağ: istekler bu bilgisayardan doğrudan YouTube'a gider; arada sunucu yok. */
ipcMain.handle('request', async (e, p, o = {}) => {
  if (!ours(e) || !/^\/(results|playlist|channel|watch|youtubei)\b/.test(p)) throw new Error('path');
  const stop = new AbortController(), headers = {'Accept-Language': (o.lang || lang) === 'tr' ? 'tr-TR,tr;q=0.9,en;q=0.6' : 'en-US,en;q=0.9'};
  if (o.method === 'POST') Object.assign(headers, {'Content-Type': 'application/json', Origin: HOME});
  const r = await yt.fetch(HOME + p, {method: o.method || 'GET', headers, body: o.body, signal: AbortSignal.any([stop.signal, AbortSignal.timeout(20000)])});
  if (!o.until) return {status: r.status, url: r.url, text: await r.text()};
  const dec = new TextDecoder(); let tail = '';                                      // aranan bilgi görülünce indirme kesilir
  for await (const c of r.body) { tail += dec.decode(c, {stream: true}); const k = tail.indexOf(o.until); if (k >= 0 && tail.indexOf('"', k + o.until.length) > 0) { const text = tail.slice(k, k + 200); stop.abort(); return {status: r.status, url: r.url, text}; } tail = tail.slice(-200); }
  return {status: r.status, url: r.url, text: ''};
});

/* Oynatıcı: YouTube'un kendi izleme sayfası, arayüzün üstünde ayrı bir katman */
const pageJS = fs.readFileSync(path.join(__dirname, 'app/player-page.js'), 'utf8');
function makeView() {
  if (view) return view;
  view = new WebContentsView({webPreferences: {session: yt, preload: path.join(__dirname, 'view-preload.js'), sandbox: true, contextIsolation: true, nodeIntegration: false, backgroundThrottling: false, autoplayPolicy: 'no-user-gesture-required'}});
  view.setBackgroundColor('#000000'); const wc = view.webContents; if (TEST) wc.setAudioMuted(true);
  const outside = u => /^https:/.test(u) && shell.openExternal(u);
  wc.setWindowOpenHandler(({url}) => { outside(url); return {action: 'deny'}; });
  wc.on('will-navigate', e => { if (!ALLOWED.test(e.url)) { e.preventDefault(); outside(e.url); } });
  wc.on('dom-ready', () => { if (mode?.id && /^https:\/\/www\.youtube\.com\/watch/.test(wc.getURL())) wc.executeJavaScript(`${pageJS};KURSU_PAGE.report(m=>kursuTell(m),${JSON.stringify({id: mode.id, rate: mode.rate})})`).catch(() => {}); });
  wc.on('did-navigate', () => mode === 'site' && send('site')); wc.on('did-navigate-in-page', () => mode === 'site' && send('site'));
  wc.on('did-fail-load', (e, code, d, u, main) => { if (main && code !== -3 && mode?.id) send('player', {error: lang === 'en' ? 'Check your internet connection.' : 'İnternet bağlantını kontrol et.'}); });
  wc.on('before-input-event', (e, i) => {
    if (!mode?.id || i.type !== 'keyDown') return; const mod = i.meta || i.control, k = i.key.toLowerCase(); if (k === 'escape' && full) return;
    if ((mod && (k === 'k' || k === 'f')) || (!mod && !i.alt && (k === 'n' || k === 'escape'))) { e.preventDefault(); win.webContents.focus(); send('key', mod ? 'search' : i.key); }
  });
  wc.on('enter-html-full-screen', () => { full = true; win.setFullScreen(true); place(); }); wc.on('leave-html-full-screen', () => { full = false; win.setFullScreen(false); place(); });
  win.contentView.addChildView(view); view.setVisible(false); return view;
}
function place() {
  if (!view) return;
  if (full) { const [w, h] = win.getContentSize(); view.setBorderRadius(0); view.setBounds({x: 0, y: 0, width: w, height: h}); return view.setVisible(true); }
  if (!rect || !mode) return view.setVisible(false);
  view.setBorderRadius(rect.r || 0); view.setBounds({x: Math.round(rect.x), y: Math.round(rect.y), width: Math.round(rect.w), height: Math.round(rect.h)}); view.setVisible(true);
}
const on = (c, f) => ipcMain.on(c, (e, ...a) => { if (ours(e)) f(...a); });
ipcMain.on('tell', (e, m) => { if (view && e.sender === view.webContents && mode?.id && m && typeof m === 'object') send('player', m); });
on('open', o => { if (!VIDEO.test(o?.id)) return; mode = {id: o.id, rate: +o.rate || 1}; lang = o.lang === 'en' ? 'en' : 'tr'; makeView().webContents.loadURL(`${HOME}/watch?v=${o.id}&hl=${lang}${o.t > 5 ? '&t=' + Math.floor(o.t) + 's' : ''}`).catch(() => {}); });
on('close', () => { mode = null; rect = null; if (view) { view.webContents.loadURL('about:blank').catch(() => {}); place(); } });
on('rect', r => { rect = r; place(); });
on('cmd', (c, x) => { if (view && mode?.id && ['toggle', 'pause', 'seek', 'skip', 'rate'].includes(c)) { if (c === 'rate') mode.rate = +x || 1; view.webContents.executeJavaScript(`globalThis.KURSU_PAGE&&KURSU_PAGE.run('${c}',${Number(x) || 0})`, true).catch(() => {}); } });
/* YouTube'un kendi sayfaları: giriş, çerez onayı, doğrulama */
on('siteOpen', (kind, l) => { mode = 'site'; const u = {login: `https://accounts.google.com/ServiceLogin?service=youtube&hl=${l}&continue=${encodeURIComponent(HOME + '/signin?action_handle_signin=true&app=desktop&next=%2F')}`, check: HOME + '/results?search_query=ders'}[kind]; if (u) makeView().webContents.loadURL(u).catch(() => {}); });
// Yalnızca oturum çerezinin varlığına bakılır; içeriği okunmaz.
ipcMain.handle('account', async () => (await yt.cookies.get({domain: 'youtube.com', name: 'SAPISID'})).length > 0);
ipcMain.handle('signOut', async e => { if (!ours(e)) return; await yt.clearStorageData(); await yt.clearCache(); });

/* Dosya ve sistem */
on('external', u => { if (/^https:\/\/(www\.youtube\.com|github\.com)\//.test(u)) shell.openExternal(u); });
on('copy', s => clipboard.writeText(String(s)));
on('theme', t => { nativeTheme.themeSource = ['light', 'dark'].includes(t) ? t : 'system'; overlay(); });
ipcMain.on('save', (e, s) => { if (ours(e)) { try { JSON.parse(s); write(U('kitaplik.json'), s); } catch {} } e.returnValue = true; });
ipcMain.handle('exportText', async (e, name, body) => { const r = await dialog.showSaveDialog(win, {defaultPath: path.join(app.getPath('documents'), String(name).replace(/[\\/:*?"<>|]/g, ' '))}); if (!r.canceled) fs.writeFileSync(r.filePath, String(body)); return !r.canceled; });
ipcMain.handle('importText', async () => { const r = await dialog.showOpenDialog(win, {filters: [{name: 'JSON', extensions: ['json']}], properties: ['openFile']}); return r.canceled ? null : read(r.filePaths[0], null); });
ipcMain.handle('start', () => {
  const file = U('kitaplik.json'); let library = read(file, null);
  if (library) try { JSON.parse(library); } catch { fs.renameSync(file, U(`kitaplik-okunamadi-${Date.now()}.json`)); library = null; }   // okunamayan kaydın üstüne yazma
  return {library, lang: app.getLocaleCountryCode() === 'TR' || /^tr/i.test(app.getPreferredSystemLanguages()[0] || app.getLocale()) ? 'tr' : 'en', version: app.getVersion(), mica: MICA};
});

/* Pencere */
const overlay = () => { const d = nativeTheme.shouldUseDarkColors; if (win && process.platform !== 'darwin') win.setTitleBarOverlay({color: OS === 'win' ? (MICA ? '#00000000' : d ? '#202020' : '#F3F3F3') : d ? '#222226' : '#FAFAFB', symbolColor: d ? '#FFFFFF' : '#1B1B1F', height: OS === 'win' ? 47 : 46}); };
function createWindow() {
  let b = {}; try { b = JSON.parse(read(U('pencere.json'), '{}')); } catch {}
  win = new BrowserWindow({width: 1280, height: 820, ...b, minWidth: 940, minHeight: 620, title: 'Kürsü', show: !TEST, icon: path.join(__dirname, 'icon.png'), autoHideMenuBar: true, titleBarStyle: 'hidden', titleBarOverlay: process.platform !== 'darwin',
    ...(MICA ? {backgroundMaterial: 'mica', backgroundColor: '#00000000'} : {backgroundColor: nativeTheme.shouldUseDarkColors ? '#202020' : '#F3F3F3'}),
    webPreferences: {preload: path.join(__dirname, 'preload.js'), additionalArguments: ['--kursu-os=' + OS], contextIsolation: true, sandbox: true, nodeIntegration: false, spellcheck: false}});
  overlay(); win.loadFile(path.join(__dirname, 'app/index.html')); win.webContents.setWindowOpenHandler(() => ({action: 'deny'})); win.webContents.on('will-navigate', e => e.preventDefault());
  win.on('resize', () => full && place()); win.on('close', () => { if (!win.isFullScreen() && !win.isMaximized()) write(U('pencere.json'), JSON.stringify(win.getBounds())); });
  win.on('closed', () => { win = view = mode = rect = null; });
}
nativeTheme.on('updated', overlay);
app.whenReady().then(() => {
  yt = session.fromPartition('persist:youtube'); yt.setPermissionRequestHandler((w, p, cb) => cb(p === 'fullscreen'));
  Menu.setApplicationMenu(Menu.buildFromTemplate([{role: 'editMenu'}, {role: 'viewMenu'}, {role: 'windowMenu'}])); createWindow();
});
app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
app.on('window-all-closed', () => app.quit());
