#!/usr/bin/env python3
"""Mac uygulamasının Swift kaynaklarından öteki platformların ortak dosyalarını üretir:
web/topics.js (konu ağacı) ve web/words.js (süzgeç sözcükleri). Swift tarafı değişince çalıştır."""
import json, os, re
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
# Konu -> Tabler simgesi. "t:" ile başlayanlar simge yerine harf gösterir.
ICONS = """
language language
code code
science atom
home home-2
culture masks-theater
design brush
health stretching
business briefcase
music piano
ai brain
history building-bank
math math-function
hobby puzzle
engineering settings-cog
computer device-desktop
family users-group
trade tools
exam checkbox
language.english letter-e
language.englishspeak message-language
language.german letter-d
language.french letter-f
language.spanish letter-s
language.russian letter-r
language.arabic t:ع
language.japanese t:あ
language.korean t:가
language.turkish letter-t
language.italian letter-i
language.chinese t:中
language.portuguese letter-p
language.sign hand-stop
language.ottoman script
code.start player-play
code.python brand-python
code.csharp hash
code.java coffee
code.js braces
code.web world
code.mobile device-mobile
code.games device-gamepad-2
code.algorithms binary-tree-2
code.database database
code.security shield-lock
code.git git-branch
code.cpp math-symbols
code.kotlin brand-android
code.swift brand-swift
code.linux terminal-2
code.devops package
science.physics bolt
science.chemistry flask
science.biology leaf
science.astronomy planet
science.anatomy man
science.genetics dna-2
science.earth mountain
science.experiments test-pipe
science.quantum atom-2
science.evolution bone
science.brain brain
science.climate cloud
home.cooking tools-kitchen-2
home.baking cake
home.repair tool
home.garden plant-2
home.sewing scissors
home.wood hammer
home.coffee coffee
home.decor sofa
home.cleaning spray
culture.nature paw
culture.space moon-stars
culture.histdoc script
culture.literature books
culture.arthistory palette
culture.film movie
culture.religion book-2
culture.mythology bolt
culture.architecture building
culture.biography id
culture.travel map-2
design.photoshop photo
design.illustrator vector-bezier-2
design.ui layout-dashboard
design.video video
design.blender cube-3d-sphere
design.photo camera
design.cad ruler-2
design.motion sparkles
design.figma brand-figma
design.fashion shirt
design.sound microphone
health.fitness barbell
health.yoga yoga
health.nutrition carrot
health.sleep bed
health.mind heartbeat
health.firstaid first-aid-kit
health.running run
health.swimming swimming
health.meditation leaf
health.posture stretching-2
health.martial karate
business.economics chart-line
business.money cash
business.accounting receipt
business.startup rocket
business.marketing speakerphone
business.project calendar
business.investing trending-up
business.career id-badge-2
business.sales shopping-cart
business.leadership users
music.guitar guitar-pick
music.piano piano
music.baglama music
music.violin music
music.singing microphone-2
music.theory playlist
music.production adjustments-horizontal
music.drums metronome
music.ney wind
music.ukulele guitar-pick
music.history vinyl
ai.basics sparkles
ai.ml topology-star-3
ai.deep topology-complex
ai.datascience chart-dots
ai.excel table
ai.powerbi chart-pie
ai.tools wand
ai.prompt message-2
ai.ethics scale
history.ottoman crown
history.republic flag
history.world world
history.geography map
history.philosophy bulb
history.psychology brain
history.sociology users
history.law gavel
history.ancient pyramid
history.worldwars shield
history.politics building-community
history.archaeology shovel
math.basic math-symbols
math.algebra square-root
math.functions math-function
math.geometry triangle
math.trig angle
math.derivative chart-arcs
math.integral math-integral
math.stats chart-bar
math.linear matrix
math.logic bulb
math.mental bolt
math.story sum
hobby.drawing pencil
hobby.painting palette
hobby.chess chess-knight
hobby.speech microphone
hobby.driving steering-wheel
hobby.productivity clock-check
hobby.calligraphy signature
hobby.origami plane-tilt
hobby.magic cards
hobby.writing writing
hobby.memory brain
hobby.camping tent
hobby.dance shoe
engineering.electronics cpu
engineering.arduino cpu-2
engineering.electric plug
engineering.mechanics engine
engineering.solid cube
engineering.car car
engineering.network network
engineering.civil building-skyscraper
engineering.aviation plane
engineering.howitworks settings
engineering.print3d printer
computer.windows brand-windows
computer.mac device-laptop
computer.phone device-mobile
computer.word file-text
computer.slides presentation
computer.safety shield-lock
computer.build cpu
computer.typing keyboard
family.parenting users
family.baby baby-carriage
family.kidsscience test-pipe
family.kidsenglish abc
family.reading book
family.crafts scissors
trade.welding flame
trade.plumbing droplet
trade.hair scissors
trade.barista mug
trade.leather shoe
trade.ceramics bowl
trade.jewelry diamond
trade.farming tractor
exam.tyt number-1
exam.ayt number-2
exam.lgs number-3
exam.kpss number-4
exam.ydt number-5
exam.ales number-6
exam.sat number-1
exam.ielts number-2
exam.toefl number-3
exam.gcse number-4
exam.gre number-5
exam.yks school
exam.license car
"""
m = dict(x.split() for x in ICONS.strip().splitlines())
src=open('Sources/KursuCore/Topics.swift').read()
Q=r'"((?:[^"\\]|\\.)*)"'
out=[];cur=None
for l in src.splitlines():
    a=re.search(r'Topic\(id: '+Q+', icon: '+Q+r', color: 0x(\w+), tr: '+Q+', en: '+Q,l)
    if a: cur={'id':a[1],'icon':m[a[1]],'color':'#'+a[3],'tr':a[4],'en':a[5],'subs':[]};out.append(cur);continue
    b=re.match(r'\s+s\('+', '.join([Q]*6)+r'\)',l)
    if b: cur['subs'].append({'id':b[1],'icon':m[b[1]],'tr':b[3],'en':b[4],'qtr':b[5],'qen':b[6]})
