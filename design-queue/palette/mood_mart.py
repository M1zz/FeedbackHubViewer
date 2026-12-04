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
K='#111111'; W='#FFFFFF'
def sheet(body,bg=W,fg=K): return f'<div class="phone mp-ph" style="height:480px!important;background:{bg};color:{fg};border-radius:22px!important;font-family:-apple-system,Helvetica,Arial,sans-serif">{SB}{body}</div>'
def rule(c=K,w=2): return f'<div style="height:{w}px;background:{c};margin:0 14px"></div>'
def grid2w(closed,fg=K,today=2):
    ds=[('수',2),('목',3),('금',4),('토',5),('일',6),('월',7),('화',8),('수',9),('목',10),('금',11),('토',12),('일',13),('월',14),('화',15)]
    cells=''.join(f'<span style="display:flex;flex-direction:column;align-items:center;justify-content:center;height:30px;border-right:1px solid {fg};border-bottom:1px solid {fg};{("background:"+RD+";color:#fff") if n in closed else ""}"><small style="font-size:8px;line-height:1;opacity:.8">{w}</small><b style="font-size:12px;line-height:1.1;{"text-decoration:underline" if n==today else ""}">{n}</b></span>' for w,n in ds)
    return f'<div style="display:grid;grid-template-columns:repeat(7,1fr);margin:0 14px;border-left:1px solid {fg};border-top:1px solid {fg}">{cells}</div>'
