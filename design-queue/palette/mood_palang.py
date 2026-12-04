import base64, io
from PIL import Image
ic=Image.open('/Users/hyunholee/Documents/workspace/Auto/팔랑북/RotoscopeiPad/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
ST='#1B1840'; ST2='#2A2660'; CY='#3CCBE6'; GH='#B08A66'; PA='#FFFDF7'; INK='#14122E'
W=330
def pad(body,bg): return f'<div style="width:100%;aspect-ratio:3/4;border:5px solid #1A1A1A;border-radius:18px;background:{bg};position:relative;overflow:hidden;box-sizing:border-box;font-size:11px">{body}</div>'
def card(inner='',w=58,h=44,extra=''): return f'<span style="flex:none;width:{w}px;height:{h}px;border-radius:9px;background:{PA};display:flex;align-items:center;justify-content:center;position:relative;{extra}">{inner}</span>'
def lab(g): return f'<div style="padding:9px 12px 4px;font-size:15px;line-height:1">{g}</div>'
def home():
    mine=card(f'<b style="font-size:26px;color:{CY}">+</b>',74,58,f'background:transparent;box-shadow:inset 0 0 0 2px {CY};')+''.join(card(f'<span style="font-size:26px">{e}</span>',74,58) for e in ['🚀','🐟','🐰'])
    tm=''.join(card(f'<span style="font-size:19px;filter:grayscale(1) opacity(.7)">{e}</span>'+(f'<i style="position:absolute;right:3px;bottom:3px;font-style:normal;font-size:8px;background:{ST};color:#fff;border-radius:50%;width:13px;height:13px;display:flex;align-items:center;justify-content:center">🔒</i>' if i>2 else ''),56,46,'opacity:.5;' if i>2 else '') for i,e in enumerate(['⚽','🐇','🌷','🐦','🐠','🦋','🚗','🚀','🐸','🎐']))
    vid=''.join(f'<span style="flex:1;height:38px;border-radius:19px;background:{ST2};display:flex;align-items:center;justify-content:center;font-size:17px">{e}</span>' for e in ['📷','🎞️','🔗'])
    return pad(f'''<div style="display:flex;justify-content:flex-end;padding:8px 10px 0;color:#C9C6F0;font-size:14px">⚙︎</div>
{lab('🖍️')}<div style="display:flex;gap:7px;padding:0 12px;overflow:hidden">{mine}</div>
{lab('✨')}<div style="display:flex;flex-wrap:wrap;gap:6px;padding:0 12px">{tm}</div>
{lab('🎬')}<div style="display:flex;gap:7px;padding:0 12px">{vid}</div>''',f'radial-gradient(circle at 50% 0,{ST2},{ST} 70%)')
def canvas():
    dot=lambda c,sel=False: f'<i style="width:15px;height:15px;border-radius:50%;background:{c};{"box-shadow:0 0 0 2px "+PA+",0 0 0 4px "+INK if sel else ""}"></i>'
    tool=lambda g,on=False: f'<span style="width:28px;height:28px;border-radius:9px;background:{CY if on else "#ECEAF6"};display:flex;align-items:center;justify-content:center;font-size:14px">{g}</span>'
    rail=''.join(dot(c,c=='#1E6BFF') for c in ['#FF3B30','#FF9500','#FFCC00','#34C759','#1E6BFF','#5856D6','#AF52DE','#FF2D55','#FFFFFF','#000000'])
    film=''.join(f'<span style="flex:none;width:30px;height:23px;border-radius:5px;background:{PA};{"box-shadow:0 0 0 2.5px "+CY if i==3 else "opacity:.8"};display:flex;align-items:center;justify-content:center;font-size:11px">{"🚀" if i<4 else ""}</span>' for i in range(7))
    return pad(f'''<div style="display:flex;align-items:center;gap:5px;padding:7px 8px;background:#F6F5FB">{tool('🏠')}<span style="width:6px"></span>{tool('🖌️',True)}{tool('🧽')}{tool('⭐')}<span style="flex:1"></span>{tool('🎙️')}{tool('⬇️')}<span style="width:44px;height:30px;border-radius:15px;background:{CY};display:flex;align-items:center;justify-content:center;font-size:14px;color:{INK}">▶</span></div>
<div style="position:absolute;left:0;right:30px;top:42px;bottom:44px;background:{PA};display:flex;align-items:center;justify-content:center"><span style="font-size:74px;filter:grayscale(1) sepia(1) opacity(.28);position:absolute;transform:translate(-6px,8px)">🚀</span><span style="font-size:74px;position:relative">🚀</span></div>
<div style="position:absolute;right:0;top:42px;bottom:44px;width:30px;background:#F6F5FB;display:flex;flex-direction:column;align-items:center;justify-content:space-evenly">{rail}</div>
<div style="position:absolute;left:0;right:0;bottom:0;height:44px;background:{ST};display:flex;align-items:center;gap:5px;padding:0 8px">{film}<span style="flex:1"></span><span style="width:34px;height:26px;border-radius:13px;background:{CY};color:{INK};display:flex;align-items:center;justify-content:center;font-weight:800">+</span></div>''','#F6F5FB')
FIG=f'margin:0;flex:none;width:{W}px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;aspect-ratio:3/4;object-fit:cover;object-position:top;border-radius:18px;border:5px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
out=f'''<h4 class="p2">다시 만든 안 · 밤 무대와 하늘색 치마</h4>
<p class="lead" style="margin:4px 0 10px">아래 "색만 고친 안"은 바뀌는 게 거의 없어 다시 잡았습니다. 아이콘은 그대로 두고, 아이콘 속 장면(밤 무대, 하늘색 치마, 갈색 잔상)을 화면의 규칙으로 옮겼습니다. 글자 없이 그림만으로 쓰는 앱이라 목업의 표시도 그림입니다. 왼쪽이 지금, 오른쪽이 바꾼 뒤입니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div class="mb-tex"><i style="background:{ST}"></i><i style="background:{CY}"></i><i style="background:{GH}"></i><i style="background:{PA}"></i></div><div class="mb-words"><span>밤 무대</span><span>하늘색 치마</span><span>잔상</span><span>흰 종이</span><span>팔랑팔랑</span></div><p class="mb-story">아이콘의 춤추는 아이는 <b>지금 장</b>이고 뒤의 갈색 선은 <b>앞 장의 잔상</b>입니다. 플립북이 움직이는 원리 그대로입니다. 그래서 <b>하늘색은 "지금 여기"</b>(지금 장, 고른 도구, 재생 단추)에만 쓰고, <b>갈색은 앞 장 그림</b>이 비칠 때 씁니다. 바탕은 그림이 돋보이는 밤 무대의 남색, 그림 그리는 곳은 흰 종이입니다. 지금 화면의 파랑 · 초록 · 보라 · 빨강 큰 단추들은 뜻 없이 색만 달라서 없앱니다.</p>
<ul class="mb-chips"><li><i style="background:{CY}"></i><b>치마 하늘색</b><code>{CY}</code><span>지금 장 · 고른 도구 · 재생 (남색 그림 9.2:1)</span></li><li><i style="background:{ST}"></i><b>밤 무대</b><code>{ST}</code><span>홈 바탕 · 장 넘기는 띠</span></li><li><i style="background:{GH}"></i><b>잔상 갈색</b><code>{GH}</code><span>비쳐 보이는 앞 장</span></li><li><i style="background:{PA}"></i><b>흰 종이</b><code>{PA}</code><span>그림 그리는 곳 · 그림 카드</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">아이콘이 이미 앱의 뜻을 다 말하고 있어 바꾸지 않습니다. 아이가 고르는 물감 열 색도 그대로입니다.</p><p class="mb-note">걸리는 점: 홈이 밝은 화면에서 어두운 무대로 바뀌어 첫인상이 크게 달라집니다. 휴지통(한 번에 지우기)은 물감 옆 큰 빨간 단추에서 지우개를 길게 누르는 자리로 옮겨, 아이가 실수로 다 지우는 일을 줄입니다. 이 자리는 부모가 한 번은 찾게 됩니다.</p><button class="mb-pick" data-mood="go" data-name="밤 무대와 하늘색 치마">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈','app04-before-home-light.jpg',home(),['한 판에 뒤섞여 있던 것을 <b>세 줄</b>로 나눕니다: 🖍️ 내 그림(맨 앞이 새 종이), ✨ 따라 그리기 열 가지, 🎬 동영상으로 그리기.','색이 다 다른 큰 단추(파랑 카메라 · 초록 동영상 · 보라 링크)는 같은 모양의 단추 셋으로 맞춥니다. 색은 뜻이 없었습니다.','빈 칸만 늘어서 있던 아래쪽을 없애고, 잠긴 밑그림은 흐리게 해서 지금 할 수 있는 것부터 보입니다.'])}
{pair('그리는 화면','app04-before-canvas-light.jpg',canvas(),['위 한 줄에 스무 개 넘게 몰려 있던 것을 <b>자리별로</b> 나눕니다: 위는 도구, 오른쪽은 물감, 아래는 장.','<b>재생 단추 하나만 하늘색</b>으로 크게 둡니다. 물감 옆에 붙어 있던 빨간 휴지통은 뺍니다.','아래 가는 막대 대신 <b>장이 그림으로 늘어선 띠</b>를 둡니다. 지금 장은 하늘색 테, 앞 장은 종이 위에 갈색으로 비칩니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_palang.html','w').write(out); print(len(out))
