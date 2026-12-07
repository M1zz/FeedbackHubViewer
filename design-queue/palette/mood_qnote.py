from PIL import Image
R='/Users/hyunholee/Documents/workspace/Auto/질문노트/docs/screenshots/marketing/ko/'
for a,b in (('iphone-01-list','list'),('iphone-02-main','one'),('iphone-05-summary','sum')):
    im=Image.open(R+a+'.png').convert('RGB'); im.resize((460,int(460*im.height/im.width))).save(f'../site/img/app18-now-{b}.jpg',quality=82)
INK='#15171C'; SUB='#5C616B'; LINE='#D9DCE2'; RULE='#B9D2F0'; OR='#E8590C'; ORT='#B8440A'; GR='#1E7B45'; BG='#FFFFFF'
MONO='font-family:ui-monospace,Menlo,monospace'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(body): return f'<div class="phone mp-ph" style="height:480px!important;background:{BG};color:{INK}">{SB}{body}</div>'
G=44  # 왼쪽 단서 칸 너비
def note(t,text): return f'<div style="display:flex;border-top:1px solid {LINE}"><span style="flex:none;width:{G}px;{MONO};font-size:9.5px;color:{SUB};padding:8px 0 0 10px;box-sizing:border-box">{t}</span><span style="flex:1;border-left:1.5px solid {RULE};padding:7px 10px;font-size:12px;white-space:normal;line-height:1.45">{text}</span></div>'
def qq(t,text,ans='',sub=False):
    c=GR if ans else OR
    a=f'<div style="margin-top:4px;padding-left:8px;border-left:2px solid {GR};color:{INK};font-size:11.5px;font-weight:400">{ans}</div>' if ans else ''
    return f'<div style="display:flex;border-top:1px solid {LINE}"><span style="flex:none;width:{G}px;padding:8px 0 0 10px;box-sizing:border-box"><b style="display:inline-flex;align-items:center;justify-content:center;width:18px;height:18px;border-radius:50%;background:{c};color:#fff;font-size:11px">{"✓" if ans else "?"}</b></span><span style="flex:1;border-left:1.5px solid {RULE};padding:7px 10px 8px {22 if sub else 10}px;font-size:12.5px;font-weight:700;white-space:normal;line-height:1.4">{text}{a}</span></div>'
