import base64, io, glob
from PIL import Image
ic=Image.open([f for f in glob.glob('/Users/hyunholee/Documents/workspace/Auto/우리집 가정법원/**/AppIcon*/*.png',recursive=True) if '/build/' not in f][0]).convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
WD='#A85A17'; WL='#E39A52'; CR='#FFE2A8'
LT=dict(bg='#FFF8EA',card='#FFFFFF',chip='#F3E7D0',ink='#2A1A0E',sub='#6F5B48',wt='#8A4A10',btn=WD,btnink='#fff')
DK=dict(bg='#15100A',card='#231A11',chip='#372A1C',ink='#FBF1DF',sub='#C2AE96',wt='#F0B36B',btn=WL,btnink='#2A1A0E')
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(p,body): return f'<div class="phone mp-ph" style="height:480px!important;background:{p["bg"]};color:{p["ink"]}">{SB}{body}</div>'
def plate(p,role,name): return f'<span style="display:inline-flex;align-items:center;gap:5px;border-radius:6px;padding:3px 8px;background:{p["ink"]};color:{p["bg"]};font-size:10.5px;font-weight:800">{role}<span style="font-weight:500;opacity:.85">{name}</span></span>'
def tabs(p):
    t=''.join(f'<span style="flex:1;text-align:center;font-size:10px;font-weight:{700 if j==0 else 500};color:{p["wt"] if j==0 else p["sub"]}">{x}</span>' for j,x in enumerate(['법원','법전','가족','설정']))
    return f'<div style="display:flex;align-items:center;min-height:36px;border-radius:14px;background:{p["card"]};box-shadow:0 0 0 1px {p["chip"]}">{t}</div>'
