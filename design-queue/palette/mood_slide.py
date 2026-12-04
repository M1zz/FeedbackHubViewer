import base64, io, glob
from PIL import Image
ic=Image.open('/Users/hyunholee/Documents/workspace/Auto/장표스냅/SlideSnap/Assets.xcassets/AppIcon.solidimagestack/Middle.solidimagestacklayer/Content.imageset/Middle.png').convert('RGBA')
bgi=Image.new('RGBA',ic.size,(0,0,0,255)); bgi.alpha_composite(ic); ic=bgi.convert('RGB').resize((320,320))
b=io.BytesIO(); ic.save(b,'JPEG',quality=88); NOW='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
K='#0A0A0A'; G='#22D36B'; W='#F4F4F0'; SUB='#9A9A94'; LINE='rgba(255,255,255,.16)'
MONO='font-family:ui-monospace,Menlo,monospace'
SB='<div class="sb"><span>9:41</span><span>●●● ◔</span></div>'
def dark(body): return f'<div class="phone mp-ph" style="height:480px!important;background:{K};color:{W}">{SB}{body}</div>'
def frame(n,kind=0,w=52,sel=False,done=False):
    bg=['#2F5BD8','#EDEDED','#EDEDED','#EDEDED','#D8553F','#1FA37A','#7B4AC9'][kind]
    inner='<i style="display:block;width:60%;height:3px;background:rgba(255,255,255,.9);margin:38% 0 0 12%"></i>' if kind in (0,4,5,6) else '<i style="display:block;width:50%;height:2px;background:#333;margin:18% 0 0 12%"></i><i style="display:block;width:70%;height:2px;background:#999;margin:8% 0 0 12%"></i><i style="display:block;width:55%;height:2px;background:#999;margin:6% 0 0 12%"></i>'
    mark=f'<b style="position:absolute;right:2px;top:2px;width:9px;height:9px;border-radius:50%;background:{G}"></b>' if done else ''
    return f'<span style="flex:none;display:flex;flex-direction:column;gap:2px;width:{w}px"><span style="position:relative;display:block;aspect-ratio:16/10;background:{bg};{"outline:2px solid "+G+";outline-offset:1px" if sel else ""}">{inner}{mark}</span><small style="{MONO};font-size:8px;color:{SUB}">{n:02d}</small></span>'
