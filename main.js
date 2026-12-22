const {app, BrowserWindow, WebContentsView, ipcMain, shell, nativeTheme, Menu, dialog, session} = require('electron');
const fs = require('fs'), path = require('path');
const {YouTube, parseLink, pool, VIDEO_ID, LIST_ID} = require('./src/youtube.js'), {judge} = require('./src/filter.js'), P = require('./src/player.js');

if (process.env.KURSU_DATA) app.setPath('userData', process.env.KURSU_DATA);   // denemeler gerçek kayda dokunmasın
app.setName('Kürsü');
// Not alırken pencere arkada kalınca ders durmasın
for (const f of ['disable-backgrounding-occluded-windows', 'disable-renderer-backgrounding', 'disable-background-media-suspend']) app.commandLine.appendSwitch(f);
app.commandLine.appendSwitch('disable-features', 'CalculateNativeWinOcclusion,MacWebContentsOcclusion');
if (!app.requestSingleInstanceLock()) app.exit();

const read = (f, d) => { try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch { return d; } };
const write = (f, o) => { fs.writeFileSync(f + '.tmp', JSON.stringify(o)); fs.renameSync(f + '.tmp', f); };
const U = f => path.join(app.getPath('userData'), f);
const MAC = process.platform === 'darwin';
let win, view, yt, tube, state, categories, catTimer, pollT, want = null, mode = null, loaded = false, full = false, rect = null;
const send = (ch, x) => { if (win && !win.isDestroyed()) win.webContents.send(ch, x); };
const prefs = () => state?.prefs || {};
const lang = () => prefs().lang === 'en' ? 'en' : 'tr';

/* ---------- Kayıt: her şey bu bilgisayarda ---------- */
function setState(s) { if (!s || typeof s !== 'object') return; state = s; write(U('kayit.json'), s); applyTheme(); }
function applyTheme() { nativeTheme.themeSource = ['light', 'dark'].includes(prefs().theme) ? prefs().theme : 'system'; }
const cache = {
  get: id => categories[id],
  set: (id, c) => {
    categories[id] = c; const ids = Object.keys(categories);
    if (ids.length > 6000) for (const k of ids.slice(0, 1000)) delete categories[k];
    clearTimeout(catTimer); catTimer = setTimeout(() => write(U('kategoriler.json'), categories), 1500);
  },
};

/* ---------- Arama ve süzme ---------- */
const searches = new Map(); let lastSid = 0;
const rules = () => ({strict: !!prefs().strict, allowed: state?.allowed || [], trusted: (state?.trusted || []).map(c => c.id), blocked: (state?.blocked || []).map(c => c.id)});
const fail = e => ({error: ['consent', 'verify', 'format'].includes(e.code) ? e.code : 'network'});
function decide(sid, items) {
  const r = rules(), open = [];
  for (const it of items) { it.verdict = judge(it, undefined, r) || undefined; if (!it.verdict) open.push(it); }
  // Belirsiz kalanların kategorisi YouTube'a sorulur; yanıt geldikçe arayüze düşer.
  setImmediate(() => pool(open, 5, async it => {
    if (sid !== lastSid) return;                           // yeni arama başladı, eskisiyle uğraşma
    const probe = it.kind === 'list' ? it.cover : it.id; let c = null;
    try { c = probe ? await tube.category(probe) : null; } catch (e) { if (sid === lastSid) send('site', {need: e.code}); }
    send('verdict', {sid, id: it.id, verdict: judge(it, c, rules())});
  }));
  return items;
}
async function begin(kind, job) {
  const sid = ++lastSid;
  try {
    const r = await job();
    if (sid !== lastSid) return {stale: true};
    searches.clear(); searches.set(sid, {kind, token: r.token, context: r.context});
    return {sid, title: r.title, items: kind === 'list' ? r.items : decide(sid, r.items), more: !!(r.token && r.context)};
  } catch (e) { return sid === lastSid ? fail(e) : {stale: true}; }
}
ipcMain.handle('search', async (e, q) => {
  q = String(q).trim().slice(0, 300); const link = parseLink(q);
  return link ? {link} : begin('search', () => tube.search(q));
});
ipcMain.handle('list', (e, id) => LIST_ID.test(id) ? begin('list', () => tube.list(id)) : {error: 'format'});
ipcMain.handle('more', async (e, sid) => {
  const s = searches.get(sid); if (!s?.token) return {items: [], more: false};
  try {
    const r = await tube.more(s.kind, s.token, s.context); if (sid !== lastSid) return {stale: true};
    s.token = r.token; return {items: s.kind === 'list' ? r.items.filter(x => x.kind === 'video') : decide(sid, r.items), more: !!r.token};
  } catch (x) { return fail(x); }
});
ipcMain.handle('lookup', async (e, id) => {                 // yapıştırılan bağlantı da aynı süzgeçten geçer
  if (!VIDEO_ID.test(id)) return {error: 'format'};
  try { const item = await tube.video(id); return item ? {item: {...item, verdict: judge(item, cache.get(id) || null, rules())}} : {error: 'format'}; } catch (x) { return fail(x); }
});

