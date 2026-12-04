import colorsys, json, base64, html, os
D = os.path.dirname(os.path.abspath(__file__))
M = os.path.join(D, '..', 'mock')

def rgb(h):
    h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) / 255 for i in (0, 2, 4))
def hexs(c): return '#%02X%02X%02X' % tuple(round(max(0, min(1, x)) * 255) for x in c)
def lum(h):
    f = lambda c: c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = rgb(h); return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)
def cr(a, b):
    x, y = sorted([lum(a), lum(b)], reverse=True); return (x + 0.05) / (y + 0.05)

def setL(h, L):
    H, _, S = colorsys.rgb_to_hls(*rgb(h)); return hexs(colorsys.hls_to_rgb(H, L, S))

def darken_until(h, ok):
    H, L, S = colorsys.rgb_to_hls(*rgb(h))
    while L > 0.02 and not ok(hexs(colorsys.hls_to_rgb(H, L, S))): L -= 0.005
    return hexs(colorsys.hls_to_rgb(H, L, S))
def lighten_until(h, ok):
    H, L, S = colorsys.rgb_to_hls(*rgb(h))
    while L < 0.98 and not ok(hexs(colorsys.hls_to_rgb(H, L, S))): L += 0.005
    return hexs(colorsys.hls_to_rgb(H, L, S))

def role(seed, lbg, dbg, dseed=None, fill=True):
    """light / lightHC / dark / darkHC. light 값은 흰 글자를 얹을 수 있고 배경 위 글자로도 읽혀야 한다."""
    out = {}
    for key, t in (('light', 4.5), ('lightHC', 7.0)):
        out[key] = darken_until(seed, lambda c: cr(c, lbg) >= t and (not fill or cr(c, '#FFFFFF') >= t))
    ds = dseed or seed
    for key, t in (('dark', 4.5), ('darkHC', 7.0)):
        out[key] = lighten_until(ds, lambda c: cr(c, dbg) >= t)
    return out

def on_ink(seed, dark_fill, t):
    ink = setL(seed, 0.07)
    return ink if cr(ink, dark_fill) >= t else '#000000'

