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
# 글자 색: 흰/회색 바탕, 다크 바탕, 그리고 자기 15% 바탕(설정 열기 단추) 위
TEXT={
 'Bell':  ('#A84500','#743000','#FF9A3D','#FFBB7A'),
 'Ready': ('#1B7030','#135224','#4FD271','#8BE5A2'),
 'Warn':  ('#B8261C','#8A1C14','#FF8278','#FFB3AD'),
}
# 아이콘만(3:1 / HC 4.5:1)
ICON={'Star':('#B07400','#8A5A00','#FFC23D','#FFD47A')}
# 흰 글자(또는 어두운 글자)가 올라가는 바탕
FILL={'Bell+OnBell':(('#A84500','#FFFFFF'),('#743000','#FFFFFF'),('#FF9A3D','#1F0D00'),('#FFBB7A','#1F0D00')),
      'Brass':(('#8A5A00','#FFFFFF'),('#6B4600','#FFFFFF'),('#8A5A00','#FFFFFF'),('#6B4600','#FFFFFF'))}
out={}
for k,v in TEXT.items():
    r={}
    for i,m in enumerate(M):
        bgs=['#FFFFFF','#F2F2F7'] if i<2 else ['#1C1C1E','#2C2C2E','#000000']
        bgs=bgs+[mix(v[i],bgs[0],0.15)]
        r[m]=round(min(cr(v[i],b) for b in bgs),2)
    out[k]=r; print(k,r)
for k,v in ICON.items():
    r={}
    for i,m in enumerate(M):
        bgs=['#FFFFFF','#F2F2F7'] if i<2 else ['#1C1C1E','#2C2C2E','#000000']
        r[m]=round(min(cr(v[i],b) for b in bgs),2)
    out[k]=r; print(k,r,'(아이콘)')
for k,v in FILL.items():
    r={m:round(cr(v[i][0],v[i][1]),2) for i,m in enumerate(M)}; out[k]=r; print(k,r)
json.dump(out,open(__file__.replace('.py','.json'),'w'),ensure_ascii=False)
