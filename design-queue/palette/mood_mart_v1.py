import base64, io, glob
from PIL import Image
ic=Image.open('/Users/hyunholee/Documents/workspace/Auto/돈꼬마트/DontGoMart/Assets.xcassets/AppIcon.appiconset/88.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
RD='#D92B2B'
LT=dict(bg='#F7F6F2',card='#FFFFFF',chip='#ECEAE3',ink='#1B1A18',sub='#65625B',rt='#B81F1F',gt='#1B7A3D',okbg='#E6F4EA')
DK=dict(bg='#121211',card='#1F1E1C',chip='#32302C',ink='#F4F2EC',sub='#ACA89E',rt='#FF8278',gt='#6BD893',okbg='#16301F')
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(p,body,bg=None): return f'<div class="phone mp-ph" style="height:480px!important;background:{bg or p["bg"]};color:{p["ink"]}">{SB}{body}</div>'
def icon(bg,cart,label):
    # 카트는 손잡이 → 바구니 → 바퀴 받침이 한 선으로 이어진다. 바퀴는 받침 선에 붙는다.
    return f'''<svg viewBox="0 0 1024 1024" role="img" aria-label="{label}"><rect width="1024" height="1024" rx="230" fill="{bg}"/><g fill="none" stroke="{cart}" stroke-width="46" stroke-linecap="round" stroke-linejoin="round"><path d="M236 318h84l24 92h430l-44 196H390l-46-196M390 606l16 62h318"/><path d="M472 410v196M604 410v196M362 508h390"/></g><circle cx="452" cy="712" r="46" fill="{cart}"/><circle cx="684" cy="712" r="46" fill="{cart}"/><circle cx="512" cy="512" r="356" fill="none" stroke="{RD}" stroke-width="80"/><path d="M262 762L762 262" stroke="{RD}" stroke-width="80" stroke-linecap="round"/></svg>'''
def no(s=14): return f'<i style="flex:none;display:inline-block;width:{s}px;height:{s}px;border-radius:50%;box-sizing:border-box;border:{max(2,s//6)}px solid {RD};background:linear-gradient(135deg,transparent 43%,{RD} 43% 57%,transparent 57%)"></i>'
def strip(p,closed):
    ds=[('수',2),('목',3),('금',4),('토',5),('일',6),('월',7),('화',8),('수',9),('목',10),('금',11),('토',12),('일',13),('월',14),('화',15)]
    return '<div style="display:grid;grid-template-columns:repeat(7,1fr);gap:4px 0">'+''.join(f'<span style="display:flex;flex-direction:column;align-items:center;gap:1px"><small style="color:{p["sub"]};font-size:9px">{w}</small><b style="width:22px;height:22px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-size:10.5px;{("background:"+RD+";color:#fff") if n in closed else ("box-shadow:inset 0 0 0 1.5px "+p["ink"] if n==2 else "")}">{n}</b></span>' for w,n in ds)+'</div>'
def stores(p):
    r=lambda n,s,d,cl=False: f'<div class="mp-row" style="border-top:1px solid {p["chip"]}"><span style="display:flex;flex-direction:column;min-width:0"><b>{n}</b><small style="color:{p["rt"] if cl else p["gt"]};font-weight:700">{s}</small></span><small style="color:{p["sub"]}">{d}</small></div>'
    return r('대형마트','오늘 영업','다음 휴무 12월 13일').replace("border-top:1px solid "+p["chip"],"")+r('코스트코','오늘 영업','다음 휴무 12월 13일')+r('동네 칼국수','오늘 쉬어요','매주 수요일',True)
def home(p):
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><small style="color:{p["sub"]};font-weight:700">12월 2일 수요일</small><span style="color:{p["sub"]};font-size:15px">⚙︎</span></div>
<div style="padding:10px 14px 6px"><div style="font-size:34px;font-weight:900;line-height:1.1;color:{p["gt"]}">오늘<br>영업해요</div><div style="margin-top:6px;font-weight:700">다음 쉬는 날까지 <b style="color:{p["rt"]}">11일</b> <small style="color:{p["sub"]};font-weight:500">12월 13일 일요일</small></div></div>
<div class="mp-card" style="background:{p["card"]};gap:6px"><small style="color:{p["sub"]};font-weight:700">앞으로 2주</small>{strip(p,{13})}</div>
<div class="mp-card" style="background:{p["card"]};padding:0 12px;gap:0">{stores(p)}</div>
<div class="bottom"><div style="display:flex;gap:6px"><div class="mp-b2" style="flex:1;background:{p["chip"]}">달력 전체 보기</div><div class="mp-b2" style="flex:1;background:{p["chip"]}">매장 고르기</div></div></div>''')
def closed(p):
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0;color:#fff"><small style="font-weight:700">12월 13일 일요일</small><span style="font-size:15px">⚙︎</span></div>
<div style="padding:14px 14px 10px;color:#fff"><div style="font-size:34px;font-weight:900;line-height:1.1">오늘<br>쉬는 날이에요</div><div style="margin-top:6px;font-weight:700">대형마트 · 코스트코 휴무</div><div style="margin-top:2px;font-size:11px">다음에 여는 날은 내일(월)입니다</div></div>
<div class="mp-card" style="background:{p["card"]};gap:6px"><small style="color:{p["sub"]};font-weight:700">앞으로 2주</small>{strip(p,{13}).replace("box-shadow:inset 0 0 0 1.5px "+p["ink"],"")}</div>
<div class="mp-card" style="background:{p["card"]};padding:0 12px;gap:0"><div class="mp-row"><span style="display:flex;flex-direction:column"><b>동네 칼국수</b><small style="color:{p["gt"]};font-weight:700">오늘 영업</small></span><small style="color:{p["sub"]}">매주 수요일 휴무</small></div></div>''',bg=RD)
def pick(p):
    opt=lambda t,on=False: f'<span style="border-radius:14px;padding:5px 10px;font-size:10.5px;font-weight:700;background:{p["ink"] if on else p["chip"]};color:{p["bg"] if on else p["ink"]}">{t}</span>'
    grp=lambda t,q,opts: f'<div class="mp-card" style="background:{p["card"]};gap:6px"><b>{t}</b><small style="color:{p["sub"]}">{q}</small><div style="display:flex;flex-wrap:wrap;gap:5px">{opts}</div></div>'
    return ph(p,f'''<div style="display:flex;justify-content:space-between;padding:8px 14px 0;font-size:14px;color:{p["sub"]}"><span>✕</span><b style="color:{p["ink"]};font-size:13px">매장 고르기</b><span></span></div>
{grp('대형마트','우리 동네는 언제 쉬나요?',opt('일요일',True)+opt('수요일')+opt('울산')+opt('제주')+opt('안 봄'))}
{grp('코스트코','어느 매장에 가나요?',opt('일반 매장',True)+opt('대구점')+opt('일산점')+opt('울산점')+opt('안 봄'))}
<div class="mp-card" style="background:{p["card"]};padding:0 12px;gap:0"><div class="mp-row"><b>설날 · 추석 당일도 표시</b><span style="color:{p["gt"]};font-weight:800">켬</span></div><div class="mp-row" style="border-top:1px solid {p["chip"]}"><b>나만의 마트 · 단골 식당</b><span style="color:{p["sub"]}">1곳 ›</span></div></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
out=f'''<h4 class="p2">다시 만든 안 · 빨강은 쉬는 날에만</h4>
<p class="lead" style="margin:4px 0 10px">아이콘의 금지 표지판을 화면의 규칙으로 삼았습니다. 이 앱이 답하는 것은 하나, "오늘 가도 되나"입니다. 왼쪽이 지금, 오른쪽이 바꾼 뒤입니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div class="mb-tex"><i style="background:{RD}"></i><i style="background:#FFFFFF"></i><i style="background:#1B1A18"></i><i style="background:radial-gradient(circle,#fff 0 52%,{RD} 53% 68%,#fff 69%)"></i></div><div class="mb-words"><span>금지 표지판</span><span>헛걸음</span><span>오늘 가도 되나</span><span>한눈에</span><span>흑백과 빨강</span></div><p class="mb-story">표지판은 멀리서 색만 보고도 뜻을 압니다. 그래서 <b>빨강은 "쉬는 날"에만</b> 씁니다. 평소 화면은 종이와 먹색으로 조용하고, 쉬는 날이면 <b>화면 전체가 빨간 표지판</b>이 됩니다. 달력에서도 빨간 동그라미가 곧 쉬는 날입니다. 지금 화면의 분홍 설정 단추, 파란 점, 청록 · 주황 · 초록 · 보라 매장 아이콘은 뜻이 없어 뺍니다.</p>
<ul class="mb-chips"><li><i style="background:{RD}"></i><b>표지판 빨강</b><code>{RD}</code><span>쉬는 날 (흰 글자 4.9:1), 글자로 쓸 때는 #B81F1F</span></li><li><i style="background:#1B7A3D"></i><b>영업 초록</b><code>#1B7A3D</code><span>"오늘 영업해요" 글자 (5.3:1). 색만으로 가르지 않게 늘 글과 함께</span></li><li><i style="background:#1B1A18"></i><b>먹</b><code>#1B1A18</code><span>글자 · 고른 항목</span></li><li><i style="background:#F7F6F2"></i><b>종이</b><code>#F7F6F2</code><span>바탕, 다크는 #121211</span></li></ul></article>
<article class="mb"><h4>아이콘 · 같은 모양으로 또렷하게</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%;box-shadow:0 0 0 1px var(--line)">{icon('#FFFFFF','#1B1A18','다듬은 아이콘')}</div><p class="mb-note">왼쪽이 지금, 오른쪽이 다듬은 것입니다. 금지 표지판 안의 카트라는 모양은 그대로 두고, 흐릿한 그림을 굵고 또렷한 선으로 다시 그립니다. 카트는 손잡이, 바구니, 바퀴가 끊기지 않고 한 덩어리로 이어지게 그렸습니다. 다크 · 틴트 판도 같은 모양으로 더합니다.</p><p class="mb-note">걸리는 점: 쉬는 날에 화면 전체가 빨갛게 바뀌는 것은 강한 표현입니다. 과하면 맨 위 카드만 빨갛게 할 수 있습니다. 아이콘을 지금 그림 그대로 두는 것도 됩니다.</p><button class="mb-pick" data-mood="go" data-name="빨강은 쉬는 날에만 + 다듬은 아이콘">화면과 다듬은 아이콘으로 할게요</button><button class="mb-pick" data-mood="keepicon" data-name="화면만, 아이콘은 그대로">화면만, 아이콘은 그대로</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈 · 영업하는 날','app11-before-home-light.jpg',home(LT),['답이 화면에서 가장 큰 글자입니다: <b>"오늘 영업해요"</b>와 <b>다음 쉬는 날까지 11일</b>.','"2주 뒤 일요일, 4주 뒤 일요일…"이 반복되던 긴 목록을 <b>앞으로 2주 한 판</b>으로 바꿉니다. 빨간 동그라미가 쉬는 날입니다. 더 먼 날짜는 "달력 전체 보기"에 있습니다.','매장을 여러 곳 고르면 <b>매장마다 오늘 여는지</b>가 한 줄씩 나옵니다. 단골 식당도 같은 줄에 섞입니다.'])}
<article class="mb"><h4>홈 · 쉬는 날</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{closed(LT)}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px"><li style="margin-bottom:6px">쉬는 날에 열면 <b>화면 위쪽이 통째로 빨간 표지판</b>이 됩니다. 글을 읽기 전에 색으로 먼저 압니다.</li><li style="margin-bottom:6px">무엇이 쉬는지와 <b>다음에 여는 날</b>을 바로 아래에 적습니다.</li><li>오늘 여는 다른 곳(단골 식당)은 그대로 초록 글자로 보입니다.</li></ul></div></article>
{pair('매장 고르기','app11-before-marts-light.jpg',pick(LT),['스위치 아홉 줄을 <b>물음 둘</b>로 줄입니다: 대형마트는 우리 동네가 언제 쉬는지, 코스트코는 어느 매장인지. 각각 하나만 고릅니다.','설날 · 추석 표시와 나만의 마트 · 단골 식당은 아래 두 줄로 둡니다.','요금제 칸은 지금처럼 설정 맨 위에 그대로 있습니다(이 화면은 매장 고르기만 따로 떼어 낸 것입니다).'])}
<article class="mb"><h4>다크 모드</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{home(DK)}</figure><figure style="{FIG}">{pick(DK)}</figure></div></article>
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_mart.html','w').write(out); print(len(out))
