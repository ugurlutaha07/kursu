// Araç çubuğundaki simge Kürsü'yü bir sekmede açar. Kurallar yalnızca Kürsü'nün kendi sayfasından çıkan istekleri etkiler.
const ME = chrome.runtime.id, HOME = 'https://www.youtube.com';
const RULES = [
  // YouTube'un izleme sayfası Kürsü sekmesinin içinde açılabilsin
  {id: 1, action: {type: 'modifyHeaders', responseHeaders: [{header: 'x-frame-options', operation: 'remove'}, {header: 'content-security-policy', operation: 'remove'}]}, condition: {urlFilter: '||www.youtube.com/watch', initiatorDomains: [ME], resourceTypes: ['sub_frame']}},
  // "Daha fazla göster" isteği YouTube'un beklediği kaynak başlığıyla gitsin
  {id: 2, action: {type: 'modifyHeaders', requestHeaders: [{header: 'origin', operation: 'set', value: HOME}]}, condition: {urlFilter: '||www.youtube.com/youtubei/', initiatorDomains: [ME], resourceTypes: ['xmlhttprequest']}},
];
const setup = () => chrome.declarativeNetRequest.updateDynamicRules({removeRuleIds: RULES.map(r => r.id), addRules: RULES});
chrome.runtime.onInstalled.addListener(async d => { await setup(); if (d.reason === 'install') chrome.tabs.create({url: 'index.html'}); });
chrome.action.onClicked.addListener(async () => {
  const [open] = await chrome.runtime.getContexts({contextTypes: ['TAB']});
  if (open) { chrome.tabs.update(open.tabId, {active: true}); chrome.windows.update(open.windowId, {focused: true}); } else chrome.tabs.create({url: 'index.html'});
});
