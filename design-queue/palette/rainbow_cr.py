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
P={
 'PrismBlue':  ('#0060C7','#00438F','#5AA9FF','#8CC4FF'),
 'SunsetOrange':('#AA4407','#7C2F04','#FFA552','#FFC48A'),
 'MeadowGreen':('#1C7431','#12521F','#4FD072','#8BE3A3'),
}
FILL={'PrismFill':('#0060C7','#00438F','#0A6BD6','#0052AD')}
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
json.dump(out,open(sys.argv[1],'w'))
