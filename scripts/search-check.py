#!/usr/bin/env python3
"""앱스토어 검색 전략을 재는 표. 기준선: 2026-11-30~12-27 첫 다운로드 1,117건.

  python3 scripts/search-check.py          앱마다 검색 노출 → 첫 다운로드 (최근 4주와 그 앞 4주)
  python3 scripts/search-check.py --pages  맞춤형 제품 페이지마다 조회 → 첫 다운로드 (기본 페이지와 나란히)
  python3 scripts/search-check.py --countries [--fetch]
                                           나라마다 검색 노출이 꺾였나, 키워드를 바꾼 것이 통했나 (--fetch 면 자료부터 새로 받는다)
  python3 scripts/search-check.py --ranks  허브가 순위를 재지 않는 나라(한 · 미 · 일 · 중 밖)에서, 검색으로 받는 사람이 있는 칸의 순위를 잰다.
                                           한 번에 1분만 재고 docs/keyword-ranks.json 에 쌓는다. 다시 부르면 이번 주에 못 잰 말부터 잇는다
  python3 scripts/search-check.py --shots  스토어의 첫 세 장이 레포의 새 그림과 같은지 (미국 스토어)
"""
import collections, datetime as dt, glob, importlib.util, json, os, re, statistics, subprocess, sys, tempfile, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
AUTO = os.path.expanduser('~/Documents/workspace/Auto')
FAR = 10  # 24x48 로 줄인 그림의 픽셀 차이 평균. 같은 그림은 5 아래, 화면만 다시 찍은 그림은 6~12, 다른 그림은 15 위


def funnel():
    spec = importlib.util.spec_from_file_location('m', f'{HERE}/marketing-results.py')
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    idx = json.loads((m.CACHE / 'analytics-index.json').read_text())
    data = {a: (m.table(a, m.ENGAGE + 'Standard', idx), m.table(a, m.LOADS + 'Standard', idx)) for a in idx}
    last = min(max(d for t in data.values() for d in t[k]) for k in (0, 1))
    end = dt.date.fromisoformat(last)
    day = lambda n: (end - dt.timedelta(days=n)).isoformat()
    spans = [(day(27), last), (day(55), day(28))]
    rows, total = [], [0, 0]
    for eng, load in data.values():
        name, seen, got = '', [0, 0], [0, 0]
        for table, out, keep in ((eng, seen, lambda x: x['Event'] == 'Impression'), (load, got, m.is_first)):
            for d, rs in table.items():
                for i, (a, b) in enumerate(spans):
                    if a <= d <= b:
                        for x in rs:
                            name = x.get('App Name', name)
                            if x['Source Type'] == 'App Store search' and keep(x): out[i] += int(x['Counts'])
        rows.append((seen[0], got[0], got[1], name)); total[0] += got[0]; total[1] += got[1]
    print(f'검색 첫 다운로드 {spans[0][0]}~{spans[0][1]}: {total[0]}건 (그 앞 4주 {total[1]}건)\n노출 | 다운 | 앞 4주 | 비율 | 앱')
    for s, g, p, n in sorted(rows, reverse=True):
        if s or g: print(f"{s} | {g} | {p} | {100 * g / s if s else 0:.2f}% | {n[:40]}")


def pages():
    """맞춤형 제품 페이지 성적. 상세 보고서의 Page Title 이 페이지 이름이다(기본은 Default product page).
    애플은 수가 적으면 줄을 감추므로 "안 나옴" 은 0 이 아니라 아직 적다는 뜻이다."""
    spec = importlib.util.spec_from_file_location('m', f'{HERE}/marketing-results.py')
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    idx = json.loads((m.CACHE / 'analytics-index.json').read_text())
    made = {}
    for f in glob.glob(f'{AUTO}/*/docs/custom-pages/*/page.md'):
        name = re.search(r'^Name:\s*(.+)$', open(f).read(), re.M)
        if name: made[(f.split('/')[-5], name.group(1).strip())] = False
    seen, got, names, last = collections.Counter(), collections.Counter(), {}, ''
    for a in idx:
        for report, out, keep in ((m.ENGAGE, seen, m.is_view), (m.LOADS, got, m.is_first)):
            for d, rs in m.table(a, report + 'Detailed', idx).items():
                last = max(last, d)
                for x in rs:
                    if keep(x) and x['Page Type'] in ('Product page', 'Store sheet'):
                        names[a] = x['App Name']; out[(a, x['Page Title'], x['Source Type'])] += int(x['Counts'])
    custom = {k[0] for k in seen | got if k[1] not in ('Default product page', 'No page', '')}
    print(f'상세 자료 {last}까지\n조회 | 첫 다운 | 앱 · 페이지 · 온 곳')
    for k in sorted((k for k in seen | got if k[0] in custom), key=lambda k: (names[k[0]], k[1], -seen[k])):
        print(f'{seen[k]} | {got[k]} | {names[k[0]][:28]} · {k[1]} · {k[2]}')
    shown = {k[1] for k in seen | got}
    for (repo, name) in sorted(made):
        if name not in shown: print(f'아직 안 나옴: {repo} · {name}')


