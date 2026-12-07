# -*- coding: utf-8 -*-
"""앱별 진짜 화면 시안 페이지. shots/<앱>/ 의 png + notes.json 을 읽어 site/ 에 페이지와 그림을 만든다."""
import json, os, subprocess, html, base64, glob, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from diffbox import boxes as _boxes
_BC_P = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'boxcache.json')
_BC = json.load(open(_BC_P)) if os.path.exists(_BC_P) else {}
def boxes(a, b):
    k = f'{a}|{b}|{os.path.getmtime(a)}|{os.path.getmtime(b)}'
    if k not in _BC: _BC[k] = [list(map(float, x)) for x in _boxes(a, b)]
    return _BC[k]
SCR = '/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad'
SHOTS, SITE, M = f'{SCR}/shots', f'{SCR}/site', f'{SCR}/mock'
os.makedirs(f'{SITE}/img', exist_ok=True)
order = [l.strip() for l in open(f'{SCR}/palette/queue.txt') if l.strip()]
done = [a for a in order if os.path.exists(f'{SHOTS}/{a}/notes.json')]
SLUG = {a: 'app%02d' % i for i, a in enumerate(order)}
VAR = [('light', '라이트'), ('lightHC', '라이트 고대비'), ('dark', '다크'), ('darkHC', '다크 고대비')]
new_files = []

def img(app, fname):
    src = f'{SHOTS}/{app}/{fname}'
    if not os.path.exists(src): return None
    rel = f'img/{SLUG[app]}-{fname[:-4]}.jpg'
    dst = f'{SITE}/{rel}'
    if not os.path.exists(dst) or os.path.getmtime(dst) < os.path.getmtime(src):
        subprocess.run(['sips', '-s', 'format', 'jpeg', '-s', 'formatOptions', '68', '--resampleWidth', '420', src, '--out', dst], capture_output=True)
        new_files.append(rel)
    return rel

def fig(app, fname, cap):
    r = img(app, fname)
    if not r: return ''
    return f'<figure><button class="zoom" data-src="{r}" aria-label="{html.escape(app)} {cap} 크게 보기"><img loading="lazy" src="{r}" alt="{html.escape(app)} {cap}"></button><figcaption>{cap}</figcaption></figure>'

