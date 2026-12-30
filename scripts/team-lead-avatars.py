import math
def wrap(key, c1, c2, body, h1='#fff', h2='#fff', h3='#fff'):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
<defs>
<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{c1}"/><stop offset="1" stop-color="{c2}"/></linearGradient>
<clipPath id="clip"><circle cx="256" cy="256" r="256"/></clipPath>
<radialGradient id="hd" cx="0.36" cy="0.28" r="0.85"><stop offset="0" stop-color="{h1}"/><stop offset="0.55" stop-color="{h2}"/><stop offset="1" stop-color="{h3}"/></radialGradient>
<linearGradient id="ct" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.16"/><stop offset="1" stop-color="#000" stop-opacity="0.22"/></linearGradient>
</defs>
<g clip-path="url(#clip)">
<rect width="512" height="512" fill="url(#bg)"/>
<circle cx="120" cy="90" r="150" fill="#fff" opacity="0.10"/>
<ellipse cx="256" cy="520" rx="210" ry="90" fill="#000" opacity="0.12"/>
{body}
</g>
</svg>'''
def eye(x, y, r=24, iris=None, brow="#3A2A2A"):
    ic = iris or "#7A4A22"
    sx = 1 if x > 256 else -1
    return (f'<ellipse cx="{x}" cy="{y}" rx="{r*1.3:.0f}" ry="{r*1.5:.0f}" fill="#fff"/>'
            f'<circle cx="{x-sx*3}" cy="{y+4}" r="{r*0.95:.0f}" fill="{ic}"/><circle cx="{x-sx*3}" cy="{y+4}" r="{r*0.5:.0f}" fill="#1E1620"/>'
            f'<circle cx="{x-sx*3-r*0.35:.0f}" cy="{y-r*0.3:.0f}" r="{r*0.3:.0f}" fill="#fff"/><circle cx="{x-sx*3+r*0.4:.0f}" cy="{y+r*0.55:.0f}" r="{r*0.13:.0f}" fill="#fff" opacity="0.85"/>'
            f'<path d="M{x-r*1.35:.0f} {y-r*0.55:.0f} Q{x} {y-r*2.0:.0f} {x+r*1.35:.0f} {y-r*0.55:.0f}" fill="none" stroke="#1E1620" stroke-width="7" stroke-linecap="round"/>'
            f'<path d="M{x-sx*r*1.2:.0f} {y-r*2.55:.0f} Q{x} {y-r*3.1:.0f} {x+sx*r*1.3:.0f} {y-r*2.2:.0f}" fill="none" stroke="{brow}" stroke-width="9" stroke-linecap="round"/>')
def blush(y=318, dx=108, c="#FF8FA3"):
    return f'<ellipse cx="{256-dx}" cy="{y}" rx="26" ry="16" fill="{c}" opacity="0.55"/><ellipse cx="{256+dx}" cy="{y}" rx="26" ry="16" fill="{c}" opacity="0.55"/>'
def smile(y=338, w=26, c="#2B2230"):
    return f'<path d="M{256-w} {y} Q256 {y+w*0.9} {256+w} {y}" fill="none" stroke="{c}" stroke-width="7" stroke-linecap="round"/>'
A = {}
# 🦉 지혜 — 경영기획실
A['planning'] = ("#6C63D9", "#2E2A7A", f'''
<path d="M150 150 L196 232 L128 228 Z" fill="#6B4A32"/><path d="M362 150 L316 232 L384 228 Z" fill="#6B4A32"/>
<ellipse cx="256" cy="300" rx="158" ry="150" fill="#8A6244"/>
<ellipse cx="256" cy="400" rx="96" ry="70" fill="#E9D3AE"/>
<path d="M214 372 q14 14 28 0 M270 372 q14 14 28 0 M242 404 q14 14 28 0" fill="none" stroke="#C9A877" stroke-width="6" stroke-linecap="round"/>
<circle cx="196" cy="268" r="70" fill="#F6E7C9"/><circle cx="316" cy="268" r="70" fill="#F6E7C9"/>
{eye(196, 268, 26, "#F5B731")}{eye(316, 268, 26, "#F5B731")}
<path d="M256 300 L236 322 Q256 356 276 322 Z" fill="#F08A24"/>
<circle cx="196" cy="268" r="62" fill="none" stroke="#2B2230" stroke-width="8"/><circle cx="316" cy="268" r="62" fill="none" stroke="#2B2230" stroke-width="8"/>
<path d="M250 262 q6 -8 12 0" fill="none" stroke="#2B2230" stroke-width="8" stroke-linecap="round"/>
''')
# 🐶 다정 — CX팀 (헤드셋)
A['cx'] = ("#FFB65C", "#E8662A", f'''
<path d="M120 216 Q84 330 132 392 Q176 372 176 250 Z" fill="#9A5B33"/><path d="M392 216 Q428 330 380 392 Q336 372 336 250 Z" fill="#9A5B33"/>
<ellipse cx="256" cy="296" rx="140" ry="138" fill="#F8DDB4"/>
<path d="M256 162 Q318 172 336 250 Q300 300 256 300 Z" fill="#C98A4E" opacity="0.9"/>
<ellipse cx="256" cy="352" rx="78" ry="62" fill="#FFF6E8"/>
{eye(204, 276, 22)}{eye(308, 276, 22)}
<ellipse cx="256" cy="326" rx="24" ry="17" fill="#2B2230"/><ellipse cx="249" cy="320" rx="8" ry="4" fill="#fff" opacity="0.6"/>
<path d="M256 343 L256 362 M228 362 Q242 378 256 362 Q270 378 284 362" fill="none" stroke="#2B2230" stroke-width="7" stroke-linecap="round"/>
<path d="M240 372 Q256 412 272 372 Z" fill="#FF7B93"/>
{blush(338, 112)}
<path d="M112 262 Q112 124 256 124 Q400 124 400 262" fill="none" stroke="#2B2230" stroke-width="16" stroke-linecap="round"/>
<rect x="88" y="244" width="44" height="74" rx="20" fill="#2B2230"/><rect x="380" y="244" width="44" height="74" rx="20" fill="#2B2230"/>
<path d="M110 318 Q112 398 196 404" fill="none" stroke="#2B2230" stroke-width="10" stroke-linecap="round"/><rect x="190" y="392" width="40" height="24" rx="12" fill="#2B2230"/>
''')
# 🦔 꼼꼼 — QA팀 (가시 + 체크)
spk = ' '.join(f'{256+ (190 if i%2==0 else 150)*math.cos(math.radians(a)):.0f},{300+(190 if i%2==0 else 150)*math.sin(math.radians(a)):.0f}' for i,a in enumerate(range(150, 392, 11)))
A['qa'] = ("#C9A27A", "#6E4A2E", f'''
<polygon points="{spk} 400,400 112,400" fill="#5A3B25"/>
<ellipse cx="256" cy="320" rx="150" ry="126" fill="#6E4A2E"/>
<ellipse cx="256" cy="336" rx="118" ry="104" fill="#F6E2C4"/>
<circle cx="150" cy="238" r="26" fill="#6E4A2E"/><circle cx="362" cy="238" r="26" fill="#6E4A2E"/><circle cx="150" cy="238" r="13" fill="#E9B79A"/><circle cx="362" cy="238" r="13" fill="#E9B79A"/>
{eye(212, 312, 20)}{eye(300, 312, 20)}
<ellipse cx="256" cy="356" rx="20" ry="15" fill="#2B2230"/>
{smile(378, 20)}{blush(352, 92)}
''')
# 🐙 셈이 — 데이터분석팀
A['data'] = ("#C98BF0", "#6B2FB3", f'''
<g fill="#D77BE0">
<rect x="96" y="330" width="60" height="120" rx="30"/><rect x="161" y="350" width="60" height="124" rx="30"/><rect x="226" y="356" width="60" height="126" rx="30"/><rect x="291" y="350" width="60" height="124" rx="30"/><rect x="356" y="330" width="60" height="120" rx="30"/>
</g>
<path d="M96 300 Q96 120 256 120 Q416 120 416 300 L416 370 L96 370 Z" fill="#E08BE8"/>
<ellipse cx="190" cy="190" rx="54" ry="28" fill="#fff" opacity="0.22" transform="rotate(-24 190 190)"/>
<g fill="#F7C6F2"><circle cx="126" cy="430" r="8"/><circle cx="191" cy="452" r="8"/><circle cx="256" cy="460" r="8"/><circle cx="321" cy="452" r="8"/><circle cx="386" cy="430" r="8"/></g>
{eye(204, 286, 26)}{eye(308, 286, 26)}
{smile(326, 22)}{blush(322, 112, "#FF7FB0")}
''')
# 🐰 쑥쑥 — 그로스팀
A['growth'] = ("#7ADB8E", "#1F9D57", f'''
<ellipse cx="196" cy="130" rx="44" ry="118" fill="#FFFFFF" transform="rotate(-10 196 130)"/><ellipse cx="316" cy="130" rx="44" ry="118" fill="#FFFFFF" transform="rotate(10 316 130)"/>
<ellipse cx="196" cy="138" rx="20" ry="86" fill="#FFB3C4" transform="rotate(-10 196 138)"/><ellipse cx="316" cy="138" rx="20" ry="86" fill="#FFB3C4" transform="rotate(10 316 138)"/>
<ellipse cx="256" cy="316" rx="146" ry="130" fill="#FFFFFF"/>
<ellipse cx="256" cy="366" rx="70" ry="52" fill="#F3F1F6"/>
{eye(200, 300, 23)}{eye(312, 300, 23)}
<path d="M240 338 Q256 326 272 338 Q256 360 240 338 Z" fill="#FF7B93"/>
<path d="M256 356 L256 372 M232 372 Q244 386 256 372 Q268 386 280 372" fill="none" stroke="#2B2230" stroke-width="7" stroke-linecap="round"/>
<rect x="244" y="380" width="24" height="24" rx="5" fill="#fff" stroke="#D9D5E0" stroke-width="4"/>
{blush(346, 108)}
''')
# 🦜 소문 — 마케팅팀
A['marketing'] = ("#FF8FB8", "#D43A7A", f'''
<path d="M226 150 Q210 80 250 70 Q250 110 262 140 Z" fill="#FF5A4F"/><path d="M262 144 Q270 74 314 82 Q298 116 296 152 Z" fill="#FFB02E"/><path d="M196 166 Q166 110 196 92 Q208 130 232 152 Z" fill="#3A8BFF"/>
<ellipse cx="256" cy="300" rx="146" ry="150" fill="#35C46A"/>
<path d="M110 300 Q110 430 256 450 Q402 430 402 300 Q330 380 256 380 Q182 380 110 300 Z" fill="#23A455"/>
<circle cx="196" cy="264" r="48" fill="#fff"/><circle cx="316" cy="264" r="48" fill="#fff"/>
{eye(200, 266, 22)}{eye(312, 266, 22)}
<path d="M206 312 Q256 268 306 312 Q300 384 256 420 Q212 384 206 312 Z" fill="#FFC42E"/>
<path d="M214 338 Q256 366 298 338 Q292 384 256 420 Q220 384 214 338 Z" fill="#F08A24"/>
<circle cx="238" cy="316" r="6" fill="#B56A12"/><circle cx="274" cy="316" r="6" fill="#B56A12"/>
{blush(330, 116, "#FFE04A")}
''')
# 🦊 눈치 — 시장조사팀
A['research'] = ("#FF9A6B", "#C73A2A", f'''
<path d="M112 250 L128 96 L232 196 Z" fill="#F2762E"/><path d="M400 250 L384 96 L280 196 Z" fill="#F2762E"/>
<path d="M140 208 L142 132 L196 186 Z" fill="#3A2A2A"/><path d="M372 208 L370 132 L316 186 Z" fill="#3A2A2A"/>
<path d="M256 160 Q420 170 420 296 Q380 440 256 452 Q132 440 92 296 Q92 170 256 160 Z" fill="#F2762E"/>
<path d="M92 296 Q150 300 200 350 Q230 388 256 452 Q132 440 92 296 Z" fill="#FFF6EC"/><path d="M420 296 Q362 300 312 350 Q282 388 256 452 Q380 440 420 296 Z" fill="#FFF6EC"/>
{eye(196, 286, 22)}{eye(316, 286, 22)}
<path d="M176 250 q20 -14 40 0 M296 250 q20 -14 40 0" fill="none" stroke="#3A2A2A" stroke-width="8" stroke-linecap="round"/>
<ellipse cx="256" cy="398" rx="24" ry="18" fill="#2B2230"/><ellipse cx="249" cy="392" rx="8" ry="4" fill="#fff" opacity="0.6"/>
{blush(340, 118)}
''')
# 🐿️ 알뜰 — 재무 · 세일즈팀
A['finance'] = ("#FFD95C", "#E39A12", f'''
<path d="M150 190 L140 104 L204 160 Z" fill="#B5652B"/><path d="M362 190 L372 104 L308 160 Z" fill="#B5652B"/>
<path d="M156 172 L152 128 L186 158 Z" fill="#F2B98A"/><path d="M356 172 L360 128 L326 158 Z" fill="#F2B98A"/>
<ellipse cx="256" cy="300" rx="150" ry="140" fill="#C97834"/>
<ellipse cx="180" cy="352" rx="74" ry="62" fill="#FBE6C8"/><ellipse cx="332" cy="352" rx="74" ry="62" fill="#FBE6C8"/>
<ellipse cx="256" cy="330" rx="56" ry="44" fill="#FBE6C8"/>
<path d="M256 170 L256 250" stroke="#8E4A1C" stroke-width="16" stroke-linecap="round" opacity="0.6"/>
{eye(202, 276, 23)}{eye(310, 276, 23)}
<ellipse cx="256" cy="326" rx="18" ry="13" fill="#2B2230"/>
<path d="M256 339 L256 352 M236 352 Q246 364 256 352 Q266 364 276 352" fill="none" stroke="#2B2230" stroke-width="7" stroke-linecap="round"/>
<rect x="242" y="360" width="28" height="30" rx="6" fill="#fff" stroke="#E2D2BC" stroke-width="4"/><path d="M256 360 L256 390" stroke="#E2D2BC" stroke-width="4"/>
{blush(352, 120)}
''')
# 🐝 부지런 — 릴리즈 · 운영팀
A['operations'] = ("#5FD6CC", "#117E86", f'''
<ellipse cx="128" cy="270" rx="80" ry="54" fill="#E6FAFF" opacity="0.9" transform="rotate(-28 128 270)"/><ellipse cx="384" cy="270" rx="80" ry="54" fill="#E6FAFF" opacity="0.9" transform="rotate(28 384 270)"/>
<path d="M206 170 Q186 110 160 96" fill="none" stroke="#2B2230" stroke-width="10" stroke-linecap="round"/><path d="M306 170 Q326 110 352 96" fill="none" stroke="#2B2230" stroke-width="10" stroke-linecap="round"/>
<circle cx="158" cy="94" r="16" fill="#2B2230"/><circle cx="354" cy="94" r="16" fill="#2B2230"/>
<clipPath id="b"><ellipse cx="256" cy="312" rx="140" ry="142"/></clipPath>
<ellipse cx="256" cy="312" rx="140" ry="142" fill="#FFD23F"/>
<g clip-path="url(#b)"><rect x="100" y="392" width="312" height="30" fill="#2B2230"/><rect x="100" y="436" width="312" height="30" fill="#2B2230"/><path d="M116 250 Q256 120 396 250 L396 150 L116 150 Z" fill="#2B2230"/></g>
{eye(204, 300, 25)}{eye(308, 300, 25)}
{smile(342, 26)}{blush(338, 106)}
''')
# 🦚 고운 — 디자인팀
fan = ''
for i, a in enumerate(range(-66, 67, 22)):
    r = math.radians(a - 90)
    x, y = 256 + 200*math.cos(r), 330 + 200*math.sin(r)
    fan += f'<path d="M256 330 L{x:.0f} {y:.0f}" stroke="#16A46B" stroke-width="54" stroke-linecap="round"/>'
for i, a in enumerate(range(-66, 67, 22)):
    r = math.radians(a - 90)
    x, y = 256 + 196*math.cos(r), 330 + 196*math.sin(r)
    fan += f'<circle cx="{x:.0f}" cy="{y:.0f}" r="22" fill="#FFD23F"/><circle cx="{x:.0f}" cy="{y:.0f}" r="14" fill="#2C6FE0"/><circle cx="{x:.0f}" cy="{y:.0f}" r="6" fill="#16233F"/>'
A['design'] = ("#6FD3F2", "#1B6FB8", f'''
{fan}
<path d="M256 196 L256 150 M234 204 L220 160 M278 204 L292 160" stroke="#1E56B8" stroke-width="7" stroke-linecap="round"/><circle cx="256" cy="146" r="11" fill="#FFD23F"/><circle cx="219" cy="156" r="11" fill="#FF6FA5"/><circle cx="293" cy="156" r="11" fill="#7BE0A6"/>
<ellipse cx="256" cy="340" rx="112" ry="124" fill="#2C6FE0"/>
<ellipse cx="256" cy="420" rx="70" ry="50" fill="#1E56B8"/>
<circle cx="212" cy="312" r="40" fill="#fff"/><circle cx="300" cy="312" r="40" fill="#fff"/>
{eye(216, 314, 20)}{eye(296, 314, 20)}
<path d="M236 350 L276 350 L256 386 Z" fill="#FFB02E"/>
{blush(366, 84, "#FF9FC2")}
''')

def suit(coat, shirt="#FFFFFF", tie=None, lapel=None):
    lp = lapel or coat
    t = f'<path d="M256 396 L240 416 L256 486 L272 416 Z" fill="{tie}"/>' if tie else ''
    return (f'<path d="M60 540 Q60 408 190 388 L322 388 Q452 408 452 540 Z" fill="{coat}"/>'
            f'<path d="M206 378 L256 452 L306 378 Z" fill="{shirt}"/>{t}'
            f'<path d="M190 380 L256 470 L214 500 L150 396 Z" fill="{lp}" opacity="0.92"/><path d="M322 380 L256 470 L298 500 L362 396 Z" fill="{lp}" opacity="0.92"/>'
            f'<path d="M60 540 Q60 408 190 388" fill="none" stroke="#000" stroke-opacity="0.12" stroke-width="10"/>')
def hoodie(c, dark):
    return (f'<path d="M60 540 Q60 408 190 388 L322 388 Q452 408 452 540 Z" fill="{c}"/>'
            f'<path d="M176 384 Q256 452 336 384 Q322 430 256 440 Q190 430 176 384 Z" fill="{dark}"/>'
            f'<path d="M232 440 L226 500 M280 440 L286 500" stroke="#fff" stroke-width="7" stroke-linecap="round"/>')
OUT = {
 "planning": suit("#27285C", tie="#E9B43A", lapel="#34377A") + '<rect x="330" y="436" width="46" height="8" rx="4" fill="#E9B43A"/>',
 "cx": hoodie("#FF8A3D", "#E06A1E") + '<circle cx="356" cy="446" r="22" fill="#fff"/><path d="M345 446 q11 12 22 0" fill="none" stroke="#FF6F91" stroke-width="5" stroke-linecap="round"/><circle cx="349" cy="440" r="3" fill="#2B2230"/><circle cx="363" cy="440" r="3" fill="#2B2230"/>',
 "qa": suit("#F4F6FA", shirt="#BFD8F2", lapel="#E3E8F0") + '<rect x="318" y="420" width="58" height="76" rx="8" fill="#8A5A36"/><rect x="326" y="432" width="42" height="56" rx="4" fill="#fff"/><path d="M334 458 L344 470 L360 446" fill="none" stroke="#2FBF71" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>',
 "data": hoodie("#6B3FC0", "#55309E") + '<g fill="#fff"><rect x="330" y="456" width="12" height="26" rx="3"/><rect x="348" y="442" width="12" height="40" rx="3"/><rect x="366" y="428" width="12" height="54" rx="3"/></g>',
 "growth": hoodie("#1F9D57", "#167A43") + '<path d="M326 480 L352 452 L368 466 L396 430" fill="none" stroke="#fff" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/><path d="M376 428 L398 428 L398 450" fill="none" stroke="#fff" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>',
 "marketing": suit("#FFE35C", shirt="#FFFFFF", tie="#FF4F8B", lapel="#FFD21F") + '<path d="M392 470 L442 436 L442 504 Z" fill="#fff"/><rect x="372" y="456" width="24" height="28" rx="6" fill="#FF4F8B"/>',
 "research": suit("#D9B98A", shirt="#FFF6EC", tie="#7A3B22", lapel="#C8A572") + '<circle cx="388" cy="446" r="30" fill="#BFE6FF" opacity="0.9" stroke="#fff" stroke-width="9"/><path d="M410 470 L436 498" stroke="#fff" stroke-width="13" stroke-linecap="round"/>',
 "finance": suit("#3E6B4A", shirt="#FFFFFF", lapel="#33593D") + '<path d="M226 404 L256 420 L226 438 Z M286 404 L256 420 L286 438 Z" fill="#C0392B"/><circle cx="256" cy="420" r="8" fill="#96281B"/><circle cx="372" cy="456" r="28" fill="#FFE27A" stroke="#fff" stroke-width="6"/><path d="M356 444 L364 470 L372 450 L380 470 L388 444 M352 454 L392 454 M352 462 L392 462" fill="none" stroke="#B9860B" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>',
 "operations": suit("#0F6E78", shirt="#FFD23F", lapel="#0B5760") + '<path d="M330 480 L392 428 L378 474 L410 486 Z" fill="#fff"/><path d="M392 428 L372 476 L378 474 Z" fill="#CDEFF2"/>',
 "design": hoodie("#1B1E2B", "#2B3042") + '<circle cx="360" cy="452" r="12" fill="#FF6FA5"/><circle cx="384" cy="440" r="12" fill="#FFD23F"/><circle cx="392" cy="466" r="12" fill="#7BE0A6"/>',
}
PROP = {"planning": '<rect x="330" y="436"', "cx": '<circle cx="356" cy="446" r="22"', "qa": '<rect x="318" y="420"', "data": '<g fill="#fff"><rect x="330" y="456"', "growth": '<path d="M326 480', "marketing": '<path d="M392 470', "research": '<circle cx="388" cy="446" r="30"', "finance": '<circle cx="372" cy="456" r="28"', "operations": '<path d="M330 480', "design": '<circle cx="360" cy="452" r="12"'}
# 귀 · 몸이 긴 얼굴은 조금 더 내려 앉힌다
DY = {"growth": 26, "design": 22, "operations": 10, "marketing": 8, "data": -14, "research": -8}
HEAD = {"planning": "#8A6244", "cx": "#F8DDB4", "qa": "#F6E2C4", "data": "#E08BE8", "growth": "#FFFFFF", "marketing": "#35C46A", "research": "#F2762E", "finance": "#C97834", "operations": "#FFD23F", "design": "#2C6FE0"}
def mix(c, t, k):
    a = [int(c[i:i+2], 16) for i in (1, 3, 5)]; b = [int(t[i:i+2], 16) for i in (1, 3, 5)]
    return '#' + ''.join(f'{round(x + (y - x) * k):02X}' for x, y in zip(a, b))
for k, (c1, c2, body) in A.items():
    base = HEAD[k]
    body = body.replace(f'fill="{base}"', 'fill="url(#hd)"')
    head = f'<g transform="translate(256 {252 + DY.get(k, 0)}) scale(0.8) translate(-256 -300)">{body}</g>'
    neck = '<ellipse cx="256" cy="398" rx="96" ry="20" fill="#000" opacity="0.18"/>'
    # 옷에도 위는 밝게 아래는 어둡게, 소품은 손이 들고 있게
    shade = '<path d="M60 540 Q60 408 190 388 L322 388 Q452 408 452 540 Z" fill="url(#ct)"/>'
    o = OUT[k]; cut = o.index('</path>') if False else None
    hand = f'<ellipse cx="372" cy="500" rx="40" ry="30" fill="{mix(base, "#000000", 0.08)}"/><ellipse cx="372" cy="492" rx="40" ry="30" fill="{base}"/><path d="M352 486 v16 M372 482 v18 M392 486 v16" stroke="{mix(base, "#000000", 0.22)}" stroke-width="4" stroke-linecap="round"/>'
    j = o.index(PROP[k]); outfit, prop = o[:j], o[j:]
    svg = wrap(k, c1, c2, outfit + shade + neck + head + f'<g transform="translate(-34 -46)">{hand}{prop}</g>', mix(base, "#FFFFFF", 0.35), base, mix(base, "#000000", 0.2))
    open(f'svg/lead-{k}.svg', 'w').write(svg)
