import math
RED='#C8321E'; REDT='#B02A18'; SOY='#2D1F1A'; GOLD='#F5B83D'; PAPER='#FAF6EE'; CREAM='#FBF3E2'
def star(cx,cy,R,fill):
    pts=[]
    for i in range(10):
        r=R if i%2==0 else R*.45; a=-math.pi/2+i*math.pi/5
        pts.append(f'{cx+r*math.cos(a):.1f},{cy+r*math.sin(a):.1f}')
    return f'<polygon points="{" ".join(pts)}" fill="{fill}" stroke="{fill}" stroke-width="{R*.14:.0f}" stroke-linejoin="round"/>'
def icon(bg,pin,ring,label,disc=None):
    cx,cy=512,442
    d=f'<circle cx="{cx}" cy="{cy}" r="205" fill="{disc}"/>' if disc else ''
    return (f'<svg viewBox="0 0 1024 1024" role="img" aria-label="{label}"><rect width="1024" height="1024" rx="230" fill="{bg}"/>'
      f'<path d="M512 890C512 890 222 652 222 442a290 290 0 0 1 580 0c0 210-290 448-290 448z" fill="{pin}"/>{d}'
      f'<circle cx="{cx}" cy="{cy}" r="205" fill="none" stroke="{ring}" stroke-width="30"/><circle cx="{cx}" cy="{cy}" r="166" fill="none" stroke="{ring}" stroke-width="9"/>'
      f'{star(cx,cy,112,GOLD)}</svg>')
def st(kind,s=26,n='',dark=False):
    paper='#231D1A' if dark else '#FFFFFF'; red='#FF8F7A' if dark else RED
    base=f'flex:none;width:{s}px;height:{s}px;border-radius:50%;display:inline-flex;align-items:center;justify-content:center;font-weight:800;font-size:{s*.46:.0f}px;line-height:1;'
    if kind=='life': return f'<b style="{base}background:{SOY};box-shadow:0 0 0 2px {RED};color:{GOLD}">★</b>'
    if kind=='n': return f'<b style="{base}background:{paper};box-shadow:inset 0 0 0 2px {red};color:{red}">{n}</b>'
    if kind=='on': return f'<b style="{base}background:{RED};color:#fff"></b>'
    return f'<b style="{base}box-shadow:inset 0 0 0 1.5px #B9AD9F;opacity:.7"></b>'
def dots(n,total=4,dark=False):
    return '<span style="display:inline-flex;gap:3px">'+''.join(st('on' if i<n else 'off',9,dark=dark) for i in range(total))+'</span>'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def tabs(p,act):
    t=''.join(f'<span style="flex:1;text-align:center;font-size:10px;font-weight:{700 if j==act else 500};color:{p["kt"] if j==act else p["sub"]}">{x}</span>' for j,x in enumerate(['지도','도장첩','취향']))
    return f'<div class="bottom"><div style="display:flex;align-items:center;min-height:38px;border-radius:14px;background:{p["card"]};box-shadow:0 0 0 1px {p["chip"]}">{t}</div></div>'
