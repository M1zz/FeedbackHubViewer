import json
def lum(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def cr(a,b):
    la,lb=lum(a),lum(b); return (max(la,lb)+0.05)/(min(la,lb)+0.05)
M=['light','lightHC','dark','darkHC']
TEXT={
 'Ink':     ('#1F4068','#162E4C','#89BDF1','#B8D8F8'),
 'Caution': ('#9A4A0E','#723508','#F0A65E','#FFCB9A'),
 'Approved':('#22703A','#185129','#6CCB87','#A4E4B4'),
 'Rejected':('#B3261E','#8A1C16','#FF8A80','#FFB7AF'),
}
FILL={  # 흰 글자(또는 OnInk)를 얹는 바탕
 'PaidSeal':('#2D5A94','#1F4673','#2D5A94','#1F4673'),
 'FreeSeal':('#22703A','#185129','#22703A','#185129'),
 'CTCSeal': ('#6A3E9C','#52307A','#6A3E9C','#52307A'),
 'Stamp':   ('#B3261E','#8A1C16','#B3261E','#8A1C16'),
}
ONINK=('#FFFFFF','#FFFFFF','#08111C','#000000')
out={}
for k,v in TEXT.items():
    r={}
    for i,m in enumerate(M):
        bgs=['#FFFFFF','#F2F2F7'] if i<2 else ['#1C1C1E','#2C2C2E','#000000']
        r[m]=round(min(cr(v[i],b) for b in bgs),2)
    out[k]=r; print(k,r)
for k,v in FILL.items():
    r={m:round(cr('#FFFFFF',v[i]),2) for i,m in enumerate(M)}; out[k]=r; print(k,r)
out['OnInk']={m:round(cr(ONINK[i],TEXT['Ink'][i]),2) for i,m in enumerate(M)}; print('OnInk',out['OnInk'])
json.dump(out,open('coaching_cr.json','w'))
