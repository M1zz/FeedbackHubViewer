INK='#111317'; SUB='#5B606A'; LINE='#D5D8DE'; OR='#E8590C'; BG='#FFFFFF'
def land(body): return f'<div style="position:relative;width:420px;max-width:100%;height:196px;border:4px solid #1A1A1A;border-radius:22px;background:{BG};color:{INK};overflow:hidden;box-sizing:border-box;font-size:11px">{body}</div>'
def staff(now=2):
    lines=''.join(f'<i style="position:absolute;left:0;right:0;top:{8+i*7}px;height:1px;background:{INK}"></i>' for i in range(5))
    xs=[(34,26),(58,30),(74,30),(92,24),(126,30),(142,33),(160,28),(176,24),(196,22),(226,22)]
    notes=''.join(f'<i style="position:absolute;left:{x}px;top:{y}px;width:9px;height:7px;border-radius:50%;background:{OR if k==now else INK};transform:rotate(-18deg)"></i><i style="position:absolute;left:{x+8}px;top:{y-18}px;width:1.2px;height:21px;background:{OR if k==now else INK}"></i>' for k,(x,y) in enumerate(xs))
    return f'<div style="position:relative;height:52px;margin:0 14px">{lines}<b style="position:absolute;left:2px;top:2px;font-size:30px;line-height:1">𝄞</b><i style="position:absolute;left:112px;top:8px;width:1px;height:29px;background:{INK}"></i><i style="position:absolute;right:0;top:8px;width:1.5px;height:29px;background:{INK}"></i>{notes}</div>'
def keys():
    w=''.join(f'<i style="flex:1;border-right:1px solid {INK};height:100%"></i>' for _ in range(14))
    bl=''.join(f'<i style="position:absolute;left:calc({(i+1)*100/14}% - 9px);top:0;width:18px;height:58%;background:{INK}"></i>' for i in (0,1,3,4,5,7,8,10,11,12))
    return f'<div style="position:relative;display:flex;height:100%;border:1.5px solid {INK};border-right:0">{w}{bl}</div>'
def seg(items,on): return '<span style="display:inline-flex;border:1.5px solid '+INK+';border-radius:5px;overflow:hidden;font-weight:700">'+''.join(f'<span style="padding:4px 9px;{"background:"+INK+";color:#fff" if t==on else ""}">{t}</span>' for t in items)+'</span>'
def main():
    lens=''.join(f'<span style="padding:3px 6px;border-radius:4px;font-size:11px;font-weight:700;{"background:"+INK+";color:#fff" if k==2 else ""}">{g}</span>' for k,g in enumerate(('온','2분','4분','8분','16분')))
    return land(f'''<div style="display:flex;align-items:center;gap:8px;padding:8px 14px 4px"><span style="display:inline-flex;align-items:center;gap:5px;background:{OR};color:#fff;border-radius:5px;padding:5px 12px;font-weight:800">▶ 듣기</span>
<span style="border:1.5px solid {INK};border-radius:5px;padding:4px 9px;font-weight:700">♩=80 · 4/4 · 사장조</span><span style="flex:1"></span>{seg(('건반','오선','말하기'),'건반')}<span style="color:{SUB};font-size:14px">⋯</span></div>
{staff(-1)}
<div style="display:flex;align-items:center;gap:6px;padding:2px 14px 4px">{lens}<span style="width:1px;height:16px;background:{LINE}"></span><span style="padding:3px 7px;border:1.5px solid {INK};border-radius:4px;font-weight:700">쉼표</span><span style="padding:3px 7px;border:1.5px solid {INK};border-radius:4px;font-weight:700">점 · 셋잇단</span><span style="flex:1"></span><span style="font-weight:700">⌫ 하나 지우기</span></div>
<div style="position:absolute;left:14px;right:14px;bottom:8px;height:54px">{keys()}</div>''')
def play():
    return land(f'''<div style="display:flex;align-items:center;gap:8px;padding:8px 14px 4px"><span style="display:inline-flex;align-items:center;gap:5px;border:1.5px solid {INK};border-radius:5px;padding:4px 12px;font-weight:800">■ 멈춤</span>
<span style="border:1.5px solid {INK};border-radius:5px;padding:4px 9px;font-weight:700">♩=80 · 4/4 · 사장조</span><span style="flex:1"></span><span style="color:{SUB}">둘째 마디 · 첫 박</span></div>
<div style="margin-top:22px">{staff(4)}</div>
<div style="position:absolute;left:14px;right:14px;bottom:12px;display:flex;gap:6px;align-items:center">{"".join(f'<i style="flex:1;height:8px;border-radius:2px;background:{OR if k==0 else LINE}"></i>' for k in range(4))}<span style="margin-left:8px;color:{SUB}">메트로놈</span></div>''')
def pair(title,img,mock,diffs):
    lis=''.join(f'<li style="margin-bottom:6px">{d}</li>' for d in diffs)
    return f'''<article class="mb"><h4>{title}</h4><div style="display:flex;flex-wrap:wrap;gap:14px;align-items:flex-start"><figure style="margin:0;width:420px;max-width:100%"><img src="img/{img}" alt="지금 {title}" style="width:100%;height:196px;object-fit:cover;object-position:top;border-radius:22px;border:4px solid #1A1A1A;display:block;box-sizing:border-box"><figcaption class="mb-note" style="text-align:center">지금</figcaption></figure><figure style="margin:0;width:420px;max-width:100%">{mock}<figcaption class="mb-note" style="text-align:center;color:var(--mark);font-weight:700">바꾼 뒤</figcaption></figure></div><ul style="margin:10px 0 0;padding-left:18px;font-size:13.5px">{lis}</ul></article>'''