LT=dict(bg=PAPER,card='#FFFFFF',chip='#EFE8DA',ink='#1F1A17',sub='#6E645C',kt=REDT,star='#8A5A00')
DK=dict(bg='#171311',card='#231D1A',chip='#342B26',ink='#F6EFE4',sub='#B5A99D',kt='#FF8F7A',star=GOLD)
def ph(p,body): return f'<div class="phone mp-ph" style="height:480px!important;background:{p["bg"]};color:{p["ink"]}">{SB}{body}</div>'
def mapscreen(p):
    road='#E6DDCB'
    pins=[('life','',30,34),('n','8',14,52),('n','6',58,60),('n','4',36,70),('n','4',70,40),('off','',52,26)]
    pp=''.join(f'<span style="position:absolute;left:{x}%;top:{y}%">{st(k,26,n)}</span>' for k,n,x,y in pins)
    return ph(p,f'''<div style="position:absolute;inset:0;background:linear-gradient(115deg,transparent 46%,{road} 46% 49%,transparent 49%),linear-gradient(20deg,transparent 60%,{road} 60% 62%,transparent 62%),linear-gradient(170deg,transparent 30%,#CFE3EA 30% 36%,transparent 36%),#F3EDDF"></div>{pp}
<div style="position:relative;margin:26px 10px 0;border-radius:12px;background:{p["card"]};padding:9px 12px;font-size:11px;color:{p["sub"]};box-shadow:0 1px 4px rgba(0,0,0,.12)">⌕ 식당 찾아서 도장 찍기</div>
<div style="position:absolute;left:8px;right:8px;bottom:54px;border-radius:14px;background:{p["card"]};padding:10px 12px;box-shadow:0 2px 10px rgba(0,0,0,.16);display:flex;flex-direction:column;gap:5px">
<div style="display:flex;gap:8px;align-items:center">{st('life',30)}<span style="display:flex;flex-direction:column;min-width:0"><b style="font-size:13px">불과 참나무</b><small style="color:{p["sub"]}">인생 맛집 · 도장 9개 · <span style="color:{p["star"]}">★ 5.0</span></small></span></div>
<div class="btn" style="background:{RED};color:#fff;min-height:36px">오늘 다녀왔어요 · 도장 찍기</div></div>{tabs(p,0)}''')
def book(p,dark=False):
    rows=[('life','','불과 참나무','인생 맛집 · 9번',4),('n','8','스시 하루','단골 · 8번',4),('n','6','멘야 소라','단골 · 6번',4),('n','3','럭키 식당','단골까지 1번',3),('n','1','나폴리 화덕','단골까지 3번',1)]
    r=''.join(f'<div class="mp-row" style="{"border-top:1px solid "+p["chip"] if i else ""}"><span style="display:flex;align-items:center;gap:8px;min-width:0">{st(k,26,n,dark)}<span style="display:flex;flex-direction:column;min-width:0"><b>{nm}</b><small style="color:{p["sub"]}">{sub}</small></span></span>{dots(d,dark=dark)}</div>' for i,(k,n,nm,sub,d) in enumerate(rows))
    seg=''.join(f'<span style="flex:1;text-align:center;padding:5px 0;border-radius:8px;font-size:10.5px;font-weight:700;{("background:"+p["card"]+";color:"+p["ink"]) if j==0 else ("color:"+p["sub"])}">{x}</span>' for j,x in enumerate(['다녀온 곳 10','가볼 곳 2']))
    return ph(p,f'''<div style="margin:8px 8px 0;border-radius:14px;background:{SOY};color:{CREAM};padding:12px;display:flex;justify-content:space-between;align-items:center;gap:8px">
<span style="display:flex;flex-direction:column;gap:2px;min-width:0"><small style="opacity:.8;font-size:10px">현호의 맛집</small><b style="font-size:15px">불과 참나무</b><small style="color:{GOLD}">★★★★★ 평균 96점</small></span>
<span style="flex:none;width:46px;height:46px;border-radius:50%;box-shadow:inset 0 0 0 3px #E8553F,inset 0 0 0 6px {SOY},inset 0 0 0 7px #E8553F;display:flex;align-items:center;justify-content:center;color:{GOLD};font-size:20px;transform:rotate(-12deg)">★</span></div>
<div style="display:flex;margin:8px 8px 2px;padding:2px;border-radius:10px;background:{p["chip"]}">{seg}</div>
<div class="mp-card" style="background:{p["card"]};padding:2px 12px;margin-top:4px">{r}</div>{tabs(p,1)}''')
def detail(p):
    stamps=''.join(st('on',20) for _ in range(9))+st('off',20)
    def sec(t,v): return f'<div class="mp-row" style="border-top:1px solid {p["chip"]}"><b>{t}</b><span style="color:{p["sub"]}">{v} ›</span></div>'
    return ph(p,f'''<div style="display:flex;justify-content:space-between;padding:8px 14px 0;font-size:14px;color:{p["sub"]}"><span>✕</span><span>⋯</span></div>
<div style="padding:2px 14px 0;display:flex;flex-direction:column;gap:3px"><small style="color:{p["kt"]};font-weight:700">인생 맛집 · 나의 미슐랭 1위</small><b style="font-size:20px">불과 참나무</b><small style="color:{p["sub"]}"><span style="color:{p["star"]}">★★★★★ 5.0</span> · 레스토랑 · 성수동</small></div>
<div class="mp-card" style="background:{p["card"]}"><small style="color:{p["sub"]}">도장 9개 · 4월부터 여덟 달째</small><div style="display:flex;flex-wrap:wrap;gap:4px">{stamps}</div></div>
<div class="mp-card" style="background:{p["card"]};padding:0 12px">{sec("방문 기록","9번").replace("border-top:1px solid "+p["chip"],"")}{sec("맛과 미식 기준","진하고 순함")}{sec("메뉴","4개")}{sec("한마디 · 메모","적음")}</div>
<div class="bottom"><div class="btn" style="background:{RED};color:#fff">오늘 다녀왔어요 · 도장 찍기</div><div style="display:flex;gap:6px;margin-top:6px"><div class="mp-b2" style="flex:1;background:{p["chip"]}">길찾기</div><div class="mp-b2" style="flex:1;background:{p["chip"]}">전화</div></div></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
out=f'''<h4 class="p2">다시 만든 안 2 · 붉은 도장과 노란 별</h4>
<p class="lead" style="margin:4px 0 10px">말씀하신 대로 고쳤습니다. 아이콘은 <b>지금 핀 모양 그대로</b> 두고 그 안에 붉은 도장을 찍었고, 별은 <b>노란색으로 도장 한가운데</b>에 놓았습니다. 화면은 색과 줄 정리로 끝내지 않고 <b>지도 · 목록 · 상세의 짜임 자체</b>를 바꿨습니다. 왼쪽이 지금, 오른쪽이 바꾼 뒤입니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>아이콘 1 · 간장 바탕 <span class="mb-rec">추천</span></h4><div class="mp-icons">{icon(SOY,CREAM,RED,"간장 바탕 아이콘")}{icon('#17110F','#3A2A24','#E8553F',"간장 바탕 아이콘 어두운 판")}</div><p class="mb-note">지금 아이콘과 바탕 · 핀 · 금별이 같고, 핀 안의 옅은 테가 붉은 도장 테로 바뀝니다. 쓰던 사람이 그대로 알아봅니다. 오른쪽은 다크 모드용입니다.</p><button class="mb-pick" data-mood="icon1" data-name="아이콘 1(간장 바탕)과 새 화면">아이콘 1과 새 화면으로 할게요</button></article>
<article class="mb"><h4>아이콘 2 · 종이 바탕</h4><div class="mp-icons">{icon(PAPER,RED,CREAM,"종이 바탕 아이콘",disc=SOY)}{icon('#1F1A17','#E8553F',CREAM,"종이 바탕 아이콘 어두운 판",disc=SOY)}</div><p class="mb-note">종이 위에 붉은 핀을 통째로 찍은 판입니다. 훨씬 눈에 띄지만 지금 아이콘과는 다른 앱처럼 보입니다. 노란 별이 붉은 바탕에 바로 닿지 않게 가운데는 간장색으로 두었습니다.</p><button class="mb-pick" data-mood="icon2" data-name="아이콘 2(종이 바탕)와 새 화면">아이콘 2와 새 화면으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('지도','app02-before-map-light.jpg',mapscreen(LT),['핀 모양이 넷(책갈피 · 왕관 · 하트 · 숫자)이던 것을 <b>도장 하나</b>로. 숫자는 다녀온 횟수, 별 도장은 인생 맛집, 빈 테는 가볼 곳입니다.','식당을 누르면 아래에 카드가 뜨고 <b>"오늘 다녀왔어요 · 도장 찍기"</b>를 바로 누릅니다. 지금은 상세로 들어가 방문 기록 + 를 찾아야 합니다.','떠 있는 단추 셋(⋯ · 반짝이 · 지도)은 검색 칸 하나로 모읍니다.'])}
{pair('목록 → 도장첩','app02-before-list-light.jpg',book(LT),['길게 쌓인 네 묶음(내 이름을 건 맛집 · 나의 미슐랭 · 가본 곳 · 가볼 곳)을 <b>맨 위 한 장 + 두 칸 전환</b>으로 줄입니다.','한 줄의 색 다섯 가지를 없애고 <b>도장과 단골까지 남은 횟수</b>만 보입니다. 네 칸이 차면 단골입니다.','탭은 넷에서 <b>셋</b>(지도 · 도장첩 · 취향)으로. 단골 후기는 도장첩의 단골집 안으로 들어갑니다.'])}
{pair('식당 상세','app02-before-detail-light.jpg',detail(LT),['표처럼 나열된 열 몇 줄 대신 <b>이름, 도장판, 주요 단추 하나</b>가 먼저 보입니다.','맛 변화 · 미식 기준 · 메뉴 · 메모는 한 줄씩 접어 두고 누르면 펼칩니다.','지도 앱 단추 다섯(Apple · 카카오 · 네이버 · 고더 · Google)은 <b>"길찾기" 하나</b>로 모으고 누르면 고릅니다.'])}
<article class="mb"><h4>다크 모드 · 도장첩</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}">{book(DK,True)}</figure><div style="flex:1;min-width:220px;font-size:13.5px;display:flex;flex-direction:column;gap:8px"><ul class="mb-chips"><li><i style="background:{RED}"></i><b>인주 붉은색</b><code>{RED}</code><span>도장 · 주요 단추 (흰 글자 5.3:1)</span></li><li><i style="background:{GOLD}"></i><b>노란 별</b><code>{GOLD}</code><span>인생 맛집 도장의 별 · 다크의 별점 (간장 위 8.9:1)</span></li><li><i style="background:#8A5A00"></i><b>짙은 금</b><code>#8A5A00</code><span>라이트의 별점 글자 (종이 위 5.6:1)</span></li><li><i style="background:{SOY}"></i><b>간장</b><code>{SOY}</code><span>아이콘 바탕 · 맨 위 카드</span></li><li><i style="background:{PAPER}"></i><b>한지</b><code>{PAPER}</code><span>바탕</span></li></ul><p class="mb-note">걸리는 점: 탭을 셋으로 줄이면 단골 후기의 자리가 바뀌어 쓰던 사람이 한 번은 찾게 됩니다. 탭 넷을 그대로 두는 것도 됩니다. 붉은색이 삭제 · 오류 색과 겹쳐 그쪽은 아이콘과 글로 구분합니다.</p></div></div></article>
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_matjip.html','w').write(out); print(len(out))
