import base64, io
from PIL import Image
ic=Image.open('/Users/hyunholee/Documents/workspace/Auto/이어생각/ThinkFlow/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
OR='#F26A1B'; ONOR='#241100'
LT=dict(bg='#FAF7F2',card='#FFFFFF',chip='#EFEAE2',ink='#1C1A18',sub='#6B655E',kt='#9D4B00',soft='#FFF1E4')
DK=dict(bg='#141312',card='#211F1D',chip='#33302C',ink='#F5F1EA',sub='#B3ACA3',kt='#FF8A45',soft='#3A2413')
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(p,body): return f'<div class="phone mp-ph" style="height:480px!important;background:{p["bg"]};color:{p["ink"]}">{SB}{body}</div>'
def pill(p,on): return f'<i style="flex:none;display:inline-block;width:16px;height:11px;border-radius:6px;background:{OR if on else "#9A948C"}"></i>'
def home(p):
    rows=[('앱 매출과 롱테일','상위 20% 앱에 집중하는 게 나을까?','1일 전'),('회의 전에 질문 세 개','아직 끊어둔 문장 없음','3일 전'),('읽은 책 정리','밑줄만으로 충분할까?','6일 전')]
    r=''.join(f'<div class="mp-row" style="{"border-top:1px solid "+p["chip"] if i else ""}"><span style="display:flex;flex-direction:column;min-width:0"><b>{t}</b><small style="color:{p["sub"]};overflow:hidden;text-overflow:ellipsis">{pill(p,False)} {s}</small></span><small style="color:{p["sub"]}">{d}</small></div>' for i,(t,s,d) in enumerate(rows))
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 2px"><b style="font-size:19px">이어생각</b><span style="color:{p["sub"]};font-size:15px">⚙︎</span></div>
<div class="mp-card" style="background:{p["card"]};gap:6px;box-shadow:inset 3px 0 0 {OR}"><small style="color:{p["kt"]};font-weight:800;display:flex;align-items:center;gap:6px">{sym(p,'끊어둔 문장',18)} 여기서 이어서 · 어제 멈춘 곳</small>
<b style="font-size:14.5px;line-height:1.35;white-space:normal">그렇다면 '의도적 지루함'을 설계하면 깊은 사고가 회복될까?</b>
<small style="color:{p["sub"]};white-space:normal;display:flex;gap:6px;align-items:flex-start">{sym(p,'핵심',16)}<span>보상 지연의 격차가 깊은 사고를 방해한다 · 숏폼 vs 딥워크</span></small>
<div class="btn" style="background:{OR};color:{ONOR};min-height:38px;margin-top:2px">이어서 생각하기</div></div>
<div style="padding:8px 16px 0;font-size:11px;font-weight:700;color:{p["sub"]}">다른 생각 3</div>
<div class="mp-card" style="background:{p["card"]};padding:2px 12px">{r}</div>
<div class="bottom"><div style="display:flex;gap:6px"><div class="mp-b2" style="flex:1;background:{p["chip"]};justify-content:flex-start;padding:0 12px;color:{p["sub"]}">새 생각 적기…</div><div class="mp-b2" style="background:{p["chip"]};padding:0 10px">흩어진 메모 1</div></div></div>''')
GLY={
 '메모':'<path d="M5 19l1-4L16 5l3 3L9 18z" fill="none" stroke="C" stroke-width="2" stroke-linejoin="round"/>',
 '정리':'<path d="M5 7h14M5 12h14M5 17h9" fill="none" stroke="C" stroke-width="2.2" stroke-linecap="round"/>',
 '핵심':'<path d="M12 4l8 8-8 8-8-8z" fill="C"/>',
 '요약':'<path d="M6 16c0-5 2-7 5-8M14 16c0-5 2-7 5-8" fill="none" stroke="C" stroke-width="2.4" stroke-linecap="round"/><circle cx="7" cy="16" r="2.2" fill="C"/><circle cx="15" cy="16" r="2.2" fill="C"/>',
 '자료':'<path d="M9 12l5-5a3 3 0 0 1 4 4l-7 7a4.5 4.5 0 0 1-6-6l6-6" fill="none" stroke="C" stroke-width="2" stroke-linecap="round"/>',
 '끊어둔 문장':'<path d="M6 5v6a3 3 0 0 0 3 3h9M14 10l4 4-4 4" fill="none" stroke="C" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>',
}
def sym(p,kind,s=22):
    if kind=='핵심': bg,fg=p['ink'],p['bg']
    elif kind=='끊어둔 문장': bg,fg=OR,ONOR
    elif kind=='자료': bg,fg='transparent',p['sub']
    else: bg,fg=p['chip'],p['ink']
    ring=f'box-shadow:inset 0 0 0 1.5px {p["sub"]};' if kind=='자료' else ''
    return f'<i style="flex:none;width:{s}px;height:{s}px;border-radius:50%;background:{bg};{ring}display:inline-flex;align-items:center;justify-content:center"><svg viewBox="0 0 24 24" width="{s*.62:.0f}" height="{s*.62:.0f}">{GLY[kind].replace("C",fg)}</svg></i>'
def thread(p):
    def it(stage,txt,who='나',mine=True):
        return f'<div style="display:flex;gap:8px;padding:7px 0;border-top:1px solid {p["chip"]}">{sym(p,stage)}<span style="display:flex;flex-direction:column;gap:1px;min-width:0"><small style="color:{p["sub"]}">{who} · {stage}</small><span style="white-space:normal;{"font-weight:700" if stage=="핵심" else ""}{"" if mine else ";color:"+p["sub"]}">{txt}</span></span></div>'
    return ph(p,f'''<div style="display:flex;justify-content:space-between;padding:8px 14px 0;font-size:14px;color:{p["sub"]}"><span>‹</span><b style="color:{p["ink"]};font-size:13px">숏폼 vs 딥워크</b><span>⋯</span></div>
<div class="mp-card" style="background:{p["soft"]};flex-direction:row;gap:8px;align-items:flex-start">{sym(p,'끊어둔 문장')}<span style="display:flex;flex-direction:column;gap:2px;min-width:0"><small style="color:{p["kt"]};font-weight:800">끊어둔 문장</small><b style="white-space:normal;font-size:12.5px">그렇다면 '의도적 지루함'을 설계하면 깊은 사고가 회복될까?</b></span></div>
<div style="padding:0 14px">{it('메모','릴스를 30분 보고 나면 책 한 쪽도 눈에 안 들어온다.')}{it('핵심','보상 지연 시간의 격차가 깊은 사고를 방해한다')}{it('자료','도파민 보상의 즉시성이 클수록 지연 보상을 견디는 능력이 약해진다.','Claude',False)}{it('정리','주의력은 근육처럼 훈련할 수 있다.')}</div>
<div class="bottom"><div class="btn" style="background:{OR};color:{ONOR}">이어서 생각하기</div><div class="mp-b2" style="margin-top:6px;background:{p["chip"]}">여기서 끊어두기</div></div>''')
def legend(p):
    rows=[('메모','연필','떠오른 대로 적은 것'),('정리','줄 맞춘 목록','다듬어 정돈한 것'),('핵심','꽉 찬 마름모','이 생각의 알맹이. 유일하게 꽉 찬 검정'),('요약','따옴표','한 줄로 줄인 결론'),('자료','클립 (테만)','내 생각이 아닌 붙인 자료'),('끊어둔 문장','이어지는 화살표','내일 여기서부터. 유일한 주황')]
    return '<ul style="list-style:none;margin:0;padding:0;display:grid;gap:8px;font-size:13.5px">'+''.join(f'<li style="display:flex;gap:10px;align-items:center">{sym(p,k,30)}<span><b>{k}</b> · {n}<br><span style="color:var(--soft);font-size:12.5px">{d}</span></span></li>' for k,n,d in rows)+'</ul>'
def bridge(p):
    return ph(p,f'''<div style="display:flex;justify-content:space-between;padding:8px 14px 0;font-size:14px;color:{p["sub"]}"><span>✕</span><b style="color:{p["ink"]};font-size:13px">여기서 끊어두기</b><span></span></div>
<div style="padding:6px 14px 0;display:flex;flex-direction:column;gap:3px"><small style="color:{p["sub"]}">{pill(p,False)} 방금 쓴 생각</small><span style="color:{p["sub"]};white-space:normal">지루함을 피하지 말고 일정에 넣어 두면 어떨까. 하루 20분 아무것도 안 하는 시간.</span></div>
<div class="mp-card" style="background:{p["soft"]};gap:4px;box-shadow:inset 0 0 0 1.5px {OR}"><small style="color:{p["kt"]};font-weight:800;display:flex;align-items:center;gap:6px">{sym(p,'끊어둔 문장',18)} 다음에 이 문장부터</small><b style="white-space:normal;font-size:13px;line-height:1.4">지루한 20분을 매일 같은 시간에 두면, 그 시간에 무슨 생각이 떠오를까?</b></div>
<div style="padding:2px 16px;font-size:10.5px;color:{p["sub"]};white-space:normal">막혀서 멈추지 말고, 아직 쓸 게 있을 때 끊어두세요. 다음에 열면 이 문장이 맨 위에서 기다립니다.</div>
<div class="bottom"><div class="btn" style="background:{OR};color:{ONOR}">끊어두고 닫기</div></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
out=f'''<h4 class="p2">다시 만든 안 · 회색은 어제, 주황은 오늘</h4>
<p class="lead" style="margin:4px 0 10px">아래 "색만 고친 안"은 바뀌는 게 거의 없어 다시 잡았습니다. 아이콘은 지금 모양을 그대로 두고, 아이콘이 이미 말하고 있는 뜻(회색 조각 = 어제 멈춘 생각, 주황 조각 = 오늘 이어 가는 생각)을 화면 전체의 규칙으로 삼았습니다. 왼쪽이 지금, 오른쪽이 바꾼 뒤입니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div class="mb-tex"><i style="background:{OR}"></i><i style="background:#9A948C"></i><i style="background:#1C1A18"></i><i style="background:#FAF7F2"></i></div><div class="mb-words"><span>끊어둔 문장</span><span>헤밍웨이</span><span>어제와 오늘</span><span>원고지</span><span>이음매</span></div><p class="mb-story">이 앱이 하는 일은 하나, <b>어제 멈춘 자리에서 오늘 바로 잇는 것</b>입니다. 그래서 주황은 <b>끊어둔 문장과 "이어서 생각하기" 단추에만</b> 씁니다. 지금 화면의 분홍 뇌, 보라 "핵심", 파랑 "정리", 청록 "자료" 딱지는 색을 빼고, 줄마다 똑같던 뇌 그림 대신 <b>뜻마다 다른 심볼</b>을 답니다(오른쪽 표).</p>
<ul class="mb-chips"><li><i style="background:{OR}"></i><b>이음 주황</b><code>{OR}</code><span>끊어둔 문장 표시 · 주요 단추 바탕 (짙은 글자 6.6:1)</span></li><li><i style="background:#9D4B00"></i><b>주황 글자</b><code>#9D4B00</code><span>밝은 바탕의 색 글자 (6.1:1), 다크는 #FF8A45</span></li><li><i style="background:#9A948C"></i><b>어제 회색</b><code>#9A948C</code><span>지난 생각 표시</span></li><li><i style="background:#FAF7F2"></i><b>원고지</b><code>#FAF7F2</code><span>바탕, 다크는 #141312</span></li></ul></article>
<article class="mb"><h4>심볼 · 뜻마다 다르게 <span class="mb-rec">새로</span></h4>{legend(LT)}<p class="mb-note">지금은 내가 쓴 줄마다 같은 뇌 그림이 붙어 무엇이 메모이고 무엇이 핵심인지 그림으로는 알 수 없습니다. 색은 쓰지 않고 모양과 채움으로만 가릅니다: 핵심만 꽉 찬 검정, 끊어둔 문장만 주황입니다. 생각 줄기의 얼굴(제목 옆 그림)은 지금처럼 고른 그림을 씁니다.</p></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">회색 조각 위에 주황 조각이 이어지는 지금 아이콘이 앱의 뜻을 가장 잘 말하고 있어서 바꾸지 않습니다. 홈 화면 다크 · 틴트 판만 같은 모양으로 더합니다.</p><p class="mb-note">걸리는 점: 스레드 앱처럼 보이던 화면이 노트 앱처럼 바뀌어 쓰던 사람에게는 첫인상이 크게 달라집니다. 줄마다 있던 단추 넷(댓글 · 단계 · 고치기 · 복사)은 줄을 누르면 나오게 됩니다.</p><button class="mb-pick" data-mood="go" data-name="회색은 어제, 주황은 오늘">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈','app03-before-home-light.jpg',home(LT),['지금은 모든 생각이 같은 크기로 흘러가는 피드입니다. 바꾼 뒤에는 <b>어제 끊어둔 문장 하나</b>가 맨 위 카드로 크게 나오고 단추는 "이어서 생각하기" 하나입니다.','다른 생각은 제목과 끊어둔 문장 한 줄씩으로 접습니다. 줄마다 있던 댓글 수 · 보내기 · 첨부 · 시간 아이콘은 뺍니다.','"무슨 생각이에요?" 입력과 "아직 정리 안 된 생각들"은 아래 한 줄(새 생각 적기, 흩어진 메모)로 내려갑니다.'])}
{pair('생각 한 줄기','app03-before-thread-light.jpg',thread(LT),['끊어둔 문장이 <b>맨 위에 고정</b>됩니다. 지금은 예시처럼 스레드 안에서 보이지 않을 때가 있습니다.','줄마다 반복되던 아이콘 넷과 색 딱지를 없애고, 줄마다 똑같던 뇌 그림은 <b>뜻마다 다른 심볼</b>(메모 · 정리 · 핵심 · 요약 · 자료)로 바뀝니다. 자료는 테만 있는 클립과 흐린 글자입니다.','아래에는 단추 둘만: <b>이어서 생각하기</b>와 <b>여기서 끊어두기</b>.'])}
{pair('문장 끊어두기','app03-before-bridge-light.jpg',bridge(LT),['빈 주황 칸만 있던 화면에 <b>방금 쓴 생각</b>을 회색으로 보여 주어 무엇에 이어 쓸지 알 수 있습니다.','적은 문장이 내일 홈 맨 위에 어떻게 보일지 그대로 보입니다.','오른쪽 위 체크 대신 아래의 큰 단추 "끊어두고 닫기" 하나로 끝냅니다.'])}
<article class="mb"><h4>다크 모드 · 홈</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{home(DK)}</figure><figure style="{FIG}">{thread(DK)}</figure></div></article>
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_thinkflow.html','w').write(out); print(len(out))