cut=''.join(f'<li><b>{a}</b> → {b}</li>' for a,b in (('오른쪽 위 그림 단추 일곱(이름 없음)','이름 붙은 셋: ▶ 듣기 · 악보 설정 한 칸 · 넣는 방법(건반 / 오선 / 말하기)'),('음 길이 줄 열두 칸','자주 쓰는 다섯 + 쉼표 + "점 · 셋잇단"'),('색 넷(파랑 · 초록 재생 · 빨강 멈춤 · 주황 음표)','먹색 + 주황 하나'),('템포 · 박자표 · 조표가 설정 안에 숨음','지금 값이 늘 보이는 한 칸(♩=80 · 4/4 · 사장조)')))
out=f'''<h4 class="p2">디자인 시안 · 흰 종이와 먹색 음표, 지금 울리는 음만 주황</h4>
<p class="lead" style="margin:4px 0 10px">레퍼런스는 <b>인쇄된 악보와 피아노 건반</b>입니다. 둘 다 흑백입니다. 이 앱이 하는 일은 헷갈리는 두 마디를 옮겨 적고 듣는 것 하나인데, 화면 위에 이름 없는 그림 단추 일곱 개와 열두 칸짜리 음 길이 줄이 있어 무엇부터 누를지 고르게 됩니다. 가짓수를 줄이고 단추에 이름을 붙였습니다. 기능은 지우지 않고 옮깁니다.</p>
<div class="mbs mbs2"><article class="mb"><h4>무드보드 · 키 컬러의 뜻</h4><div style="background:#fff;border:1.5px solid {INK};padding:12px 0">{staff(2)}</div>
<div class="mb-words"><span>인쇄 악보</span><span>흑백 건반</span><span>메트로놈</span><span>지금 이 음</span></div>
<p class="mb-story"><b>주황은 "지금 울리는 음"</b>입니다. 재생 중에 짚어 주는 음표, 메트로놈의 지금 박, 그리고 소리를 내는 "듣기" 단추. 그 밖의 모든 것은 악보처럼 흰 바탕에 먹색입니다. 지금의 파란 앱 색, 초록 재생 단추, 빨간 멈춤 단추, 하늘색 고른 칸은 없앱니다. 고른 것은 먹색 바탕에 흰 글자로 보입니다.</p>
<ul class="mb-chips"><li><i style="background:{OR}"></i><b>울림 주황</b><code>{OR}</code><span>지금 울리는 음 · 지금 박 · 듣기 (흰 글자 4.6:1)</span></li>
<li><i style="background:{INK}"></i><b>먹색</b><code>{INK}</code><span>오선 · 음표 · 글자 · 고른 칸 (18:1). 다크에서는 검은 바탕에 흰 음표</span></li>
<li><i style="background:{SUB}"></i><b>보조 글자</b><code>{SUB}</code><span>마디 · 박 안내 (6.4:1)</span></li></ul></article>
<article class="mb"><h4>무엇이 줄어드나</h4><ul style="margin:0;padding-left:18px;font-size:13.5px;line-height:1.75">{cut}</ul>
<p class="mb-note">아이콘은 그대로입니다.</p>
<p class="mb-note">걸리는 점: 참고 사진 · 복사 · 여러 성부 · 음자리표는 ⋯ 안으로 들어가 한 번 더 눌러야 합니다. 참고 사진을 자주 쓰는 분에게는 불편해집니다. 점음표와 셋잇단음표도 한 번 더 누릅니다. 파랑이 사라지면 스토어 그림과 요금제 화면도 같이 맞춰야 합니다. 화면 짜임이 바뀌는 것은 "미리 써 보기" 스위치 뒤에 두고, 색은 바로 바뀝니다.</p>
<button class="mb-pick" data-mood="go" data-name="흰 종이와 먹색 음표, 지금 울리는 음만 주황">이 안으로 할게요</button></article></div>
<h4 class="p2" style="font-size:15px">화면 · 지금과 바꾼 뒤</h4>
<div class="mbs" style="grid-template-columns:1fr">
{pair('적기','app19-before-piano-light.jpg',main(),['왼쪽 위에 <b>"▶ 듣기"</b> 하나가 이 앱의 주 단추입니다. 지금은 오른쪽 끝의 초록 동그라미입니다.','<b>넣는 방법 셋(건반 / 오선 / 말하기)</b>이 한 줄 고르기로 모입니다. 지금은 건반 단추, 마이크 단추, 오선 길게 누르기로 흩어져 있습니다.','템포 · 박자표 · 조표는 <b>지금 값이 적힌 한 칸</b>이고, 누르면 바꿉니다. 음 길이는 다섯 칸과 쉼표, "점 · 셋잇단"으로 줄입니다.'])}
{pair('듣기','app19-before-staff-light.jpg',play(),['재생 중에는 넣는 도구가 모두 사라지고 <b>악보와 메트로놈 박</b>만 남습니다.','지금 울리는 음표와 지금 박만 주황입니다. 오른쪽 위에 몇째 마디 몇째 박인지 글로도 적습니다.','멈춤은 빨간 동그라미 대신 듣기 단추가 있던 자리의 "■ 멈춤"입니다.'])}
</div><p id="mb-msg" class="ap-msg" role="status"></p>'''
open('mood_chogyeon.html','w').write(out); print(len(out))
