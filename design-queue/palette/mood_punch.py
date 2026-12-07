from PIL import Image
R='/Users/hyunholee/Documents/workspace/Auto/펀칭/'
im=Image.open(R+'docs/screenshots/raw/ko/07-tags.png').convert('RGB'); im.resize((460,int(460*im.height/im.width))).save('../site/img/app17-now-box.jpg',quality=82)
K='#141216'; W='#FBF8F2'; O='#F08A3C'; INK='#2A2140'; SUB='#A29CA8'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
OUT='filter:drop-shadow(1.5px 0 0 #fff) drop-shadow(-1.5px 0 0 #fff) drop-shadow(0 1.5px 0 #fff) drop-shadow(0 -1.5px 0 #fff)'
def pack(name,n,ems,on=False):
    head=f'background:{O};color:#fff' if on else f'background:{W};color:{INK};border-bottom:1px dashed #CFC8BC'
    st=''.join(f'<span style="font-size:22px;line-height:1;{OUT}">{e}</span>' for e in ems)
    return f'''<div style="background:#E9E4DA;border-radius:4px;overflow:hidden"><div style="{head};padding:6px 8px 7px;text-align:center">
<i style="display:block;width:22px;height:6px;border-radius:3px;background:{K};margin:0 auto 5px"></i><b style="font-size:12px;display:block">{name}</b>
<small style="font-size:9.5px;opacity:.85">{"여기에 모으는 중 · " if on else ""}{n}장</small></div>
<div style="display:grid;grid-template-columns:repeat(3,1fr);gap:6px 2px;padding:9px 6px 10px;justify-items:center">{st}</div></div>'''
def box():
    return f'''<div class="phone mp-ph" style="height:480px!important;background:{K};color:#fff">{SB}
<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><span style="color:{SUB}">‹</span><b style="font-size:15px">수집함</b><span style="color:{SUB};font-size:14px">⌕ &nbsp;＋</span></div>
<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:14px 14px 0">{pack('일상 스티커',12,'🐶🐱🍩🧁🐕🍦',True)}{pack('카페 기록',3,'☕🍡🍪')}{pack('산책길',7,'🌳🦆🌼🐿️🍂🪨')}
<div style="border:1.5px dashed #5A5560;border-radius:4px;display:flex;align-items:center;justify-content:center;color:{SUB};font-size:12px;min-height:90px">＋ 새 묶음</div></div>
<div style="position:absolute;left:14px;right:14px;bottom:14px"><div class="btn" style="border:1.5px solid #fff;border-radius:4px">지도에서 보기</div></div></div>'''
FIG='margin:0;flex:none;width:230px;max-width:100%'
li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in [
 '레퍼런스는 <b>문구점 걸이에 걸린 스티커 묶음</b>입니다. 수집함마다 걸이 구멍이 뚫린 머리띠와, 그 아래 흰 테두리로 오려 낸 스티커가 보입니다.',
 '지금은 색 카드에 사진이 겹쳐 있어 무엇이 몇 장 들었는지 알기 어렵습니다. 묶음은 <b>안에 든 스티커를 그대로</b> 보여 줍니다.',
 '<b>주황 머리띠 = 지금 찍으면 여기에 모이는 묶음</b>입니다. 작은 빨간 "모으는 중" 딱지를 대신합니다. 주황은 아이콘의 색입니다.',
 '검색 칸과 #음식 · #강아지 · #고양이 칩 줄을 위쪽 돋보기 하나로 접습니다. 누르면 찾기와 갈래가 나옵니다. 오른쪽 위 단추 셋(지도 · 더하기 · 사진에서 가져오기)은 돋보기와 더하기 둘로 줄이고, 지도는 아래 단추로 내립니다.',
 '걸리는 점: 스티커가 많은 묶음은 앞의 여섯 장만 보입니다. 사진에서 가져오기는 더하기 안으로 들어가 한 번 더 눌러야 합니다.'])
out=f'''<h4 class="p2">수집함 시안 · 문구점 스티커 걸이</h4>
<p class="lead" style="margin:4px 0 10px">첫 장(고르기)은 좋다고 하셔서 그대로 두고, <b>수집함만</b> 다시 그렸습니다. 아이콘은 그대로입니다.</p>
<div class="mbs" style="grid-template-columns:1fr"><article class="mb"><h4>수집함</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start">
<figure style="{FIG}"><img src="img/app17-now-box.jpg" alt="지금 수집함" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure>
<figure style="{FIG}">{box()}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure>
<ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div>
<button class="mb-pick" data-mood="go" data-name="수집함: 문구점 스티커 걸이" style="margin-top:12px">이 안으로 할게요</button></article></div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_punch.html','w').write(out); print(len(out))