secs, nav = [], []
for app in done:
    n = json.load(open(f'{SHOTS}/{app}/notes.json'))
    sid = SLUG[app]
    nav.append(f'<a href="#{sid}">{html.escape(app)}</a>')
    rows = []
    for p in n.get('palette', []):
        sw = ''.join(f'<td><span class="sw" style="background:{p.get(k, "#000")}"></span><code>{p.get(k, "")}</code><span class="ratio">{(p.get("contrast") or {}).get(k, "")}</span></td>' for k, _ in VAR)
        rows.append(f'<tr><th scope="row">{html.escape(p.get("role", ""))}<small>{html.escape(p.get("use", ""))}</small></th>{sw}</tr>')
    table = f'<div class="tw"><table><thead><tr><th>색</th>{"".join(f"<th>{l}</th>" for _, l in VAR)}</tr></thead><tbody>{"".join(rows)}</tbody></table></div>'
    screens = []
    for s in n.get('screens', []):
        s = s.split()[0]
        rows2 = []
        for mode, ml in (('light', '라이트'), ('dark', '다크')):
            bs, as_, ahs = (f'{SHOTS}/{app}/{x}' for x in (f'before-{s}-{mode}.png', f'after-{s}-{mode}.png', f'after-{s}-{mode}HC.png'))
            b = img(app, f'before-{s}-{mode}.png')
            a = img(app, f'after-{s}-{mode}.png')
            ahc = img(app, f'after-{s}-{mode}HC.png')
            if not (b and a): continue
            def marks(other, cls):
                if not other or not os.path.exists(other): return '', 0
                bx = boxes(bs, other)
                return ''.join(f'<i class="mk {cls}" style="left:{x:.1f}%;top:{y:.1f}%;width:{w:.1f}%;height:{h:.1f}%"></i>' for x, y, w, h in bx), len(bx)
            mn, cn = marks(as_, 'n'); mh, ch_ = marks(ahs if ahc else None, 'hc')
            def one(r, cls, alt):
                return f'<button class="zoom {cls}" data-src="{r}" aria-label="{html.escape(alt)} 크게 보기"><img loading="lazy" src="{r}" alt="{html.escape(alt)}"></button>'
            asis = one(b, '', f'{app} {s} 지금 {ml}')
            tobe = one(a, 'n', f'{app} {s} 시안 {ml}') + (one(ahc, 'hc', f'{app} {s} 시안 {ml} 고대비') if ahc else '')
            cnt = f'<span class="cnt n">달라진 곳 {cn}</span>' + (f'<span class="cnt hc">달라진 곳 {ch_}</span>' if ahc else '')
            rows2.append(f'<div class="duo"><div class="duo-h"><span>AS IS</span><b>{ml}</b>{cnt}<span class="tb">TO BE<span class="hcl"> 고대비</span></span></div><div class="duo-i"><div class="cell">{asis}{mn}{mh}</div><div class="cell tobe">{tobe}{mn}{mh}</div></div></div>')
        if not rows2: continue
        screens.append(f'<div class="screen"><h4>{html.escape(s)}</h4><div class="pairs">{"".join(rows2)}</div></div>')
    ch = ''.join(f'<li>{html.escape(c)}</li>' for c in n.get('changes', []))
    co = ''.join(f'<li>{html.escape(c)}</li>' for c in n.get('concerns', []))
    secs.append(f'''<section class="app" id="{sid}"><h3><span class="id">{html.escape(app)}</span></h3>
{''.join(screens)}
<details open><summary>색 묶음 (대비는 실제 바탕 기준)</summary>{table}</details>
<div class="cols"><div><h5>무엇이 바뀌나 (AS IS → TO BE)</h5><ul>{ch}</ul></div><div><h5>정해 주실 것 · 주의</h5><ul>{co}</ul></div></div></section>''')

pending = [a for a in order if a not in done]
sec = f'''<h2>앱별 시안 ({len(done)}/{len(order)})</h2>
<p class="lead">앱마다 진짜 화면에 새 색을 입혀 찍었습니다. 화면마다 왼쪽이 지금(AS IS), 바로 붙은 오른쪽이 시안(TO BE)이고, 분홍 상자가 색이 달라진 곳입니다. 그림을 누르면 크게 보입니다. 아직 코드에 넣지 않았고, 승인한 앱만 넣습니다.</p>
<nav class="toc">{''.join(nav)}</nav>
{''.join(secs)}
<p class="lead">만드는 중: {html.escape(', '.join(pending)) or '없음'}</p>'''

t = open(f'{M}/template.html').read()
t = t.replace('<title>앱 디자인 시안</title>', '<title>앱 디자인 시안</title>')
t = t.replace('예: <b>A 전부 승인</b>, <b>B1 승인, B2는 버튼을 위로</b>', '위 단추로 앱마다 승인·고쳐줘·보류를 누르면 저장됩니다. 색(제안 1)과 화면 다시 짜기(제안 2)가 함께 있는 앱은 한 번에 정합니다. 예: <b>골드위크 승인</b>, <b>마이파이는 주황안으로</b>, <b>B1 승인</b>')
t = t.replace('{{PALETTE}}', sec)
for k, f in (('GW', 'gw'), ('CL', 'cl')):
    t = t.replace('{{%s}}' % k, 'data:image/jpeg;base64,' + base64.b64encode(open(f'{M}/{f}.jpg', 'rb').read()).decode())