def home(p):
    row=lambda e,t,s: f'<div class="mp-row" style="border-top:1px solid {p["chip"]}"><span style="display:flex;align-items:center;gap:8px;min-width:0"><span style="font-size:16px">{e}</span><span style="display:flex;flex-direction:column;min-width:0"><b>{t}</b><small style="color:{p["sub"]}">{s}</small></span></span><span style="color:{p["sub"]}">›</span></div>'
    return ph(p,f'''<div style="padding:8px 14px 2px"><b style="font-size:19px">우리 집 가정법원</b></div>
<div class="mp-card" style="background:{p["card"]};gap:6px;box-shadow:inset 0 3px 0 {WD}"><small style="color:{p["wt"]};font-weight:800">재판을 기다리는 사건 2건</small><b style="font-size:14px;white-space:normal">게임 시간 약속을 어긴 사건</b><div style="display:flex;gap:5px;flex-wrap:wrap">{plate(p,'판사','아빠')}{plate(p,'검사','엄마')}{plate(p,'피고','지호')}</div>
<div class="btn" style="background:{p["btn"]};color:{p["btnink"]};min-height:38px;margin-top:2px">🔨 재판 열기</div></div>
<div style="padding:8px 16px 4px;font-size:11px;font-weight:700;color:{p["sub"]}">새로 접수하기</div>
<div style="display:flex;gap:7px;padding:0 8px"><div style="flex:1;border-radius:12px;background:{p["card"]};padding:10px;display:flex;flex-direction:column;gap:2px"><span style="font-size:18px">😤</span><b>억울해요</b><small style="color:{p["sub"]};white-space:normal">내가 직접 고소해요</small></div><div style="flex:1;border-radius:12px;background:{p["card"]};padding:10px;display:flex;flex-direction:column;gap:2px"><span style="font-size:18px">🚨</span><b>법을 어겼어요</b><small style="color:{p["sub"]};white-space:normal">재판에 넘겨요</small></div></div>
<div class="mp-card" style="background:{p["card"]};padding:0 12px;gap:0">{row('📚','판례 보기','끝난 사건 2건').replace("border-top:1px solid "+p["chip"],"")}{row('🎓','법원 공부하기','역할과 재판 순서')}</div>
<div class="bottom">{tabs(p)}</div>''')
def trial(p):
    seg=''.join(f'<i style="flex:1;height:5px;border-radius:3px;background:{WD if i<1 else p["chip"]}"></i>' for i in range(8))
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><span style="color:{p["sub"]};font-size:12px">⏸ 멈추기</span><b style="font-size:12px">2026형사3호</b><span style="width:40px"></span></div>
<div style="display:flex;gap:3px;padding:8px 14px 2px">{seg}</div><div style="padding:0 14px;font-size:10.5px;color:{p["sub"]}">1/8 · 개정 선언</div>
<div class="mp-card" style="background:{p["card"]};gap:8px;margin-top:8px"><div>{plate(p,'판사','아빠')} <small style="color:{p["sub"]}">가 큰 소리로 말해요</small></div><b style="font-size:13.5px;line-height:1.5;white-space:normal">"지금부터 우리 집 가정법원 형사 재판을 시작하겠습니다. 「게임 시간 약속을 어긴 사건」입니다. 모두 바르게 앉아 주세요!"</b></div>
<div style="display:flex;flex-direction:column;align-items:center;gap:6px;margin-top:14px"><div style="width:96px;height:96px;border-radius:50%;background:{WD};display:flex;align-items:center;justify-content:center;font-size:44px">🔨</div><b style="color:{p["wt"]}">탕! 탕! 탕!</b><small style="color:{p["sub"]}">의사봉을 세 번 두드리면 다음으로 넘어가요</small></div>
<div class="bottom"><div class="mp-b2" style="background:{p["chip"]};min-height:38px">두드리지 않고 다음으로</div></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
out=f'''<h4 class="p2">다시 만든 안 · 나무 의사봉과 명패</h4>
<p class="lead" style="margin:4px 0 10px">아이콘은 그대로 두고, 아이콘의 나무 의사봉을 화면의 주인공으로 데려왔습니다. 왼쪽이 지금, 오른쪽이 바꾼 뒤입니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div class="mb-tex"><i style="background:{WD}"></i><i style="background:{CR}"></i><i style="background:#2A1A0E"></i><i style="background:#FFF8EA"></i></div><div class="mb-words"><span>탕탕탕</span><span>나무 의사봉</span><span>명패</span><span>조서 종이</span><span>놀이 같은 재판</span></div><p class="mb-story">이 앱에서 싸움을 놀이로 바꾸는 물건은 <b>의사봉</b>입니다. 그래서 <b>나무색은 "재판을 움직이는 것"에만</b> 씁니다(재판 열기, 의사봉, 진행 막대). 누가 말할 차례인지는 색이 아니라 법정의 <b>명패</b> 모양으로 보입니다(판사 · 검사 · 피고). 바탕은 조서 종이의 미색입니다. 지금 홈의 파랑 · 주황 그라데이션 타일과 재판 화면의 회색 망치 그림, 겨자색 단추는 아이콘과 이어지지 않아 없앱니다.</p>
<ul class="mb-chips"><li><i style="background:{WD}"></i><b>의사봉 나무</b><code>{WD}</code><span>주요 단추 · 진행 막대 (흰 글자 5.3:1), 다크는 밝은 나무 {WL}에 짙은 글자</span></li><li><i style="background:#2A1A0E"></i><b>먹 갈색</b><code>#2A1A0E</code><span>글자 · 명패 바탕</span></li><li><i style="background:#FFF8EA"></i><b>조서 종이</b><code>#FFF8EA</code><span>바탕, 다크는 #15100A</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">웃는 얼굴의 나무 의사봉이 "무섭지 않은 법정"을 이미 말하고 있어 바꾸지 않습니다. 재판 화면의 의사봉도 이 캐릭터 그림으로 바꿉니다(목업의 망치는 임시 그림입니다).</p><p class="mb-note">걸리는 점: 재판 화면에서 "다음" 단추 대신 의사봉을 두드려 넘어가게 하면 아이들은 좋아하지만 단계마다 세 번씩 눌러야 합니다. 그래서 개정 선언과 판결처럼 <b>의사봉이 나오는 단계에서만</b> 그렇게 하고, 나머지 단계는 지금처럼 "다음" 단추를 씁니다.</p><button class="mb-pick" data-mood="go" data-name="나무 의사봉과 명패">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈','app10-before-home-light.jpg',home(LT),['크기만 크고 속이 빈 타일 다섯 대신, <b>기다리는 사건</b>이 맨 위에 나오고 단추는 <b>"재판 열기"</b> 하나입니다. 기다리는 사건이 없으면 이 카드는 접수 안내로 바뀝니다.','접수 둘은 말을 쉽게 바꿉니다: <b>"억울해요"</b>(민사)와 <b>"법을 어겼어요"</b>(형사). 파랑 · 주황 그라데이션은 뺍니다.','판례 보기와 법원 공부하기는 한 줄씩으로 줄입니다.'])}
{pair('재판 진행','app10-before-trial-light.jpg',trial(LT),['누가 말할 차례인지 <b>명패</b>로 보입니다. 지금은 하늘색 알약 안의 작은 글자입니다.','점 여덟 개 대신 <b>진행 막대와 "1/8 · 개정 선언"</b>으로 지금 어디인지 알려 줍니다.','회색 망치 그림을 <b>큰 나무 의사봉</b>으로 바꾸고(입체 그림자 없이 평평하게), 세 번 두드리면 다음으로 넘어갑니다. "재판 잠시 멈추기"는 왼쪽 위로 옮겨 실수로 누르지 않게 합니다.'])}
<article class="mb"><h4>다크 모드</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{home(DK)}</figure><figure style="{FIG}">{trial(DK)}</figure></div></article>
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_court.html','w').write(out); print(len(out))
