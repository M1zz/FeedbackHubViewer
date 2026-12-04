import base64, io, math
from PIL import Image
ic=Image.open('/Users/hyunholee/Documents/workspace/Auto/음력날짜계산기/DDayCounter/Assets.xcassets/AppIcon.appiconset/AppIcon-dark.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
NT='#0B0D1F'; MO='#FFD15C'; CO='#F0645A'; HL='rgba(255,255,255,.18)'; SUBT='#A9AECB'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def sky(body): 
    stars=''.join(f'<i style="position:absolute;left:{x}%;top:{y}%;width:2px;height:2px;border-radius:50%;background:#fff;opacity:{o}"></i>' for x,y,o in [(8,9,.7),(22,4,.4),(71,7,.8),(90,14,.5),(60,3,.4),(36,12,.5),(84,30,.3),(5,34,.4)])
    return f'<div class="phone mp-ph" style="height:480px!important;background:{NT};color:#fff">{stars}{SB}{body}</div>'
def moon(day,s=30):
    """음력 day(1~30)의 달 모양을 SVG로. 초승(오른쪽이 밝음) → 보름 → 그믐(왼쪽이 밝음)."""
    ph=(day-1)/29.53*2*math.pi; k=math.cos(ph)   # 1=삭, -1=망
    r=10; rx=abs(k)*r; waxing=day<=15
    # 밝은 반원 + 타원(볼록/오목)
    lit_side=1 if waxing else 0
    half=f'M12 2 A{r} {r} 0 0 {lit_side} 12 22'
    ell=f'A{rx:.2f} {r} 0 0 {(1 if k<0 else 0) if waxing else (0 if k<0 else 1)} 12 2'
    return f'<svg viewBox="0 0 24 24" width="{s}" height="{s}" style="flex:none"><circle cx="12" cy="12" r="10" fill="#1E2240"/><path d="{half} {ell} Z" fill="{MO}"/></svg>'
def row(day,name,who,lunar,solar,d,first=False):
    return f'<div style="display:flex;align-items:center;gap:10px;padding:9px 0;{"" if first else "border-top:1px solid "+HL}">{moon(day,26)}<span style="display:flex;flex-direction:column;min-width:0;flex:1"><b style="font-size:12.5px">{name} <small style="font-weight:500;color:{SUBT}">{who}</small></b><small style="color:{SUBT}">{lunar} → {solar}</small></span><b style="font-size:15px;font-variant-numeric:tabular-nums">{d}</b></div>'
def home():
    return sky(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 16px 0"><small style="color:{SUBT};font-weight:700">오늘 · 음력 10월 24일</small><b style="font-size:18px;color:{MO}">＋</b></div>
<div style="display:flex;flex-direction:column;align-items:center;padding:8px 0 10px;gap:2px">{moon(3,84)}<small style="color:{MO};font-weight:800;letter-spacing:.08em;margin-top:6px">초사흘 달이 뜨는 날</small><b style="font-size:19px">엄마 생신</b><div style="font-size:44px;font-weight:900;line-height:1;color:{CO}">9<small style="font-size:15px;color:#fff"> 일 남음</small></div><small style="color:{SUBT}">음력 11월 3일 → 2026년 12월 11일 금요일</small></div>
<div style="height:1px;background:{HL};margin:0 16px"></div>
<div style="padding:0 16px">{row(20,'할아버지 제사','할아버지','음 12.20','1월 27일 수','56',True)}{row(14,'아빠 생신','아빠','음 2.14','3월 21일 일','109')}{row(0,'결혼기념일','아내','양력','4월 27일 화','146').replace(moon(0,26),'<i style="flex:none;width:26px;height:26px;border-radius:50%;box-sizing:border-box;border:1.5px solid #fff;display:flex;align-items:center;justify-content:center;font-style:normal;font-size:9px;font-weight:800">양</i>')}{row(9,'할머니 생신','할머니','음 8.9','9월 9일 목','281')}</div>''')
def editor():
    seg=lambda a,b_,on=0: f'<div style="display:flex;border:1px solid #fff"><b style="flex:1;text-align:center;padding:6px 0;font-size:11px;{"background:#fff;color:"+NT if on==0 else ""}">{a}</b><b style="flex:1;text-align:center;padding:6px 0;font-size:11px;{"background:#fff;color:"+NT if on==1 else ""}">{b_}</b></div>'
    line=lambda k,v: f'<div style="display:flex;justify-content:space-between;align-items:baseline;padding:9px 0;border-top:1px solid {HL}"><small style="color:{SUBT};font-weight:700">{k}</small><b>{v}</b></div>'
    return sky(f'''<div style="display:flex;justify-content:space-between;padding:8px 16px 0;font-size:12px"><span style="color:{SUBT}">취소</span><b style="color:{MO}">저장</b></div>
<div style="padding:10px 16px 0;display:flex;flex-direction:column;gap:8px"><b style="font-size:22px;border-bottom:2px solid #fff;padding-bottom:4px">엄마 생신</b>{seg('음력','양력')}
<div style="display:flex;align-items:center;gap:12px;padding:6px 0">{moon(3,54)}<span style="display:flex;flex-direction:column"><b style="font-size:20px">11월 3일</b><small style="color:{MO};font-weight:700">올해는 12월 11일 금요일</small><small style="color:{SUBT}">내년은 11월 30일 화요일</small></span></div></div>
<div style="padding:0 16px">{line('누구의 날','엄마')}{line('세는 방식','남은 날 (D-day)')}{line('알림','7일 전 · 하루 전')}{line('위젯에 고정','켬')}</div>
<div style="position:absolute;left:16px;right:16px;bottom:14px;text-align:center;font-size:11px;color:{CO};font-weight:700">이 날 지우기</div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
phases=''.join(f'<span style="display:flex;flex-direction:column;align-items:center;gap:3px;font-size:11px">{moon(d,34)}<b>{n}</b><small style="color:{SUBT}">{t}</small></span>' for d,n,t in [(1,'1일','삭'),(3,'3일','초승'),(8,'8일','상현'),(12,'12일',''),(15,'15일','보름'),(20,'20일',''),(23,'23일','하현'),(28,'28일','그믐')])
out=f'''<h4 class="p2">디자인 시안 · 그날 뜨는 달</h4>
<p class="lead" style="margin:4px 0 10px">레퍼런스는 두 가지 실물입니다: <b>달의 모양을 날짜순으로 늘어놓은 천문 달력</b>과, 양력 숫자 밑에 음력을 작게 적는 <b>벽걸이 달력</b>. 음력 날짜는 곧 달의 모양이라(3일은 초승달, 15일은 보름달), 날마다 색과 그림을 고르게 하는 대신 <b>그날 뜨는 달</b>을 그 날의 얼굴로 씁니다. 둥근 카드와 옅은 색 대신 아이콘의 밤하늘에 가는 줄과 숫자만 둡니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div style="background:{NT};color:#fff;border-radius:12px;padding:12px;display:flex;justify-content:space-between;gap:4px">{phases}</div><div class="mb-words"><span>천문 달력</span><span>초승 · 보름 · 그믐</span><span>밤하늘</span><span>벽걸이 달력의 작은 음력</span><span>기다리는 날</span></div><p class="mb-story"><b>달 노랑은 달에만</b> 씁니다. 엄마 생신이 음력 11월 3일이면 그 날의 얼굴은 초사흘 초승달이고, 보름날 제사라면 둥근 달입니다. 해마다 양력 날짜는 바뀌어도 <b>달 모양은 늘 같아서</b> 그 날을 알아보는 표지가 됩니다. <b>산호색은 남은 날 숫자에만</b> 쓰고(아이콘 달력의 머리띠 색), 나머지는 흰 글자와 가는 줄입니다. 양력으로 넣은 날은 달 대신 "양" 테두리 동그라미입니다.</p>
<ul class="mb-chips"><li><i style="background:{NT}"></i><b>밤하늘</b><code>{NT}</code><span>바탕. 라이트 · 다크 모두 같은 밤하늘 (흰 글자 18:1)</span></li><li><i style="background:{MO}"></i><b>달 노랑</b><code>{MO}</code><span>달 · 저장 같은 주요 글자 (밤하늘 위 13:1)</span></li><li><i style="background:{CO}"></i><b>산호</b><code>{CO}</code><span>남은 날 숫자 · 지우기 (밤하늘 위 6.1:1)</span></li><li><i style="background:{SUBT}"></i><b>별빛 회색</b><code>{SUBT}</code><span>보조 글자 (8.6:1)</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">밤하늘의 달력과 초승달. 화면이 이 아이콘 속으로 들어간 모양이 되므로 바꾸지 않습니다.</p><p class="mb-note">걸리는 점: 날마다 고르던 <b>그림 이모지와 색 여덟 가지를 없앱니다.</b> 고를 것이 줄지만, 지금 색으로 날을 구분하던 분은 달 모양과 이름으로 구분하게 됩니다. 그리고 화면이 라이트 모드에서도 어두운 밤하늘입니다. 밝은 화면을 원하시면 흰 종이에 검은 달 판도 만들 수 있습니다.</p><button class="mb-pick" data-mood="go" data-name="그날 뜨는 달">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈','app13-before-home-light.jpg',home(),['가장 가까운 날 하나가 <b>그날 뜨는 달과 함께 크게</b> 나옵니다: 엄마 생신, 9일 남음, 음력 11월 3일이 올해 양력으로 언제인지.','나머지는 가는 줄로만 나눈 목록입니다. 왼쪽이 <b>그날의 달 모양</b>, 오른쪽이 남은 날. 줄마다 달랐던 분홍 · 보라 · 파랑 · 주황 · 초록은 없앱니다.','맨 위에 <b>오늘의 음력 날짜</b>를 늘 적어 둡니다. 음력 날짜를 확인하러 여는 분이 많습니다.'])}
{pair('날 넣기 · 고치기','app13-before-editor-light.jpg',editor(),['음력 날짜를 넣으면 <b>달 모양과 "올해는 12월 11일 금요일, 내년은 11월 30일 화요일"</b>이 바로 나옵니다. 이 앱의 핵심인 음력 → 양력 바꾸기가 입력 화면의 주인공입니다.','관계 칩 열몇 개, 그림 고르기, 색 여덟 가지를 없애고 <b>네 줄</b>(누구의 날, 세는 방식, 알림, 위젯 고정)로 줄입니다.','지우기는 맨 아래 작은 글자로 내려 실수로 누르지 않게 합니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_lunar.html','w').write(out); print(len(out))
