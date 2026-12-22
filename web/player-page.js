// YouTube'un kendi izleme sayfasına eklenenler. Yalnızca oynatıcının çevresi gizlenir; video reklamlarına ve oynatıcı denetimlerine dokunulmaz.
// Bilgisayar ve Android sürümleri ile tarayıcı uzantısı bu dosyayı paylaşır.
(() => {
  const api = {};
  api.css = `html,body{overflow:hidden!important;background:#000!important}
#masthead-container,#guide,tp-yt-app-drawer,ytd-mini-guide-renderer,#secondary,#below,#comments,#chat-container,#cinematics,#cinematics-container,#movie_player .iv-branding,#movie_player .branding-img-container{display:none!important}
#page-manager{margin:0!important}
#movie_player{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;z-index:2147483000!important;background:#000!important;border-radius:0!important}
#movie_player .html5-video-container{width:100%!important;height:100%!important}
#movie_player video.html5-main-video{width:100%!important;height:100%!important;left:0!important;top:0!important;object-fit:contain!important}
#movie_player .ytp-ce-element,#movie_player .ytp-endscreen-content,#movie_player .ytp-pause-overlay,#movie_player .ytp-fullscreen-grid,#movie_player [class*="videowall"],#movie_player .ytp-suggested-action{display:none!important}
#movie_player:not(.ad-showing) .ytp-chrome-top{display:none!important}
#movie_player .ytp-chrome-bottom{width:calc(100% - 24px)!important;left:12px!important}`;
  const find = () => { const p = document.getElementById('movie_player'), v = p && p.querySelector('video.html5-main-video, video'); return [p, v]; };
  /** Oynatıcının o anki durumu. Otomatik oynatma kapalı tutulur: sıradaki videoya kullanıcı karar verir. */
  api.read = () => {
    const [p, v] = find(); if (!p) return null;
    const s = p.getPlayerResponse && p.getPlayerResponse()?.playabilityStatus;
    if (s && s.status && s.status !== 'OK') { const e = document.querySelector('yt-playability-error-supported-renderers'); return {blocked: s.status, reason: ((e && e.innerText.trim()) || s.reason || '').slice(0, 240)}; }
    if (!v) return null;
    const a = p.querySelector('.ytp-autonav-toggle-button[aria-checked="true"]'); if (a) a.click(); const er = p.querySelector('.ytp-error');
    return {id: (p.getVideoData && p.getVideoData().video_id) || '', ad: p.classList.contains('ad-showing'), t: v.currentTime || 0, d: v.duration || 0, paused: v.paused, ended: v.ended || (p.getPlayerState && p.getPlayerState() === 0), rate: v.playbackRate, error: er && er.offsetParent ? er.innerText.slice(0, 160) : ''};
  };
  /** Reklam oynarken hiçbir komut çalışmaz. */
  api.run = (c, x) => {
    const [p, v] = find(); if (!p || !v || p.classList.contains('ad-showing')) return;
    if (c === 'toggle') v.paused ? v.play() : v.pause(); else if (c === 'pause') v.pause(); else if (c === 'seek') p.seekTo(+x || 0, true);
    else if (c === 'skip') p.seekTo(Math.max(0, v.currentTime + (+x || 0)), true); else if (c === 'rate') p.setPlaybackRate(+x || 1);
  };
  /** Durumu saniyede bir ve oynatıcı olaylarında bildirir; bekleyen hız ve konumu ders başlayınca uygular. */
  api.report = (send, want) => {
    let started = false, last = '';
    const style = document.createElement('style'); style.textContent = api.css; document.documentElement.append(style);
    const tell = tick => {
      const m = api.read(); if (!m) return; const [, v] = find();
      if (v && !v.kursu) { v.kursu = 1; for (const e of ['play', 'pause', 'seeked', 'ended', 'ratechange']) v.addEventListener(e, () => tell(false)); }
      if (!m.blocked && !m.ad && m.d > 0 && !started) { started = true; dispatchEvent(new Event('resize')); if (want.rate && want.rate !== m.rate) api.run('rate', want.rate); }
      if (started && m.id && want.id && m.id !== want.id && !m.ad) { v.pause(); return; }   // sayfa kendiliğinden başka videoya geçerse izin verilmez
      const s = JSON.stringify(m); if (!tick && s === last) return; last = s; send({...m, tick});
    };
    setInterval(() => tell(true), 1000);
  };
  if (typeof module === 'object') module.exports = api; else globalThis.KURSU_PAGE = api;
})();
