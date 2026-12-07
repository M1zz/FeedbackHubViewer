import base64, io
from PIL import Image
R='/Users/hyunholee/Documents/workspace/Auto/욕망의 무지개/'
ic=Image.open(R+'ScheduleDensityApp/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
for src,dst in (('02-list','list'),('03-two-questions','ask')):
    im=Image.open(R+f'docs/screenshots/marketing/ko/{src}.png').convert('RGB'); w,h=im.size
    im.crop((int(w*.135),int(h*.275),int(w*.865),h)).resize((460,int(460*(h*.725)/(w*.73)))).save(f'../site/img/app15-now-{dst}.jpg',quality=82)
INK='#17171C'; BG='#F5F5F7'; SUB='#5E606A'; LINE='#D5D7DD'; Y='#F2C230'
C={'r':'#E5483D','o':'#EE7B30','y':'#F2C230','g':'#3F9E4D','b':'#3B82D6','v':'#5B55D6','p':'#9A4FCB'}
EMPTY='#FFFFFF'
MONO='font-family:ui-monospace,Menlo,monospace'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(body): return f'<div class="phone mp-ph" style="height:480px!important;background:{BG};color:{INK}">{SB}{body}</div>'
def brick(c,solid=True,w=18):
    st=f'background:{C[c]}' if solid else f'box-shadow:inset 0 0 0 2px {C[c]}'
    return f'<i style="display:block;flex:none;width:{w}px;height:20px;border-radius:3px;{st}"></i>'
COLS=['r','o','y','g','b','v','p']
def hatch(c): return f'background:repeating-linear-gradient(135deg,{c} 0 3px,{c}55 3px 6px)'
TAKEN='#C9CBD3'
def cell(k,state,h=22):
    # 좌석 예매표처럼: 빈자리는 그 자리의 무지개색, 찬 자리는 회색(이미 정해진 것)
    if state=='.': st=f'background:{C[COLS[k]]}'
    elif state=='x': st=f'background:{TAKEN}'
    else: st=f'background:repeating-linear-gradient(135deg,{TAKEN} 0 3px,#E3E4E9 3px 6px)'
    return f'<i style="display:block;flex:1;height:{h}px;border-radius:5px;{st}"></i>'
HATCH=f'repeating-linear-gradient(135deg,{TAKEN} 0 3px,#E3E4E9 3px 6px)'
def hrs(h,top=False): return f'<b style="text-align:right;align-self:center;white-space:nowrap;font-size:11.5px;font-weight:{800 if top else 500};color:{INK if h else "#A9ABB3"}">{str(h)+"시간" if h else "없음"}</b>'
def daylab(d,wd,today=False): return f'<span style="line-height:1.15"><b style="display:block;font-size:12px">{"오늘" if today else wd}</b><small style="{MONO};font-size:8.5px;color:{SUB}">{d}{" "+wd if today else ""}</small></span>'
def row(d,wd,pat,h):
    cells=''.join(cell(k,c) for k,c in enumerate(pat))
    return f'<div style="display:grid;grid-template-columns:34px 1fr 34px;gap:4px;align-items:center;padding:3px 14px">{daylab(d,wd)}<span style="display:flex;gap:4px">{cells}</span>{hrs(h,True)}</div>'
def wall():
    days=[('3/4','수',2),('3/5','목',5),('3/6','금',3),('3/7','토',4),('3/8','일',0),('3/9','월',2),('3/10','화',3)]
    # (세로줄, 첫 날, 날마다 x=하는 날 o=걸려 있는 날) : 한 덩어리가 한 일. 걸려 있는 날도 자리를 차지한다.
    tasks=[(0,0,'xxo'),(0,4,'xox'),(1,0,'xxxoxx'),(2,0,'x'),(2,4,'x'),(2,6,'x'),(3,2,'xxo'),(3,5,'xx'),(4,3,'xx'),(5,0,'x'),(5,4,'xo'),(6,4,'o')]
    taken={(c,r0+k) for c,r0,pat in tasks for k in range(len(pat))}
    g=''
    for r,(d,wd,h) in enumerate(days):
        g+=f'<span style="grid-column:1;grid-row:{r+1}">{daylab(d,wd,r==0)}</span><span style="grid-column:9;grid-row:{r+1};display:grid">{hrs(h,h>=5)}</span>'
        for c in range(7):
            if (c,r) not in taken: g+=f'<i style="grid-column:{c+2};grid-row:{r+1};border-radius:5px;background:{C[COLS[c]]}"></i>'
    # 빈 날이 이어지면 그 사이를 가는 줄로 잇는다 (비어 있는 기간이 한눈에)
    for c in range(7):
        r=0
        while r<len(days):
            if (c,r) in taken: r+=1; continue
            e=r
            while e+1<len(days) and (c,e+1) not in taken: e+=1
            if e>r: g+=f'<i style="grid-column:{c+2};grid-row:{r+1}/span {e-r+1};justify-self:center;width:4px;border-radius:2px;background:{C[COLS[c]]}"></i>'
            r=e+1
    for c,r0,pat in tasks:
        inner=''.join(f'<i style="display:block;flex:1;border-radius:5px;{"background:"+TAKEN if ch=="x" else ""}"></i>' for ch in pat)
        g+=f'<span style="grid-column:{c+2};grid-row:{r0+1}/span {len(pat)};border-radius:5px;background:{HATCH};display:flex;flex-direction:column;gap:6px">{inner}</span>'
    return ph(f"""<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><small style="{MONO};color:{SUB}">오늘부터 7일</small><span style="font-size:15px;color:{SUB}">⚙︎ &nbsp;＋</span></div>
<div style="padding:4px 14px 8px"><div style="color:{SUB};font-size:12px">오늘은 2시간 비어요</div><div style="font-size:22px;font-weight:800;line-height:1.2;white-space:normal;letter-spacing:-.3px;margin-top:2px">목요일이<br>가장 한가해요</div><div style="margin-top:4px;color:{SUB};font-size:12px">붙잡는 일 둘 · 빈 시간 5시간</div></div>
<div style="display:grid;grid-template-columns:34px repeat(7,1fr) 34px;grid-auto-rows:22px;gap:6px 4px;padding:3px 14px">{g}</div>
<div style="padding:8px 14px 0;display:flex;gap:5px;align-items:center;font-size:10px;color:{SUB}"><span style="display:flex;gap:1px">{''.join(f'<i style="display:block;width:4px;height:12px;background:{C[c]}"></i>' for c in COLS)}</span><span>빈자리</span><i style="display:block;width:12px;height:12px;border-radius:3px;background:{TAKEN}"></i><span>하는 날</span><i style="display:block;width:12px;height:12px;border-radius:3px;background:{HATCH}"></i><span>걸려 있는 날</span></div>
<div style="position:absolute;left:14px;right:14px;bottom:44px"><div class="btn" style="background:{INK};color:#fff;border-radius:6px">목요일에 무엇을 할까 ›</div></div>
<div style="position:absolute;left:0;right:0;bottom:0;display:flex;border-top:1px solid {LINE};background:{BG};font-size:11px"><span style="flex:1;text-align:center;padding:9px 0;color:{SUB}">할 일</span><span style="flex:1;text-align:center;padding:9px 0;font-weight:700;box-shadow:inset 0 2px 0 {INK}">무지개</span></div>""")
def cand(t,sub,dur,first=False,fit=True):
    btn=f'background:{INK};color:#fff' if first else f'box-shadow:inset 0 0 0 1.5px {INK}'
    right=f'<span style="border-radius:3px;padding:5px 8px;font-size:11px;font-weight:700;{btn}">놓기</span>' if fit else f'<small style="color:{SUB};font-size:10px">시간이 모자라요</small>'
    return f'<div style="display:flex;align-items:center;gap:8px;padding:9px 0;border-top:1px solid {LINE};{"" if fit else "opacity:.55"}"><span style="flex:1;white-space:normal"><b style="font-size:12.5px">{t}</b><br><small style="color:{SUB}">{sub}</small></span><small style="{MONO};color:{SUB}">{dur}</small>{right}</div>'
def plan():
    return ph(f"""<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0;color:{SUB}"><span>‹ 무지개</span></div>
<div style="padding:8px 14px 0"><small style="{MONO};color:{SUB}">3/5 목 · 빈 시간 5시간</small><div style="font-size:18px;font-weight:700;margin-top:2px">목요일에 무엇을 할까요?</div></div>
<div style="margin-top:10px">{row('3/5','목','xx.....',5)}</div>
<div style="padding:10px 14px 0"><small style="{MONO};color:{SUB}">마감이 가까운 순</small>{cand('머리말 쓰기','3분기 보고서 · 3/9까지','1시간 30분',True)}{cand('부산 여행 계획','3/14까지','1시간')}{cand('지역별 그래프 그리기','3분기 보고서','1시간')}{cand('이사 짐 정리','날짜 없음','6시간',False,False)}</div>
<div style="position:absolute;left:14px;right:14px;bottom:14px;color:{SUB};font-size:11px;white-space:normal">놓으면 그날 빈 시간이 줄고, 목요일에 할 일 맨 위에 섭니다.</div>""")
def item(t,sub='',right=''):
    return f'<div style="display:flex;align-items:center;gap:8px;padding:8px 0;border-top:1px solid {LINE}"><i style="width:14px;height:14px;border:1.5px solid {SUB};border-radius:3px;flex:none"></i><span style="flex:1;white-space:normal"><span style="font-size:12.5px">{t}</span>{"<br><small style=color:"+SUB+">"+sub+"</small>" if sub else ""}</span><small style="{MONO};color:{SUB}">{right}</small></div>'
def piece(t,sub):
    return f'<div style="display:flex;align-items:center;gap:8px;background:{Y};color:{INK};border-radius:3px;padding:9px 10px;margin-top:4px"><b style="font-size:13px">ϟ</b><span style="flex:1"><b style="font-size:13px">{t}</b>{"<br><small>"+sub+"</small>" if sub else ""}</span><small style="{MONO}">5분</small></div>'
def todo():
    placed=f'<div style="display:flex;align-items:center;gap:8px;border:1.5px solid {INK};border-radius:4px;padding:9px 10px;margin-top:4px;background:#fff"><i style="width:14px;height:14px;border:1.5px solid {INK};border-radius:3px;flex:none"></i><span style="flex:1"><b style="font-size:13px">자른 면 사포질</b><br><small style="color:{SUB}">주방 선반</small></span><small style="{MONO}">1시간</small></div>'
    return ph(f"""<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><b style="font-size:17px">할 일</b><span style="font-size:15px;color:{SUB}">⇪ &nbsp;＋</span></div>
<div style="padding:8px 12px 0"><small style="{MONO};color:{SUB}">오늘 놓아 둔 일 · 빈 시간 2시간 중 1시간</small>{placed}</div>
<div style="padding:10px 12px 0"><small style="{MONO};color:{SUB}">5분이 나면 · 셋</small>{piece('영수증 사진 찍기','연말정산')}{piece('다나에게 금요일 답장','')}{piece('지난 분기 파일 열기','3분기 보고서')}</div>
<div style="padding:10px 12px 0"><small style="{MONO};color:{SUB}">시간을 떼어 둘 일 · 넷</small>{item('머리말 쓰기','3분기 보고서','날 정하기 ›')}{item('부산 여행 계획','3/14까지','날 정하기 ›')}{item('도서관 책 연장','','3/6 금')}</div>
<div style="position:absolute;left:0;right:0;bottom:0;display:flex;border-top:1px solid {LINE};background:{BG};font-size:11px"><span style="flex:1;text-align:center;padding:9px 0;font-weight:700;box-shadow:inset 0 2px 0 {INK}">할 일</span><span style="flex:1;text-align:center;padding:9px 0;color:{SUB}">무지개</span></div>""")
def q(t,yes=True):
    on=f'background:{INK};color:#fff'; off=f'box-shadow:inset 0 0 0 1.5px {LINE};color:{SUB}'
    return f'<div style="padding:10px 0;border-top:1px solid {LINE}"><b style="font-size:13px;white-space:normal">{t}</b><div style="display:flex;gap:6px;margin-top:7px"><span class="btn" style="flex:1;border-radius:3px;{on if yes else off}">예</span><span class="btn" style="flex:1;border-radius:3px;{off if yes else on}">아니오</span></div></div>'
def ask():
    return ph(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0;color:{SUB}"><span>‹ 3분기 보고서</span><b style="color:{INK}">완료</b></div>
<div style="padding:10px 14px 0"><small style="{MONO};color:{SUB}">단계</small><div style="font-size:18px;font-weight:700;margin-top:2px">지난 분기 파일 열기</div><small style="color:{SUB}">5분</small></div>
<div style="padding:10px 14px 0">{q('시동 없이 바로 시작되나요?')}{q('5분 안에 끝까지 가나요?')}</div>
<div style="margin:6px 14px 0;display:flex;align-items:center;gap:10px;border-top:1px solid {LINE};padding-top:12px"><i style="display:block;width:44px;height:22px;border-radius:3px;background:{Y};flex:none"></i><span style="white-space:normal"><b>조각입니다</b><br><small style="color:{SUB}">5분이 나면 집는 목록 맨 위로 올라갑니다.</small></span></div>
<div style="margin:10px 14px 0;display:flex;align-items:center;gap:10px;opacity:.45"><i style="display:block;width:110px;height:22px;border-radius:3px;box-shadow:inset 0 0 0 2px {SUB};flex:none"></i><small style="color:{SUB};white-space:normal">하나라도 아니오면 덩어리</small></div>
<div style="position:absolute;left:14px;right:14px;bottom:14px;color:{SUB};font-size:11px;white-space:normal">앱이 먼저 답해 둡니다. 틀렸을 때만 고치세요.</div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair_new(title,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><div style="height:480px;border-radius:22px;border:2px dashed #B9BBC3;box-sizing:border-box;display:flex;align-items:center;justify-content:center;text-align:center;color:#5E606A;font-size:13px;padding:20px">지금은 이 화면이 없습니다.<br>빈 날을 보고 무엇을 할지는<br>머릿속으로 정합니다.</div><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">새로 생김</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
strip=''.join(f'<div style="display:flex;gap:4px;margin-bottom:4px">{"".join(brick(c,s,w) for c,s,w in r)}</div>' for r in [[('r',1,58),('o',1,58),('y',1,58)],[('r',1,28),('o',1,58),('y',1,58),('b',1,28)],[('o',1,58),('y',1,58),('g',1,58)],[('y',1,28),('g',1,58),('b',1,58),('v',1,28)]])
out=f'''<h4 class="p2">디자인 시안 · 무지개는 빈자리에 뜬다</h4>
<p class="lead" style="margin:4px 0 10px">이 앱이 하는 일은 한 문장입니다: <b>덩어리는 여유 있는 날에, 조각은 짬에.</b> 지금은 무지개가 바쁜 날만 보여 주고 거기서 끝납니다. 시안은 여유 있는 날을 먼저 말하고, 그날에 일을 놓게 하고, 그날이 오면 다시 만나게 합니다. 레퍼런스는 남은 자리가 눈에 띄는 <b>좌석 예매표</b>입니다. "끝나지 않은 일은 손대지 않는 날에도 나를 붙잡는다"는 그대로 둡니다. 걸려 있는 날도 자리를 차지합니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div style="background:#14131A;padding:14px">{strip}</div><div class="mb-words"><span>좌석 예매표</span><span>남은 자리</span><span>한 줄이 하루</span><span>5분 조각</span><span>먹색 글자</span></div><p class="mb-story"><b>무지개색은 빈자리의 것</b>입니다. 지금은 일이 겹칠수록 색이 짙어져서 색이 "빡빡함"을 뜻하는데, 이것을 뒤집습니다. 색이 많이 보이는 날이 여유 있는 날입니다. <b>회색은 이미 찬 자리</b>(하는 날은 회색, 걸려 있는 날은 빗금 회색)이고, 앱 자신의 글자와 단추는 먹색입니다. 예외는 하나, <b>노랑은 "5분이 나면 집는 조각"</b>입니다.</p>
<ul class="mb-chips"><li><i style="background:{INK}"></i><b>먹색</b><code>{INK}</code><span>글자 · 고른 단추 (바탕 위 16:1)</span></li>
<li><i style="background:{Y}"></i><b>조각 노랑</b><code>{Y}</code><span>5분 조각의 바탕. 그 위 글자는 먹색 (10:1)</span></li>
<li><i style="background:linear-gradient(90deg,#E5483D,#EE7B30,#F2C230,#3F9E4D,#3B82D6,#5B55D6,#9A4FCB)"></i><b>빈자리 무지개</b><code>일곱 색</code><span>첫째 자리 빨강부터 일곱째 보라까지. 글자는 얹지 않음</span></li>
<li><i style="background:{TAKEN}"></i><b>찬 자리 회색</b><code>{TAKEN}</code><span>하는 날. 걸려 있는 날은 빗금</span></li>
<li><i style="background:{BG}"></i><b>줄눈 회색</b><code>{BG}</code><span>바탕. 다크에서는 아이콘의 밤색 #14131A</span></li>
<li><i style="background:{SUB}"></i><b>보조 글자</b><code>{SUB}</code><span>날짜 · 설명 (5.6:1)</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">무지개색 벽돌이 줄지어 쌓인 모양. 화면이 이 아이콘을 따라가므로 바꾸지 않습니다.</p><p class="mb-note">걸리는 점: <b>색의 뜻이 지금과 정반대</b>가 됩니다(지금은 색이 많으면 바쁜 날). 쓰던 분에게 첫 화면에서 한 번 알려 줘야 합니다. 한 날에 <b>칸(붙잡는 일)과 시간(빈 시간) 두 가지</b>가 함께 보여서, 칸은 꽉 찼는데 시간은 남는 날이 생깁니다. 걸려 있는 일이 많은 날입니다. 빈 시간은 일에 걸리는 시간을 적어 둬야 맞고, 적지 않은 일은 어림값을 씁니다. "무엇을 할까"와 "오늘 놓아 둔 일"은 디자인이 아니라 <b>새 기능</b>입니다. 맥 화면은 따로 맞춰야 합니다.</p><button class="mb-pick" data-mood="go" data-name="무지개는 빈자리에 뜬다">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('무지개','app15-before-rainbow-light.jpg',wall(),['<b>오늘부터 7일</b>을 봅니다. 월~일로 자르면 지난 날이 자리만 차지합니다. 맨 위는 오늘 빈 시간을 먼저, 그다음 가장 한가한 날을 말합니다.','오른쪽 숫자는 칸 수가 아니라 <b>빈 시간</b>입니다. 30분짜리 일과 종일 걸리는 일이 똑같은 한 칸이라, 칸만 세면 여유를 잘못 말합니다. 앱이 이미 계산하는 값입니다.','<b>빈자리에만 무지개색</b>, 찬 자리는 회색입니다. 빈 날이 이어지면 <b>가는 줄로 이어</b> 며칠 동안 비는지가 보입니다. 같은 일은 세로로 이어진 한 기둥이고, 기둥 안에서 짙은 칸은 하는 날, 빗금은 걸려 있는 날입니다.','<b>가장 한가한 날은 붙잡는 일이 가장 적은 날</b>로 고릅니다. 걸려 있는 날은 시간은 쓰지 않아도 자리를 차지합니다.'])}
{pair_new('여유 있는 날 쓰기',plan(),['단추나 아무 날의 빈자리를 누르면 <b>"목요일에 무엇을 할까요?"</b>가 뜹니다.','시간을 떼어 둬야 하는 일(덩어리)만 <b>마감이 가까운 순</b>으로 나오고, 그날 빈 시간에 <b>들어가지 않는 일은 흐리게</b> 보입니다. 고를 것은 "놓기" 하나입니다.','놓으면 그날 빈 시간이 줄고, 그날이 오면 할 일 맨 위에 섭니다.'])}
{pair('할 일','app15-now-list.jpg',todo(),['맨 위에 <b>오늘 놓아 둔 일</b>이 섭니다. 무지개에서 세운 계획을 그날 다시 만나는 자리입니다. 지금은 계획과 목록이 이어지지 않습니다.','그 아래가 <b>5분이 나면</b>(노란 조각), 그 아래가 <b>시간을 떼어 둘 일</b>입니다. 아직 날을 못 정한 일은 "날 정하기 ›"로 무지개의 그 화면에 갑니다.','초록 바탕 · 초록 번개 · 파란 "오늘" · 주황 점 · 날짜 딱지와 아래 숫자 줄을 없앱니다.'])}
{pair('물음 둘','app15-now-ask.jpg',ask(),['물음마다 붙어 있던 설명과 출처 글을 빼고 <b>물음과 예 · 아니오</b>만 남깁니다(설명은 물음을 누르면 나옵니다).','결과를 초록 상자 글 대신 <b>벽돌 모양</b>으로 보여 줍니다: 짧은 노란 벽돌은 조각, 긴 테두리 벽돌은 덩어리.','"앱 판정으로 되돌리기" 파란 글 대신, 앱이 먼저 답해 둔다는 한 줄만 아래에 둡니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_rainbow.html','w').write(out); print(len(out))