/* ---------- Oynatıcı ---------- */
function makeView() {
  if (view) return;
  view = new WebContentsView({webPreferences: {session: yt, sandbox: true, contextIsolation: true, nodeIntegration: false, backgroundThrottling: false, autoplayPolicy: 'no-user-gesture-required'}});
  view.setBackgroundColor('#000000');
  const wc = view.webContents;
  if (process.env.KURSU_DATA) wc.setAudioMuted(true);
  const outside = url => { if (/^https:/.test(url)) shell.openExternal(url); };
  wc.setWindowOpenHandler(({url}) => { outside(url); return {action: 'deny'}; });
  wc.on('will-navigate', e => { if (!P.ALLOWED.test(e.url)) { e.preventDefault(); outside(e.url); } });
  wc.on('dom-ready', () => { if (mode === 'watch' && /youtube\.com\/watch/.test(wc.getURL())) wc.insertCSS(P.CSS); });
  wc.on('did-navigate', (e, url) => { if (mode === 'site') send('site', {host: new URL(url).host}); });
  wc.on('did-fail-load', (e, code, desc, url, main) => { if (main && code !== -3) send('video', {id: want?.id, ready: false, error: 'network'}); });
  wc.on('before-input-event', (e, i) => {
    if (mode !== 'watch' || i.type !== 'keyDown') return;
    const k = i.key.toLowerCase(), mod = i.meta || i.control;
    if (k === 'escape' && full) return;
    if ((mod && k === 'k') || (!mod && !i.alt && (k === 'n' || k === 'escape'))) { e.preventDefault(); win.webContents.focus(); send('key', mod ? 'search' : k); }
  });
  wc.on('enter-html-full-screen', () => { full = true; win.setFullScreen(true); place(); });
  wc.on('leave-html-full-screen', () => { full = false; win.setFullScreen(false); place(); });
  win.contentView.addChildView(view); view.setVisible(false);
}
function place() {
  if (!view) return;
  if (full) { const [w, h] = win.getContentSize(); view.setBorderRadius(0); view.setBounds({x: 0, y: 0, width: w, height: h}); view.setVisible(true); return; }
  if (!rect || !mode) { view.setVisible(false); return; }
  view.setBorderRadius(rect.r || 0);
  view.setBounds({x: Math.round(rect.x), y: Math.round(rect.y), width: Math.round(rect.w), height: Math.round(rect.h)});
  view.setVisible(true);
}
function closeView() { want = null; mode = null; rect = null; clearInterval(pollT); if (view) { view.webContents.loadURL('about:blank').catch(() => {}); place(); } }
async function poll() {
  if (!want || !view || view.webContents.isDestroyed()) return;
  const cur = want; let s;
  try { s = await view.webContents.executeJavaScript(P.READ); } catch { return; }
  if (cur !== want) return;
  if (s.ready && s.id && s.id !== want.id && !s.ad) {      // sayfa kendiliğinden başka videoya geçerse izin verilmez
    if (loaded) { const id = want.id; closeView(); send('video', {id, ready: true, ended: true, moved: true}); }
    return;
  }
  if (s.ready && !s.ad && s.d > 0 && !loaded) {            // reklam bitti, ders başladı: bekleyen hız ve konum uygulanır
    loaded = true; const run = code => view.webContents.executeJavaScript(code).catch(() => {});
    if (want.rate !== s.rate) run(P.js.rate(want.rate));
    if (want.seek !== undefined) run(P.js.seek(want.seek));
  }
  send('video', {...s, id: want.id});
}
ipcMain.on('v:open', (e, o) => {
  if (!VIDEO_ID.test(o?.id)) return;
  makeView(); want = {id: o.id, rate: +o.rate || 1}; mode = 'watch'; loaded = false;
  view.webContents.loadURL(P.watchUrl(o.id, +o.t || 0, lang())).catch(() => {});
  clearInterval(pollT); pollT = setInterval(poll, 1000);
});
ipcMain.on('v:close', closeView);
ipcMain.on('v:rect', (e, r) => { rect = r; place(); });
ipcMain.on('v:cmd', (e, c, x) => {
  if (!view || !want || !Object.hasOwn(P.js, c)) return;
  if (!loaded && (c === 'rate' || c === 'seek')) { want[c] = +x || (c === 'rate' ? 1 : 0); return; }
  view.webContents.executeJavaScript(P.js[c](x), true).catch(() => {});
});