css = '''.toc{display:flex;flex-wrap:wrap;gap:6px 12px;margin:12px 0 4px}.toc a{color:var(--mark)}
.app{background:var(--paper);border:1px solid var(--line);border-radius:16px;padding:20px;margin-top:22px}
.screen h4{margin:14px 0 6px;font-size:13px;color:var(--soft);letter-spacing:.04em}
.pairs{display:flex;gap:18px 22px;flex-wrap:wrap}
.duo{width:min(440px,100%)}
.duo-h{display:grid;grid-template-columns:1fr auto 1fr;align-items:end;gap:6px;font-size:12px;font-weight:700;letter-spacing:.04em;color:var(--soft);margin-bottom:4px}
.duo-h b{text-align:center;color:var(--ink,inherit);font-weight:600}.duo-h .tb{text-align:right;color:var(--mark)}
.duo-h .cnt{grid-column:1/-1;grid-row:2;text-align:center;font-weight:600;color:#D1176C}
.duo-i{display:grid;grid-template-columns:1fr 1fr;gap:3px;background:var(--line);border-radius:14px;overflow:hidden;border:1px solid var(--line)}
.cell{position:relative;min-width:0;overflow:hidden}.cell .zoom{width:100%}.cell img{width:100%;display:block;border:0!important;border-radius:0!important}
.cell.tobe::after{content:"";position:absolute;inset:0;box-shadow:inset 0 0 0 2px var(--mark);pointer-events:none}
.mk{position:absolute;border:2px solid #FF2D95;border-radius:5px;box-shadow:0 0 0 1px rgba(0,0,0,.55),inset 0 0 0 1px rgba(255,255,255,.6);pointer-events:none;margin:-2px}
body.nomk .mk{display:none}
.mk.hc,.cnt.hc{display:none}body.hc .mk.hc,body.hc .cnt.hc{display:block}body.hc .mk.n,body.hc .cnt.n{display:none}
.zoom.hc,.hcl{display:none}body.hc .zoom.hc{display:block}body.hc .zoom.n{display:none}body.hc .hcl{display:inline}
.none{font-size:12px;color:var(--soft);padding:20px 0}
.shots{display:flex;gap:18px;flex-wrap:wrap}
.grp{display:flex;gap:8px;flex-wrap:wrap;padding:8px;border-radius:12px}
.grp.before{background:color-mix(in srgb,var(--soft) 10%,transparent)}
.grp.after{background:color-mix(in srgb,var(--mark) 10%,transparent)}
figure{margin:0;display:flex;flex-direction:column;gap:4px;width:132px}
figure img{width:100%;border-radius:12px;display:block;border:1px solid var(--line)}
figcaption{font-size:11px;color:var(--soft)}
.zoom{all:unset;cursor:zoom-in;display:block;border-radius:12px}.zoom:focus-visible{outline:2px solid var(--mark);outline-offset:2px}
details{margin-top:14px}summary{cursor:pointer;font-weight:600}
.tw{overflow-x:auto;margin-top:8px}table{border-collapse:collapse;font-size:12.5px;min-width:560px}
th,td{border-top:1px solid var(--line);padding:6px 8px;text-align:left;vertical-align:top}
th small{display:block;color:var(--soft);font-weight:400}
.sw{display:inline-block;width:14px;height:14px;border-radius:4px;vertical-align:-2px;margin-right:5px;border:1px solid var(--line)}
code{font-family:var(--mono);font-size:11.5px}.ratio{display:block;font-family:var(--mono);font-size:11px;color:var(--soft)}
.cols{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:16px;margin-top:12px}
.cols h5{margin:0 0 4px;font-size:14px}.cols ul{margin:0;padding-left:18px;font-size:13.5px}
[hidden]{display:none!important}
#lb{position:fixed;inset:0;background:rgba(0,0,0,.82);display:grid;place-items:center;z-index:20;padding:20px}
#lb img{max-height:92vh;max-width:92vw;border-radius:16px}
</style>'''
t = t.replace('</style>', css, 1)
t += '''<div id="lb" hidden><img alt=""></div><script>
const lb=document.getElementById('lb'),li=lb.querySelector('img');
document.addEventListener('click',e=>{const b=e.target.closest('.zoom');if(b){li.src=b.dataset.src;li.alt=b.querySelector('img').alt;lb.hidden=false;return}if(!lb.hidden)lb.hidden=true});
document.addEventListener('keydown',e=>{if(e.key==='Escape')lb.hidden=true});
</script>'''
t = t.replace('<nav class="toc">', '''<div id="ap" class="ap" hidden>
<div class="ap-top"><button id="ap-prev" aria-label="이전 앱">◀</button><div class="ap-title"><span id="ap-n"></span><b id="ap-name"></b></div><button id="ap-next" aria-label="다음 앱">▶</button></div>
<div class="ap-act"><button data-v="approve" class="v-approve">승인</button><button data-v="change" class="v-change">고쳐줘</button><button data-v="hold" class="v-hold">보류</button></div></div>
<div class="ap2" id="ap2"><div class="ap-dots" id="ap-dots"></div>
<label class="ap-hc"><input type="checkbox" id="ap-mk" checked> 달라진 곳 표시 <span style="color:#D1176C">▢</span></label><label class="ap-hc"><input type="checkbox" id="ap-hc"> TO BE 를 고대비로 보기</label>
<textarea id="ap-note" rows="2" placeholder="고쳐줘: 고칠 점이나 '정해 주실 것' 답 (예: 주황안으로)"></textarea>
<p id="ap-msg" class="ap-msg" role="status"></p></div>
<nav class="toc">''', 1)
t = t.replace('</style>', '''.ap{position:sticky;top:0;z-index:10;background:var(--paper);border:1px solid var(--line);border-radius:14px;padding:6px 8px;margin:14px 0 6px;box-shadow:0 4px 14px rgba(0,0,0,.08);display:flex;flex-wrap:wrap;gap:6px 10px;align-items:center}
.ap .ap-top{flex:1 1 230px}.ap .ap-act{flex:1 1 230px;margin-top:0!important}.ap .ap-title b{font-size:16px!important}.ap button{min-height:40px!important;padding:6px 10px!important}
.ap2{margin-bottom:8px}
.ap-top{display:flex;align-items:center;gap:10px}.ap-title{flex:1;text-align:center}.ap-title span{display:block;font-size:12px;color:var(--soft)}.ap-title b{font-size:19px}
.ap button{font:inherit;border:1px solid var(--line);background:transparent;color:inherit;border-radius:10px;padding:9px 14px;cursor:pointer;min-height:44px}
.ap-act{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-top:10px}
.ap-act button[aria-pressed=true]{color:#fff;border-color:transparent}
.v-approve[aria-pressed=true]{background:#1B7A3A}.v-change[aria-pressed=true]{background:#A84500}.v-hold[aria-pressed=true]{background:#555}
.ap textarea{width:100%;box-sizing:border-box;margin-top:8px;font:inherit;padding:8px;border-radius:10px;border:1px solid var(--line);background:transparent;color:inherit}
.ap-dots{display:flex;flex-wrap:wrap;gap:4px;justify-content:center;margin-top:8px}.ap-dots button{all:unset;cursor:pointer;width:12px;height:12px;border-radius:50%;border:1.5px solid var(--soft)}
.ap-dots button.cur{outline:2px solid var(--mark);outline-offset:2px}.ap-dots .approve{background:#1B7A3A;border-color:#1B7A3A}.ap-dots .change{background:#A84500;border-color:#A84500}.ap-dots .hold{background:#777;border-color:#777}
.ap-hc{display:block;text-align:center;font-size:13px;margin-top:6px;cursor:pointer}
.ap-msg{margin:6px 0 0;font-size:12.5px;color:var(--soft);min-height:1em}
body.one .app{display:none}body.one .app.on{display:block}body.one .toc{display:none}
</style>''', 1)
t += '''<script>
(function(){
const apps=[...document.querySelectorAll('section.app')];if(!apps.length)return;
const $=id=>document.getElementById(id),dec={};let i=0,db=null;
document.body.classList.add('one');$('ap').hidden=false;
apps.forEach((s,k)=>{const b=document.createElement('button');b.setAttribute('aria-label',s.querySelector('.id').textContent);b.onclick=()=>go(k);$('ap-dots').appendChild(b)});
function go(k){i=(k+apps.length)%apps.length;apps.forEach((s,j)=>s.classList.toggle('on',j===i));render();history.replaceState(null,'','#'+apps[i].id);$('ap').scrollIntoView({block:'start'})}
function render(){const s=apps[i],d=dec[s.id]||{};$('ap-n').textContent=(i+1)+' / '+apps.length;$('ap-name').textContent=s.querySelector('.id').textContent;
document.querySelectorAll('.ap-act button').forEach(b=>b.setAttribute('aria-pressed',String(d.verdict===b.dataset.v)));
if(document.activeElement!==$('ap-note'))$('ap-note').value=d.note||'';
[...$('ap-dots').children].forEach((b,j)=>{b.className=(dec[apps[j].id]||{}).verdict||'';b.classList.toggle('cur',j===i)});
const n=Object.values(dec).filter(x=>x.verdict).length;$('ap-msg').textContent=db?('정한 앱 '+n+' / '+apps.length+(d.verdict?'':' · 아직 안 정함')):'저장 연결 중… (안 되면 화면에서만 기록됩니다)'}
async function save(v){const s=apps[i];const d={app:s.querySelector('.id').textContent,verdict:v,note:$('ap-note').value.trim(),at:new Date().toISOString()};dec[s.id]=d;render();
if(!db)return;try{await db.doc('decisions/'+s.id).set(d);$('ap-msg').textContent='저장했습니다 · '+d.app}catch(e){$('ap-msg').textContent='저장 못 함: '+(e&&e.code||'오류')}}
document.querySelectorAll('.ap-act button').forEach(b=>b.onclick=()=>{save(b.dataset.v);if(b.dataset.v!=='change')setTimeout(()=>go(i+1),350)});
$('ap-note').addEventListener('change',()=>{const d=dec[apps[i].id];save(d&&d.verdict||'change')});
$('ap-mk').onchange=e=>document.body.classList.toggle('nomk',!e.target.checked);
$('ap-hc').onchange=e=>document.body.classList.toggle('hc',e.target.checked);
$('ap-prev').onclick=()=>go(i-1);$('ap-next').onclick=()=>go(i+1);
document.addEventListener('keydown',e=>{if(e.target.tagName==='TEXTAREA')return;if(e.key==='ArrowRight')go(i+1);if(e.key==='ArrowLeft')go(i-1)});
const h=location.hash.slice(1),hk=apps.findIndex(s=>s.id===h);go(hk>=0?hk:0);
(async()=>{try{const c=window.claude&&await window.claude.use('db');if(!c){render();return}db=c;let first=true;
const t=setTimeout(()=>{if(first)render()},10000);
db.collection('decisions').onSnapshot(q=>{q.docs.forEach(d=>{if(d.exists)dec[d.id]=d.data()});if(first&&hk<0){first=false;clearTimeout(t);const u=apps.findIndex(s=>!(dec[s.id]||{}).verdict);go(u>=0?u:0)}else{first=false;render()}},()=>render())}catch(e){render()}})();
})();
</script>'''
# B(화면 다시 짜기) 제안을 그 앱 칸 안으로 옮긴다 — 한 앱씩 볼 때 다른 앱 제안이 아래에 따라 나오지 않게.
import re
for bid, bapp in (('b1', '골드위크'), ('b2', '아이일정'), ('b3', '코칭일지')):
    m = re.search(r'<section class="prop" id="%s">.*?</section>' % bid, t, re.S)
    if not m or bapp not in SLUG: continue
    blk = m.group(0); t = t.replace(blk, '')
    blk = re.sub(r'<h3><span class="id">B\d</span>', '<h3>', blk)
    k = t.index('<section class="app" id="%s">' % SLUG[bapp]); e = t.index('</section>', k)
    t = t[:e] + '<h4 class="p2">제안 2 · 화면 다시 짜기</h4>' + blk.replace('<section class="prop"', '<div class="prop"').replace('</section>', '</div>') + t[e:]
    t = t[:k] + t[k:].replace('<div class="screen">', '<h4 class="p2">제안 1 · 색</h4><div class="screen">', 1)