APPS = [
 # 앱, 씨앗 색, 다크 씨앗, 밝은 바탕, 어두운 바탕, 다크 전용, 바뀌는 것
 ('골드위크', 'B85E00', 'FFA32E', None, None, False, '주황 글자 27곳은 경고색, 노랑 Pro 배지 12곳은 앱 색, 초록 19곳은 완료색으로'),
 ('마이파이', '2E96E8', None, None, None, False, '앱 색이 시스템 주황이던 것을 아이콘 파랑으로. 주황 23곳 교체, 초록 버튼 위 흰 글자 7곳'),
 ('세끼', 'F77C40', None, None, None, False, '앱 색이 비어 기본 파랑이던 것을 아이콘 주황으로. 통계의 주황 글자 25곳 · 초록 23곳'),
 ('인생맛집', 'F07C1E', None, None, None, False, '점수 주황 글자 25곳, 순위 배지(주황 위 흰 글자) 16곳, 노랑 별 17곳'),
 ('장표스냅', '347AE7', None, None, None, False, '다크 값이 없던 앱 색에 세 가지 더함. 경고 주황 4곳'),
 ('욕망의 무지개', '007AFF', None, None, None, False, '경고 주황 23곳, 초록 21곳 (무지개 일정 색은 그대로)'),
 ('불타는내인생', 'AD4D13', None, 'F7F1E6', '000000', False, '다크 강조가 시스템 주황이던 것만 앱 색으로. 나머지는 이미 잘 되어 있음'),
 ('달빛', '6F6AD6', 'A8A4F2', 'F6F5FB', '121019', True, '옛 colorset 28개를 이 묶음으로 정리'),
 ('벅뚜벅뚜', 'A8241C', 'DB4D3D', 'F5F2E8', '171719', False, '발견 표시 주황 9곳, 앱 색(AccentColor) 한 가지뿐이던 것'),
 ('펀칭', 'E8504E', None, None, '141210', True, '코드에 박힌 색 111곳 중 강조 빨강부터'),
 ('이어생각', 'FF9533', None, None, None, False, '이어 쓰기 주황 글자 10곳, 구매 버튼(주황 위 흰 글자)'),
 ('팔랑북', 'F07C1E', None, None, None, False, '"다음 그림 그리기" · 구매 버튼(주황 위 흰 글자), 주황 글자 7곳'),
 ('질문노트', '5E5CE6', '7D7AFF', None, None, False, '미해결 표시 주황, 해결 초록'),
 ('밑줄', 'D9852E', 'F2A34A', None, None, False, '앱 색은 이미 네 가지. 경고 · 완료색만 더함'),
 ('일본길찾기', '345698', '8FAEEE', 'F4F1EA', '0E131E', False, '고대비 값을 더함. 내릴 역 주황 → 경고색'),
 ('오늘의 주접', 'F05878', None, None, '1C1C1E', True, '시스템 주황이던 앱 색을 아이콘 분홍으로. 주황 글자 11곳, 노랑 별 4곳'),
 ('말문', '3B4CCA', '7D94FF', None, None, False, '초록 글자 28곳, 주황 글자 20곳, 주황 버튼 11곳'),
 ('코칭일지', '1F4068', '89BDF1', None, None, False, '주황 경고 9곳'),
 ('아이일정', '3C7CF0', None, None, None, False, '앱 색이 없어 기본 파랑이던 것을 아이콘 파랑으로'),
 ('한국길찾기', 'CD2E3A', 'E5505B', None, None, False, '앱 색은 이미 네 가지. 주황 열차 표시 6곳 → 경고색'),
 ('StickyPresenter 리모컨', 'F2C83A', None, None, None, False, '앱 색이 없어 기본 파랑이던 것을 아이콘 노랑으로(밝은 화면에서는 짙은 호박색)'),
 ('보태줘', '14606E', None, None, None, False, '한 가지뿐이던 앱 색에 다크 · 고대비'),
 ('한땀', 'CC3D36', 'FF7366', 'FAF5ED', '1A1714', False, '선택 시안 9곳, 잠금 노랑 5곳, 주황 5곳'),
 ('달빛 오락실', 'F2C759', None, None, '0F1226', True, '코드에 박힌 금색 · 민트를 colorset으로'),
 ('음력날짜계산기', '4C6EF5', None, None, None, False, '사용자가 고르는 D-day 색은 아이콘 바탕에만, 숫자는 기본 글자색'),
 ('돈꼬마트', 'ED8987', None, None, None, False, '분홍은 밝은 화면에서 흰 글자가 안 읽혀 짙은 장미색으로. 영업 · 휴무 문구 초록 · 주황'),
 ('쑥쑥용돈', '269E66', None, None, None, False, '지갑 금액 초록 글자, 주황 라벨 4곳'),
 ('우리집 가정법원', 'C9A227', None, None, None, False, '재판 중 · 벌칙 주황 6곳, 신고 타일(주황 위 흰 글자)'),
 ('초견', '3373D9', None, None, None, False, '"확인할 음" 주황 칩, 재생 초록 버튼'),
 ('걱정주차장', 'FFCC38', None, None, '1A1C21', True, '아스팔트 · 노란 선 색을 colorset으로'),
 ('조주기능사실기', 'CD6C4D', None, None, None, False, '합격 점수 초록 글자 6곳'),
 ('링롱', '0076FD', None, None, None, False, '초록 상태 8곳, 주황 경고 5곳, 노랑 별'),
 ('낫마템포', '0A7EA4', '22D3EE', None, None, False, '앱 색은 거의 됨. 고대비 값과 박자 빨강의 다크 값'),
 ('하늘색', '4A90D9', '79B4EA', None, None, False, '고대비 두 가지를 더함'),
]

