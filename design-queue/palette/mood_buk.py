import base64, io
from PIL import Image
R='/Users/hyunholee/Documents/workspace/Auto/벅뚜벅뚜/'
ic=Image.open(R+'FootprintDiary/Assets.xcassets/AppIcon.appiconset/AppIcon.png').convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
im=Image.open(R+'docs/screenshots/raw/ko/05-diary.png').convert('RGB'); im.resize((460,int(460*im.height/im.width))).save('../site/img/app16-now-diary.jpg',quality=82)
INK='#141821'; BG='#FFFFFF'; SUB='#5B6270'; LINE='#E1E4EA'
G='#22B455'; GT='#157A38'; B='#2F80ED'; OLD='#A9CBF5'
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
    for y in (60,105,150,195,240): d+=line(24,y,160,y,B)
    for x in (24,58,92,126,160): d+=line(x,60,x,240,B)
    d+=line(160,105,204,105,OLD)+line(204,105,204,170,OLD)+line(58,240,58,300,OLD)+line(58,300,110,300,OLD)
    d+=line(160,195,196,195,G,7,3.2)+line(196,195,196,268,G,7,3.2)+line(196,268,136,268,G,7,3.2)
    d+=stamp(92,105,'☕')+stamp(126,195,'⌂')+stamp(58,150,'♣')+stamp(200,56,'⛰',True)
    d+=f'<i style="position:absolute;left:{136-9}px;top:{268-9}px;width:18px;height:18px;border-radius:50%;box-sizing:border-box;border:4px solid {B};background:{G}"></i>'
    return ph(f"""<div style="position:absolute;left:0;right:0;top:22px;bottom:36px">{d}</div>{TABS('지도')}""")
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
chips=[(G,'처음 초록','#22B455','처음 걷는 길의 점. 아이콘의 맑은 초록. 글자로 쓸 때는 #157A38 (5.4:1)'),(B,'다시 파랑','#2F80ED','걸어 본 길 · 도장. 아이콘의 맑은 파랑'),(OLD,'바랜 파랑','#A9CBF5','석 달 넘게 안 밟은 길. 회색을 쓰지 않고 파랑을 옅게'),(INK,'먹색','#141821','글자 · 주 단추 (17:1)')]
chips=''.join(f'<li><i style="background:{c}"></i><b>{n}</b><code>{h}</code><span>{t}</span></li>\n' for c,n,h,t in chips)
story=f'''<p class="mb-story"><b>초록은 "처음 걷는 길", 파랑은 "걸어 본 길"</b>입니다. 아이콘의 발자국이 이미 그 두 색 점이고, 색도 아이콘처럼 <b>맑게</b> 씁니다.
지금 앱은 오늘은 붉은 먹, 지난 걸음은 남빛, 도장은 인주 빨강이라 아이콘과 다른 앱처럼 보입니다.
길은 선이 아니라 <b>점</b>으로 찍습니다. 도장은 파란 동그라미이고, 가볼 곳은 점선 동그라미입니다.
그리고 <b>지도는 아무것도 요구하지 않습니다.</b> 어디가 비었는지 알리지 않고, 오늘 얼마 걸었는지 내세우지 않고, 무엇을 하라는 단추도 두지 않습니다. 걸은 자리가 그려질 뿐입니다.</p>'''
concern='''<p class="mb-note">사용자 지적(2026-12-07, 기기에서 보고): "어디가 비었는지는 알려 줄 필요도 없고 그 어떤 행동도 요구하지 마. 오늘 얼마 걸었는지도 전면에서 보여 줄 필요 없어. 색상 너무 칙칙해졌는데." 그래서 앞 시안의 나침반 칩, "여기에 도장 찍기" 단추, 아래 숫자 판을 모두 없애고 색을 밝혔습니다.</p>
<p class="mb-note">걸리는 점: 붉은 도장(인주)과 미색 종이는 지금 앱의 얼굴이라, 빨강을 빼면 쓰던 분에게는 다른 앱처럼 보일 수 있습니다.
도장은 지도를 길게 눌러서만 찍게 되어, 처음 쓰는 분은 찍는 법을 모를 수 있습니다(첫 실행 안내에서 한 번만 알립니다).
밝은 초록 점은 흰 바탕과의 대비가 2.7:1 이라 그림 기준 3:1 에 조금 못 미칩니다(고대비 모드에서는 넘습니다).
위젯과 스토어 그림도 같은 색으로 다시 맞춰야 합니다.</p>'''
out=f'''<h4 class="p2">디자인 시안 · 초록은 처음, 파랑은 다시</h4>
<p class="lead" style="margin:4px 0 10px">레퍼런스는 <b>아이콘의 점 발자국</b>과 <b>스탬프 랠리 수첩</b>, 그리고 아무 말도 적혀 있지 않은 <b>백지도</b>입니다. 아이콘은 파랑 · 초록 점이 이어진 길인데 앱 안은 붉은 인주와 남색 선이라 서로 다른 앱 같습니다. 앱을 아이콘 쪽으로 맞춥니다. 아이콘은 그대로 둡니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div style="background:#16181D;padding:16px;display:flex;gap:6px;align-items:center;flex-wrap:wrap">{trail}</div>
<div class="mb-words"><span>점 발자국</span><span>백지</span><span>스탬프 랠리</span><span>처음</span><span>다시</span></div>{story}
<ul class="mb-chips">{chips}</ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">파랑 · 초록 점이 이어진 길과 걷는 열매. 바꾸지 않습니다.</p>{concern}
<button class="mb-pick" data-mood="go" data-name="초록은 처음, 파랑은 다시">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('지도','app16-before-map-light.jpg',mapscreen(),['지도가 <b>화면 끝까지</b> 갑니다. 위쪽 단추 다섯, 숫자 줄("24.9km · +252m"), 왼쪽 아래 단추들이 사라집니다.','길을 선 대신 <b>맑은 색 점</b>으로 찍습니다. 초록은 처음 걸은 길, 파랑은 걸어 본 길, 옅은 파랑은 바랜 길입니다.','<b>아무것도 권하지 않습니다.</b> 나침반과 필름은 일지 탭 안으로, 도장 목록은 도장 탭으로 갑니다. 도장은 지도를 길게 눌러 찍습니다.'])}
{pair('도장','app16-before-stamps-light.jpg',stamps(),['목록 대신 <b>스탬프 랠리 수첩</b>처럼 동그란 도장이 줄지어 찍힙니다.','<b>가볼 곳은 점선 동그라미</b>(아직 안 찍힌 칸), 가본 곳은 채운 도장입니다. 닿으면 칸이 채워집니다.','갈래 칩 줄(전부 · 기준점 · 쉼터 · 자연 · 동물 …)을 없애고 찾기 한 줄만 둡니다. 갈래는 찾기 안에서 고릅니다.'])}
{pair('일지','app16-now-diary.jpg',diary(),['날마다 화면 절반을 차지하던 <b>동그란 % 그래프를 점 한 줄</b>로 바꿉니다. 초록 점이 그날 처음 걸은 몫입니다. 한 화면에 한 주가 보입니다.','맨 위에 <b>이번 주 처음 걸은 길</b>을 크게 둡니다.','"한 줄 남겨보세요" 같은 빈 안내는 날을 눌렀을 때만 나옵니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_buk.html','w').write(out); print(len(out))
