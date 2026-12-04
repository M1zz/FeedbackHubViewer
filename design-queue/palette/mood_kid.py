import base64, io
from PIL import Image
ic=Image.open('/Users/hyunholee/Documents/workspace/Auto/아이일정/CalendarSnap/Assets.xcassets/AppIcon.appiconset/AppIcon-dark.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
NV='#1F3A7A'; ORG='#F5871F'; TL='#1FB5A6'
LT=dict(bg='#F6F7FB',card='#FFFFFF',chip='#E8EBF3',ink='#141A2E',sub='#5E6478',nt=NV,btn=NV,note='#FFF4D1',notet='#5A4300')
DK=dict(bg='#0E1220',card='#1A2033',chip='#2A3149',ink='#F0F2FA',sub='#A7AEC4',nt='#A9BEFF',btn='#2F52B0',note='#3A3012',notet='#FFE08A')
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(p,body): return f'<div class="phone mp-ph" style="height:480px!important;background:{p["bg"]};color:{p["ink"]}">{SB}{body}</div>'
def kid(n,c,s=18): return f'<b style="flex:none;width:{s}px;height:{s}px;border-radius:50%;background:{c};color:#1A1200;font-size:{s*.5:.0f}px;display:inline-flex;align-items:center;justify-content:center">{n}</b>'
def bottom(p): return f'<div class="bottom"><div class="btn" style="background:{p["btn"]};color:#fff">◎ 알림장 찍기</div><div style="display:flex;gap:6px;margin-top:6px"><div class="mp-b2" style="flex:1;background:{p["chip"]}">앨범에서</div><div class="mp-b2" style="flex:1;background:{p["chip"]}">문자 붙여넣기</div></div></div>'
def dotspan(cs): return ''.join('<i style="width:5px;height:5px;border-radius:50%;background:'+c+'"></i>' for c in cs)
def home(p):
    days=''.join(f'<span style="flex:1;display:flex;flex-direction:column;align-items:center;gap:2px"><small style="color:{p["sub"]}">{d}</small><b style="width:22px;height:22px;border-radius:50%;display:flex;align-items:center;justify-content:center;{("background:"+p["btn"]+";color:#fff") if n==2 else ""}">{n}</b><span style="display:flex;gap:2px;height:5px">{dotspan(cs)}</span></span>' for d,n,cs in [('월',30,[]),('화',1,[ORG]),('수',2,[ORG,TL]),('목',3,[TL]),('금',4,[]),('토',5,[]),('일',6,[])])
    def ev(k,c,t,when,prep=None):
        pr=f'<small style="align-self:flex-start;background:{p["note"]};color:{p["notet"]};border-radius:6px;padding:1px 6px;font-weight:700">🎒 {prep}</small>' if prep else ''
        return f'<div style="display:flex;gap:8px;padding:7px 0;border-top:1px solid {p["chip"]}">{kid(k,c)}<span style="display:flex;flex-direction:column;gap:2px;min-width:0"><b>{t} <small style="color:{p["sub"]};font-weight:500">{when}</small></b>{pr}</span></div>'
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 2px"><b style="font-size:19px">아이일정</b><span style="color:{p["sub"]};font-size:15px">⚙︎</span></div>
<div class="mp-card" style="background:{p["note"]};color:{p["notet"]};gap:3px"><small style="font-weight:800">내일 챙길 것</small><div style="display:flex;gap:7px;align-items:center">{kid('지',ORG,20)}<b style="font-size:14px;white-space:normal">편한 운동화, 물병</b></div><small>지호 · 숲 체험 · 종일</small></div>
<div class="mp-card" style="background:{p["card"]};gap:6px"><div style="display:flex;justify-content:space-between"><b>12월 첫째 주</b><small style="color:{p["sub"]}">‹ ›</small></div><div style="display:flex">{days}</div></div>
<div style="padding:0 14px"><small style="color:{p["sub"]};font-weight:700">오늘 · 12월 2일 수요일</small>{ev('지',ORG,'숲 체험','종일','편한 운동화, 물병').replace("border-top:1px solid "+p["chip"],"")}{ev('서',TL,'영어 특별활동','오전 11:00')}</div>{bottom(p)}''')
def review(p):
    def row(d,w,k,c,t,prep=None,when='종일'):
        pr=f'<small style="align-self:flex-start;background:{p["note"]};color:{p["notet"]};border-radius:6px;padding:1px 6px;font-weight:700">🎒 {prep}</small>' if prep else f'<small style="color:{p["sub"]}">준비물 없음</small>'
        return f'<div style="display:flex;gap:9px;padding:8px 0;border-top:1px solid {p["chip"]};align-items:flex-start"><span style="flex:none;width:34px;text-align:center;display:flex;flex-direction:column"><b style="font-size:15px;line-height:1.1">{d}</b><small style="color:{p["sub"]}">{w}</small></span><span style="display:flex;flex-direction:column;gap:2px;min-width:0;flex:1"><b style="white-space:normal">{t}</b><small style="color:{p["sub"]}">{when}</small>{pr}</span>{kid(k,c)}</div>'
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><span style="color:{p["sub"]};font-size:14px">✕</span><b style="font-size:13px">읽어 온 일정 4개</b><span></span></div>
<div style="padding:2px 14px 0;font-size:10.5px;color:{p["sub"]};white-space:normal">틀린 곳만 눌러서 고치세요. 필요 없는 일정은 밀어서 지웁니다.</div>
<div class="mp-card" style="background:{p["card"]};padding:0 12px;gap:0"><small style="padding-top:8px;color:{p["nt"]};font-weight:800">2027년 1월</small>{row(5,'화','지',ORG,'가을 운동회','도시락, 운동화').replace("border-top:1px solid "+p["chip"],"")}{row(12,'화','지',ORG,'인형극 관람',None,'오전 10:00')}{row(18,'월','지',ORG,'김장 체험','앞치마')}{row(22,'금','지',ORG,'생일잔치')}</div>
<div class="bottom"><div class="btn" style="background:{p["btn"]};color:#fff">일정 4개 저장 + 알림 받기</div></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
out=f'''<h4 class="p2">다시 만든 안 · 색은 아이의 것, 노란 쪽지는 준비물</h4>
<p class="lead" style="margin:4px 0 10px">앞의 두 제안(색, 첫 화면 단추)은 바뀌는 폭이 작아 디자인을 처음부터 다시 잡았습니다. 아이콘은 그대로 두고, 아이콘 달력 칸의 주황 점과 청록 점(두 아이)을 화면의 규칙으로 삼았습니다. 왼쪽이 지금, 오른쪽이 바꾼 뒤입니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div class="mb-tex"><i style="background:{NV}"></i><i style="background:{ORG}"></i><i style="background:{TL}"></i><i style="background:#FFF4D1"></i></div><div class="mb-words"><span>알림장</span><span>달력 고리</span><span>아이마다 한 색</span><span>준비물 쪽지</span><span>전날 저녁</span></div><p class="mb-story">이 앱이 지켜 주는 것은 일정이 아니라 <b>준비물</b>입니다(도시락, 체육복, 앞치마). 그리고 부모가 가장 먼저 알고 싶은 것은 <b>누구의 일인가</b>입니다. 그래서 <b>주황 · 청록 같은 밝은 색은 아이에게만</b> 줍니다(지호는 주황, 서아는 청록). 앱 자체의 색은 아이콘 달력 고리의 <b>남색</b> 하나이고, 준비물은 냉장고에 붙이는 <b>노란 쪽지</b>로 어디서나 같은 모양입니다. 지금은 앱의 파랑, 아이 색, "종일" 하늘색 칩이 섞여 있습니다.</p>
<ul class="mb-chips"><li><i style="background:{NV}"></i><b>고리 남색</b><code>{NV}</code><span>앱의 색 · 주요 단추 (흰 글자 10:1), 다크 글자는 #A9BEFF</span></li><li><i style="background:{ORG}"></i><b>아이 색</b><code>{ORG}</code><span>아이마다 하나(주황, 청록 …). 동그라미 바탕에만, 글자색으로는 안 씀</span></li><li><i style="background:#FFF4D1"></i><b>준비물 쪽지</b><code>#FFF4D1</code><span>준비물 줄 바탕 (짙은 글자 #5A4300, 8.6:1)</span></li><li><i style="background:#F6F7FB"></i><b>알림장 종이</b><code>#F6F7FB</code><span>바탕, 다크는 #0E1220</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">남색 고리, 주황 머리띠, 칸마다 찍힌 주황 · 청록 점이 이미 이 규칙을 말하고 있어 바꾸지 않습니다.</p><p class="mb-note">걸리는 점: 아래 탭 둘(스캔 · 달력)이 없어지고 달력이 첫 화면이 됩니다. 찍기는 늘 아래 단추에 있습니다. 읽어 온 일정 화면에서 날짜와 메모를 바로 고치던 칸은 줄을 눌러야 열립니다. 고칠 일이 많은 알림장이면 한 번씩 더 눌러야 합니다.</p><button class="mb-pick" data-mood="go" data-name="색은 아이의 것, 노란 쪽지는 준비물">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('첫 화면 (달력)','app08-before-calendar-light.jpg',home(LT),['탭 둘을 없애고 <b>달력이 첫 화면</b>이 됩니다. 맨 위에는 <b>"내일 챙길 것"</b> 노란 쪽지가 먼저 나옵니다. 챙길 것이 없으면 쪽지는 숨습니다.','일정마다 <b>아이 색 동그라미</b>가 앞에 붙고, 준비물은 노란 쪽지 모양으로 같은 자리에 나옵니다.','찍는 단추는 오른쪽 위 작은 아이콘이 아니라 <b>아래쪽 큰 "알림장 찍기"</b> 하나입니다. 앨범과 문자 붙여넣기는 그 밑 작은 단추입니다.'])}
{pair('읽어 온 일정 확인','app08-before-home-light.jpg',review(LT),['일정 하나가 화면 4분의 1을 차지하던 입력 칸 묶음을 <b>한 줄</b>로 줄입니다. 네 개가 한 화면에 다 보입니다.','날짜를 왼쪽에 크게 세워 달력표처럼 읽고, 준비물은 노란 쪽지로 눈에 띕니다. 고칠 때만 줄을 눌러 엽니다.','위쪽 아이콘 다섯(설정 · 휴지통 · 붙여넣기 · 카메라 · 앨범)은 닫기 하나만 남깁니다.'])}
<article class="mb"><h4>다크 모드</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{home(DK)}</figure><figure style="{FIG}">{review(DK)}</figure></div></article>
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_kid.html','w').write(out); print(len(out))
