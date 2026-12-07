NILA='#2F3FA8'; OR='#F28C1E'; ONO='#1A1206'; INK='#14162B'; SUB='#5A5E78'; LINE='#C9CCE0'; BG='#FFFFFF'
MONO='font-family:ui-monospace,Menlo,monospace'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(body): return f'<div class="phone mp-ph" style="height:480px!important;background:{BG};color:{INK}">{SB}{body}</div>'
def tabs(on):
    t=''.join(f'<span style="flex:1;text-align:center;padding:9px 0;{"font-weight:800;color:"+NILA+";box-shadow:inset 0 2px 0 "+NILA if x==on else "color:"+SUB}">{x}</span>' for x in ('대화','내 표현','설정'))
    return f'<div style="position:absolute;left:0;right:0;bottom:0;display:flex;border-top:1px solid {LINE};background:#fff;font-size:11.5px">{t}</div>'
def trow(t,name,state):
    if state=='now': return f'<div style="display:flex;align-items:center;gap:10px;padding:9px 10px;margin:0 -10px;background:{OR};color:{ONO};border-radius:4px"><b style="{MONO};font-size:12px">{t}</b><b style="flex:1;font-size:13.5px">{name}</b><b style="font-size:11px">지금</b></div>'
    mark='✓' if state=='done' else ''
    return f'<div style="display:flex;align-items:center;gap:10px;padding:9px 0;border-top:1px solid {LINE};{"color:"+SUB if state=="done" else ""}"><span style="{MONO};font-size:12px;color:{SUB}">{t}</span><span style="flex:1;font-size:13.5px">{name}</span><b style="color:{NILA}">{mark}</b></div>'
