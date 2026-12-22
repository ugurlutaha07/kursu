// İzleme sayfasından yalnızca oynatıcının durumu geçer.
const {contextBridge, ipcRenderer} = require('electron');
if (location.hostname === 'www.youtube.com') contextBridge.exposeInMainWorld('kursuTell', m => ipcRenderer.send('tell', m));
