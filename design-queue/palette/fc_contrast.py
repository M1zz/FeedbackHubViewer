def L(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def cr(a,b):
    a,b=L(a),L(b); return (max(a,b)+.05)/(min(a,b)+.05)
def mix(fg,bg,a):
    f=[int(fg[i:i+2],16) for i in (1,3,5)]; g=[int(bg[i:i+2],16) for i in (1,3,5)]
    return '#'+''.join('%02X'%round(x*a+y*(1-a)) for x,y in zip(f,g))
BG={'light':['#F2F2F7','#FFFFFF'],'lightHC':['#F2F2F7','#FFFFFF'],'dark':['#000000','#1C1C1E'],'darkHC':['#000000','#242426']}
P={
 'Brass':   dict(light='#76590F',lightHC='#4E3A06',dark='#D9B44A',darkHC='#EBCB6E'),
 'OnBrass': dict(light='#FFFFFF',lightHC='#FFFFFF',dark='#1E1806',darkHC='#000000'),
 'Mahogany':dict(light='#9A3D0C',lightHC='#6B2906',dark='#F59A5B',darkHC='#FFC9A3'),
 'Acquit':  dict(light='#246A32',lightHC='#174D23',dark='#6FD07F',darkHC='#9BE3A6'),
 'Crimson': dict(light='#B02028',lightHC='#7C141A',dark='#FF8A80',darkHC='#FFC2BC'),
}
import json,sys
res={}
for k,v in P.items():
    res[k]={}
    for m,c in v.items():
        if k=='OnBrass':
            x=cr(c,P['Brass'][m])
        else:
            # worst of: plain bgs, and 14% tint of itself over card bg (badges)
            bgs=BG[m]+[mix(c,BG[m][1],0.14),mix(c,BG[m][0],0.14)]
            x=min(cr(c,b) for b in bgs)
            if k=='Brass' and m.startswith('light'): x=min(x,cr('#FFFFFF',c))
        need=7 if m.endswith('HC') else 4.5
        res[k][m]=round(x,2); flag='' if x>=need else ' <-- FAIL'
        print(k,m,c,round(x,2),flag)
T={'Docket':['#2C4A86','#3A3F8C'],'Siren':['#B3261E','#A3450D'],'Summons':['#7B3F20','#5E2C16'],'Casebook':['#2F5D46','#1F4434'],'Study':['#7D5F11','#5F480B']}
for k,(a,b) in T.items():
    print('tile',k,round(cr('#FFFFFF',a),2),round(cr('#FFFFFF',b),2),'sub88%',round(cr(mix('#FFFFFF',a,0.88),a),2),'HC',round(cr('#FFFFFF',mix('#000000',a,0.3)),2))
json.dump({'roles':res,'tiles':{k:[round(cr('#FFFFFF',a),2),round(cr('#FFFFFF',b),2)] for k,(a,b) in T.items()}},open(sys.argv[1] if len(sys.argv)>1 else '/dev/null','w'))
