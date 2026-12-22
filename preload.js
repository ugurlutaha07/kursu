const {contextBridge, ipcRenderer: r} = require('electron');
const on = ch => f => r.on(ch, (e, x) => f(x));
contextBridge.exposeInMainWorld('kursu', {
  init: () => r.invoke('init'), save: s => r.send('save', s), saveNow: s => r.sendSync('saveNow', s),
  search: q => r.invoke('search', q), list: id => r.invoke('list', id), more: sid => r.invoke('more', sid), lookup: id => r.invoke('lookup', id),
  video: {open: o => r.send('v:open', o), close: () => r.send('v:close'), rect: x => r.send('v:rect', x), cmd: (c, x) => r.send('v:cmd', c, x)},
  menu: items => r.invoke('menu', items), site: kind => r.send('site', kind), account: () => r.invoke('account'), signOut: () => r.invoke('signOut'), external: id => r.send('external', id), exportNotes: (name, body) => r.invoke('exportNotes', name, body),
  onVerdict: on('verdict'), onVideo: on('video'), onKey: on('key'), onSite: on('site'),
});
