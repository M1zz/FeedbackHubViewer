import base64, io
from PIL import Image
R='/Users/hyunholee/Documents/workspace/Auto/벅뚜벅뚜/'
ic=Image.open(R+'FootprintDiary/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
im=Image.open(R+'docs/screenshots/raw/ko/05-diary.png').convert('RGB'); im.resize((460,int(460*im.height/im.width))).save('../site/img/app16-now-diary.jpg',quality=82)
INK='#141821'; BG='#FFFFFF'; SUB='#5B6270'; LINE='#E1E4EA'
G='#2E9E4A'; GT='#1B7836'; B='#1F5AA8'; OLD='#B9C2CF'
MONO='font-family:ui-monospace,Menlo,monospace'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def ph(body): return f'<div class="phone mp-ph" style="height:480px!important;background:{BG};color:{INK}">{SB}{body}</div>'
def dot(x,y,c,r=2.6): return f'<i style="position:absolute;left:{x-r:.1f}px;top:{y-r:.1f}px;width:{2*r}px;height:{2*r}px;border-radius:50%;background:{c}"></i>'
def line(x1,y1,x2,y2,c,step=7,r=2.6):
    n=max(1,int(((x2-x1)**2+(y2-y1)**2)**.5/step))
    return ''.join(dot(x1+(x2-x1)*i/n,y1+(y2-y1)*i/n,c,r) for i in range(n+1))
def stamp(x,y,g,todo=False):
    st=f'border:1.5px dashed {B};color:{B};background:#fff' if todo else f'background:{B};color:#fff'
    return f'<b style="position:absolute;left:{x-10}px;top:{y-10}px;width:20px;height:20px;border-radius:50%;box-sizing:border-box;display:flex;align-items:center;justify-content:center;font-size:10px;{st}">{g}</b>'
TABS=lambda on: '<div style="position:absolute;left:0;right:0;bottom:0;display:flex;border-top:1px solid '+LINE+';background:#fff;font-size:11px">'+''.join(f'<span style="flex:1;text-align:center;padding:9px 0;{"font-weight:700;color:"+INK if t==on else "color:"+SUB}">{t}</span>' for t in ('지도','도장','일지'))+'</div>'
def mapscreen():
    d=''
    for y in (40,75,110,145,180): d+=line(20,y,150,y,B)
    for x in (20,52,85,118,150): d+=line(x,40,x,180,B)
    d+=line(150,75,200,75,OLD)+line(200,75,200,130,OLD)+line(52,180,52,215,OLD)
    d+=line(150,145,185,145,G,7,3.2)+line(185,145,185,200,G,7,3.2)+line(185,200,130,200,G,7,3.2)
    d+=stamp(85,75,'☕')+stamp(118,145,'⌂')+stamp(52,110,'♣')+stamp(196,40,'⛰',True)
    d+=f'<i style="position:absolute;left:{130-9}px;top:{200-9}px;width:18px;height:18px;border-radius:50%;box-sizing:border-box;border:4px solid {B};background:{G}"></i>'
    return ph(f'''<div style="position:relative;height:250px;margin-top:4px">{d}
<span style="position:absolute;right:10px;top:4px;border:1.5px solid {INK};border-radius:999px;padding:4px 9px;font-size:11px;font-weight:700;background:#fff">↑ 북쪽이 비었어요</span></div>
<div style="padding:10px 16px 0;border-top:1px solid {LINE}"><small style="color:{SUB}">오늘 처음 걸은 길</small><div style="display:flex;align-items:baseline;gap:8px"><b style="font-size:34px;letter-spacing:-1px;color:{GT}">252m</b><span style="display:flex;gap:3px">{"".join(f'<i style="width:6px;height:6px;border-radius:50%;background:{G};display:block"></i>' for _ in range(5))}</span></div>
<div style="margin-top:4px;color:{SUB};font-size:12px">지금까지 그린 길 <b style="color:{B}">24.9km</b></div></div>
<div style="position:absolute;left:16px;right:16px;bottom:44px"><div class="btn" style="background:{INK};color:#fff;border-radius:999px">여기에 도장 찍기</div></div>{TABS('지도')}''')
def rs(g,name,sub,todo=False):
    st=f'border:2px dashed {B};color:{B}' if todo else f'background:{B};color:#fff'
    return f'<div style="text-align:center"><b style="display:flex;align-items:center;justify-content:center;width:46px;height:46px;border-radius:50%;box-sizing:border-box;margin:0 auto;font-size:19px;{st}">{g}</b><div style="font-size:11.5px;font-weight:700;margin-top:4px">{name}</div><small style="color:{SUB};font-size:9.5px">{sub}</small></div>'
def stamps():
    return ph(f'''<div style="padding:8px 16px 0"><b style="font-size:20px">도장</b><div style="margin-top:6px;border-bottom:1.5px solid {INK};padding-bottom:6px;color:{SUB};font-size:12px">⌕ 이름 · 종류로 찾기</div></div>
<div style="padding:12px 16px 0"><small style="{MONO};color:{SUB}">가볼 곳 · 2</small><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px 4px;margin-top:8px">{rs('≋','개천','아직 안 가 봄',True)}{rs('⛰','언덕','아직 안 가 봄',True)}</div></div>
<div style="padding:14px 16px 0"><small style="{MONO};color:{SUB}">가본 곳 · 5</small><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px 4px;margin-top:8px">{rs('⌂','집','기준점')}{rs('▭','벤치','4번')}{rs('♣','은행나무','2번')}{rs('☕','퇴근길 카페','7번')}{rs('🐾','치즈 고양이','1번')}</div></div>{TABS('도장')}''')
def day(d,km,new,n):
    dots=''.join(f'<i style="display:block;width:7px;height:7px;border-radius:50%;background:{G if i<n else B}"></i>' for i in range(18))
    return f'<div style="padding:10px 0;border-top:1px solid {LINE}"><div style="display:flex;justify-content:space-between;align-items:baseline"><b style="font-size:13px">{d}</b><span style="font-size:12px"><b style="color:{GT}">처음 {new}</b> <span style="color:{SUB}">/ {km}</span></span></div><div style="display:flex;gap:3px;margin-top:7px">{dots}</div></div>'
def diary():
    return ph(f'''<div style="display:flex;justify-content:space-between;align-items:baseline;padding:8px 16px 0"><b style="font-size:20px">일지</b><span style="font-size:12px;color:{SUB}">목록 · <span style="text-decoration:underline">달력</span></span></div>
<div style="padding:8px 16px 4px"><small style="color:{SUB}">이번 주 처음 걸은 길</small><div style="font-size:30px;font-weight:800;letter-spacing:-1px;color:{GT}">1.6km</div></div>
<div style="padding:0 16px">{day('오늘','2.4km','362m',3)}{day('10/7 수','2.2km','682m',6)}{day('10/6 화','1.9km','0m',0)}{day('10/5 월','3.1km','540m',3)}</div>
<div style="padding:8px 16px 0;display:flex;gap:6px;align-items:center;font-size:10px;color:{SUB}"><i style="width:7px;height:7px;border-radius:50%;background:{G};display:block"></i>처음 걷는 길<i style="width:7px;height:7px;border-radius:50%;background:{B};display:block;margin-left:6px"></i>걸어 본 길</div>{TABS('일지')}''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
trail=''.join(f'<i style="display:block;width:{w}px;height:{w}px;border-radius:50%;background:{c}"></i>' for w,c in [(26,B),(18,G),(22,B),(14,B),(20,G),(16,B),(24,G),(14,B),(20,B),(18,G)])
chips=[(G,'처음 초록','#2E9E4A','처음 걷는 길의 점. 글자로 쓸 때는 짙은 초록 #1B7836 (흰 바탕 5.4:1)'),(B,'다시 파랑','#1F5AA8','걸어 본 길 · 도장 (흰 바탕 6.6:1)'),(OLD,'바랜 회청','#B9C2CF','석 달 넘게 안 밟은 길. 글자에는 안 씀'),(INK,'먹색','#141821','글자 · 주 단추 (17:1)')]
chips=''.join(f'<li><i style="background:{c}"></i><b>{n}</b><code>{h}</code><span>{t}</span></li>\n' for c,n,h,t in chips)
story=f'''<p class="mb-story"><b>초록은 "처음 걷는 길", 파랑은 "걸어 본 길"</b>입니다. 아이콘의 발자국이 이미 그 두 색 점입니다.
지금 앱은 오늘은 붉은 먹, 지난 걸음은 남빛, 도장은 인주 빨강이라 아이콘과 다른 앱처럼 보입니다.
이 앱이 세는 것은 "오늘"이 아니라 <b>"처음"</b>이므로 색도 처음인지 아닌지를 말하게 합니다.
길은 선이 아니라 <b>점</b>으로 찍습니다(한 걸음이 한 점). 도장은 파란 동그라미이고, 가볼 곳은 아직 비어 있는 점선 동그라미입니다.</p>'''
concern='''<p class="mb-note">걸리는 점: 붉은 도장(인주)과 미색 종이는 지금 앱의 얼굴이라, 빨강을 빼면 쓰던 분에게는 다른 앱처럼 보일 수 있습니다.
"오늘 걸은 길"을 색으로 구분하지 않게 되므로 오늘 길은 끝의 "지금 선 자리" 고리와 아래 숫자로 알립니다.
지도 위쪽 단추 다섯(수첩 · 목록 · 나침반 · 필름 · 설정)을 탭 셋으로 바꾸면 필름과 설정은 일지 탭 안으로 들어갑니다.
위젯과 스토어 그림도 같은 색으로 다시 맞춰야 합니다.</p>'''
out=f'''<h4 class="p2">디자인 시안 · 초록은 처음, 파랑은 다시</h4>
<p class="lead" style="margin:4px 0 10px">레퍼런스는 <b>아이콘의 점 발자국</b>과 <b>스탬프 랠리 수첩</b>입니다. 아이콘은 파랑 · 초록 점이 이어진 길인데 앱 안은 붉은 인주와 남색 선이라 서로 다른 앱 같습니다. 앱을 아이콘 쪽으로 맞춥니다. 아이콘은 그대로 둡니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div style="background:#16181D;padding:16px;display:flex;gap:6px;align-items:center;flex-wrap:wrap">{trail}</div>
<div class="mb-words"><span>점 발자국</span><span>백지</span><span>스탬프 랠리</span><span>처음</span><span>다시</span></div>{story}
<ul class="mb-chips">{chips}</ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">파랑 · 초록 점이 이어진 길과 걷는 열매. 바꾸지 않습니다.</p>{concern}
<button class="mb-pick" data-mood="go" data-name="초록은 처음, 파랑은 다시">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('지도','app16-before-map-light.jpg',mapscreen(),['길을 선 대신 <b>점</b>으로 찍습니다. 초록 점은 오늘 처음 걸은 길, 파란 점은 걸어 본 길, 회청 점은 바랜 길입니다.','아래에 이 앱의 답 하나를 크게 둡니다: <b>오늘 처음 걸은 길 252m</b>. 지금은 작은 붉은 글자 "+252m"입니다.','위쪽 단추 다섯을 없애고 <b>지도 · 도장 · 일지</b> 탭 셋으로 나눕니다. 나침반은 따로 열지 않아도 "북쪽이 비었어요" 한 줄로 지도 위에 답이 떠 있습니다.'])}
{pair('도장','app16-before-stamps-light.jpg',stamps(),['목록 대신 <b>스탬프 랠리 수첩</b>처럼 동그란 도장이 줄지어 찍힙니다.','<b>가볼 곳은 점선 동그라미</b>(아직 안 찍힌 칸), 가본 곳은 채운 도장입니다. 닿으면 칸이 채워집니다.','갈래 칩 줄(전부 · 기준점 · 쉼터 · 자연 · 동물 …)을 없애고 찾기 한 줄만 둡니다. 갈래는 찾기 안에서 고릅니다.'])}
{pair('일지','app16-now-diary.jpg',diary(),['날마다 화면 절반을 차지하던 <b>동그란 % 그래프를 점 한 줄</b>로 바꿉니다. 초록 점이 그날 처음 걸은 몫입니다. 한 화면에 한 주가 보입니다.','맨 위에 <b>이번 주 처음 걸은 길</b>을 크게 둡니다.','"한 줄 남겨보세요" 같은 빈 안내는 날을 눌렀을 때만 나옵니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_buk.html','w').write(out); print(len(out))
