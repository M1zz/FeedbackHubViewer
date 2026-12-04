import json,sys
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
# 글자 색: 종이 · 카드 · 옅은 칩 바탕 모두
P={
 'Seal':     ('#A8241C','#761812','#F0705F','#FAB2A8'),
 'Vermilion':('#A82A18','#761C10','#FF7A5F','#FFA896'),
 'Ochre':    ('#904408','#683006','#F0A057','#F7C493'),
 'Pine':     ('#296536','#17421F','#6CCB84','#9BDDAB'),
 'Gilt':     ('#715600','#4F3D00','#E8BF3A','#F2D77A'),
}
out={}
for k,v in P.items():
    r={}
    for i,m in enumerate(M):
        bgs=['#F5F2E8','#FFFFFF','#F2F2F7','#EAE7DD'] if i<2 else ['#171719','#1C1C1E','#2C2C2E','#000000']
        bgs=bgs+[mix(v[i],bgs[0],0.15)]
        r[m]=round(min(cr(v[i],b) for b in bgs),2)
    out[k]=r; print(k,r)
On={'light':'#FFFFFF','lightHC':'#FFFFFF','dark':'#1F0705','darkHC':'#1F0705'}
r={m:round(cr(On[m],P['Seal'][i]),2) for i,m in enumerate(M)}; out['OnSeal']=r; print('OnSeal',r)
json.dump(out,open(sys.argv[1],'w'),ensure_ascii=False)