LBG, DBG = '#F2F2F7', '#1C1C1E'
WARN = role('E8590C', LBG, DBG, 'FF9F43', fill=False)
GOOD = role('2F9E44', LBG, DBG, '51CF66', fill=False)
QN = [('light', '라이트'), ('lightHC', '라이트 고대비'), ('dark', '다크'), ('darkHC', '다크 고대비')]

out, cards = {}, []
for name, seed, dseed, lbg, dbg, fdark, note in APPS:
    lb = '#' + (lbg or LBG.lstrip('#')); db = '#' + (dbg or DBG.lstrip('#'))
    b = role('#' + seed, lb, db, ('#' + dseed) if dseed else None)
    on = {'light': '#FFFFFF', 'lightHC': '#FFFFFF',
          'dark': on_ink('#' + seed, b['dark'], 4.5), 'darkHC': on_ink('#' + seed, b['darkHC'], 7)}
    w = {k: (darken_until(WARN[k], lambda c: cr(c, lb) >= (7 if 'HC' in k else 4.5)) if 'light' in k else lighten_until(WARN[k], lambda c: cr(c, db) >= (7 if 'HC' in k else 4.5))) for k, _ in QN}
    g = {k: (darken_until(GOOD[k], lambda c: cr(c, lb) >= (7 if 'HC' in k else 4.5)) if 'light' in k else lighten_until(GOOD[k], lambda c: cr(c, db) >= (7 if 'HC' in k else 4.5))) for k, _ in QN}
    out[name] = {'Brand': b, 'OnBrand': on, 'Warn': w, 'Good': g, 'bg': {'light': lb, 'dark': db}}
    qs = []
    for k, lab in QN:
        bg = lb if 'light' in k else db
        fg = '#111' if 'light' in k else '#F2F2F2'
        dim = ' style="opacity:.45"' if fdark and 'light' in k else ''
        qs.append(f'''<div class="q" style="background:{bg};color:{fg}"{dim}><span class="lab">{lab}</span>
<div class="b" style="background:{b[k]};color:{on[k]}">저장</div>
<div class="num" style="margin-top:3px">단추 {cr(b[k], on[k]):.1f} : 1</div>
<div class="t" style="color:{b[k]}">강조 글자 <span class="num">{cr(b[k], bg):.1f}</span></div>
<div class="t" style="color:{w[k]};margin-top:2px">주의 2건 <span class="num">{cr(w[k], bg):.1f}</span></div>
<div class="t" style="color:{g[k]};margin-top:2px">완료 <span class="num">{cr(g[k], bg):.1f}</span></div></div>''')
    tag = ' <span class="cap">다크 전용 앱</span>' if fdark else ''
    tp = os.path.join(M, 'thumbs', name + '.jpg')
    now = (f'<div class="mcol"><span class="cap">지금</span><img class="mini shotm" alt="{html.escape(name)} 지금 화면" src="data:image/jpeg;base64,'
           + base64.b64encode(open(tp, 'rb').read()).decode() + '"></div>') if os.path.exists(tp) else \
          '<div class="mcol"><span class="cap">지금</span><div class="mini noshot">스크린샷 없음</div></div>'
    def mini(k, lab):
        dark = 'dark' in k
        bg = db if dark else lb; card = '#2C2C2E' if dark and not dbg else ('#FFFFFF' if not dark else '#00000033')
        fg = '#F2F2F2' if dark else '#111'; sub = '#A1A1AA' if dark else '#6B6B72'
        return f'''<div class="mcol"><span class="cap">시안 · {lab}</span><div class="mini" style="background:{bg};color:{fg}">
<div class="mt">{html.escape(name)}</div>
<div class="mc" style="background:{card}"><div style="color:{sub};font-size:9px">오늘</div><div style="font-size:22px;font-weight:800;color:{b[k]};line-height:1.1">12</div>
<div style="height:4px;border-radius:2px;background:{sub}33;margin-top:4px"><div style="width:62%;height:4px;border-radius:2px;background:{b[k]}"></div></div></div>
<div class="mc" style="background:{card}"><div class="mr"><span>할 일 하나</span><b style="color:{g[k]}">완료</b></div><div class="mr"><span>할 일 둘</span><b style="color:{w[k]}">주의</b></div></div>
<div class="mb" style="background:{b[k]};color:{on[k]}">주요 단추</div></div></div>'''
    screens = f'<div class="minis">{now}{mini("light", "라이트")}{mini("dark", "다크")}</div>'
    cards.append(f'''<div class="pal" id="{html.escape(name)}"><h4>{html.escape(name)}{tag}</h4>
{screens}<div class="quads">{''.join(qs)}</div><p class="was">{html.escape(note)}</p></div>''')