def shutter(label='장표 찍기'): return f'<div style="position:absolute;left:0;right:0;bottom:10px;display:flex;flex-direction:column;align-items:center;gap:4px"><span style="width:54px;height:54px;border-radius:50%;border:3px solid {G};display:flex;align-items:center;justify-content:center"><i style="width:40px;height:40px;border-radius:50%;background:{W}"></i></span><small style="font-weight:700">{label}</small></div>'
def lst():
    def lec(t,d,n,kinds,done):
        fr=''.join(frame(i+1,k,46,done=(i<done)) for i,k in enumerate(kinds))
        return f'<div style="padding:9px 14px;border-top:1px solid {LINE}"><div style="display:flex;justify-content:space-between;align-items:baseline"><b style="font-size:12.5px">{t}</b><small style="{MONO};color:{SUB}">{n}장</small></div><small style="{MONO};font-size:9px;color:{SUB}">{d}</small><div style="display:flex;gap:5px;margin-top:5px;overflow:hidden">{fr}</div></div>'
    return dark(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 6px"><b style="font-size:18px">장표</b><span style="color:{SUB};font-size:13px">⌕ &nbsp; ⚙︎</span></div>
{lec('UX 리서치 방법론','2026.09.24 목 14:00',6,[0,1,2,3,1],4)}{lec('마케팅 전략 세미나','2026.09.18 금 10:10',4,[4,1,2,1],0)}{lec('데이터 분석 입문','2026.09.11 금 19:30',5,[5,1,3,2,1],5)}{shutter()}''')
def sheet():
    fr=''.join(frame(i+1,k,62,sel=(i==3),done=(i<3)) for i,k in enumerate([0,1,2,3,1,2]))
    return dark(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 2px;color:{SUB};font-size:14px"><span>‹</span><span>⋯</span></div>
<div style="padding:0 14px 8px"><b style="font-size:17px">UX 리서치 방법론</b><br><small style="{MONO};color:{SUB}">2026.09.24 목 · 6장 · 3장 알았어요</small></div>
<div style="display:grid;grid-template-columns:repeat(3,auto);gap:10px 8px;padding:0 14px;justify-content:space-between">{fr}</div>
<div style="position:absolute;left:14px;right:14px;bottom:12px;display:flex;gap:8px"><div class="btn" style="flex:1;background:{G};color:#06140C;border-radius:4px">공부하기 · 남은 3장</div><div class="btn" style="width:48px;border:1.5px solid {W};border-radius:4px;font-size:16px">◉</div></div>''')
def study():
    return dark(f'''<div style="display:flex;justify-content:space-between;align-items:center;padding:8px 14px 2px"><span style="color:{SUB};font-size:14px">✕</span><small style="{MONO};color:{SUB}">04 / 06</small><span style="color:{SUB}">✦</span></div>
<div style="margin:8px 14px 0;aspect-ratio:16/10;background:#EDEDED;color:#111;padding:12px;box-sizing:border-box;position:relative"><b style="font-size:12px">방법별 활용 빈도</b><div style="margin-top:8px;display:flex;flex-direction:column;gap:5px">{''.join(f'<i style="display:block;height:7px;width:{w}%;background:#2F5BD8"></i>' for w in (82,64,57,23))}</div>
<i style="position:absolute;left:-4px;top:-4px;width:12px;height:12px;border-left:3px solid {G};border-top:3px solid {G}"></i><i style="position:absolute;right:-4px;top:-4px;width:12px;height:12px;border-right:3px solid {G};border-top:3px solid {G}"></i><i style="position:absolute;left:-4px;bottom:-4px;width:12px;height:12px;border-left:3px solid {G};border-bottom:3px solid {G}"></i><i style="position:absolute;right:-4px;bottom:-4px;width:12px;height:12px;border-right:3px solid {G};border-bottom:3px solid {G}"></i></div>
<div style="padding:12px 14px 0"><small style="{MONO};color:{SUB}">먼저 떠올려 보세요</small><div style="font-weight:700;font-size:13px;margin-top:3px;white-space:normal">가장 많이 쓰는 리서치 방법은 무엇이었나요?</div><div style="margin-top:8px;border-top:1px solid {LINE};padding-top:8px;color:{SUB}">눌러서 메모와 장표 글자 보기</div></div>
<div style="position:absolute;left:14px;right:14px;bottom:12px;display:flex;gap:8px"><div class="btn" style="flex:1;border:1.5px solid {W};border-radius:4px">다시 볼래요</div><div class="btn" style="flex:1;background:{G};color:#06140C;border-radius:4px">알았어요</div></div>''')
FIG='margin:0;flex:none;width:230px;max-width:100%'
def pair(title,img,mock,diffs):
    li=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="{FIG}"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:480px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="{FIG}">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure><ul style="margin:0;padding-left:18px;flex:1;min-width:220px;font-size:13.5px">{li}</ul></div></article>'''
strip=''.join(frame(i+1,k,54,done=(i<3)) for i,k in enumerate([0,1,2,3,1,2,4,1]))
out=f'''<h4 class="p2">디자인 시안 · 밀착 인화지와 초록 모서리</h4>
<p class="lead" style="margin:4px 0 10px">레퍼런스는 실물 두 가지입니다: 필름 한 통을 한 장에 줄지어 뽑는 <b>밀착 인화지</b>(검은 바탕, 칸마다 번호)와 <b>불 꺼진 강의실의 스크린</b>. 이 앱이 하는 일도 장표를 한 통씩 찍어 모으는 것입니다. 아이콘은 그대로 두고, 아이콘의 검은 바탕과 초록 모서리를 화면의 규칙으로 삼았습니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div style="background:{K};padding:12px;display:flex;gap:6px;overflow:hidden">{strip}</div><div class="mb-words"><span>밀착 인화지</span><span>불 꺼진 강의실</span><span>초록 모서리</span><span>칸 번호</span><span>잡았다</span></div><p class="mb-story"><b>초록은 "잡았다"는 뜻 하나</b>입니다. 카메라가 장표 모서리를 잡았을 때, 셔터, 그리고 공부에서 "알았어요"로 내 것이 된 장표의 표시. 화면에서 밝은 것은 <b>장표뿐</b>입니다. 바탕은 강의실처럼 검고, 강의마다 달랐던 파랑 · 빨강 · 초록 · 보라 표지 카드와 주황 "다시 볼래요" 단추, 시스템 파랑은 없앱니다. 번호와 날짜는 필름 가장자리 글자처럼 고정폭 글꼴로 씁니다.</p>
<ul class="mb-chips"><li><i style="background:{G}"></i><b>모서리 초록</b><code>{G}</code><span>모서리 잡힘 · 셔터 · 알았어요 (검정 위 10:1, 그 위 글자는 짙은 색)</span></li><li><i style="background:{K}"></i><b>암실 검정</b><code>{K}</code><span>바탕. 라이트 · 다크 모두 검정</span></li><li><i style="background:{W}"></i><b>스크린 흰색</b><code>{W}</code><span>글자 · 테두리 단추 (18:1)</span></li><li><i style="background:{SUB}"></i><b>필름 회색</b><code>{SUB}</code><span>번호 · 날짜 (7:1)</span></li></ul></article>
<article class="mb"><h4>아이콘 · 지금 모양 그대로</h4><div class="mp-icons"><img src="{NOW}" alt="지금 아이콘" style="width:100%;border-radius:22%"></div><p class="mb-note">검은 바탕의 흰 장표와 초록 모서리. 화면이 이 아이콘과 같은 세계가 되므로 바꾸지 않습니다.</p><p class="mb-note">걸리는 점: 화면이 라이트 모드에서도 늘 검습니다(카메라 앱처럼). 낮에 밖에서 목록을 볼 때는 밝은 화면보다 덜 편할 수 있습니다. 강의 표지 색이 사라져 강의를 색으로 구분하던 분은 제목과 첫 장표 그림으로 구분하게 됩니다. 요금제 화면과 맥 · 아이패드 · 비전 프로 화면도 같은 규칙으로 맞춰야 해서 작업 범위가 큽니다.</p><button class="mb-pick" data-mood="go" data-name="밀착 인화지와 초록 모서리">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('강의 목록','app14-before-list-light.jpg',lst(),['색 표지 카드 대신 강의마다 <b>장표가 줄지어 선 한 줄</b>입니다. 무엇을 찍었는지 표지가 아니라 장표로 봅니다. 초록 점은 이미 아는 장표입니다.','오른쪽 위 카메라 · + · 목록 · ⋯ 넷을 없애고, 아래 가운데 <b>큰 셔터 하나</b>가 "장표 찍기"입니다. 검색과 설정만 위에 남습니다.','날짜와 장 수는 필름 가장자리처럼 작은 고정폭 글자로 적습니다.'])}
{pair('강의 한 통','app14-before-detail-light.jpg',sheet(),['장표가 <b>번호 붙은 밀착 인화지</b>로 놓입니다. 아는 장표에는 초록 점, 고른 장표에는 초록 테.','위쪽 아이콘 넷(공부 · 더하기 · 카메라 · ⋯)을 아래 <b>"공부하기 · 남은 3장"</b> 하나와 이어 찍기 단추로 줄입니다. 나머지는 ⋯ 안으로.','제목 아래 한 줄로 몇 장 중 몇 장을 아는지 보입니다.'])}
{pair('공부하기','app14-before-study-light.jpg',study(),['장표가 어두운 화면 가운데 <b>스크린처럼</b> 뜨고 네 모서리에 초록 꺾쇠가 붙습니다.','메모와 장표 글자가 처음부터 다 보이던 것을 <b>먼저 떠올려 보고 눌러서 확인</b>하게 바꿉니다. 답이 먼저 보이면 공부가 되지 않습니다.','주황 "다시 볼래요"는 흰 테두리 단추로, <b>"알았어요"만 초록</b>으로 둡니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_slide.html','w').write(out); print(len(out))
