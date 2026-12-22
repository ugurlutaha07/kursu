// YouTube'un kendi izleme sayfası. Yalnızca oynatıcının çevresi gizlenir; video reklamlarına ve oynatıcı denetimlerine dokunulmaz.
const CSS = `
html,body{overflow:hidden!important;background:#000!important}
#masthead-container,#guide,tp-yt-app-drawer,ytd-mini-guide-renderer,#secondary,#below,#comments,#chat-container{display:none!important}
#page-manager{margin:0!important}
#movie_player{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;z-index:2147483000!important;background:#000!important;border-radius:0!important}
#movie_player .html5-video-container{width:100%!important;height:100%!important}
#movie_player video.html5-main-video{width:100%!important;height:100%!important;left:0!important;top:0!important;object-fit:contain!important}
#movie_player .ytp-ce-element,#movie_player .ytp-endscreen-content,#movie_player .ytp-pause-overlay,#movie_player .ytp-fullscreen-grid,#movie_player [class*="videowall"],#movie_player .ytp-suggested-action{display:none!important}
#movie_player:not(.ad-showing) .ytp-chrome-top{display:none!important}
#movie_player .ytp-chrome-bottom{width:calc(100% - 24px)!important;left:12px!important}
`;
// Otomatik oynatma kapalı tutulur: sıradaki videoya kullanıcı karar verir.
const READ = `(()=>{const p=document.getElementById('movie_player'),v=p&&p.querySelector('video.html5-main-video');if(!p||!v)return {ready:false};
const a=p.querySelector('.ytp-autonav-toggle-button[aria-checked="true"]');if(a)a.click();
const er=p.querySelector('.ytp-error');
return {ready:true,id:(p.getVideoData&&p.getVideoData().video_id)||'',ad:p.classList.contains('ad-showing'),t:v.currentTime||0,d:v.duration||0,paused:v.paused,ended:v.ended||(p.getPlayerState&&p.getPlayerState()===0),rate:v.playbackRate,error:er&&er.offsetParent?er.innerText.slice(0,160):''}})()`;
const on = body => `(()=>{const p=document.getElementById('movie_player'),v=p&&p.querySelector('video.html5-main-video');if(p&&v&&!p.classList.contains('ad-showing')){${body}}})()`;
const js = {
  pause: () => on('v.pause()'),
  toggle: () => on('v.paused?v.play():v.pause()'),
  seek: t => on(`p.seekTo&&p.seekTo(${Number(t) || 0},true)`),
  skip: s => on(`p.seekTo&&p.seekTo(Math.max(0,v.currentTime+(${Number(s) || 0})),true)`),
  rate: r => on(`p.setPlaybackRate&&p.setPlaybackRate(${Number(r) || 1})`),
};
const ALLOWED = /^https:\/\/([\w-]+\.)*(youtube\.com|google\.com|google\.[a-z]{2,3}|google\.co(m)?\.[a-z]{2}|youtube-nocookie\.com)\//;
const watchUrl = (id, t, lang) => `https://www.youtube.com/watch?v=${encodeURIComponent(id)}&hl=${lang}${t > 5 ? '&t=' + Math.floor(t) + 's' : ''}`;
module.exports = {CSS, READ, js, ALLOWED, watchUrl};
