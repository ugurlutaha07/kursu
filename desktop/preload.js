const {contextBridge, ipcRenderer: r} = require('electron');
const hear = c => f => { r.on(c, (e, x) => f(x)); };
contextBridge.exposeInMainWorld('KURSU', {
  os: (process.argv.find(a => a.startsWith('--kursu-os=')) || '=linux').split('=')[1],
  call: (c, ...a) => { if (['request', 'account', 'signOut', 'exportText', 'importText', 'start'].includes(c)) return r.invoke(c, ...a); },
  tell: (c, ...a) => { if (['open', 'close', 'rect', 'cmd', 'siteOpen', 'external', 'copy', 'theme'].includes(c)) r.send(c, ...a); },
  save: s => r.sendSync('save', s), onPlayer: hear('player'), onKey: hear('key'), onSite: hear('site'),
});
