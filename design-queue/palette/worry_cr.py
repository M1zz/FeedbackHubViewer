import json
def lum(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def cr(a,b):
    la,lb=lum(a),lum(b); return (max(la,lb)+0.05)/(min(la,lb)+0.05)
def mix(fg,bg,a):
    f=[int(fg[1:][i:i+2],16) for i in (0,2,4)]; b=[int(bg[1:][i:i+2],16) for i in (0,2,4)]
    return '#'+''.join('%02X'%round(f[i]*a+b[i]*(1-a)) for i in range(3))
M=['light','lightHC','dark','darkHC']
# 앱은 늘 다크(아스팔트). 라이트 칸 = 다크 값, 라이트 고대비 = 다크 고대비 값.
ASPHALT={'n':'#1A1C21','hc':'#111216'}; RAISED={'n':'#292B33','hc':'#24262D'}
def bgs(hc): k='hc' if hc else 'n'; return [ASPHALT[k],RAISED[k]]
TEXT={  # 아스팔트 · 올린 칸 위 글자
 'LaneYellow':('#FFCC38','#FFD966'),
 'ReadyGreen':('#4FD18B','#8AE3B2'),
 'Cone':('#FF9548','#FFBC8A'),
 'BrakeLight':('#FF7A6E','#FFAEA6'),
}
FILL={  # (바탕, 글자)
 'LaneYellow+OnLane':(('#FFCC38','#21212A'),('#FFD966','#0E0F12')),
 'ReadyGreen+OnLane':(('#4FD18B','#21212A'),('#8AE3B2','#0E0F12')),
 'SignBlue+white':(('#2563D0','#FFFFFF'),('#1A4CA8','#FFFFFF')),
 'Ticket+Ink':(('#FAF5E6','#21212A'),('#FFFBF0','#0E0F12')),
}
out={}
for k,(n,h) in TEXT.items():
    r={}
    for i,m in enumerate(M):
        hc=m.endswith('HC'); v=h if hc else n
        b=bgs(hc)
        r[m]=round(min(cr(v,x) for x in b),2)
    out[k]=r; print(k,r)
for k,(n,h) in FILL.items():
    r={m:round(cr(*(h if m.endswith('HC') else n)),2) for m in M}; out[k]=r; print(k,r)
# 칩: 흰 글자 위 색 25% (올린 칸 위)
for k,(n,h) in {**TEXT,'SignBlue':('#2563D0','#1A4CA8')}.items():
    print('chip',k,round(cr('#FFFFFF',mix(n,RAISED['n'],0.25)),2),round(cr('#FFFFFF',mix(h,RAISED['hc'],0.25)),2))
json.dump(out,open(__file__.replace('.py','.json'),'w'),ensure_ascii=False)
