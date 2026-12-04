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
# 바탕: 양피지 미색 · 따뜻한 미색 · 그 위 카드 / 검정 · 그을린 검정 · 카드
BG={'light':['#F7F1E6','#F2EBDE','#E9E1D3'],'dark':['#000000','#140F0A','#221D18']}
P={
 'Ember':  {'light':'#9C4310','lightHC':'#71300A','dark':'#FF8033','darkHC':'#FFA66B'},
 'Scorch': {'light':'#B0222E','lightHC':'#7E1420','dark':'#FF6E7A','darkHC':'#FFA3AB'},
 'Sprout': {'light':'#17662F','lightHC':'#0E4A21','dark':'#4DC76B','darkHC':'#8BE09F'},
 'OnEmber':{'light':'#FFFBF5','lightHC':'#FFFFFF','dark':'#000000','darkHC':'#000000'},
}
out={}
for k in ['Ember','Scorch','Sprout']:
    out[k]={m:round(min(cr(P[k][m],b) for b in BG[m[:-2] if m.endswith('HC') else m]),2) for m in M}
out['OnEmber']={m:round(cr(P['OnEmber'][m],P['Ember'][m]),2) for m in M}
out['Ember-vs-Scorch(색 차이 참고)']={m:round(cr(P['Ember'][m],P['Scorch'][m]),2) for m in M}
# 닫기 캡슐: 불씨 85% 위 글자
out['OnEmber@85%']={m:round(cr(P['OnEmber'][m],mix(P['Ember'][m],BG['light' if m.startswith('light') else 'dark'][1],0.85)),2) for m in M}
for k,v in out.items(): print(k,v)
json.dump({'palette':P,'contrast':out},open(__file__.replace('.py','.json'),'w'),ensure_ascii=False,indent=1)
