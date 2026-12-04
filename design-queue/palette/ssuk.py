import json,sys
def lum(h):
    h=h.lstrip('#');c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def cr(a,b):
    la,lb=lum(a),lum(b);return (max(la,lb)+0.05)/(min(la,lb)+0.05)
def mix(fg,bg,a):
    f=[int(fg[i:i+2],16) for i in (1,3,5)];b=[int(bg[i:i+2],16) for i in (1,3,5)]
    return '#'+''.join('%02X'%round(f[i]*a+b[i]*(1-a)) for i in range(3))
BG={'light':['#FFFFFF','#F2F2F7'],'lightHC':['#FFFFFF','#F2F2F7'],'dark':['#1C1C1E','#000000'],'darkHC':['#2C2C2E','#000000']}
P={
 'Sprout':  {'light':'#1A774B','lightHC':'#135536','dark':'#3DC486','darkHC':'#94EBBF'},
 'Leaf':    {'light':'#2A7A2F','lightHC':'#1D5A22','dark':'#5FD068','darkHC':'#95E39B'},
 'Coin':    {'light':'#B04A00','lightHC':'#843600','dark':'#FFA552','darkHC':'#FFC48D'},
 'Berry':   {'light':'#C42B30','lightHC':'#931E22','dark':'#FF7D7A','darkHC':'#FFC4C1'},
 'Piggy':   {'light':'#1F63D1','lightHC':'#164A9E','dark':'#6DA8FF','darkHC':'#BAD7FF'},
 'Plum':    {'light':'#8A3FC4','lightHC':'#672D95','dark':'#C99BFF','darkHC':'#E8D6FF'},
 'Grape':   {'light':'#4F4CC9','lightHC':'#3A379A','dark':'#9C9AFF','darkHC':'#D6D5FF'},
}
ON={'light':'#FFFFFF','lightHC':'#FFFFFF','dark':'#08200F','darkHC':'#08200F'}
out={}
ok=True
for r,v in P.items():
    out[r]={}
    for m,c in v.items():
        need=7 if 'HC' in m else 4.5
        vals=[cr(c,b) for b in BG[m]]+[cr(c,mix(c,BG[m][0],0.1))]
        fill=cr(ON[m],c)
        mn=min(vals); out[r][m]=round(mn,2)
        flag='' if mn>=need and fill>=need else ' <<'
        if flag: ok=False
        print(f'{r:7}{m:8}{c} text {mn:5.2f} onFill {fill:5.2f}{flag}')
json.dump(out,open(sys.argv[1] if len(sys.argv)>1 else '/dev/null','w'))
print('ALL OK' if ok else 'FAIL')
