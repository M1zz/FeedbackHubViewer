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
# 글자 · 선으로 쓰는 색: 실제 바탕(종이, 회색 칩, 반투명 칩, 자기 색 0.2 깔린 칩) 대비
TEXT={
 'Ink':  ('#1D54B5','#133777','#78A2EA','#C8D9F6'),
 'Check':('#B04A00','#883900','#FF9530','#FFB574'),
 'Stop': ('#A7251D','#6F1813','#FF7166','#FFCCC8'),
}
TINT={'Ink':True,'Check':False,'Stop':True}
# 흰(또는 OnInk) 글자 · 아이콘이 올라가는 꽉 찬 바탕
FILL={
 'Go':      ('#1B7A3A','#135A2A','#1B7A3A','#135A2A','#FFFFFF'),
 'StopFill':('#C42B22','#951E17','#C42B22','#951E17','#FFFFFF'),
}
ONINK=('#FFFFFF','#FFFFFF','#0A1A33','#0A1A33')
out={}
for k,v in TEXT.items():
    r={}
    for i,m in enumerate(M):
        bgs=['#FFFFFF','#F2F2F7'] if i<2 else ['#000000','#1C1C1E','#252527']
        if TINT[k]: bgs+= [mix(v[i],'#F2F2F7' if i<2 else '#1C1C1E',0.2)]
        r[m]=round(min(cr(v[i],b) for b in bgs),2)
    out[k]=r; print(k,r)
for k,v in FILL.items():
    r={m:round(cr(v[4],v[i]),2) for i,m in enumerate(M)}; out[k]=r; print(k,'white on',r)
    # 꽉 찬 단추가 바탕과 구분되는지(그래픽 3:1 참고)
    print('  vs bg',{m:round(cr(v[i],'#FFFFFF' if i<2 else '#000000'),2) for i,m in enumerate(M)})
out['OnInk']={m:round(cr(ONINK[i],TEXT['Ink'][i]),2) for i,m in enumerate(M)}; print('OnInk',out['OnInk'])
json.dump(out,open('/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/palette/chogyeon_cr.json','w'))