t = re.sub(r'<h2>B\. 화면 다시 짜기</h2>\s*<p class="lead">.*?</p>', '', t, flags=re.S)
t = t.replace('는 B를 승인받은 뒤 같은 모양으로 다음 묶음을 올립니다.', '는 골드위크 · 아이일정 · 코칭일지의 제안 2를 승인받은 뒤 같은 모양으로 올립니다.')
t = t.replace('</style>', '.p2{margin:22px 0 4px;font-size:17px;color:var(--mark)}.app>.p2:first-of-type{margin-top:8px}.app .prop{border:0;padding:0;margin:0;background:none}\n.wrap,.phone{word-break:keep-all;overflow-wrap:anywhere}.phone .row>*{min-width:0}\n</style>', 1)
for mapp, mfile in (('골드위크', 'mood_goldweek.html'), ('마이파이', 'mood_mypi.html'), ('인생맛집', 'mood_matjip.html'), ('이어생각', 'mood_thinkflow.html'), ('팔랑북', 'mood_palang.html'), ('말문', 'mood_malmun.html'), ('아이일정', 'mood_kid.html'), ('오늘의 주접', 'mood_jujob.html'), ('우리집 가정법원', 'mood_court.html'), ('돈꼬마트', 'mood_mart.html'), ('음력날짜계산기', 'mood_lunar.html'), ('장표스냅', 'mood_slide.html'), ('욕망의 무지개', 'mood_rainbow.html')):
    mood = open(f'{SCR}/palette/{mfile}').read().replace('<p id="mb-msg" class="ap-msg"', '<p class="ap-msg mb-msg"')
    k = t.index('<section class="app" id="%s">' % SLUG[mapp]); k = t.index('</h3>', k) + 5
    t = t[:k] + mood + t[k:]
    if mapp in ('마이파이', '인생맛집', '이어생각', '팔랑북', '말문', '아이일정', '오늘의 주접', '우리집 가정법원', '돈꼬마트', '음력날짜계산기', '장표스냅'):
        t = t[:k] + t[k:].replace('<div class="screen">', '<h4 class="p2">참고 · 앞서 만든 안</h4><div class="screen">', 1)
