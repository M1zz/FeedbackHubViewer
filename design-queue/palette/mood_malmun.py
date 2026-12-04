import base64, io
from PIL import Image
ic=Image.open('/Users/hyunholee/Documents/workspace/Auto/말문/IndonesianSmallTalk/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
NI='#3B4CCA'; OR='#F58A1F'; ONOR='#2A1200'
LT=dict(bg='#F5F5FB',card='#FFFFFF',chip='#E9EAF5',ink='#15172B',sub='#62657A',nt=NI,ot='#9A4B00',mine='#FFF0DE')
DK=dict(bg='#0F1124',card='#1B1E38',chip='#2A2E50',ink='#F1F2FA',sub='#A9ADC6',nt='#A8B4FF',ot='#FFA54D',mine='#3A2610')
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(p,body): return f'<div class="phone mp-ph" style="height:480px!important;background:{p["bg"]};color:{p["ink"]}">{SB}{body}</div>'
def tabs(p,act=0):
    t=''.join(f'<span style="flex:1;text-align:center;font-size:9.5px;font-weight:{700 if j==act else 500};color:{p["nt"] if j==act else p["sub"]}">{x}</span>' for j,x in enumerate(['회화','단어장','키보드','퇴근길']))
    return f'<div style="display:flex;align-items:center;min-height:36px;border-radius:14px;background:{p["card"]};box-shadow:0 0 0 1px {p["chip"]}">{t}</div>'
def home(p):
    rows=[('🏢','첫 출근 날','평일 · 6개 장면','0/6'),('🏡','동네에서 보내는 주말','주말 · 6개 장면','0/6'),('✍️','내가 만든 장면','3개','')]
    r=''.join(f'<div class="mp-row" style="{"border-top:1px solid "+p["chip"] if i else ""}"><span style="display:flex;align-items:center;gap:8px;min-width:0"><span style="font-size:17px">{e}</span><span style="display:flex;flex-direction:column;min-width:0"><b>{t}</b><small style="color:{p["sub"]}">{s}</small></span></span><small style="color:{p["sub"]}">{n} ›</small></div>' for i,(e,t,s,n) in enumerate(rows))
    dots=''.join(f'<i style="flex:1;height:5px;border-radius:3px;background:{OR if i<2 else p["chip"]}"></i>' for i in range(6))
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 2px"><b style="font-size:18px">🇮🇩 말문 <small style="color:{p["sub"]};font-weight:500">인도네시아어 ⌄</small></b><span style="color:{p["sub"]};font-size:15px">⚙︎</span></div>
<div class="mp-card" style="background:{NI};color:#fff;gap:5px"><small style="opacity:.9;font-weight:700">오늘 이어서 · 반둥 여행 첫날</small><b style="font-size:16px;white-space:normal">3번째 장면 · 호텔 체크인 🏨</b><div style="display:flex;gap:3px">{dots}</div><small style="opacity:.9">2/6 · 약 4분</small>
<div class="btn" style="background:{OR};color:{ONOR};min-height:38px;margin-top:2px">말문 열기</div></div>
<div style="padding:8px 16px 0;font-size:11px;font-weight:700;color:{p["sub"]}">다른 하루 코스</div>
<div class="mp-card" style="background:{p["card"]};padding:2px 12px">{r}</div>
<div class="bottom">{tabs(p)}</div>''')
def practice(p):
    ch=lambda n,t,m,sel=False: f'<div style="display:flex;gap:8px;align-items:flex-start;padding:8px 10px;border-radius:12px;background:{p["mine"] if sel else p["card"]};{"box-shadow:inset 0 0 0 1.5px "+OR if sel else ""}"><b style="flex:none;width:18px;height:18px;border-radius:50%;background:{OR if sel else p["chip"]};color:{ONOR if sel else p["ink"]};font-size:10px;display:flex;align-items:center;justify-content:center">{n}</b><span style="display:flex;flex-direction:column;min-width:0"><b style="white-space:normal">{t}</b><small style="color:{p["sub"]};white-space:normal">{m}</small></span></div>'
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><span style="color:{p["sub"]};font-size:14px">‹</span><b style="font-size:13px">카페에서 · 2/6</b><b style="font-size:11px;color:{p["ot"]}">★ 20</b></div>
<div style="padding:8px 12px 0;display:flex;flex-direction:column;gap:6px">
<div style="align-self:flex-start;max-width:82%;border-radius:14px 14px 14px 4px;background:{p["card"]};padding:8px 10px;box-shadow:inset 3px 0 0 {NI}"><small style="color:{p["nt"]};font-weight:700">상대 ▸</small><div style="font-weight:700;white-space:normal">Iya! Kopinya enak banget di sini 😍</div><small style="color:{p["sub"]}">네! 여기 커피 정말 맛있어요</small></div>
<div style="align-self:flex-end;max-width:82%;border-radius:14px 14px 4px 14px;background:{p["mine"]};padding:8px 10px"><small style="color:{p["ot"]};font-weight:700">나 ▸</small><div style="font-weight:700;white-space:normal">Bener! Kamu biasanya pesan apa? ☕</div></div>
<div style="align-self:flex-start;max-width:82%;border-radius:14px 14px 14px 4px;background:{p["card"]};padding:8px 10px;box-shadow:inset 3px 0 0 {NI}"><small style="color:{p["nt"]};font-weight:700">상대 ▸</small><div style="font-weight:700;white-space:normal">Cappuccino! Kamu?</div></div></div>
<div style="padding:8px 14px 2px;font-size:11px;font-weight:800;color:{p["ot"]}">내 차례 · 뭐라고 할까요?</div>
<div style="padding:0 12px;display:flex;flex-direction:column;gap:5px">{ch(1,'Aku juga suka cappuccino!','저도 카푸치노 좋아해요!',True)}{ch(2,'Tergantung mood, kadang matcha 🍵','기분에 따라 달라요, 가끔 말차')}</div>
<div class="bottom"><div class="btn" style="background:{OR};color:{ONOR}">🎙 소리 내어 말하기</div></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
out=f'''<h4 class="p2">다시 만든 안 · 쪽빛은 듣는 말, 주황은 내 말</h4>
<p class="lead" style="margin:4px 0 10px">아래 "색만 고친 안"은 바뀌는 게 거의 없어 다시 잡았습니다. 아이콘은 그대로 두고, 아이콘의 두 말풍선을 화면의 규칙으로 삼았습니다. 왼쪽이 지금, 오른쪽이 바꾼 뒤입니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div class="mb-tex"><i style="background:{NI}"></i><i style="background:{OR}"></i><i style="background:#FFFFFF"></i><i style="background:linear-gradient(135deg,{NI} 0 50%,{OR} 50%)"></i></div><div class="mb-words"><span>말문이 트이다</span><span>두 말풍선</span><span>내 차례</span><span>바틱 쪽빛</span><span>먼저 말 걸기</span></div><p class="mb-story">말문은 듣기만 하던 사람이 <b>입을 여는 순간</b>을 만드는 앱입니다. 그래서 <b>쪽빛은 듣는 쪽</b>(상대의 말, 코스, 앱의 틀)이고 <b>주황은 내가 말하는 쪽</b>(내 말풍선, 내 차례의 답, "말문 열기" 단추)입니다. 화면에서 주황이 보이면 "지금 내가 말할 차례"입니다. 지금 화면의 초록 "긍정+" 딱지, 노란 별 칩, 하늘색 소리 단추처럼 뜻이 겹치는 색은 뺍니다.</p>
<ul class="mb-chips"><li><i style="background:{NI}"></i><b>쪽빛</b><code>{NI}</code><span>상대의 말 · 오늘 카드 (흰 글자 6.6:1), 다크 글자는 #A8B4FF</span></li><li><i style="background:{OR}"></i><b>말문 주황</b><code>{OR}</code><span>내 차례 · 주요 단추 바탕 (짙은 글자 8.0:1)</span></li><li><i style="background:#9A4B00"></i><b>주황 글자</b><code>#9A4B00</code><span>밝은 바탕의 색 글자 (6.3:1), 다크는 #FFA54D</span></li><li><i style="background:#F5F5FB"></i><b>옅은 쪽빛 종이</b><code>#F5F5FB</code><span>바탕, 다크는 #0F1124</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">쪽빛 바탕의 흰 말풍선과 주황 말풍선이 이미 "상대와 나"를 말하고 있어 바꾸지 않습니다.</p><p class="mb-note">걸리는 점: 홈에서 하루 코스 카드마다 보이던 여섯 장면 시간표(이모지 줄)는 코스를 눌러야 보이게 됩니다. 연습 화면의 발음 표기(Eh, ka-mu…)와 "긍정+" 판정은 문장을 누르면 나오게 됩니다. 지금 이름 없이 그림만 있는 아래 탭 넷에는 이름을 붙입니다.</p><button class="mb-pick" data-mood="go" data-name="쪽빛은 듣는 말, 주황은 내 말">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈','app06-before-home-light.jpg',home(LT),['지금은 하루 코스 카드가 통째로 줄지어 있어 어디서 시작할지 골라야 합니다. 바꾼 뒤에는 <b>오늘 이어 갈 장면 하나</b>가 쪽빛 카드로 나오고 단추는 <b>"말문 열기"</b> 하나입니다.','다른 코스는 한 줄씩으로 접습니다. 여섯 장면 시간표는 코스 안에서 봅니다.','이름 없던 아래 탭 넷에 <b>이름</b>(회화 · 단어장 · 키보드 · 퇴근길)을 붙이고, 떠 있던 + 단추는 "내가 만든 장면" 줄로 옮깁니다.'])}
{pair('회화 연습','app06-before-practice-light.jpg',practice(LT),['상대의 말은 쪽빛 줄, <b>내 말은 주황 바탕</b>으로 한눈에 갈립니다. 지금은 둘 다 흰 말풍선이고 파란 테로만 구분됩니다. 고르는 칸도 같은 규칙입니다: 내 답을 고를 차례면 주황, 상대의 답을 맞힐 차례면 쪽빛이고 물음 문구는 지금 것을 그대로 씁니다.','문장마다 붙던 발음 표기 줄, "긍정+" 딱지, 재생 단추를 빼고 <b>문장과 뜻 두 줄</b>만 둡니다. 나머지는 문장을 누르면 나옵니다.','위쪽 단추 셋(갈래 · 소리 · 별)은 별 점수만 남기고, 아래에 <b>"소리 내어 말하기"</b> 단추 하나를 둡니다.'])}
<article class="mb"><h4>다크 모드</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{home(DK)}</figure><figure style="{FIG}">{practice(DK)}</figure></div></article>
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_malmun.html','w').write(out); print(len(out))
