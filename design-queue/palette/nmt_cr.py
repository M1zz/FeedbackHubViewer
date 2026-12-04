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
P={
 'Cue':     ('#076A8C','#044D66','#22D3EE','#7AEBFA'),
 'Downbeat':('#B0241F','#861A15','#FF7A70','#FFB0A8'),
 'OnMark':  ('#196B2F','#0F4E21','#4ADE80','#8EF0B0'),
}
INK=('#FFFFFF','#FFFFFF','#06161C','#06161C')
out={}
for k,v in P.items():
    r={}
    for i,m in enumerate(M):
        bgs=['#FFFFFF','#F2F2F7'] if i<2 else ['#1C1C1E','#2C2C2E','#000000']
        bgs=bgs+[mix(v[i],bgs[0],0.15)]
        r[m]={'text':round(min(cr(v[i],b) for b in bgs),2),'ink':round(cr(v[i],INK[i]),2)}
    out[k]=r; print(k,r)
json.dump(out,open(__file__.replace('.py','.json'),'w'),ensure_ascii=False)
