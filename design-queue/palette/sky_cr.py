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
# text roles: on page backgrounds (and their own 12% tint)
T={'Noon':('#1D5FA6','#143F6B','#86BEF0','#BEDDF8'),
   'Dusk':('#A3410C','#6E2B07','#F7A46C','#FFD0B2'),
   'Clear':('#176B51','#0E4A37','#66D4AB','#A6EAD0')}
OnSky=('#FFFFFF','#FFFFFF','#071526','#071526')
Bubble=('#1D5FA6','#143F6B','#1D5FA6','#143F6B')
out={}
for k,v in T.items():
    r={}
    for i,m in enumerate(M):
        bgs=['#FFFFFF','#F2F2F7'] if i<2 else ['#1C1C1E','#2C2C2E','#000000']
        bgs=bgs+[mix(v[i],bgs[0],0.12),mix(v[i],bgs[1],0.12)]
        r[m]=round(min(cr(v[i],b) for b in bgs),2)
    out[k]=r; print(k,r)
out['OnSky(한낮 위)']={m:round(cr(OnSky[i],T['Noon'][i]),2) for i,m in enumerate(M)}
out['OnSky(맑음 위)']={m:round(cr(OnSky[i],T['Clear'][i]),2) for i,m in enumerate(M)}
out['Bubble']={m:round(cr('#FFFFFF',Bubble[i]),2) for i,m in enumerate(M)}
for k in list(out)[3:]: print(k,out[k])
json.dump(out,open(sys.argv[0].replace('.py','.json'),'w'),ensure_ascii=False)