# 스토어 로케일 → 그 말로 찾는 나라. 영어권 · 중남미처럼 여럿인 곳은 가장 큰 나라 하나로 본다(aso_weekly.py 와 같은 짝)
LANDS = {'ko': 'KR', 'en-US': 'US', 'en-GB': 'GB', 'ja': 'JP', 'zh-Hans': 'CN', 'zh-Hant': 'TW', 'de-DE': 'DE', 'fr-FR': 'FR',
         'es-ES': 'ES', 'es-MX': 'MX', 'it': 'IT', 'pt-BR': 'BR', 'ru': 'RU', 'th': 'TH', 'vi': 'VN', 'id': 'ID'}
MIN_SEEN = 10     # 앞 기간 하루 노출(가운뎃값)이 이보다 적으면 우연에 흔들려 판정하지 않는다
MIN_AFTER = 7     # 바꾼 뒤 이만큼은 지나야 판정한다
SPAN = 14         # 바꾸기 전과 견주는 날 수


def countries():
    """나라별 검색 노출. 같은 날 우리 다른 앱도 그 나라에서 함께 줄었으면 키워드 탓이 아니므로 그 몫(시장)을 나눠서 본다."""
    spec = importlib.util.spec_from_file_location('m', f'{HERE}/marketing-results.py')
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    if '--fetch' in sys.argv:
        try: subprocess.run([str(m.HUB), '--fetch-analytics'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1800, check=True)
        except (OSError, subprocess.SubprocessError) as e: print(f'⚠️ 새 자료를 못 받음({type(e).__name__}) — 받아 둔 것으로 센다')
    idx = json.loads((m.CACHE / 'analytics-index.json').read_text())
    apps = {v['id']: (b, v['name']) for b, v in json.loads((m.CACHE / 'connect-apps-v2.json').read_text()).items()}
    fields = json.loads((m.CACHE / 'keyword-fields.json').read_text())
    seen, got, last = collections.Counter(), collections.Counter(), ''
    for a in (a for a in idx if a in apps):
        for report, out, keep in ((m.ENGAGE, seen, lambda x: x['Event'] == 'Impression'), (m.LOADS, got, m.is_first)):
            for d, rs in m.table(a, report + 'Standard', idx).items():
                if out is seen: last = max(last, d)
                for x in rs:
                    if x['Source Type'] == 'App Store search' and keep(x): out[(a, x['Territory'], d)] += int(x['Counts'])
    end = dt.date.fromisoformat(last)
    first = dt.date.fromisoformat(min(k[2] for k in seen))
    span = lambda start, n: [(start + dt.timedelta(days=i)).isoformat() for i in range(n)]
    total = lambda table, a, land, days: sum(table[(a, land, d)] for d in days)
    # 하루 노출은 가운뎃값으로 본다 — 평균은 행사로 하루 몰린 것을 "그 뒤로 줄었다" 로 읽는다
    usual = lambda a, land, days: statistics.median(seen[(a, land, d)] for d in days)
    changed = {}
    for key, log in fields.items():
        b, l = key.split('|')
        changed[(b, l)] = [(dt.date.fromtimestamp(x['seenAt'] + 978307200), log[i - 1]['terms'], x['terms'])
                           for i, x in enumerate(log) if i and not x.get('isBaseline')]

    def compare(a, land, before, after):
        """(하루 노출 앞, 뒤, 배율, 시장을 나눈 배율). 자료가 모자라면 None."""
        x, y = usual(a, land, before), usual(a, land, after)
        if x < MIN_SEEN: return None
        others = [usual(o, land, after) / n for o in apps if o != a and (n := usual(o, land, before)) >= MIN_SEEN]
        market = statistics.median(others) if len(others) >= 3 else 1
        return x, y, y / x, y / x / max(market, .1)

    judged, falling = [], []
    for a, (b, name) in apps.items():
        for l, land in LANDS.items():
            log = changed.get((b, l), [])
            if log:
                when, old, new = log[-1]
                floor = max(first, log[-2][0] if len(log) > 1 else first)          # 그 앞 키워드가 걸려 있던 때만
                # 허브가 바뀐 것을 본 날은 실제보다 하루 이틀 늦을 수 있어 앞뒤로 비운다
                start = max(floor, when - dt.timedelta(days=SPAN + 2))
                before = span(start, (when - dt.timedelta(days=2) - start).days)
                after = span(when + dt.timedelta(days=1), min(SPAN, (end - when).days))
                if len(before) >= MIN_AFTER and len(after) >= MIN_AFTER and (r := compare(a, land, before, after)):
                    loads = [7 * total(got, a, land, d) / len(d) for d in (before, after)]
                    judged.append((r[3], name, l, when, r, loads, [t for t in old if t not in new], [t for t in new if t not in old]))
            week, prior = span(end - dt.timedelta(days=6), 7), span(end - dt.timedelta(days=27), 21)
            if (r := compare(a, land, prior, week)) and r[2] <= .5 and r[3] <= .6:
                falling.append((r[3], name, l, land, r))
    show = lambda r: f'하루 {r[0]:.0f} → {r[1]:.0f} ({r[2]:.2f}배, 그 나라 다른 앱들 몫을 빼면 {r[3]:.2f}배)'
    bad = sorted(x for x in judged if x[4][2] <= .5 and x[0] <= .6)
    # 말이 거의 그대로거나(뺀 말이 둘 이하), 다운로드가 줄지 않았거나 주 2건도 안 되던 칸이면 되돌릴 근거가 모자란다
    worse = [x for x in bad if len(x[6]) > 2 and x[5][0] >= 2 and x[5][1] < x[5][0]]
    unsure = [x for x in bad if x not in worse]
    better = sorted((x for x in judged if x[4][2] >= 1.5 and x[0] >= 1.5), key=lambda x: -x[0])
    print(f'검색 노출 자료 {first}~{last}. 나라마다 키워드를 바꾼 {len(judged)}칸을 견줌\n')
    for title, rows in (('되돌릴 칸 — 키워드를 바꾼 뒤 노출이 절반 넘게 줄고(다른 앱보다 뚜렷이) 다운로드도 줄었다', worse),
                        ('되돌리지 않는 칸 — 노출은 줄었지만 바꾼 말이 적거나 다운로드로 확인되지 않는다. 순위를 보고 다시 짠다', unsure), ('잘된 칸 — 지킨다', better)):
        print(f'## {title}')
        for _, name, l, when, r, loads, out, put in rows:
            print(f'- {name[:34]} · {l} · {when} 에 바뀜: {show(r)}, 검색 다운로드 주 {loads[0]:.1f} → {loads[1]:.1f}')
            print(f'    뺀 말: {", ".join(out) or "없음"}\n    넣은 말: {", ".join(put) or "없음"}')
        print('' if rows else '- 없음\n')
    print('## 지난 7일에 꺾인 나라 — 그 앞 3주보다 절반 넘게 줄고, 다른 앱보다 뚜렷이 더 줄었다')
    for _, name, l, land, r in sorted(falling): print(f'- {name[:34]} · {l}({land}): {show(r)}')
    if not falling: print('- 없음')


RANKS = f'{AUTO}/docs/keyword-ranks.json'
HUB_LANDS = {'KR', 'US', 'JP', 'CN'}   # 허브가 날마다 재는 나라(KeywordStore.countries)
MIN_LOADS = 3                          # 4주에 이만큼은 검색으로 받은 칸만 — 다 재면 몇 시간이 걸린다
BUDGET = 50                            # 한 번에 재는 시간(초). 요청 사이 3초보다 잦으면 애플이 막는다


def ranks():
    spec = importlib.util.spec_from_file_location('m', f'{HERE}/marketing-results.py')
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    idx = json.loads((m.CACHE / 'analytics-index.json').read_text())
    fields = json.loads((m.CACHE / 'keyword-fields.json').read_text())
    try: log = json.load(open(RANKS))
    except FileNotFoundError: log = {}
    cells = []
    for b, v in json.loads((m.CACHE / 'connect-apps-v2.json').read_text()).items():
        table = m.table(v['id'], m.LOADS + 'Standard', idx) if v['id'] in idx else {}
        if not table: continue
        since = (dt.date.fromisoformat(max(table)) - dt.timedelta(days=27)).isoformat()
        got = collections.Counter()
        for d, rs in table.items():
            for x in rs:
                if d >= since and x['Source Type'] == 'App Store search' and m.is_first(x): got[x['Territory']] += int(x['Counts'])
        cells += [(got[land], b, v, l, land) for l, land in LANDS.items()
                  if land not in HUB_LANDS and got[land] >= MIN_LOADS and fields.get(f'{b}|{l}')]
    week = dt.date.today().strftime('%G-W%V')
    todo = [(key, v, land, term) for n, b, v, l, land in sorted(cells, key=lambda c: -c[0])
            for key in [f'{b}|{l}'] for term in fields[key][-1]['terms'] if term not in log.get(key, {}).get(week, {})]
    stop = time.time() + BUDGET
    for key, v, land, term in todo:
        if time.time() > stop: break
        url = 'https://itunes.apple.com/search?' + urllib.parse.urlencode({'term': term, 'country': land.lower(), 'entity': 'software', 'limit': 200})
        try:
            found = json.load(urllib.request.urlopen(url, timeout=15))['results']
            log.setdefault(key, {}).setdefault(week, {})[term] = next((i for i, x in enumerate(found, 1) if x['trackId'] == int(v['id'])), None)
        except Exception as e: print(f'못 잼: {term} ({type(e).__name__})')
        time.sleep(3)
    with open(RANKS, 'w') as f: json.dump(log, f, ensure_ascii=False, indent=1)
    left = sum(term not in log.get(key, {}).get(week, {}) for key, _, _, term in todo)
    print(f'{len(cells)}칸 · 이번 주({week})에 남은 말 {left}개' + (' — 다시 부르면 이어서 잰다' if left else ' — 다 쟀다') + '. 지금 순위(지난번), - 는 200위 밖')
    for n, b, v, l, land in sorted(cells, key=lambda c: -c[0]):
        past = log.get(f'{b}|{l}', {})
        if not (now := past.get(week)): continue
        was = past[max(w for w in past if w < week)] if any(w < week for w in past) else {}
        line = [f"{t} {r or '-'}" + (f"({was[t] or '-'})" if t in was else '') for t, r in sorted(now.items(), key=lambda x: x[1] or 999)]
        print(f"- {v['name'][:30]} · {l} · 검색 다운로드 {n} · 50위 안 {sum((r or 999) <= 50 for r in now.values())}/{len(now)}: {', '.join(line)}")


def thumb(path):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-vf', 'scale=24:48', '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-'],
                       capture_output=True).stdout
    return b if len(b) == 24 * 48 * 3 else None


