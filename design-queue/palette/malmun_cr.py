def lum(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def cr(a,b):
    la,lb=lum(a),lum(b); return (max(la,lb)+0.05)/(min(la,lb)+0.05)
def mix(fg,bg,a):
    f=[int(fg[1:][i:i+2],16) for i in (0,2,4)]; b=[int(bg[1:][i:i+2],16) for i in (0,2,4)]
    return '#'+''.join('%02X'%round(f[i]*a+b[i]*(1-a)) for i in range(3))
P={
 'Nila':  ('#3B4CCA','#2D3AA6','#8C9EFF','#B3BFFF'),
 'Daun':  ('#1C7431','#145724','#5BD27A','#93E5A8'),
 'Sogan': ('#AC460E','#83340A','#FFA25C','#FFC496'),
 'Kunyit':('#835C00','#604300','#F5C04A','#FFD98A'),
 'Cabai': ('#BF241D','#901A15','#FF8077','#FFAAA4'),
}
FILL={'NilaFill':('#3B4CCA','#2D3AA6','#4255D6','#3343BB'),'DaunFill':('#1C7431','#145724','#1C7431','#145724'),'CabaiFill':('#BF241D','#901A15','#BF241D','#901A15')}
out={}
for k,v in P.items():
    r={}
    for i,mode in enumerate(['light','lightHC','dark','darkHC']):
        bgs=['#FFFFFF','#F2F2F7'] if i<2 else ['#1C1C1E','#2C2C2E','#000000']
        bgs=bgs+[mix(v[i],bgs[0],0.12)]
        r[mode]=round(min(cr(v[i],b) for b in bgs),2)
    out[k]=r; print(k,r)
for k,v in FILL.items():
    r={m:round(cr('#FFFFFF',v[i]),2) for i,m in enumerate(['light','lightHC','dark','darkHC'])}; out[k]=r; print(k,r)
import json; json.dump(out,open('/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/palette/malmun_cr.json','w'))
