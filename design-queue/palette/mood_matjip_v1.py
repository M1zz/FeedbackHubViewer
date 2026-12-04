import base64, io
from PIL import Image
def L(h):
    v=[int(h[i:i+2],16)/255 for i in (1,3,5)]
    v=[c/12.92 if c<=.03928 else ((c+.055)/1.055)**2.4 for c in v]
    return .2126*v[0]+.7152*v[1]+.0722*v[2]
def cr(a,b):
    a,b=sorted((L(a),L(b)),reverse=True); return round((a+.05)/(b+.05),1)
ic=Image.open('/Users/hyunholee/Documents/workspace/Auto/인생맛집/RestaurantMap/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((160,160))
b=io.BytesIO(); ic.save(b,'JPEG',quality=85); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
STAR='M512 300l62 126 139 20-101 98 24 138-124-65-124 65 24-138-101-98 139-20z'
def icon(kind, bg, a, b2, label):
    if kind=='stamp':   # 종이 위 둥근 도장
        body=f'<circle cx="512" cy="512" r="330" fill="none" stroke="{a}" stroke-width="46"/><circle cx="512" cy="512" r="262" fill="none" stroke="{a}" stroke-width="14"/><g transform="translate(512 512) scale(1.25) translate(-512 -492)"><path d="{STAR}" fill="{a}"/></g>'
    elif kind=='pin':   # 지금 아이콘을 잇는 핀과 별
        body=f'<path d="M512 880C512 880 232 640 232 430a280 280 0 0 1 560 0c0 210-280 450-280 450z" fill="{b2}"/><g transform="translate(512 430) scale(.95) translate(-512 -492)"><path d="{STAR}" fill="{a}"/></g>'
    else:               # 숯불: 그릇 위 불씨
        body=f'<path d="M512 880C512 880 232 640 232 430a280 280 0 0 1 560 0c0 210-280 450-280 450z" fill="{a}"/><circle cx="512" cy="430" r="150" fill="{b2}"/>'
    return f'<svg viewBox="0 0 1024 1024" role="img" aria-label="{label}"><rect width="1024" height="1024" rx="230" fill="{bg}"/>{body}</svg>'
ROWS=[('불과 참나무','9번'),('스시 하루','8번'),('멘야 소라','6번'),('럭키 식당','4번'),('나폴리 화덕','4번')]
def phone(p):
    rows=''
    for i,(n,v) in enumerate(ROWS):
        top = i<3
        st = f'background:{p["key"]};color:{p["onkey"]}' if top else f'box-shadow:inset 0 0 0 1.5px {p["keytext"]};color:{p["keytext"]}'
        stars='★★★★★' if i<4 else '★★★★☆'
        rows+=f'<div class="mp-row" style="{"border-top:1px solid "+p["chip"] if i else ""}"><span style="display:flex;align-items:center;gap:8px;min-width:0"><b style="flex:none;width:24px;height:24px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-size:11px;{st}">{i+1}</b><span style="display:flex;flex-direction:column;min-width:0"><b>{n}</b><small style="color:{p["sub"]}"><span style="color:{p["star"]}">{stars}</span> · {v}</small></span></span><span style="color:{p["sub"]}">›</span></div>'
    tabs=''.join(f'<span style="flex:1;text-align:center;font-size:10px;font-weight:{700 if j==1 else 500};color:{p["keytext"] if j==1 else p["sub"]}">{t}</span>' for j,t in enumerate(['지도','목록','단골 후기','취향']))
    return f'''<div class="phone mp-ph" style="background:{p["bg"]};color:{p["ink"]}">
<div class="sb"><span>9:41</span><span>●●● ◔</span></div>
<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 16px 0"><b style="font-size:20px">나의 미슐랭</b><b style="width:28px;height:28px;border-radius:50%;display:flex;align-items:center;justify-content:center;background:{p["key"]};color:{p["onkey"]};font-size:16px">+</b></div>
<div style="padding:2px 16px 4px;font-size:10.5px;color:{p["sub"]}">별점이 높은 순 · 식당 12곳</div>
<div class="mp-card" style="background:{p["card"]};padding:2px 12px">{rows}</div>
<div class="bottom"><div style="display:flex;align-items:center;min-height:40px;border-radius:14px;background:{p["card"]};box-shadow:0 0 0 1px {p["chip"]}">{tabs}</div></div></div>'''
D=[
 dict(id='A',name='인주 도장',rec=True,line='"여기, 내가 보증합니다." 다녀올 때마다 찍는 붉은 도장.',
  tex=['#C8321E','#FAF6EE','radial-gradient(circle,transparent 0 38%,#C8321E 39% 52%,transparent 53% 62%,#C8321E 63% 68%,#FAF6EE 69%)','#1F1A17'],
  words=['인주','방문 도장','내 이름을 건','빨간 안내서','한지'],
  story='이 앱에서 식당은 <b>도장</b>으로 남습니다. 갈 때마다 도장이 차오르고, 네 번이면 단골, 꾸준히 가면 인생 맛집. 맨 위 칸 이름도 "내 이름을 건 맛집"입니다. 키 컬러는 이름을 걸 때 찍는 <b>인주의 붉은색</b>이고, 미식 안내서의 빨간 표지와도 닿습니다. 붉은색이 보이는 곳은 전부 "내가 보증한 것"입니다.',
  icons=[('stamp','#FAF6EE','#C8321E','', '인주 도장 아이콘'),('stamp','#1F1A17','#E8553F','','인주 도장 아이콘 어두운 판')],
  inote='미색 종이에 붉은 둥근 도장과 별. 음식 앱이 흔히 쓰는 꽉 찬 주황 · 빨강 바탕이 아니라 종이 위 도장이라 홈 화면에서 구별됩니다.',
  light=dict(bg='#FAF6EE',card='#FFFFFF',chip='#EFE8DA',ink='#1F1A17',sub='#6E645C',key='#C8321E',onkey='#FFFFFF',keytext='#B02A18',star='#B02A18'),
  dark=dict(bg='#171311',card='#231D1A',chip='#342B26',ink='#F6EFE4',sub='#B5A99D',key='#C8321E',onkey='#FFFFFF',keytext='#FF8F7A',star='#FF8F7A'),
  chips=[('#C8321E','인주 붉은색','도장 · 순위 · 주요 단추 바탕 (흰 글자 {c1}:1)',('#C8321E','#FFFFFF')),('#B02A18','붉은 글자','별점 · 색 글자 (종이 위 {c1}:1)',('#B02A18','#FAF6EE')),('#1F1A17','먹','글자',None),('#FAF6EE','한지','바탕',None)],
  note='왕관 · 하트 · 노란 순위 · 파란 칩 · 초록 꼬리표를 붉은 도장 하나로 모읍니다. 걸리는 점: 붉은색이 지금의 오류 · 삭제 색과 겹치므로 경고는 아이콘과 글로 구분해야 하고, 아이콘이 지금(간장색 + 금별)과 완전히 달라집니다.'),
 dict(id='B',name='간장과 금별',rec=False,line='지금 아이콘 그대로. 짙은 간장 바탕에 금별 하나.',
  tex=['#2D1F1A','#F5B83D','#F7F1E6','linear-gradient(135deg,#2D1F1A 0 50%,#F5B83D 50%)'],
  words=['금별','간장','안내서 표지','오래된 식당','묵직함'],
  story='지금 아이콘이 이미 말하고 있는 것을 화면까지 잇는 안입니다. <b>별은 금색, 나머지는 간장색</b>. 금색은 별점과 순위에만 쓰고, 단추와 글자는 모두 간장색이라 화면이 조용하고 별만 빛납니다.',
  icons=[('pin','#2D1F1A','#F5B83D','#FBF3E2','간장과 금별 아이콘'),('pin','#F7F1E6','#F5B83D','#2D1F1A','간장과 금별 아이콘 밝은 판')],
  inote='지금 아이콘의 핀과 별을 굵게 다듬기만 합니다. 쓰던 사람이 그대로 알아봅니다.',
  light=dict(bg='#F7F1E6',card='#FFFFFF',chip='#ECE3D2',ink='#2D1F1A',sub='#6F6259',key='#2D1F1A',onkey='#FBF3E2',keytext='#2D1F1A',star='#8A5A00'),
  dark=dict(bg='#1A1210',card='#271C18',chip='#3A2B25',ink='#FBF3E2',sub='#B8AA9E',key='#F5B83D',onkey='#2D1F1A',keytext='#F5B83D',star='#F5B83D'),
  chips=[('#2D1F1A','간장','글자 · 주요 단추 바탕 (미색 글자 {c1}:1)',('#2D1F1A','#FBF3E2')),('#F5B83D','금별','다크의 별 · 순위 · 단추 (간장 글자 {c1}:1)',('#F5B83D','#2D1F1A')),('#8A5A00','짙은 금','라이트의 별 글자 (종이 위 {c1}:1)',('#8A5A00','#F7F1E6')),('#F7F1E6','미색','바탕',None)],
  note='아이콘과 가장 잘 이어지고 위험이 적습니다. 다만 라이트 모드의 금색은 글자로 쓰려면 짙은 금으로 어두워져 "금별" 느낌이 약해지고, 화면이 갈색 위주라 음식 앱치고 무겁게 보일 수 있습니다.'),
 dict(id='C',name='숯불',rec=False,line='불 앞에서 익는 냄새. 앞서 색만 고친 안의 주황.',
  tex=['#B4440E','#FF8A4C','#1C1614','radial-gradient(circle,#FFC53D 0 20%,#FF8A4C 21% 55%,#B4440E 56%)'],
  words=['숯불','불맛','따뜻함','식욕','익숙함'],
  story='음식 앱에서 가장 익숙한 따뜻한 주황입니다. 지금 화면 여기저기의 시스템 주황을 <b>읽히는 숯불색 하나</b>로 모읍니다. 앞서 보여 드린 "색만 고친 안"과 같은 색입니다.',
  icons=[('ember','#1C1614','#FF7A33','#FFE1B8','숯불 아이콘'),('ember','#FFF3E6','#B4440E','#FFF3E6','숯불 아이콘 밝은 판')],
  inote='검은 숯 바탕에 주황 핀. 눈에는 띄지만 음식 · 배달 앱 대부분이 주황이라 홈 화면에서 비슷해 보입니다.',
  light=dict(bg='#FBF6F1',card='#FFFFFF',chip='#F0E6DC',ink='#1C1614',sub='#6B605A',key='#B4440E',onkey='#FFFFFF',keytext='#B4440E',star='#8C5E00'),
  dark=dict(bg='#151110',card='#221B18',chip='#342A25',ink='#F7EFE8',sub='#B7A9A0',key='#FF8A4C',onkey='#2A1206',keytext='#FF8A4C',star='#FFC53D'),
  chips=[('#B4440E','숯불','순위 · 주요 단추 바탕 (흰 글자 {c1}:1)',('#B4440E','#FFFFFF')),('#8C5E00','꿀','별점 (종이 위 {c1}:1)',('#8C5E00','#FBF6F1')),('#1C1614','숯','글자',None),('#FBF6F1','밥 김','바탕',None)],
  note='바뀌는 폭이 가장 작습니다. 안전하지만 주황 + 노랑 두 색이 남고, "왜 이 색인가"에 대한 답이 A · B보다 약합니다.'),
]
for d in D:
    for m in ('light','dark'):
        p=d[m]
        for k,bgk in (('ink','card'),('sub','card'),('keytext','card'),('star','card'),('onkey','key')):
            c=cr(p[k],p[bgk]); assert c>=4.5,(d['id'],m,k,c)
out=f'''<h4 class="p2">다시 만든 안 · 무드보드, 키 컬러, 아이콘, 목록 화면</h4>
<p class="lead" style="margin:4px 0 10px">아래 "색만 고친 안"은 주황을 읽히게 고친 것뿐이라, 인생 맛집이 무엇을 남기는 앱인지부터 세 방향으로 다시 잡았습니다. 방향마다 키 컬러의 뜻, 새 아이콘(밝은 · 어두운 판), 새 목록 화면(라이트 · 다크)을 함께 보입니다.</p>
<div class="mp-now"><img src="{NOW}" alt="지금 아이콘"><div><b>지금</b><br>아이콘은 간장색 바탕에 미색 핀과 금별인데, 화면은 시스템 파랑(탭 · 링크)에 주황 왕관, 분홍 하트, 노란 순위, 노란 별, 파란 칩, 초록 꼬리표까지 <b>한 줄에 색이 다섯</b>입니다. 무엇이 중요한지 눈이 고르지 못합니다.<br><b>새 목록 화면(세 방향 공통)</b>: 한 줄에는 <b>순위 도장, 이름, 별점과 다녀온 횟수</b>만 둡니다. 왕관 · 하트 · 순위 점은 도장 하나로 합치고(1~3위는 꽉 찬 도장), 날짜와 음식 종류는 상세로 보냅니다. 지도 핀도 같은 도장을 씁니다. 탭 넷은 그대로입니다.</div></div>
<div class="mbs mbs2">'''
REC='<span class="mb-rec">추천</span>'
for d in D:
    out+=f'<article class="mb" id="matjip-{d["id"]}"><h4>{d["id"]}. {d["name"]} {REC if d["rec"] else ""}</h4><p class="mb-line">{d["line"]}</p>\n'
    out+='<div class="mb-tex">'+''.join(f'<i style="background:{x}"></i>' for x in d['tex'])+'</div><div class="mb-words">'+''.join(f'<span>{w}</span>' for w in d['words'])+f'</div><p class="mb-story">{d["story"]}</p>\n'
    out+='<h5 class="mp-h">새 아이콘</h5><div class="mp-icons">'+''.join(icon(*i) for i in d['icons'])+f'</div><p class="mb-note">{d["inote"]}</p>\n'
    out+='<h5 class="mp-h">새 목록 화면</h5><div class="mp-phones">'+phone(d['light'])+phone(d['dark'])+'</div>\n<ul class="mb-chips">'
    for h,n,u,pair in d['chips']:
        out+=f'<li><i style="background:{h}"></i><b>{n}</b><code>{h}</code><span>{u.format(c1=cr(*pair)) if pair else u}</span></li>'
    out+=f'</ul><p class="mb-note">{d["note"]}</p>\n<button class="mb-pick" data-mood="{d["id"]}" data-name="{d["name"]}">{d["id"]} 방향으로 할게요</button></article>'
out+='</div><p id="mb-msg" class="ap-msg" role="status"></p>'
open('mood_matjip.html','w').write(out); print(len(out))