def shots(repo):
    root = f'{AUTO}/{repo}'
    folder = next((p for l in ('en-US', 'en') if os.path.isdir(p := f'{root}/docs/screenshots/marketing/{l}')), None)
    ids = {i for f in glob.glob(f'{root}/*.xcodeproj/project.pbxproj')
           for i in re.findall(r'PRODUCT_BUNDLE_IDENTIFIER = "?([\w.\-]+)"?;', open(f, errors='ignore').read())}
    if not folder or not ids: return None
    live = None
    try:
        for b in sorted(ids, key=len)[:4]:
            r = json.load(urllib.request.urlopen(f'https://itunes.apple.com/lookup?bundleId={b}&country=us', timeout=15))['results']
            if r: live = r[0]; break
        if not live or not live.get('screenshotUrls'): return None
        mine = [t for f in glob.glob(folder + '/**/*', recursive=True) if f.lower().endswith(('.png', '.jpg', '.jpeg')) and (t := thumb(f))]
        far = []
        with tempfile.TemporaryDirectory() as tmp:
            for i, u in enumerate(live['screenshotUrls'][:3]):
                p = f'{tmp}/{i}'
                with open(p, 'wb') as f: f.write(urllib.request.urlopen(u, timeout=20).read())
                t = thumb(p)
                if t and mine: far.append(round(min(sum(abs(a - b) for a, b in zip(t, q)) / len(t) for q in mine), 1))
        return repo, live['version'], far
    except Exception as e:
        return repo, f'못 봄 ({type(e).__name__})', []


if '--shots' in sys.argv:
    repos = [r for r in sorted(os.listdir(AUTO)) if os.path.isdir(f'{AUTO}/{r}/docs/screenshots')]
    with ThreadPoolExecutor(8) as ex: found = [x for x in ex.map(shots, repos) if x]
    old = sorted((x for x in found if max(x[2], default=0) >= FAR), key=lambda x: -max(x[2]))
    print(f'본 앱 {len(found)}개 · 스토어 그림이 레포와 다른 앱 {len(old)}개')
    for r, v, far in old: print(f'  {r} (스토어 {v}) 첫 세 장 차이 {far}')
    for r, v, far in found:
        if not far: print(f'  {r}: {v} — 견주지 못함')
elif '--pages' in sys.argv:
    pages()
elif '--countries' in sys.argv:
    countries()
elif '--ranks' in sys.argv:
    ranks()
else:
    funnel()
