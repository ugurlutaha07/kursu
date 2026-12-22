// Yalnızca Kürsü sekmesinin içindeki izleme sayfasında çalışır; olağan YouTube sekmelerine dokunmaz.
(() => {
  const parentOrigin = location.ancestorOrigins?.[0] || ''; if (window === top || !parentOrigin.startsWith('chrome-extension://') || !window.name.startsWith('kursu:')) return;
  let want = {}; try { want = JSON.parse(window.name.slice(6)); } catch { return; }
  addEventListener('message', e => { if (e.source === parent && e.origin === parentOrigin && e.data?.kursu) KURSU_PAGE.run(e.data.kursu, e.data.x); });
  KURSU_PAGE.report(m => parent.postMessage({kursu: m}, parentOrigin), want);
  addEventListener('keydown', e => { const k = e.key.toLowerCase(), mod = e.ctrlKey || e.metaKey; if (document.fullscreenElement || e.altKey) return; if ((mod && k === 'k') || (!mod && (k === 'n' || k === 'escape'))) { e.preventDefault(); e.stopPropagation(); parent.postMessage({kursuKey: mod ? 'search' : e.key}, parentOrigin); } }, true);
})();
