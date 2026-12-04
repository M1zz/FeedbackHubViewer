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
# 글자: 앱 바탕 위
TEXT={'Projector':('#1B63D6','#1B479E','#6095E9','#A3C2F2'),
      'Lamp':('#B5440A','#872D0A','#FF9F43','#FFBE80'),
      'Ready':('#237933','#155722','#51CF66','#8AE399')}
# 흰(또는 OnProjector) 글자의 바탕
FILL={'Projector':(('#1B63D6','#FFFFFF'),('#1B479E','#FFFFFF'),('#6095E9','#040F20'),('#A3C2F2','#040F20')),
      'LampFill':(('#B5440A','#FFFFFF'),('#872D0A','#FFFFFF'),('#B5440A','#FFFFFF'),('#872D0A','#FFFFFF')),
      'ReadyFill':(('#237933','#FFFFFF'),('#155722','#FFFFFF'),('#237933','#FFFFFF'),('#155722','#FFFFFF'))}
# 카메라·사진 위(검은 반투명 바탕) — 가장 밝은 경우: 흰 사진 위 검정 40%
ONDARK={'LampOnDark':('#FFB273','#FFE7D6'),'ReadyOnDark':('#74DE8C','#D1F4DD'),'Laser':('#FFD60A','#FFEB97')}
out={}
for k,v in TEXT.items():
    r={}
    for i,m in enumerate(M):
        bgs=['#FFFFFF','#F2F2F7'] if i<2 else ['#000000','#1C1C1E','#2C2C2E']
        bgs+= [mix(v[i],bgs[0],0.12)]
        r[m]=round(min(cr(v[i],b) for b in bgs),2)
    out[k]=r
for k,v in FILL.items():
    out[k if k!='Projector' else 'OnProjector']={m:round(cr(v[i][0],v[i][1]),2) for i,m in enumerate(M)}
cam=mix('#000000','#808080',0.4)  # 회색 사진 위 검정 40% 캡슐
for k,(n,h) in ONDARK.items():
    out[k]={'light':round(cr(n,cam),2),'lightHC':round(cr(h,cam),2),'dark':round(cr(n,cam),2),'darkHC':round(cr(h,cam),2)}
for k,v in out.items(): print(k,v)
json.dump(out,open('/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/palette/slidesnap_cr.json','w'))