print(len(out),sum(len(t['subs']) for t in out))
open('web/topics.js','w').write("// Mac uygulamasındaki Topics.swift ile aynı konu ağacı.\n(typeof module==='object'?module:{}).exports=globalThis.TOPICS=[\n"+',\n'.join(json.dumps({k:v for k,v in t.items() if k!='subs'},ensure_ascii=False)[:-1]+', "subs": [\n'+',\n'.join('  '+json.dumps(s,ensure_ascii=False) for s in t['subs'])+']}' for t in out)+"\n];\n")

f=open('Sources/KursuCore/EducationFilter.swift').read()
words={}
for name in ('strongWords','weakWords','hardNo','softNo'):
    s=f[f.index('let '+name):]; s=s[s.index('= [')+3:]; s=s[:s.index('\n    ]')]
    words[name]=re.findall(Q,s)
r=open('Sources/KursuCore/TopicRanker.swift').read(); s=r[r.index('filler: Set = [')+15:]
words['filler']=re.findall(Q,s[:s.index(']')])
open('web/words.js','w').write("// Süzgeç sözcükleri. Kaynağı EducationFilter.swift; elle değiştirme, scripts/ortak.py üretir.\n(typeof module==='object'?module:{}).exports=globalThis.WORDS="+json.dumps(words,ensure_ascii=False).replace('], "','],\n"')+";\n")
print({k:len(v) for k,v in words.items()})

# Mac uygulaması da aynı simgeleri kullanır: Sources/Kursu/Icons.swift
js=open('web/icons.js').read(); svg=json.loads(js[js.index('{'):js.rindex('}')+1].replace(',\n}','\n}'))
ui='layout-grid info-circle layout-sidebar-right alert-triangle player-play refresh notes circle-check heart heart-filled bookmark bookmark-filled playlist users user-circle settings plus star search arrow-left folder folder-plus dots-vertical trash x player-pause arrows-shuffle check history chevron-right'.split()
svg['picture-in-picture']='<path d="M11 19h-6a2 2 0 0 1 -2 -2v-10a2 2 0 0 1 2 -2h14a2 2 0 0 1 2 2v4"/><path d="M14 14m0 1a1 1 0 0 1 1 -1h5a1 1 0 0 1 1 1v3a1 1 0 0 1 -1 1h-5a1 1 0 0 1 -1 -1z"/>'
ui.append('picture-in-picture')
names=sorted({v for v in m.values() if not v.startswith('t:')}|{n for n in ui if n in svg}); eksik=[n for n in ui if n not in svg]
if eksik: print('eksik simge:',eksik)
esc=lambda s:json.dumps(s,ensure_ascii=False)
open('Sources/Kursu/Icons.swift','w').write("// scripts/ortak.py üretir, elle değiştirme. Simgeler: Tabler Icons, MIT lisansı, Paweł Kuna. https://tabler.io/icons\nenum IconData {\n    static let topics: [String: String] = [\n"+'\n'.join(f'        {esc(k)}: {esc(v)},' for k,v in m.items())+"\n    ]\n    static let paths: [String: String] = [\n"+'\n'.join('        '+esc(n)+': '+esc(re.sub(r'<path stroke="none" d="M0 0h24v24H0z" fill="none"/>','',svg[n]))+',' for n in names)+"\n    ]\n}\n")
print('simge:',len(names))