/* ---------- YouTube'un kendi sayfaları: giriş, çerez onayı, doğrulama ---------- */
ipcMain.on('site', (e, kind) => {
  const url = {login: 'https://accounts.google.com/ServiceLogin?service=youtube&hl=' + lang() + '&continue=' + encodeURIComponent('https://www.youtube.com/signin?action_handle_signin=true&app=desktop&next=%2F'), check: 'https://www.youtube.com/results?search_query=ders'}[kind];
  if (!url) return; closeView(); makeView(); mode = 'site'; view.webContents.loadURL(url).catch(() => {});
});
ipcMain.handle('account', async () => (await yt.cookies.get({domain: 'youtube.com', name: 'SAPISID'})).length > 0);
ipcMain.handle('signOut', async () => { closeView(); await yt.clearStorageData(); await yt.clearCache(); return true; });
ipcMain.handle('menu', (e, items) => new Promise(res => { let c = null; Menu.buildFromTemplate(items.map(x => ({label: String(x.label), click: () => { c = x.id; }}))).popup({window: win, callback: () => setTimeout(() => res(c), 60)}); }));
ipcMain.on('external', (e, id) => { if (VIDEO_ID.test(id)) shell.openExternal('https://www.youtube.com/watch?v=' + id); });
ipcMain.handle('exportNotes', async (e, name, body) => {
  const r = await dialog.showSaveDialog(win, {defaultPath: path.join(app.getPath('documents'), String(name).replace(/[\\/:*?"<>|]/g, ' ').slice(0, 80).trim() + '.md'), filters: [{name: 'Markdown', extensions: ['md']}]});
  if (r.canceled) return false; fs.writeFileSync(r.filePath, String(body)); return true;
});

/* ---------- Pencere ---------- */
ipcMain.handle('init', () => ({state, locale: app.getLocaleCountryCode() === 'TR' ? 'tr' : app.getPreferredSystemLanguages()[0] || app.getLocale(), platform: process.platform, version: app.getVersion()}));
ipcMain.on('save', (e, s) => setState(s));
ipcMain.on('saveNow', (e, s) => { setState(s); e.returnValue = true; });
function createWindow() {
  const b = read(U('pencere.json'), {});
  win = new BrowserWindow({width: 1280, height: 820, ...b, minWidth: 900, minHeight: 620, title: 'Kürsü', ...(MAC ? {titleBarStyle: 'hiddenInset', trafficLightPosition: {x: 18, y: 20}} : {icon: path.join(__dirname, 'build/icon.png'), autoHideMenuBar: true}),
    backgroundColor: nativeTheme.shouldUseDarkColors ? '#131518' : '#EEF0F2', show: !process.env.KURSU_HIDDEN,
    webPreferences: {preload: path.join(__dirname, 'preload.js'), contextIsolation: true, sandbox: true, nodeIntegration: false}});
  win.loadFile('app/index.html');
  win.webContents.setWindowOpenHandler(() => ({action: 'deny'}));
  win.webContents.on('will-navigate', e => e.preventDefault());
  win.on('resize', () => full && place());
  win.on('close', () => { if (!win.isFullScreen()) write(U('pencere.json'), win.getBounds()); });
  win.on('closed', () => { win = null; view = null; want = null; mode = null; clearInterval(pollT); });
}
app.whenReady().then(() => {
  fs.mkdirSync(app.getPath('userData'), {recursive: true});
  state = read(U('kayit.json'), null); categories = read(U('kategoriler.json'), {});
  yt = session.fromPartition('persist:youtube');
  yt.setUserAgent(yt.getUserAgent(), lang() === 'tr' ? 'tr-TR,tr;q=0.9,en;q=0.6' : 'en-US,en;q=0.9');
  yt.setPermissionRequestHandler((w, p, cb) => cb(p === 'fullscreen'));
  tube = new YouTube({fetch: (u, o) => yt.fetch(u, o), cache, lang});
  applyTheme();
  const tr = lang() === 'tr';
  Menu.setApplicationMenu(Menu.buildFromTemplate([...(MAC ? [{role: 'appMenu'}] : []), {role: 'editMenu', label: tr ? 'Düzen' : 'Edit'}, {label: tr ? 'Görünüm' : 'View', submenu: [{label: tr ? 'Ara' : 'Search', accelerator: 'CmdOrCtrl+K', click: () => send('key', 'search')}, {type: 'separator'}, {role: 'togglefullscreen', label: tr ? 'Tam ekran' : 'Full screen'}, {role: 'toggleDevTools', label: tr ? 'Geliştirici araçları' : 'Developer tools'}]}, {role: 'windowMenu', label: tr ? 'Pencere' : 'Window'}]));
  createWindow();
});
app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
app.on('activate', () => { if (!win && app.isReady()) createWindow(); });
app.on('window-all-closed', () => app.quit());
app.on('will-quit', () => { if (categories) write(U('kategoriler.json'), categories); });
