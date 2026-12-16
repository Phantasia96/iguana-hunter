# 由 game.js 共用的部分加上 src/fps-*.js 組成 fps.js
import re,sys
L=open('game.js').read().split('\n')
def sec(a,b):  # 1-based inclusive line ranges located by markers
    return '\n'.join(L[a-1:b])
def find(prefix,start=0):
    for i,l in enumerate(L):
        if i>=start and l.startswith(prefix):return i+1
    raise SystemExit('marker not found: '+prefix)
A=sec(find('/* ================= 數字格式'),find('/* ================= 渲染器與場景')-1)
A=A.replace("const KEY='iguanaHunter3d.v1',OLD='iguanaHunter.v1';","const KEY='iguanaHunterFPS.v1',OLD='iguanaHunterFPS.none';")
A=A.replace("opt:{snd:1,shd:1}","opt:{snd:1,shd:1,sens:1}")
B=sec(find('/* 共用幾何與材質 */'),find('/* ================= 場景地形')-1)
C=sec(find('/* ================= 綠鬣蜥'),find('function spawnIg(')-1)
C=C.replace('let igs=[],hitboxes=[];','let igs=[];')
D=sec(find('/* ================= 飄字'),find('/* ================= 獵人單位')-1)
E=sec(find('/* ================= 獵人單位'),find('const FENCE_X')-1)
F=sec(find('/* ================= 介面面板'),find('/* 設定 */')-1)
F='\n'.join(l for l in F.split('\n') if not l.startswith('function clearField('))
G=sec(find('/* ================= 劇情'),find('/* ================= 主迴圈')-1)
for a,b in [('看到在爬的就點下去，用網子把牠抓起來。','看到在爬的就靠過去，按滑鼠左鍵揮網子把牠抓起來。牠們很怕人，靠太近會逃，要用 Shift 衝刺追上去。'),
            ('存夠了，就到右邊的「獵人」分頁找幫手。','存夠了，按 Tab 打開管理選單找幫手。'),
            ('牠們皮比較硬，要多點幾下才抓得到。','牠們力氣比較大，要多揮幾下才抓得到。'),
            ('打開右邊的「獵人」分頁，請人來幫忙吧。','按 Tab 打開管理選單，請人來幫忙吧。')]:
    assert a in G,a; G=G.replace(a,b)
P=[open('src/fps-%d.js'%i).read() for i in (1,2,3)]
out="/* 綠鬣蜥獵人：第一人稱版（由 src/build_fps.py 產生，請改 src/ 與 game.js） */\n(()=>{\n'use strict';\nconst T=THREE;\nconst $=s=>document.querySelector(s);\nconst rnd=(a,b)=>a+Math.random()*(b-a);\nconst clamp=(v,a,b)=>Math.max(a,Math.min(b,v));\n"
out+='\n'.join([A,P[0],B,C,D,E,P[1],F,G,P[2]])
open('fps.js','w').write(out)
print('ok',len(out))
