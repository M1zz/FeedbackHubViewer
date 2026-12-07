import base64, io
from PIL import Image
R='/Users/hyunholee/Documents/workspace/Auto/욕망의 무지개/'
ic=Image.open(R+'ScheduleDensityApp/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
for src,dst in (('02-list','list'),('03-two-questions','ask')):
    im=Image.open(R+f'docs/screenshots/marketing/ko/{src}.png').convert('RGB'); w,h=im.size
    im.crop((int(w*.135),int(h*.275),int(w*.865),h)).resize((460,int(460*(h*.725)/(w*.73)))).save(f'../site/img/app15-now-{dst}.jpg',quality=82)
INK='#17171C'; BG='#E6E7EC'; SUB='#5E606A'; LINE='#D5D7DD'; Y='#F2C230'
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
def cell(k,state):
    # 찬 칸은 가는 색 띠(이미 정해진 것), 빈칸은 크고 흰 벽돌(쓸 수 있는 자리)
    if state=='.': return f'<i style="display:block;flex:1;height:22px;border-radius:3px;background:{EMPTY};box-shadow:inset 0 0 0 1px #B4B7C0"></i>'
    st=f'background:{C[COLS[k]]}' if state=='x' else hatch(C[COLS[k]])
    return f'<i style="display:block;flex:1;height:6px;border-radius:2px;{st}"></i>'
def row(d,wd,pat,today=False):
    n=sum(1 for c in pat if c=='.'); full=n>=5
    cells=''.join(cell(k,c) for k,c in enumerate(pat))
    end=f'<b style="flex:none;width:30px;text-align:center;{MONO};font-size:9.5px;{"background:"+INK+";color:#fff;border-radius:3px;padding:1px 0" if full else "color:"+SUB}">{"빈 "+str(n) if n else "꽉"}</b>'
    return f'<div style="display:flex;align-items:center;gap:3px;padding:3px 12px;{"box-shadow:inset 3px 0 0 "+INK if today else ""}"><span style="{MONO};font-size:9.5px;width:38px;flex:none;white-space:nowrap;color:{INK if today else SUB};font-weight:{700 if today else 400}">{d} {wd}</span>{cells}{end}</div>'
def wall():
    rows=[('3/2','월','x....x.'),('3/3','화','o.x..o.'),('3/4','수','ox...x.',True),('3/5','목','xx.....'),('3/6','금','ox.x...'),
          ('3/7','토','xo.x...'),('3/8','일','xo.xx..'),('3/9','월','.x.ox..'),('3/10','화','xxxoxxo'),('3/11','수','.xxo..x')]
    body=''.join(row(*r) for r in rows)
    return ph(f"""<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><b style="font-size:17px">무지개</b><span style="font-size:15px;color:{SUB}">⚙︎ &nbsp;＋</span></div>
<div style="margin:8px 12px 8px;padding:9px 10px;background:{INK};color:#fff;border-radius:4px"><small style="{MONO};opacity:.7">가장 여유 있는 날</small><div style="display:flex;align-items:center;gap:8px;margin-top:2px"><b style="font-size:14px;flex:1">3/5 목 · 다섯 자리 비었어요</b><span style="background:#fff;color:{INK};border-radius:3px;padding:4px 7px;font-size:11px;font-weight:700">무엇을 할까 ›</span></div></div>
{body}
<div style="padding:6px 14px 0;display:flex;gap:6px;align-items:center;font-size:10px;color:{SUB}"><i style="display:block;width:16px;height:14px;border-radius:3px;background:#fff;box-shadow:inset 0 0 0 1px #B4B7C0"></i><span>빈칸</span><i style="display:block;width:16px;height:5px;border-radius:2px;background:{C['b']}"></i><span>손대는 날</span><i style="display:block;width:16px;height:5px;border-radius:2px;{hatch(C['b'])}"></i><span>걸려 있는 날</span></div>
<div style="position:absolute;left:0;right:0;bottom:0;display:flex;border-top:1px solid {LINE};background:{BG};font-size:11px"><span style="flex:1;text-align:center;padding:9px 0;color:{SUB}">할 일</span><span style="flex:1;text-align:center;padding:9px 0;font-weight:700;box-shadow:inset 0 2px 0 {INK}">무지개</span></div>""")
def cand(t,sub,dur,first=False):
    btn=f'background:{INK};color:#fff' if first else f'box-shadow:inset 0 0 0 1.5px {INK}'
    return f'<div style="display:flex;align-items:center;gap:8px;padding:9px 0;border-top:1px solid {LINE}"><span style="flex:1;white-space:normal"><b style="font-size:12.5px">{t}</b><br><small style="color:{SUB}">{sub}</small></span><small style="{MONO};color:{SUB}">{dur}</small><span style="border-radius:3px;padding:5px 8px;font-size:11px;font-weight:700;{btn}">놓기</span></div>'
def plan():
    return ph(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0;color:{SUB}"><span>‹ 무지개</span></div>
<div style="padding:8px 14px 0"><small style="{MONO};color:{SUB}">여유 있는 날</small><div style="font-size:18px;font-weight:700;margin-top:2px">3/5 목에 무엇을 할까요?</div></div>
<div style="margin-top:8px">{row('3/5','목','xx.....',True)}</div>
<div style="padding:4px 14px 0;color:{SUB};font-size:11px;white-space:normal">다섯 자리가 비었습니다. 시간을 떼어 둬야 하는 일을 여기에 놓으세요.</div>
<div style="padding:10px 14px 0"><small style="{MONO};color:{SUB}">마감이 가까운 순</small>{cand('머리말 쓰기','3분기 보고서 · 3/9까지','1시간 30분',True)}{cand('부산 여행 계획','3/14까지','1시간')}{cand('지역별 그래프 그리기','3분기 보고서','1시간')}</div>
<div style="position:absolute;left:14px;right:14px;bottom:14px;color:{SUB};font-size:11px;white-space:normal">놓으면 그날 줄에 벽돌이 생깁니다. 5분 조각은 여기 나오지 않습니다.</div>''')
def item(t,sub='',right=''):
    return f'<div style="display:flex;align-items:center;gap:8px;padding:8px 0;border-top:1px solid {LINE}"><i style="width:14px;height:14px;border:1.5px solid {SUB};border-radius:3px;flex:none"></i><span style="flex:1;white-space:normal"><span style="font-size:12.5px">{t}</span>{"<br><small style=color:"+SUB+">"+sub+"</small>" if sub else ""}</span><small style="{MONO};color:{SUB}">{right}</small></div>'
def piece(t,sub):
    return f'<div style="display:flex;align-items:center;gap:8px;background:{Y};color:{INK};border-radius:3px;padding:9px 10px;margin-top:4px"><b style="font-size:13px">ϟ</b><span style="flex:1"><b style="font-size:13px">{t}</b>{"<br><small>"+sub+"</small>" if sub else ""}</span><small style="{MONO}">5분</small></div>'
def todo():
    return ph(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><b style="font-size:17px">할 일</b><span style="font-size:15px;color:{SUB}">⇪ &nbsp;＋</span></div>
<div style="padding:8px 12px 0"><small style="{MONO};color:{SUB}">5분이 나면 · 셋</small>{piece('영수증 사진 찍기','연말정산')}{piece('다나에게 금요일 답장','')}{piece('지난 분기 파일 열기','3분기 보고서')}</div>
<div style="padding:12px 12px 0"><small style="{MONO};color:{SUB}">시간을 떼어 둘 일 · 다섯</small>{item('자른 면 사포질','주방 선반','오늘')}{item('머리말 쓰기','3분기 보고서','날 정하기 ›')}{item('부산 여행 계획','3/14까지','날 정하기 ›')}{item('도서관 책 연장','','3/6 금')}{item('화분에 물 주기','','3/7 토')}</div>
<div style="padding:8px 12px 0;color:{SUB};font-size:11px">끝낸 일 2 ›</div>
<div style="position:absolute;left:0;right:0;bottom:0;display:flex;border-top:1px solid {LINE};background:{BG};font-size:11px"><span style="flex:1;text-align:center;padding:9px 0;font-weight:700;box-shadow:inset 0 2px 0 {INK}">할 일</span><span style="flex:1;text-align:center;padding:9px 0;color:{SUB}">무지개</span></div>''')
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
out=f'''<h4 class="p2">디자인 시안 · 하루는 벽돌 한 줄, 자리마다 무지개 한 색</h4>
<p class="lead" style="margin:4px 0 10px">레퍼런스는 아이콘에 이미 있는 <b>벽돌 쌓기</b>입니다. 벽돌 한 줄이 하루이고, 벽돌 하나가 그날 굴리는 일 하나입니다. 하루에는 자리가 일곱 개 있고, <b>첫째 자리는 늘 빨강, 둘째는 주황 … 일곱째는 보라</b>입니다. <b>빈 자리가 주인공</b>입니다. 빈칸은 크고 흰 벽돌로, 이미 찬 칸은 가는 색 띠로 줄였습니다. 찬 칸은 어차피 정해진 것이고, 정할 수 있는 것은 빈칸이기 때문입니다. 그리고 이 앱의 쓸모는 <b>여유 있는 날을 어떻게 쓸지 정하는 것</b>이므로, 화면이 빡빡한 날이 아니라 여유 있는 날을 먼저 말하고 거기에 일을 놓게 합니다. 지금 화면은 빈칸이 바탕에 묻혀 보이지 않고, 같은 세로줄 안에서 색이 바뀝니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div style="background:#14131A;padding:14px">{strip}</div><div class="mb-words"><span>벽돌 쌓기</span><span>한 줄이 하루</span><span>꽉 찬 줄</span><span>5분 조각</span><span>먹색 글자</span></div><p class="mb-story"><b>무지개색은 자리의 것</b>입니다. 같은 세로줄은 언제나 같은 색이라, 일곱 색이 다 켜진 날이 꽉 찬 날입니다. 앱 자신은 색을 쓰지 않고 먹색으로만 말합니다(지금의 시스템 파랑 단추 · 탭 · 초록 줄 바탕을 없앱니다). 예외는 하나, <b>노랑은 "5분이 나면 집는 조각"</b>입니다. 지금은 조각이 초록 번개와 초록 바탕, "5분에 집기" 초록 딱지로 흩어져 있습니다. <b>흰 벽돌은 빈칸, 가는 색 띠는 손대는 날, 빗금 띠는 아직 걸려 있는 날</b>입니다. 걸려 있는 날도 자리를 차지하므로 빈칸처럼 보이면 안 됩니다. 지금은 옅은 색으로 나눠서 밝은 화면에서 구분이 잘 안 됩니다.</p>
<ul class="mb-chips"><li><i style="background:{INK}"></i><b>먹색</b><code>{INK}</code><span>글자 · 고른 단추 · 꽉 찬 줄 (바탕 위 16:1)</span></li>
<li><i style="background:{Y}"></i><b>조각 노랑</b><code>{Y}</code><span>5분 조각의 바탕. 그 위 글자는 먹색 (10:1)</span></li>
<li><i style="background:{EMPTY}"></i><b>빈칸 흰색</b><code>{EMPTY}</code><span>비어 있는 자리. 화면에서 가장 밝은 것. 테두리 #B4B7C0</span></li>
<li><i style="background:{BG}"></i><b>줄눈 회색</b><code>{BG}</code><span>바탕. 다크에서는 아이콘의 밤색 #14131A</span></li>
<li><i style="background:{SUB}"></i><b>보조 글자</b><code>{SUB}</code><span>날짜 · 설명 (5.6:1)</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">무지개색 벽돌이 줄지어 쌓인 모양. 화면이 이 아이콘을 따라가므로 바꾸지 않습니다.</p><p class="mb-note">걸리는 점: 색이 자리의 것이 되면 <b>색으로 일을 구분할 수 없습니다</b>. 같은 세로줄에서 한 일이 끝나고 다른 일이 시작돼도 같은 색이라, 두 일 사이를 한 칸 띄우거나 벽돌을 누르면 일 이름이 뜨게 해야 합니다. 지금 일마다 고른 색이 있다면 그 설정은 쓸모가 없어집니다. "여유 있는 날 쓰기"는 디자인이 아니라 <b>새 기능</b>입니다. 일에 걸리는 시간과 마감이 적혀 있어야 추천 순서가 맞고, 하루 자리 수(일곱)를 사람마다 다르게 둘지도 정해야 합니다. 맥 화면은 따로 맞춰야 합니다.<button class="mb-pick" data-mood="go" data-name="하루는 벽돌 한 줄, 자리마다 무지개 한 색">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('무지개','app15-before-rainbow-light.jpg',wall(),['<b>빈칸이 크고 흰 벽돌</b>이고, 찬 칸은 가는 색 띠입니다. 화면에서 밝게 보이는 곳이 곧 쓸 수 있는 자리입니다.','<b>같은 세로줄은 같은 색</b>입니다: 빨강 · 주황 · 노랑 · 초록 · 파랑 · 남색 · 보라. 색이 많이 켜진 줄일수록 빡빡한 날입니다.','맨 위 한 줄이 <b>가장 여유 있는 날</b>을 먼저 말하고, 누르면 그날 무엇을 할지 고르는 화면으로 갑니다. 오른쪽 숫자는 찬 개수가 아니라 <b>빈칸 수</b>이고, 여유 있는 날에 먹색 딱지가 붙습니다.'])}
{pair_new('여유 있는 날 쓰기',plan(),['여유 있는 날(또는 아무 날의 빈칸)을 누르면 <b>"이 날에 무엇을 할까요?"</b>가 뜹니다.','시간을 떼어 둬야 하는 일(덩어리)만 <b>마감이 가까운 순</b>으로 나옵니다. 고를 것은 "놓기" 하나입니다.','놓으면 무지개의 그날 줄에 벽돌이 생기고, 할 일 목록의 그 일 오른쪽에 날짜가 적힙니다.'])}
{pair('할 일','app15-now-list.jpg',todo(),['목록을 둘로 나눕니다: <b>5분이 나면</b>(노란 조각)과 <b>시간을 떼어 둘 일</b>. 짬이 나면 노란 것만 보면 됩니다.','초록 바탕 · 초록 번개 · 파란 "오늘" · 주황 점 · 날짜 딱지로 흩어진 표시를 <b>노랑 하나와 오른쪽 작은 글자</b>로 줄입니다.','시간을 떼어 둘 일에는 오른쪽에 <b>놓은 날짜</b>가 적히고, 아직 날을 못 정한 일은 <b>"날 정하기 ›"</b>로 위에 모입니다. 아래의 ϟ3 ○2 ◷3 ✓2 숫자 줄은 없앱니다.'])}
{pair('물음 둘','app15-now-ask.jpg',ask(),['물음마다 붙어 있던 설명과 출처 글을 빼고 <b>물음과 예 · 아니오</b>만 남깁니다(설명은 물음을 누르면 나옵니다).','결과를 초록 상자 글 대신 <b>벽돌 모양</b>으로 보여 줍니다: 짧은 노란 벽돌은 조각, 긴 테두리 벽돌은 덩어리.','"앱 판정으로 되돌리기" 파란 글 대신, 앱이 먼저 답해 둔다는 한 줄만 아래에 둡니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_rainbow.html','w').write(out); print(len(out))
