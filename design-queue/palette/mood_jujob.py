import base64, io, glob
from PIL import Image
ic=Image.open(glob.glob('/Users/hyunholee/Documents/workspace/Auto/오늘의 주접/Jujob/Assets.xcassets/AppIcon.appiconset/*.png')[0]).convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
YE='#FFD93B'; PL='#3A1830'; PK='#FF5E7E'; CO='#FF9A62'
LT=dict(bg=f'linear-gradient(160deg,{CO},{PK})',ink=PL,sub='#5A2A45',chip='rgba(255,255,255,.55)',chipink=PL,card='#FFF7F2',cardink=PL,cardsub='#7A4A62',btn=PL,btnink='#fff')
DK=dict(bg='linear-gradient(160deg,#3A1830,#1E0C1B)',ink='#FFEFF3',sub='#E2B8C8',chip='rgba(255,255,255,.12)',chipink='#FFEFF3',card='#2E1528',cardink='#FFEFF3',cardsub='#D6A9BC',btn=YE,btnink=PL)
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(p,body): return f'<div class="phone mp-ph" style="height:480px!important;background:{p["bg"]};color:{p["ink"]}">{SB}{body}</div>'
def bubble(txt,size=17): return f'<div style="position:relative;margin:10px 14px 0;background:{YE};color:{PL};border-radius:22px;padding:20px 14px;text-align:center;font-weight:800;font-size:{size}px;line-height:1.4;white-space:normal;box-shadow:0 6px 0 rgba(58,24,48,.18)">{txt}<i style="position:absolute;left:26px;bottom:-12px;width:0;height:0;border:12px solid transparent;border-top-color:{YE};border-bottom:0;border-left:0"></i></div>'
def home(p):
    chips=''.join(f'<span style="flex:none;border-radius:14px;padding:5px 10px;font-size:10.5px;font-weight:700;background:{YE if i==0 else p["chip"]};color:{PL if i==0 else p["chipink"]}">{t}</span>' for i,t in enumerate(['🌅 아침','🚶 출근길','👔 면접 전','💪 힘들 때','🎲 아무거나']))
    return ph(p,f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 0"><b style="font-size:12px">🔥 12일째 주접 중</b><span style="font-size:15px">⚙︎</span></div>
{bubble('아침부터 그렇게<br>예뻐도 돼요?<br>범죄예요, 얼굴 범죄.')}
<div style="display:flex;justify-content:flex-end;gap:14px;padding:16px 20px 0;font-size:16px"><span>♡</span><span>⇪</span></div>
<div style="padding:6px 14px 4px;font-size:11px;font-weight:700;color:{p["sub"]}">지금 어떤 순간이에요?</div>
<div style="display:flex;gap:6px;padding:0 14px;overflow:hidden">{chips}</div>
<div class="bottom"><div class="btn" style="background:{p["btn"]};color:{p["btnink"]}">주접 한 번 더</div><div style="display:flex;gap:6px;margin-top:6px"><div class="mp-b2" style="flex:1;background:{p["chip"]};color:{p["chipink"]}">모아 둔 주접</div><div class="mp-b2" style="flex:1;background:{p["chip"]};color:{p["chipink"]}">위젯 꾸미기</div></div></div>''')
def record(p):
    def st(e,t,s,on=True): return f'<div style="flex:1;border-radius:14px;padding:10px 4px;text-align:center;background:{YE if on else p["chip"]};color:{PL if on else p["chipink"]};opacity:{1 if on else .7}"><div style="font-size:20px">{e}</div><b style="font-size:10.5px">{t}</b><br><small>{s}</small></div>'
    return ph(p,f'''<div style="display:flex;justify-content:space-between;padding:8px 14px 0;font-size:14px"><span>✕</span><b style="font-size:13px">나의 주접 기록</b><span></span></div>
<div style="text-align:center;padding:14px 0 4px"><div style="font-size:44px;font-weight:900;line-height:1">12<small style="font-size:15px">일째</small></div><small style="color:{p["sub"]}">최고 31일 · 모두 57일</small></div>
<div style="padding:8px 14px 4px;font-size:11px;font-weight:700;color:{p["sub"]}">받은 스티커</div>
<div style="display:flex;gap:8px;padding:0 14px">{st('🏆','일주일','10월 13일')}{st('🏆','한 달','11월 5일')}{st('🔒','백 일','88일 남음',False)}</div>
<div class="mp-card" style="background:{p["card"]};color:{p["cardink"]};margin-top:14px"><small style="font-weight:800;color:{p["cardsub"]}">한 달 달성으로 열린 특별 주접</small><b style="white-space:normal">삼십 일을 매일 온 당신,<br>달력이 팬클럽 가입했어요.</b></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
SAMPLES=[('아침','알람이 운 게 아니에요.<br>당신 깨우기 아쉬워서 운 거예요.'),('출근길','지하철이 오늘 유난히 붐비죠?<br>다들 당신 보러 탄 거예요.'),('면접 전','면접관이 질문을 까먹을 거예요.<br>당신 보느라 바빠서.'),('시험 전','문제가 당신을 보면<br>알아서 풀리고 싶어질 거예요.'),('운동 전','덤벨이 떨고 있어요.<br>오늘 당신이 온다는 소문에.'),('힘들 때','오늘 버틴 당신에게<br>지구가 기립 박수 중이에요.'),('기분 다운','기분이 내려가도 괜찮아요.<br>당신 값어치는 상한가 고정이에요.'),('데이트 전','거울이 방금 그러던데요.<br>오늘은 자기가 설렌대요.'),('퇴근길','퇴근하는 뒷모습까지<br>엔딩 크레딧감이에요.'),('월요일 (새 갈래)','월요일이 당신을 만나려고<br>일요일을 밀어냈대요.'),('야근 (새 갈래)','야근하는 당신 옆모습에<br>모니터가 먼저 반했어요.'),('생일 (새 갈래)','오늘이 공휴일이 아닌 게<br>달력의 실수예요.')]
samples=''.join(f'<div style="border-radius:16px;background:{YE};color:{PL};padding:10px 12px"><small style="font-weight:800;opacity:.75">{c}</small><div style="font-weight:800;font-size:13.5px;line-height:1.4">{t}</div></div>' for c,t in SAMPLES)
out=f'''<h4 class="p2">다시 만든 안 · 노란 말풍선과 분홍 노을, 그리고 주접 보강</h4>
<p class="lead" style="margin:4px 0 10px">아이콘은 그대로 두고, 아이콘의 노란 말풍선 얼굴과 분홍 바탕을 화면으로 옮겼습니다. 아울러 주접 문구 자체를 늘리는 계획과 새 문구 맛보기를 함께 보입니다. 왼쪽이 지금, 오른쪽이 바꾼 뒤입니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div class="mb-tex"><i style="background:{YE}"></i><i style="background:linear-gradient(160deg,{CO},{PK})"></i><i style="background:{PL}"></i><i style="background:#FFF7F2"></i></div><div class="mb-words"><span>말풍선</span><span>팬심</span><span>윙크</span><span>분홍 노을</span><span>과하게</span></div><p class="mb-story">이 앱의 주인공은 단추가 아니라 <b>주접 한마디</b>입니다. 그래서 <b>노랑은 주접이 담긴 말풍선에만</b> 씁니다. 화면 어디서든 노란 것이 곧 "나에게 하는 말"입니다. 바탕은 아이콘의 <b>분홍 노을</b>, 글자와 주요 단추는 아이콘 입 안의 <b>짙은 자두색</b>입니다. 지금 화면의 진회색 판과 파랑 · 초록 · 보라 · 하늘색 단추 여섯은 아이콘과 이어지지 않아 없앱니다.</p>
<ul class="mb-chips"><li><i style="background:{YE}"></i><b>말풍선 노랑</b><code>{YE}</code><span>주접 말풍선 · 받은 스티커 (자두색 글자 11:1)</span></li><li><i style="background:{PK}"></i><b>분홍 노을</b><code>{PK}</code><span>바탕(주황에서 분홍으로). 위 글자는 자두색 (4.6:1 이상)</span></li><li><i style="background:{PL}"></i><b>자두</b><code>{PL}</code><span>글자 · 주요 단추 바탕 (흰 글자 15:1) · 다크 바탕</span></li></ul><p class="mb-note">걸리는 점: 분홍 바탕 위 글자는 자두색만 씁니다(흰 글자는 대비가 모자랍니다). 위젯에서 고르는 글꼴 · 배경 꾸미기는 그대로 두고, 앱 화면의 말풍선만 노랑으로 고정합니다.</p></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">하트 눈으로 윙크하는 노란 말풍선이 앱의 성격을 다 말하고 있어 바꾸지 않습니다.</p><button class="mb-pick" data-mood="go" data-name="노란 말풍선과 분홍 노을 + 주접 보강">화면과 주접 보강 둘 다 할게요</button><button class="mb-pick" data-mood="design" data-name="화면만">화면만 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈','app09-before-home-light.jpg',home(LT),['작은 위젯 미리보기와 단추 여섯이던 화면을 <b>큰 말풍선 하나</b>로 바꿉니다. 열자마자 주접이 화면의 주인공입니다.','단추 여섯은 이렇게 줄입니다: 다음 주접은 <b>"주접 한 번 더"</b> 하나, 기분 선택은 말풍선 아래 <b>순간 고르기</b> 한 줄, 즐겨찾기와 히스토리는 <b>"모아 둔 주접"</b> 하나, 이름 설정은 설정 안으로, 나의 기록은 맨 위 <b>"12일째"</b>로.','하트(즐겨찾기)와 공유는 말풍선 바로 아래에 둡니다.'])}
{pair('나의 기록','app09-before-achievements-light.jpg',record(LT),['회색 칸 셋(현재 · 최고 · 총)을 <b>큰 숫자 하나와 한 줄</b>로 줄입니다.','업적은 트로피 목록 대신 <b>노란 스티커</b>로 붙고, 아직 못 받은 것은 며칠 남았는지 보입니다.','스티커로 열린 <b>특별 주접</b>을 그 자리에서 읽습니다.'])}
<article class="mb"><h4>다크 모드</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{home(DK)}</figure><figure style="{FIG}">{record(DK)}</figure></div></article>
<article class="mb"><h4>주접 보강 · 문구를 늘리는 계획</h4><p class="mb-story">지금 주접은 363개인데, 절반 가까이가 "랜덤"(100개)과 "덕질"(40개)이고 <b>아침 · 면접 전 · 힘들 때 같은 상황별은 갈래마다 13~16개</b>뿐입니다. 순간을 골라 쓰는 사람은 2주면 같은 말을 다시 봅니다. 그리고 "당신은 이미 충분히 멋져요"처럼 주접이라기보다 평범한 응원인 문구가 섞여 있습니다.</p>
<ul style="margin:0;padding-left:18px;font-size:13.5px"><li style="margin-bottom:6px"><b>상황별 14갈래를 각각 30개로</b> 채웁니다(새 문구 약 220개). 한 달 동안 매일 새 말을 봅니다.</li><li style="margin-bottom:6px"><b>새 갈래 셋</b>: 월요일, 야근, 생일(각 20개). 주접이 가장 필요한 순간인데 지금 없습니다.</li><li style="margin-bottom:6px">새 문구의 기준은 셋입니다: <b>과장한다, 그 상황의 물건이나 장면을 끌어온다, 둘째 줄에서 뒤집는다.</b> 평범한 응원은 새로 쓰지 않습니다.</li><li style="margin-bottom:6px">옛 문구는 번호가 고정이라 지우지 않습니다. 새 문구는 끝 번호 뒤에 붙이고 <b>24개 언어</b>로 그 나라 말맛에 맞게 다시 씁니다(직역하지 않습니다).</li><li>합치면 363개에서 <b>약 640개</b>가 됩니다. 스토어 소개 글의 "363개"도 함께 고칩니다.</li></ul>
<h5 class="mp-h">새 문구 맛보기 (이 말투로 씁니다)</h5><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:8px">{samples}</div></article>
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_jujob.html','w').write(out); print(len(out))