t = t.replace('</style>', """.mbs{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:14px}
.mb{border:1px solid var(--line);border-radius:14px;padding:14px;min-width:0;display:flex;flex-direction:column;gap:10px}
.mb h4{margin:0;font-size:17px}.mb-rec{font-size:11px;background:var(--mark);color:var(--paper);border-radius:6px;padding:2px 6px;vertical-align:2px}
.mb-line{margin:0;font-weight:600}.mb-story,.mb-note{margin:0;font-size:13.5px}.mb-note{color:var(--soft)}
.mb-tex{display:grid;grid-template-columns:repeat(4,1fr);gap:6px}.mb-tex i{aspect-ratio:1;border-radius:10px;border:1px solid var(--line)}
.mb-words{display:flex;flex-wrap:wrap;gap:4px 6px}.mb-words span{font-size:12px;border:1px solid var(--line);border-radius:20px;padding:2px 9px}
.mb-week{display:grid;grid-template-columns:repeat(7,1fr);gap:4px;padding:8px;border-radius:12px;border:1px solid var(--line)}
.mb-week span{display:flex;flex-direction:column;align-items:center;justify-content:center;aspect-ratio:1;border-radius:8px;font-size:13px;font-weight:600}
.mb-week em{font-style:normal;font-size:9.5px;font-weight:500;opacity:.8}
.mb-heroes{display:grid;grid-template-columns:1fr 1fr;gap:8px}
.mb-hero{border-radius:14px;padding:12px 10px 10px;display:flex;flex-direction:column;gap:5px;min-width:0;white-space:nowrap;border:1px solid var(--line)}
.mb-tag{font-size:10px;letter-spacing:.06em}.mb-num{font-size:38px;font-weight:800;line-height:1}.mb-num small{font-size:15px;font-weight:600}
.mb-bar{display:flex;gap:2px;height:8px;border-radius:4px;overflow:hidden}.mb-bar i{display:block}
.mb-card{border-radius:10px;padding:8px;font-size:12.5px;display:flex;flex-direction:column;gap:1px;margin-top:4px}
.mb-btn{border-radius:10px;min-height:38px;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px;margin-top:4px}
.mb-chips{list-style:none;margin:0;padding:0;display:grid;gap:5px;font-size:12.5px}
.mb-chips li{display:grid;grid-template-columns:18px auto auto 1fr;gap:6px;align-items:center}.mb-chips i{width:18px;height:18px;border-radius:5px;border:1px solid var(--line)}
.mb-chips span{color:var(--soft);grid-column:2/-1}
.mb-pick{font:inherit;font-weight:700;min-height:44px;border-radius:10px;border:1.5px solid var(--mark);background:transparent;color:var(--mark);cursor:pointer;margin-top:auto}
.mb-pick[aria-pressed=true]{background:var(--mark);color:var(--paper)}
.mbs2{grid-template-columns:repeat(auto-fit,minmax(min(100%,400px),1fr))}
.mp-h{margin:4px 0 0;font-size:13px;color:var(--soft)}.mp-icons{display:grid;grid-template-columns:1fr 1fr;gap:10px;max-width:260px}.mp-icons svg{width:100%;display:block;filter:drop-shadow(0 3px 8px rgba(0,0,0,.18))}
.mp-phones{display:grid;grid-template-columns:1fr 1fr;gap:8px}.mp-ph{width:100%!important;height:400px!important;border-width:4px!important;border-radius:22px!important;font-size:11px!important}
.mp-ph .bottom{left:8px!important;right:8px!important;bottom:8px!important}.mp-ph .btn{min-height:40px;font-size:12px;white-space:nowrap}
.mp-card{margin:6px 8px;border-radius:12px;padding:10px 12px;display:flex;flex-direction:column;gap:4px}
.mp-b2{border-radius:9px;min-height:32px;display:flex;align-items:center;justify-content:center;font-weight:600;font-size:11px;white-space:nowrap}
.mp-row{display:flex;justify-content:space-between;align-items:center;padding:8px 0;gap:6px;white-space:nowrap;overflow:hidden}.mp-row small{font-size:10px}
.mp-now{display:flex;gap:12px;align-items:flex-start;border:1px solid var(--line);border-radius:14px;padding:12px;margin-bottom:12px;font-size:13.5px}.mp-now img{width:64px;height:64px;border-radius:14px;flex:none}
</style>""", 1)
t += """<script>(async()=>{let db=null;try{db=window.claude&&await window.claude.use('db')}catch(e){}
document.querySelectorAll('section.app').forEach(sec=>{const bs=[...sec.querySelectorAll('.mb-pick')],m=sec.querySelector('.mb-msg');if(!bs.length)return;
const show=v=>bs.forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.mood===v)));
if(db)try{db.doc('moods/'+sec.id).onSnapshot(d=>{if(d.exists)show(d.data().mood)},()=>{})}catch(e){}
bs.forEach(b=>b.onclick=async()=>{show(b.dataset.mood);m.textContent=b.dataset.name+' 방향을 골랐습니다.';
if(db)try{await db.doc('moods/'+sec.id).set({mood:b.dataset.mood,name:b.dataset.name,at:new Date().toISOString()});m.textContent+=' 저장했습니다.'}catch(e){m.textContent+=' (저장 못 함: 대화로 알려 주세요)'}})})})();</script>"""
t = t.replace('답할 때는 번호로 말해 주세요. ', '').replace(', <b>B1 승인</b>', '').replace('색은 아래 A에서', '색은 아래에서')
open(f'{SITE}/index.html', 'w').write(t)
json.dump(_BC, open(_BC_P, 'w'))
json.dump(new_files, open(f'{SITE}/new_files.json', 'w'), ensure_ascii=False)
print(len(done), 'apps;', len(new_files), 'new images')