def trow(n,st,sub,closed=False,fg=K): return f'<div style="display:flex;justify-content:space-between;align-items:baseline;padding:7px 0;border-bottom:1px solid {fg};margin:0 14px"><b style="font-size:12.5px">{n}</b><span style="font-size:10px;opacity:.75;flex:1;text-align:right;padding-right:8px">{sub}</span><b style="font-size:12px;{("background:"+RD+";color:#fff;padding:1px 6px") if closed else ""}">{st}</b></div>'
# A. 일력 — 하루 한 장 뜯는 달력
def cal_open(dark=False):
    bg,fg=(K,W) if dark else (W,K)
    return sheet(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:4px 14px 4px;font-size:10px;font-weight:700;letter-spacing:.08em"><span>2026 · 12월</span><span>설정</span></div>{rule(fg,3)}
<div style="display:flex;align-items:flex-end;justify-content:space-between;padding:2px 14px 0"><b style="font-size:118px;line-height:.95;letter-spacing:-.04em;font-weight:900">2</b><span style="text-align:right;padding-bottom:10px"><b style="font-size:17px;display:block">수요일</b><b style="font-size:22px;display:block;line-height:1.15">오늘<br>영업</b></span></div>{rule(fg,3)}
<div style="display:flex;justify-content:space-between;align-items:baseline;padding:6px 14px"><b style="font-size:11px;letter-spacing:.06em">다음 휴무</b><span><b style="font-size:20px;color:{"#FF6B60" if dark else "#B81F1F"}">13일 일요일</b> <b style="font-size:12px">11일 남음</b></span></div>{rule(fg,1)}
{trow('대형마트','영업','다음 휴무 13일',fg=fg)}{trow('코스트코','영업','다음 휴무 13일',fg=fg)}{trow('동네 칼국수','휴무','매주 수요일',True,fg)}
<div style="padding:10px 14px 4px;font-size:10px;font-weight:700;letter-spacing:.06em">앞으로 2주</div>{grid2w({13},fg)}
<div style="position:absolute;left:14px;right:14px;bottom:10px;display:flex;border:2px solid {fg}"><b style="flex:1;text-align:center;padding:8px 0;font-size:11px;border-right:2px solid {fg}">달력 전체</b><b style="flex:1;text-align:center;padding:8px 0;font-size:11px">매장 고르기</b></div>''',bg,fg)
def cal_closed():
    fg=K
    return sheet(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:4px 14px 4px;font-size:10px;font-weight:700;letter-spacing:.08em"><span>2026 · 12월</span><span>설정</span></div>{rule(RD,3)}
<div style="display:flex;align-items:flex-end;justify-content:space-between;padding:2px 14px 0;color:#B81F1F"><b style="font-size:118px;line-height:.95;letter-spacing:-.06em;font-weight:900">13</b><span style="text-align:right;padding-bottom:10px"><b style="font-size:17px;display:block">일요일</b></span></div>
<div style="background:{RD};color:#fff;margin:0 14px;padding:8px 10px;display:flex;justify-content:space-between;align-items:baseline"><b style="font-size:24px">오늘 휴무</b><b style="font-size:11px">대형마트 · 코스트코</b></div>
<div style="display:flex;justify-content:space-between;align-items:baseline;padding:6px 14px"><b style="font-size:11px;letter-spacing:.06em">다음에 여는 날</b><b style="font-size:20px">내일 월요일</b></div>{rule(fg,1)}
{trow('대형마트','휴무','둘째 · 넷째 일요일',True)}{trow('코스트코','휴무','둘째 · 넷째 일요일',True)}{trow('동네 칼국수','영업','매주 수요일 휴무')}
<div style="padding:10px 14px 4px;font-size:10px;font-weight:700;letter-spacing:.06em">앞으로 2주</div>{grid2w({13,27},today=13).replace(">2<",">13<",1)}''')
# B. 가게 문 팻말 — 영업중 / 금일 휴업
def door(open_=True):
    c='#0E6B34' if open_ else RD
    big='영업중' if open_ else '금일<br>휴업'
    sub='다음 휴무 12월 13일 일요일 · 11일 남음' if open_ else '대형마트 · 코스트코 · 내일 월요일에 엽니다'
    return sheet(f'''<div style="display:flex;justify-content:space-between;padding:4px 14px 0;font-size:10px;font-weight:700"><span>12월 {"2일 수요일" if open_ else "13일 일요일"}</span><span>설정</span></div>
<div style="margin:6px 14px 0;height:22px;position:relative"><i style="position:absolute;left:50%;top:0;width:8px;height:8px;margin-left:-4px;border-radius:50%;background:{K}"></i><i style="position:absolute;left:18%;right:50%;top:4px;height:2px;background:{K};transform-origin:right;transform:rotate(-14deg)"></i><i style="position:absolute;left:50%;right:18%;top:4px;height:2px;background:{K};transform-origin:left;transform:rotate(14deg)"></i></div>
<div style="margin:0 14px;background:{c};color:#fff;border:3px solid {K};outline:2px solid #fff;outline-offset:-8px;padding:22px 8px;text-align:center"><b style="font-size:{50 if open_ else 46}px;line-height:1.05;font-weight:900;letter-spacing:.02em">{big}</b></div>
<div style="padding:8px 14px 6px;font-size:11px;font-weight:700;text-align:center">{sub}</div>{rule(K,2)}
{trow('대형마트','영업' if open_ else '휴무','',not open_)}{trow('코스트코','영업' if open_ else '휴무','',not open_)}{trow('동네 칼국수','휴무' if open_ else '영업','',open_)}
<div style="padding:10px 14px 4px;font-size:10px;font-weight:700">앞으로 2주</div>{grid2w({13},today=2 if open_ else 13)}''')
def pick_table():
    opt=lambda t,on=False: f'<span style="flex:1;text-align:center;padding:7px 0;font-size:10.5px;font-weight:700;border-right:1px solid {K};{("background:"+K+";color:#fff") if on else ""}">{t}</span>'
    grp=lambda t,opts: f'<div style="padding:10px 14px 4px;font-size:11px;font-weight:800">{t}</div><div style="display:flex;margin:0 14px;border:1px solid {K};border-right:0">{opts}</div>'
    return sheet(f'''<div style="display:flex;justify-content:space-between;padding:4px 14px 4px;font-size:10px;font-weight:700"><span>닫기</span><span>매장 고르기</span><span style="width:24px"></span></div>{rule(K,3)}
{grp('대형마트 · 우리 동네는 언제 쉬나요',opt('일요일',True)+opt('수요일')+opt('울산')+opt('제주')+opt('안 봄'))}
{grp('코스트코 · 어느 매장에 가나요',opt('일반',True)+opt('대구')+opt('일산')+opt('울산')+opt('안 봄'))}
<div style="height:12px"></div>{rule(K,1)}{trow('설날 · 추석 당일 표시','켬','')}{trow('나만의 마트 · 단골 식당','1곳','')}''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
out=f'''<h4 class="p2">다시 만든 안 2 · 레퍼런스를 바꿨습니다</h4>
<p class="lead" style="margin:4px 0 10px">앞의 안은 미색 바탕에 둥근 카드와 알약 단추라 제가 만든 다른 앱 시안들과 똑같았습니다. 이번에는 화면 밖 실물에서 레퍼런스를 가져왔습니다: <b>A는 하루 한 장 뜯는 일력</b>, <b>B는 가게 문에 거는 "영업중 / 금일 휴업" 팻말</b>입니다. 둘 다 둥근 카드, 그림자, 옅은 색이 없고 <b>흰색 · 검정 · 빨강과 굵은 줄, 큰 숫자</b>로만 짭니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>A. 일력 <span class="mb-rec">추천</span></h4><p class="mb-line">벽에 걸린 일력. 큰 날짜 숫자, 굵은 가로줄, 빨간 날.</p><p class="mb-story">레퍼런스: 은행 · 약국에서 나눠 주던 <b>하루 한 장짜리 일력</b>. 날짜 숫자가 종이의 절반을 차지하고, 쉬는 날은 숫자가 빨갛습니다. "빨간 날 = 쉬는 날"은 한국 사람이면 설명 없이 아는 규칙이라, 이 앱이 말하려는 것과 정확히 겹칩니다. 화면은 표와 줄로만 나누고 모서리는 각지게 둡니다.</p><div style="display:flex;flex-wrap:wrap;gap:14px"><figure style="{FIG}">{cal_open()}<figcaption class="mb-note" style="text-align:center">영업하는 날</figcaption></figure><figure style="{FIG}">{cal_closed()}<figcaption class="mb-note" style="text-align:center">쉬는 날</figcaption></figure></div><button class="mb-pick" data-mood="A" data-name="일력">A 일력으로 할게요</button></article>
<article class="mb"><h4>B. 가게 문 팻말</h4><p class="mb-line">문에 걸린 팻말을 뒤집는다. 영업중 / 금일 휴업.</p><p class="mb-story">레퍼런스: 가게 유리문에 끈으로 걸어 두는 <b>양면 팻말</b>. 앱을 여는 것이 곧 가게 문 앞에 서는 것입니다. 초록 "영업중"과 빨강 "금일 휴업" 두 장뿐이라 가장 빨리 읽히지만, 팻말 그림이 화면을 많이 차지하고 장식처럼 보일 수 있습니다.</p><div style="display:flex;flex-wrap:wrap;gap:14px"><figure style="{FIG}">{door(True)}<figcaption class="mb-note" style="text-align:center">영업하는 날</figcaption></figure><figure style="{FIG}">{door(False)}<figcaption class="mb-note" style="text-align:center">쉬는 날</figcaption></figure></div><button class="mb-pick" data-mood="B" data-name="가게 문 팻말">B 팻말로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">지금 화면과 나란히 (A 일력 기준)</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈','app11-before-home-light.jpg',cal_open(),['답이 숫자와 함께 가장 크게 나옵니다: <b>2 · 수요일 · 오늘 영업</b>. 쉬는 날에는 숫자가 빨개지고 빨간 띠 "오늘 휴무"가 붙습니다.','"2주 뒤 일요일…"이 반복되던 목록은 <b>다음 휴무 한 줄</b>과 <b>앞으로 2주 달력표</b>로 줄입니다. 빨간 칸이 쉬는 날입니다.','매장마다 오늘 여는지는 <b>표 한 줄씩</b>. 단골 식당도 같은 표에 섞입니다.'])}
{pair('매장 고르기','app11-before-marts-light.jpg',pick_table(),['스위치 아홉 줄을 <b>물음 둘</b>로 줄입니다. 칸 하나를 고르면 검게 채워집니다.','지금은 대형마트를 여러 개 켤 수 있는데 이 안은 하나만 고릅니다. 두 지역을 함께 보는 분이 있으면 여러 개 고르기로 바꿉니다.','요금제 칸은 지금처럼 설정 맨 위에 그대로 있습니다.'])}
<article class="mb"><h4>다크 모드 (A) · 아이콘</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{cal_open(True)}</figure><div style="flex:1;min-width:240px;display:flex;flex-direction:column;gap:10px"><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%;box-shadow:0 0 0 1px var(--line)">{icon('#FFFFFF','#1B1A18','다듬은 아이콘')}</div><p class="mb-note">아이콘은 왼쪽이 지금, 오른쪽이 다듬은 것입니다. 말씀하신 대로 <b>카트가 끊기지 않게</b> 손잡이, 바구니, 바퀴 받침을 한 선으로 이었고 바퀴도 받침에 붙였습니다. 금지 표지판 모양은 그대로입니다.</p><ul class="mb-chips"><li><i style="background:{RD}"></i><b>빨간 날</b><code>{RD}</code><span>쉬는 날 칸 · 띠 (흰 글자 4.9:1), 글자로는 #B81F1F</span></li><li><i style="background:#111"></i><b>먹</b><code>#111111</code><span>글자 · 줄 · 고른 칸</span></li><li><i style="background:#fff"></i><b>종이 흰색</b><code>#FFFFFF</code><span>바탕. 다크는 검정 바탕에 흰 줄</span></li></ul></div></div></article>
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_mart.html','w').write(out); print(len(out))