def home():
    rows=trow('09:00','공항 입국심사','done')+trow('11:00','공항철도 표 사기','now')+trow('14:30','호텔 체크인','')+trow('16:00','사진 부탁하기','')+trow('19:00','저녁 주문','')+trow('21:30','로비에서 길 묻기','')
    return ph(f'''<div style="padding:10px 16px 0"><small style="{MONO};color:{SUB}">🇮🇩 인도네시아어 · 하루 코스</small><div style="font-size:21px;font-weight:800;margin-top:2px;letter-spacing:-.3px">반둥 여행 첫날</div><div style="color:{SUB};font-size:12px;margin-top:2px">여섯 장면 중 하나 끝 · 다음은 약 2분</div></div>
<div style="padding:10px 16px 0">{rows}</div>
<div style="position:absolute;left:16px;right:16px;bottom:50px"><div class="btn" style="background:{OR};color:{ONO};border-radius:6px;font-size:14px">말문 열기</div><div style="text-align:center;margin-top:9px;font-size:12px;color:{NILA};font-weight:700">다른 장면 고르기 ›</div></div>{tabs('대화')}''')
def opt(t,sub): return f'<div style="display:flex;align-items:center;gap:8px;padding:10px 0;border-top:1px solid {LINE}"><span style="flex:1"><b style="font-size:13px">{t}</b><br><small style="color:{SUB}">{sub}</small></span><span style="color:{SUB}">›</span></div>'
def scene():
    return ph(f'''<div style="padding:8px 16px 0;color:{SUB}">‹ 반둥 여행 첫날</div>
<div style="padding:10px 16px 0"><small style="{MONO};color:{SUB}">11:00 · 두 번째 장면</small><div style="font-size:21px;font-weight:800;margin-top:2px">공항철도 표 사기</div></div>
<div style="padding:12px 16px 0"><div style="border-left:3px solid {NILA};padding:2px 0 2px 10px"><small style="color:{NILA};font-weight:700">듣는 말</small><div style="font-size:14px;font-weight:700;white-space:normal">Mau ke mana, Pak?</div><small style="color:{SUB}">어디로 가세요?</small></div>
<div style="border-right:3px solid {OR};padding:2px 10px 2px 0;margin-top:10px;text-align:right"><small style="color:#9A5200;font-weight:700">내 말</small><div style="font-size:14px;font-weight:700;white-space:normal">Ke Bandung, satu tiket.</div><small style="color:{SUB}">반둥이요, 표 한 장이요.</small></div></div>
<div style="padding:12px 16px 0">{opt('발음만 연습하기','듣고 따라 말하면 점수가 나와요')}{opt('대본으로 읽기','대화 전체를 한 번에 봐요')}{opt('듣기만 하기','운전 중이나 걸을 때. 퇴근길 모드')}</div>
<div style="position:absolute;left:16px;right:16px;bottom:16px"><div class="btn" style="background:{OR};color:{ONO};border-radius:6px;font-size:14px">말문 열기</div></div>''')
def li(t,sub,right='›'): return f'<div style="display:flex;align-items:center;gap:8px;padding:10px 0;border-top:1px solid {LINE}"><span style="flex:1"><span style="font-size:13px;font-weight:700">{t}</span>{"<br><small style=color:"+SUB+">"+sub+"</small>" if sub else ""}</span><small style="color:{SUB}">{right}</small></div>'
def mine():
    seg=f'<div style="display:flex;border:1.5px solid {INK};border-radius:6px;overflow:hidden;font-size:12.5px;font-weight:700"><span style="flex:1;text-align:center;padding:7px 0">표현</span><span style="flex:1;text-align:center;padding:7px 0;background:{INK};color:#fff">내가 만든 장면</span></div>'
    return ph(f'''<div style="padding:10px 16px 0"><div style="font-size:21px;font-weight:800">내 표현</div><div style="margin-top:10px">{seg}</div></div>
<div style="padding:10px 16px 0">{li('사무실 첫인사','직접 만듦 · 대화 6줄')}{li('단골 카페 주문','AI가 만듦 · 대화 8줄')}{li('하숙집 주인과','함께 보는 중 · 두 사람','공유')}</div>
<div style="padding:14px 16px 0"><small style="{MONO};color:{SUB}">새 장면</small>
<div style="display:grid;grid-template-columns:1fr 1fr;gap:6px;margin-top:6px">{"".join(f'<span style="border:1.5px solid {INK};border-radius:6px;padding:9px 6px;text-align:center;font-size:12px;font-weight:700">{t}</span>' for t in ('AI로 만들기','직접 쓰기','대화 붙여 넣기','학습 노트에서'))}</div></div>{tabs('내 표현')}''')
def sett():
    return ph(f'''<div style="padding:10px 16px 0"><div style="font-size:21px;font-weight:800">설정</div></div>
<div style="margin:10px 16px 0;border:1.5px solid {INK};border-radius:6px;padding:10px 12px;display:flex;align-items:center;gap:10px"><span style="font-size:26px">🇮🇩</span><span style="flex:1"><small style="color:{SUB}">배우는 언어</small><br><b style="font-size:15px">인도네시아어</b></span><b style="color:{NILA};font-size:12px">바꾸기</b></div>
<div style="padding:8px 16px 0">{li('말문 Pro','모든 하루 코스와 AI 장면')}{li('키보드','채팅창에서 내 표현 꺼내 쓰기')}{li('연습 기록','3일 연속 · 이번 주 4회')}{li('사용 방법 다시 보기','')}{li('앞으로 만들 기능','')}{li('문의 · 지원','')}</div>{tabs('설정')}''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs,nowtext=''):
    lis=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    left=f'<img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box">' if img else f'<div style="height:480px;border-radius:22px;border:2px dashed #B9BBC3;box-sizing:border-box;display:flex;align-items:center;justify-content:center;text-align:center;color:#5E606A;font-size:13px;padding:20px;line-height:1.7">{nowtext}</div>'
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{left}<figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{lis}</ul></div></article>'''
board=''.join(f'<div style="display:flex;gap:14px;padding:5px 0;border-top:1px solid #33375A;{MONO};font-size:12px;color:{c}"><span>{t}</span><span style="flex:1">{n}</span><span>{s}</span></div>' for t,n,s,c in (('09:00','공항 입국심사','끝','#8E93B8'),('11:00','공항철도 표 사기','지금',OR),('14:30','호텔 체크인','','#E8EAF6'),('16:00','사진 부탁하기','','#E8EAF6')))
cut=''.join(f'<li><b>{a}</b> → {b}</li>' for a,b in (('홈 구역 7개','다음 장면 하나와 그 하루의 시각표'),('탭 4개 + 주황 ＋ + 위쪽 톱니','탭 3개(대화 · 내 표현 · 설정)'),('연습 방식 7가지가 홈 · 탭 · 구역에 흩어짐','"말문 열기" 하나. 나머지 셋은 장면 안에서'),('만들기 길 4가지가 ＋ 메뉴와 연습 도구에 나뉨','내 표현 ▸ 내가 만든 장면 한곳'),('키보드 탭 · 퇴근길 모드 탭','설정의 한 줄 · 장면의 "듣기만 하기"')))
out=f'''<h4 class="p2">디자인 시안 2 · 하루는 시각표, 지금 장면은 주황</h4>
<p class="lead" style="margin:4px 0 10px">"너무 복잡하다"는 지적이 맞습니다. 앞 시안은 모양만 바꾸고 <b>가짓수는 그대로</b> 두었습니다. 이번에는 정해 주신 네 가지(홈은 다음 장면 하나 · 탭은 셋 · 홈의 연습은 말문 열기 하나 · 만들기는 내 표현 안)대로 줄였습니다. 레퍼런스는 <b>역의 출발 시각표</b>입니다. 하루 코스가 이미 시각이 붙은 장면들이기 때문입니다. 기능은 지우지 않고 자리만 옮깁니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div style="background:#14162B;padding:12px 14px">{board}</div>
<div class="mb-words"><span>출발 시각표</span><span>지금 한 줄</span><span>가는 줄</span><span>쪽빛 듣는 말</span><span>주황 내 말</span></div>
<p class="mb-story">색의 뜻은 승인하신 그대로입니다: <b>쪽빛은 듣는 말, 주황은 내 말.</b> 여기에 하나를 더합니다. <b>주황은 "지금 내가 할 것"</b>입니다. 화면마다 주황은 한 곳뿐입니다(지금 장면 줄과 "말문 열기"). 옅은 카드와 그림자 대신 흰 바탕에 먹색 글자와 가는 줄로 가릅니다. 가시성 지적도 여기서 풉니다.</p>
<ul class="mb-chips"><li><i style="background:{OR}"></i><b>주황</b><code>{OR}</code><span>지금 할 것 · 내 말. 위 글자는 짙은 색 (8:1)</span></li>
<li><i style="background:{NILA}"></i><b>쪽빛</b><code>{NILA}</code><span>듣는 말 · 고른 탭 · 누르는 글 (흰 바탕 8.6:1)</span></li>
<li><i style="background:{INK}"></i><b>먹색</b><code>{INK}</code><span>글자 · 테두리 (17:1)</span></li>
<li><i style="background:{SUB}"></i><b>보조 글자</b><code>{SUB}</code><span>시각 · 설명 (6.5:1)</span></li></ul></article>
<article class="mb"><h4>무엇이 줄어드나</h4><ul style="margin:0;padding-left:18px;font-size:13.5px;line-height:1.75">{cut}</ul>
<p class="mb-note">아이콘은 그대로입니다.</p>
<p class="mb-note">걸리는 점: 하루 코스를 안 쓰고 상황별 회화만 고르던 분은 "다른 장면 고르기"로 한 번 더 들어가야 합니다. 퇴근길 모드를 날마다 쓰는 분은 탭 한 번이 장면을 연 뒤 한 번으로 바뀝니다. 키보드 탭이 없어져 키보드 기능을 알릴 자리가 줄어듭니다. 홈에서 Pro 단추가 사라집니다(설정 맨 위와 잠긴 장면에서 만납니다). 화면 대부분을 다시 짜는 큰 변경이라 "미리 써 보기" 스위치 뒤에 둡니다.</p>
<button class="mb-pick" data-mood="go" data-name="하루는 시각표, 지금 장면은 주황">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('대화 (홈)','app06-now-home.jpg',home(),['홈은 <b>지금 하루 코스의 시각표</b> 하나입니다. 다음 장면 줄만 주황이고, 끝낸 장면에는 표시가 붙습니다.','단추는 <b>"말문 열기" 하나</b>입니다. 다른 코스와 상황별 회화는 "다른 장면 고르기" 한 줄 안에 있습니다.','위쪽 톱니와 빈 줄, 떠 있는 주황 ＋, 카드마다 있던 그림 줄과 진행 막대가 없어집니다. 배우는 언어는 맨 위 작은 글자로만 보입니다.'])}
{pair('장면','',scene(),['장면을 누르면 <b>듣는 말(쪽빛, 왼쪽)과 내 말(주황, 오른쪽)</b>이 먼저 한 쌍 보입니다.','홈의 "연습 도구" 구역과 퇴근길 모드 탭에 있던 것이 여기 <b>세 줄</b>로 옵니다: 발음만 연습하기 · 대본으로 읽기 · 듣기만 하기.','가장 아래 "말문 열기"가 기본 연습입니다.'],'지금은 장면을 누르면 바로 연습이 시작되고,<br>발음 연습 · 대본 보기 · 퇴근길 모드는<br>홈의 다른 구역과 다른 탭에서<br>장면을 다시 골라야 합니다.')}
{pair('내 표현','',mine(),['"내 표현" 탭에 <b>표현 / 내가 만든 장면</b> 둘을 둡니다.','만드는 길 넷(AI로 만들기 · 직접 쓰기 · 대화 붙여 넣기 · 학습 노트에서)이 <b>한곳</b>에 모입니다.','함께 보는 장면은 따로 구역을 두지 않고 목록에서 "공유" 표시로 보입니다.'],'지금은 만들기가 홈의 ＋ 메뉴(둘),<br>연습 도구의 "대화 가져오기",<br>다른 화면의 "학습 노트 가져오기"로<br>흩어져 있고, 만든 장면은 홈의<br>세 구역에 나뉘어 보입니다.')}
{pair('설정','app06-now-settings.jpg',sett(),['설정이 <b>탭</b>이 됩니다. 어느 화면에서든 한 번에 갑니다.','맨 위가 <b>배우는 언어</b>입니다. 설정에서 가장 자주 바꾸는 것입니다.','키보드 관리와 연습 기록이 여기 한 줄씩으로 옵니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_malmun2.html','w').write(out); print(len(out))