json.dump(out, open(os.path.join(D, 'palettes.json'), 'w'), ensure_ascii=False, indent=1)
min_ok = all(cr(v['Brand'][k], v['OnBrand'][k]) >= (7 if 'HC' in k else 4.5) - 0.01 for v in out.values() for k, _ in QN)
print('all buttons pass:', min_ok)
for n, v in out.items():
    bad = [k for k, _ in QN if cr(v['Brand'][k], v['OnBrand'][k]) < (7 if 'HC' in k else 4.5) - .01]
    if bad: print('FAIL', n, bad, v['Brand'], v['OnBrand'])

sec = f'''<h2>A. 앱별 색 묶음</h2>
<p class="lead">앱마다 네 가지 색(앱 색, 그 위 글자, 주의, 완료)을 라이트 · 라이트 고대비 · 다크 · 다크 고대비 네 모양으로 만듭니다. 숫자는 대비(글자와 바탕)이고, 보통은 4.5 이상, 고대비는 7 이상이 되게 계산했습니다. 승인하면 앱마다 colorset을 만들고 시스템 주황 · 노랑 · 초록 글자를 이 색으로 바꿉니다. 앱 색의 느낌(색상)은 지금 앱 색이나 아이콘에서 가져왔고, 밝은 화면에서 진하게만 만들었습니다.</p>
<div class="palette">{''.join(cards)}</div>'''

t = open(os.path.join(M, 'template.html')).read()
t = t.replace('{{PALETTE}}', sec)
t = t.replace('</style>', '''.palette{grid-template-columns:repeat(auto-fill,minmax(340px,1fr))}
.minis{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-top:10px}
.mcol{display:flex;flex-direction:column;gap:4px;min-width:0}
.mcol .cap{font-size:10.5px}
.mini{width:100%;aspect-ratio:9/19.5;border-radius:14px;border:3px solid #1A1A1A;overflow:hidden;font-size:9.5px;line-height:1.3;display:flex;flex-direction:column;gap:5px;padding:16px 6px 8px;box-sizing:border-box;position:relative}
.shotm{padding:0;object-fit:cover;object-position:top;display:block;height:auto}
.noshot{display:grid;place-items:center;background:var(--bg);color:var(--soft)}
.mt{font-weight:800;font-size:11px;padding:0 3px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.mc{border-radius:8px;padding:6px}
.mr{display:flex;justify-content:space-between;padding:2px 0}
.mb{margin-top:auto;border-radius:9px;min-height:26px;display:grid;place-items:center;font-weight:700;font-size:10px}
</style>''', 1)
for k, f in (('GW', 'gw'), ('CL', 'cl')):
    t = t.replace('{{%s}}' % k, 'data:image/jpeg;base64,' + base64.b64encode(open(os.path.join(M, f + '.jpg'), 'rb').read()).decode())
open(os.path.join(M, '디자인 시안.html'), 'w').write(t)
gw = out['골드위크']['Brand']; print('골드위크', gw, '코칭', out['코칭일지']['Brand'], '아이일정', out['아이일정']['Brand'])
