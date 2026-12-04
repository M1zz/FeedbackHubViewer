import json
def lum(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def cr(a,b):
    la,lb=lum(a),lum(b); return round((max(la,lb)+0.05)/(min(la,lb)+0.05),2)
# 밤 바탕 (표준 / 고대비)
SURF={'Night':('#232323','#141414'),'NightCard':('#41464D','#2E3238'),'NightTile':('#2D3135','#1F2226')}
SYS=('#000000','#1C1C1E','#2C2C2E')
# 글자 역할: (표준, 고대비) — 밝은/어두운 모드 같은 값 (판이 늘 밤색)
TXT={'Heart':('#FF9AAF','#FFC2CF'),'Star':('#FFD35C','#FFE59E'),'Glow':('#FFA867','#FFCBA3'),
     'Fresh':('#6EDC8A','#A6EBB6'),'Whisper':('#B4B8BF','#D3D6DB')}
out={}
for k,(n,h) in TXT.items():
    bn=[s[0] for s in SURF.values()]+list(SYS); bh=[s[1] for s in SURF.values()]+list(SYS)
    a=min(cr(n,b) for b in bn); b=min(cr(h,x) for x in bh)
    out[k]={'light':a,'lightHC':b,'dark':a,'darkHC':b}; print(k,out[k])
# 꽉 찬 단추: 분홍 바탕 + 아주 어두운 글자
for fill,hc in (('#FF9AAF','#FFC2CF'),):
    r={'light':cr('#2A0710',fill),'lightHC':cr('#2A0710',hc)}; r['dark']=r['light']; r['darkHC']=r['lightHC']; out['OnHeart']=r; print('OnHeart',r)
# white on surfaces
for k,(n,h) in SURF.items(): print(k,'white',cr('#FFFFFF',n),cr('#FFFFFF',h),'gray8E',cr('#8E8E93',n))
json.dump(out,open('/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/palette/jujob_cr.json','w'))
