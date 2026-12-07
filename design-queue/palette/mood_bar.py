import base64, io
from PIL import Image
R='/Users/hyunholee/Documents/workspace/Auto/조주기능사실기/'
ic=Image.open(R+'BartenderPractice/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
im=Image.open(R+'docs/screenshots/marketing/ko/01-practice.png').convert('RGB'); w,h=im.size
im.crop((int(w*.17),int(h*.275),int(w*.83),int(h*.94))).resize((460,int(460*(h*.665)/(w*.66)))).save('../site/img/app20-now-practice.jpg',quality=82)
INK='#2A1A2E'; SUB='#665A69'; LINE='#DAD5DB'; CO='#C2502F'; OL='#56751B'; BG='#FFFFFF'
MONO='font-family:ui-monospace,Menlo,monospace'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(body): return f'<div class="phone mp-ph" style="height:480px!important;background:{BG};color:{INK}">{SB}{body}</div>'
def grid():
    st='ggggggcg'+'gggcgggg'+'ggcggggg'+'gcgg....'+'........'
    out=''
    for ch in st:
        if ch=='g': s=f'background:{OL}'
        elif ch=='c': s=f'box-shadow:inset 0 0 0 2px {CO}'
        else: s=f'box-shadow:inset 0 0 0 1px {LINE}'
        out+=f'<i style="display:block;aspect-ratio:1;border-radius:3px;{s}"></i>'
    return f'<div style="display:grid;grid-template-columns:repeat(8,1fr);gap:4px">{out}</div>'
def home():
    return ph(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 16px 0"><small style="{MONO};color:{SUB}">조주기능사 실기 · 40잔</small><span style="color:{SUB};font-size:14px">⚙︎</span></div>
<div style="padding:4px 16px 10px"><div style="font-size:24px;font-weight:800;letter-spacing:-.4px">24잔은 합격선</div><div style="color:{SUB};font-size:12px;margin-top:2px">4잔은 다시 봐야 하고, 12잔은 아직 안 만들어 봤어요</div></div>
<div style="padding:0 16px">{grid()}</div>
<div style="padding:8px 16px 0;display:flex;gap:6px;align-items:center;font-size:10px;color:{SUB}"><i style="width:10px;height:10px;border-radius:2px;background:{OL};display:block"></i>합격선<i style="width:10px;height:10px;border-radius:2px;box-shadow:inset 0 0 0 2px {CO};display:block;margin-left:6px"></i>다시 볼 잔<i style="width:10px;height:10px;border-radius:2px;box-shadow:inset 0 0 0 1px {LINE};display:block;margin-left:6px"></i>아직</div>
<div style="position:absolute;left:16px;right:16px;bottom:16px"><div class="btn" style="background:{CO};color:#fff;border-radius:4px;font-size:14px">주문 받기</div>
<div style="display:flex;justify-content:space-between;padding:11px 0 0;margin-top:10px;border-top:1px solid {LINE};font-size:13px"><b>모의고사 · 3잔 7분</b><span style="color:{SUB}">최근 2번 합격 ›</span></div></div>''')
def slot(n,v,on=False,done=False):
    return f'<div style="display:flex;gap:8px;padding:6px 0;border-top:1px dashed {LINE};font-size:12px"><span style="{MONO};width:44px;color:{SUB}">{n}</span><b style="flex:1;color:{INK if done else SUB}">{v}</b>{"<b style=color:"+CO+">고르는 중</b>" if on else ""}</div>'
def glass(name,sel=False): return f'<div style="border:1.5px solid {CO if sel else LINE};border-radius:4px;padding:8px 2px;text-align:center;font-size:10.5px;{"box-shadow:inset 0 0 0 1px "+CO if sel else ""}"><div style="font-size:16px;line-height:1">{name[0]}</div>{name[1]}</div>'
def practice():
    gs=''.join(glass(g,k==1) for k,g in enumerate([('▽','칵테일'),('▽','마가리타'),('▯','하이볼'),('▭','올드 패션드'),('▯','콜린스'),('♀','사워')]))
    return ph(f'''<div style="padding:8px 16px 0;color:{SUB}">‹ 그만하기</div>
<div style="margin:8px 16px 0;border:1.5px solid {INK};border-radius:4px;padding:10px 12px 6px"><small style="{MONO};color:{SUB}">주문</small><div style="font-size:19px;font-weight:800">마가리타</div>
{slot('잔','칵테일 글라스',done=True)}{slot('재료','',on=True)}{slot('조주법','')}{slot('가니쉬','')}</div>
<div style="padding:10px 16px 0"><small style="{MONO};color:{SUB}">재료 · 넣을 것을 모두 고르세요</small>
<div style="display:flex;flex-wrap:wrap;gap:6px;margin-top:8px">{"".join(f'<span style="border:1.5px solid {CO if s else LINE};border-radius:4px;padding:6px 9px;font-size:12px;font-weight:{700 if s else 400};{"color:"+CO if s else ""}">{t}</span>' for t,s in (('데킬라 1½ oz',1),('트리플 섹 ½ oz',1),('라임 주스',0),('드라이 진',0),('그레나딘',0),('보드카',0),('레몬 주스',0)))}</div></div>
<div style="position:absolute;left:16px;right:16px;bottom:16px"><div class="btn" style="background:{INK};color:#fff;border-radius:4px">재료 다 골랐어요</div></div>''')
def srow(n,sc,full,detail='',ok=True):
    return f'<div style="display:flex;gap:8px;padding:9px 0;border-top:1px solid {LINE};font-size:12.5px"><b style="width:16px;color:{OL if ok else CO}">{"✓" if ok else "✕"}</b><span style="flex:1"><b>{n}</b>{"<br><small style=color:"+SUB+";white-space:normal>"+detail+"</small>" if detail else ""}</span><span style="{MONO}"><b>{sc}</b><span style="color:{SUB}"> / {full}</span></span></div>'
def result():
    return ph(f'''<div style="padding:8px 16px 0;color:{SUB}">‹ 처음으로</div>
<div style="padding:8px 16px 0"><small style="{MONO};color:{SUB}">채점표 · 마가리타</small><div style="display:flex;align-items:baseline;gap:10px"><b style="font-size:44px;letter-spacing:-2px;line-height:1.1">93</b><b style="font-size:16px;color:{OL}">합격</b><span style="flex:1"></span><small style="color:{SUB}">합격선 60</small></div></div>
<div style="padding:6px 16px 0">{srow('잔',20,20,'칵테일 글라스')}{srow('조주법',20,20,'셰이크')}{srow('재료',33,40,'라임 주스: ½ oz 로 골랐어요 → 정답 ¾ oz',False)}{srow('가니쉬',20,20,'소금 리밍')}</div>
<div style="position:absolute;left:16px;right:16px;bottom:16px;display:flex;gap:8px"><div class="btn" style="flex:1;border:1.5px solid {INK};border-radius:4px">이 잔 다시</div><div class="btn" style="flex:1;background:{CO};color:#fff;border-radius:4px">다음 주문</div></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    lis=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{lis}</ul></div></article>'''
cut=''.join(f'<li><b>{a}</b> → {b}</li>' for a,b in (('홈의 실습 방식 셋(랜덤 · 골라서 · 모의고사)','"주문 받기" 하나와 모의고사 한 줄. 골라서 하기는 40칸에서 그 잔을 누르면 됩니다'),('나의 기록 숫자 셋(평균 · 합격률 · 횟수)과 보강 목록','40칸 한 판(합격선 / 다시 볼 잔 / 아직)'),('단계마다 "이전 · 다음" 두 단추','하나를 고르면 저절로 다음 칸. 여러 개 고르는 재료만 단추 하나'),('채점 결과의 동그란 점수 + 항목 카드 + 재료 카드','채점표 한 장(네 줄)과 틀린 곳의 정답')))
ticket=f'<div style="background:#fff;border:1.5px solid {INK};padding:10px 12px;{MONO};font-size:12px;color:{INK}"><div style="display:flex;justify-content:space-between"><b>주문 · 마가리타</b><span>No. 17</span></div><div style="border-top:1px dashed {INK};margin:6px 0"></div><div style="display:flex;justify-content:space-between"><span>잔</span><span>20 / 20 <b style="color:{OL}">✓</b></span></div><div style="display:flex;justify-content:space-between"><span>재료</span><span>33 / 40 <b style="color:{CO}">✕</b></span></div><div style="display:flex;justify-content:space-between"><span>조주법</span><span>20 / 20 <b style="color:{OL}">✓</b></span></div><div style="display:flex;justify-content:space-between"><span>가니쉬</span><span>20 / 20 <b style="color:{OL}">✓</b></span></div></div>'
out=f'''<h4 class="p2">디자인 시안 · 주문 전표와 채점표</h4>
<p class="lead" style="margin:4px 0 10px">레퍼런스는 <b>바의 주문 전표</b>와 <b>실기 시험 채점표</b>입니다. 시험은 40잔 가운데 무작위 3잔을 7분 안에 만드는 것이라, 이 앱이 답해야 할 물음은 하나입니다: <b>"40잔 가운데 몇 잔이 준비됐나."</b> 지금 홈은 실습 방식 셋과 숫자 셋, 목록 하나가 그 답을 나눠 들고 있습니다. 가짓수부터 줄였습니다. 기능은 지우지 않고 옮깁니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4>{ticket}
<div class="mb-words"><span>주문 전표</span><span>채점표</span><span>40칸</span><span>올리브</span><span>코랄 한 잔</span></div>
<p class="mb-story">색은 아이콘의 잔에서 가져옵니다. <b>올리브 초록은 "합격선을 넘은 것"</b>, <b>코랄은 "지금 만들 한 잔"과 "다시 볼 것"</b>입니다. 주 단추, 고르는 중인 칸, 틀린 표시가 코랄입니다. 나머지는 흰 종이에 아이콘 바탕의 짙은 자두색 글자와 가는 줄입니다. 지금의 주황 · 파랑 · 빨강 네모 아이콘, 초록 동그라미 점수, 시스템 파랑 단추는 없앱니다.</p>
<ul class="mb-chips"><li><i style="background:{CO}"></i><b>코랄</b><code>{CO}</code><span>주문 받기 · 고르는 중 · 다시 볼 잔 (흰 글자 4.9:1)</span></li>
<li><i style="background:{OL}"></i><b>올리브 초록</b><code>{OL}</code><span>합격선 · 맞음 (흰 바탕 5.5:1)</span></li>
<li><i style="background:{INK}"></i><b>자두 먹색</b><code>{INK}</code><span>글자 · 테두리 (15:1)</span></li>
<li><i style="background:{SUB}"></i><b>보조 글자</b><code>{SUB}</code><span>항목 이름 · 설명 (6.3:1)</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div>
<ul style="margin:10px 0 0;padding-left:18px;font-size:13.5px;line-height:1.7">{cut}</ul>
<p class="mb-note">걸리는 점: "합격선"은 그 잔의 <b>가장 최근 점수가 60점 이상</b>인 것으로 셉니다(평균이 아님). 한 번 잘 만들면 초록이 되므로 실제보다 좋아 보일 수 있습니다. 최근 두 번으로 볼지 정해 주시면 좋습니다. "주문 받기"는 다시 볼 잔과 아직 안 만든 잔을 먼저 냅니다(지금의 랜덤은 40잔에서 고르게 냅니다). 레시피만 읽고 싶을 때는 칸을 눌러 들어가야 합니다. 화면 짜임은 "미리 써 보기" 스위치 뒤에 둡니다.</p>
<button class="mb-pick" data-mood="go" data-name="주문 전표와 채점표">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('홈','app20-before-home-light.jpg',home(),['맨 위 큰 글자가 답입니다: <b>"24잔은 합격선"</b>. 그 아래 40칸이 한 잔씩입니다. 초록은 합격선, 코랄 테는 다시 볼 잔, 빈칸은 아직 안 만든 잔.','단추는 <b>"주문 받기" 하나</b>. 약한 잔과 안 만든 잔부터 나옵니다. 칸을 누르면 그 잔의 레시피와 "이 잔 만들기"가 열립니다.','모의고사는 아래 한 줄. 숫자 셋과 "보강이 필요한 칵테일" 목록은 40칸이 대신합니다.'])}
{pair('만들기','app20-now-practice.jpg',practice(),['위에 <b>주문 전표</b>가 있고, 고를 때마다 잔 · 재료 · 조주법 · 가니쉬 네 칸이 채워집니다. 지금은 "1/4 잔 고르기"와 막대뿐이라 앞에서 무엇을 골랐는지 보이지 않습니다.','하나만 고르는 단계(잔 · 조주법 · 가니쉬)는 <b>누르면 바로 다음</b>으로 갑니다. 전표의 칸을 누르면 그 단계로 돌아가 고칩니다.','고른 것은 코랄 테와 굵은 글자로 보입니다.'])}
{pair('채점','app20-before-result-light.jpg',result(),['동그란 그래프 대신 <b>채점표 한 장</b>입니다. 점수는 큰 숫자, 그 옆에 합격.','네 줄(잔 · 조주법 · 재료 · 가니쉬)에 점수가 적히고, <b>틀린 줄에만 내가 고른 것과 정답</b>이 나옵니다.','아래 단추 둘: "이 잔 다시"와 <b>"다음 주문"</b>.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_bar.html','w').write(out); print(len(out))