def home():
    return ph(f'''<div style="display:flex;justify-content:space-between;align-items:baseline;padding:8px 14px 6px"><span><b style="font-size:16px">3강 경사하강법</b> <span style="color:{SUB}">⌄</span></span><span style="color:{SUB};font-size:14px">⋯</span></div>
<div style="display:flex;font-size:12px;font-weight:700;border-bottom:1.5px solid {INK}"><span style="flex:1;text-align:center;padding:7px 0;background:{INK};color:#fff">노트</span><span style="flex:1;text-align:center;padding:7px 0">복습 · 못 푼 질문 4</span></div>
{note('10:00','손실 함수 = 예측이 얼마나 틀렸는지 재는 값')}
{qq('10:12','기울기의 반대 방향으로 가면 왜 손실이 줄어드나요?','기울기는 가장 가파르게 커지는 방향. 반대로 조금 가면 가장 빨리 작아진다.')}
{qq('10:18','한 걸음은 얼마나 커야 하나요?','',True)}
{note('10:20','학습률 η 가 크면 발산, 작으면 너무 느림')}
{qq('10:26','골짜기가 여러 개면 가장 낮은 곳을 못 찾지 않나요?')}
<div style="position:absolute;left:14px;right:14px;bottom:12px;display:flex;gap:8px"><div class="btn" style="flex:2;background:{OR};color:#fff;border-radius:6px">? 질문 적기</div><div class="btn" style="flex:1;border:1.5px solid {INK};border-radius:6px">메모</div></div>''')
def one():
    return ph(f'''<div style="padding:8px 14px 0;color:{SUB}">‹ 3강 경사하강법 · 10:18</div>
<div style="padding:10px 14px 0"><b style="display:inline-flex;align-items:center;justify-content:center;width:20px;height:20px;border-radius:50%;background:{OR};color:#fff;font-size:12px">?</b>
<div style="font-size:18px;font-weight:800;line-height:1.3;white-space:normal;margin-top:6px">한 걸음은 얼마나 커야 하나요? 학습률은 누가 정하죠?</div>
<small style="color:{SUB}">앞 질문: 기울기의 반대 방향으로 가면 왜 …</small></div>
<div style="margin:12px 14px 0;border:1.5px solid {INK};border-radius:6px;padding:10px;min-height:84px"><small style="{MONO};color:{SUB}">내 말로 적은 답</small><div style="color:{SUB};font-size:12.5px;margin-top:4px;white-space:normal">답을 내 말로 적으면 이 질문은 풀린 것이 되고, 복습의 배운 점에 들어갑니다.</div></div>
<div style="padding:10px 14px 0"><div style="display:flex;justify-content:space-between;padding:10px 0;border-top:1px solid {LINE};font-size:13px"><b>AI에게 물어볼 말 복사</b><span style="color:{SUB}">다섯 가지 ›</span></div>
<div style="display:flex;justify-content:space-between;padding:10px 0;border-top:1px solid {LINE};font-size:13px"><b>꼬리질문 적기</b><span style="color:{SUB}">1 ›</span></div></div>
<div style="position:absolute;left:14px;right:14px;bottom:12px"><div class="btn" style="background:{GR};color:#fff;border-radius:6px">답 적고 풀기</div></div>''')
def rev():
    def un(t,q): return f'<div style="display:flex;gap:8px;padding:9px 0;border-top:1px solid {LINE}"><span style="{MONO};font-size:9.5px;color:{SUB};padding-top:2px">{t}</span><b style="flex:1;font-size:12.5px;white-space:normal">{q}</b><span style="color:{SUB}">›</span></div>'
    def le(q,a): return f'<div style="padding:9px 0;border-top:1px solid {LINE}"><b style="font-size:12.5px;white-space:normal;display:block">{q}</b><div style="margin-top:4px;padding-left:8px;border-left:2px solid {GR};font-size:11.5px;white-space:normal;line-height:1.45">{a}</div></div>'
    return ph(f'''<div style="display:flex;justify-content:space-between;align-items:baseline;padding:8px 14px 6px"><span><b style="font-size:16px">3강 경사하강법</b> <span style="color:{SUB}">⌄</span></span><span style="color:{SUB};font-size:14px">⋯</span></div>
<div style="display:flex;font-size:12px;font-weight:700;border-bottom:1.5px solid {INK}"><span style="flex:1;text-align:center;padding:7px 0">노트</span><span style="flex:1;text-align:center;padding:7px 0;background:{INK};color:#fff">복습 · 못 푼 질문 4</span></div>
<div style="padding:10px 14px 0"><small style="{MONO};color:{ORT};font-weight:700">아직 못 푼 질문 · 4</small>{un('10:18','한 걸음은 얼마나 커야 하나요?')}{un('10:26','골짜기가 여러 개면 가장 낮은 곳을 못 찾지 않나요?')}{un('11:22','미니배치 크기는 어떻게 고르나요?')}</div>
<div style="padding:12px 14px 0"><small style="{MONO};color:{GR};font-weight:700">배운 점 · 4</small>{le('기울기의 반대 방향으로 가면 왜 손실이 줄어드나요?','기울기는 가장 가파르게 커지는 방향. 반대로 조금 가면 가장 빨리 작아진다.')}{le('손실 함수는 꼭 제곱 오차여야 하나요?','아니다. 문제에 맞는 것을 고른다.')}</div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    lis=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{lis}</ul></div></article>'''
cornell=f'<div style="background:#fff;border:1.5px solid {INK};display:grid;grid-template-columns:70px 1fr;grid-template-rows:86px 40px;font-size:11px;color:{SUB}"><div style="border-right:1.5px solid {RULE};padding:6px"><b style="color:{OR}">질문</b><br>단서 칸</div><div style="padding:6px">메모<br>강의를 들으며 적는 칸</div><div style="grid-column:1/3;border-top:1.5px solid {INK};padding:6px"><b style="color:{GR}">배운 점</b> · 내 말로 정리하는 칸</div></div>'
cut=''.join(f'<li><b>{a}</b> → {b}</li>' for a,b in (('질문 목록과 메모가 다른 화면','한 장의 노트(시간순으로 함께)'),('보기 여섯(목록 · 메모 · 요약 · 그래프 · 타임블록 · 학습 상태)','둘(노트 · 복습). 그래프 · 타임블록 · 학습 상태는 ⋯ 안'),('스위치 둘(해결됨 · 배운 점에 포함)','"답 적고 풀기" 하나'),('위쪽의 미해결만 · 보기 · 글씨 크기 · 설정','복습 탭이 곧 "못 푼 질문 먼저". 나머지는 ⋯ 안')))
out=f'''<h4 class="p2">디자인 시안 · 코넬 노트 한 장</h4>
<p class="lead" style="margin:4px 0 10px">레퍼런스는 <b>코넬 노트</b>입니다. 왼쪽 좁은 칸에 질문, 오른쪽에 메모, 아래에 내 말로 정리한 요약. 이 앱이 하려는 일(질문을 적고 → 답을 찾아 → 내 말로 정리해 배운 점으로)이 그 종이 한 장의 짜임과 같습니다. 지금은 질문 · 메모 · 요약이 서로 다른 화면에 흩어져 있습니다. 가짓수부터 줄였습니다. 기능은 지우지 않고 옮깁니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4>{cornell}
<div class="mb-words"><span>코넬 노트</span><span>단서 칸</span><span>여백 줄</span><span>못 푼 질문</span><span>배운 점</span></div>
<p class="mb-story">아이콘의 두 점이 그대로 뜻입니다. <b>주황은 아직 못 푼 질문, 초록은 내 말로 풀어 배운 점.</b> 주황은 "질문 적기"와 물음표 표시에만, 초록은 풀린 표시와 답 옆 줄, "답 적고 풀기"에만 씁니다. 나머지는 흰 종이에 먹색 글자이고, 왼쪽 칸을 가르는 <b>하늘색 세로줄</b>이 노트의 여백 줄입니다. 보라색 단추와 파랑 · 연두 블록 바탕은 없앱니다.</p>
<ul class="mb-chips"><li><i style="background:{OR}"></i><b>못 푼 주황</b><code>{OR}</code><span>질문 표시 · 질문 적기 (흰 글자 4.6:1). 글자로 쓸 때 {ORT}</span></li>
<li><i style="background:{GR}"></i><b>배운 초록</b><code>{GR}</code><span>풀린 표시 · 답 줄 · 답 적고 풀기 (5.4:1)</span></li>
<li><i style="background:{RULE}"></i><b>여백 줄 하늘색</b><code>{RULE}</code><span>단서 칸과 메모 칸을 가르는 줄. 글자에는 안 씀</span></li>
<li><i style="background:{INK}"></i><b>먹색</b><code>{INK}</code><span>글자 · 고른 탭 (17:1)</span></li></ul></article>
<article class="mb"><h4>무엇이 줄어드나</h4><ul style="margin:0;padding-left:18px;font-size:13.5px;line-height:1.75">{cut}</ul>
<p class="mb-note">아이콘은 그대로입니다.</p>
<p class="mb-note">걸리는 점: "해결됨"과 "배운 점에 포함"을 하나로 합치면, <b>풀었지만 배운 점에는 넣고 싶지 않은 질문</b>을 따로 둘 수 없습니다(복습에서 "빼기"로 뺄 수는 있게 둡니다). 지금 쓰는 분의 기록은 해결됨 = 풀림으로 옮깁니다. 타임블록마다 색을 고르던 것은 노트 화면에서 보이지 않게 됩니다. 맥 · 아이패드 · 비전 프로는 화면이 넓어 왼쪽 칸과 오른쪽 칸을 진짜 두 칸으로 둘 수 있지만 따로 맞춰야 합니다. 큰 변경이라 "미리 써 보기" 스위치 뒤에 둡니다.</p>
<button class="mb-pick" data-mood="go" data-name="코넬 노트 한 장">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('노트 (첫 화면)','app18-now-list.jpg',home(),['질문과 메모가 <b>시간순으로 한 장</b>에 섭니다. 왼쪽 좁은 칸은 시각과 질문 표시, 하늘색 줄 오른쪽이 내용입니다.','못 푼 질문은 주황 물음표, 푼 질문은 초록 표시와 함께 <b>내가 적은 답이 바로 아래</b> 보입니다. 꼬리질문은 들여 씁니다.','아래 단추는 둘: <b>질문 적기</b>(크게)와 메모. 위쪽의 미해결만 · 보기 메뉴는 "노트 / 복습" 두 칸으로 바뀝니다.'])}
{pair('질문 하나','app18-now-one.jpg',one(),['"해결됨" · "배운 점에 포함" 두 스위치 대신 <b>"답 적고 풀기" 하나</b>입니다. 내 말로 답을 적는 것이 곧 푸는 것입니다.','AI 프롬프트 다섯 가지와 꼬리질문은 각각 <b>한 줄</b>로 접습니다.','시점은 맨 위 작은 글자로 올리고, 누르면 고칩니다.'])}
{pair('복습','app18-now-sum.jpg',rev(),['<b>아직 못 푼 질문이 먼저</b>, 그 아래 배운 점입니다. 지금 요약은 메모가 맨 위라 풀 것이 어디 있는지 내려가야 보입니다.','탭 이름에 못 푼 질문 수가 적혀 있어 열기 전에 압니다.','메모 전체는 노트 탭에 있으므로 복습에서는 되풀이하지 않습니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_qnote.html','w').write(out); print(len(out))
