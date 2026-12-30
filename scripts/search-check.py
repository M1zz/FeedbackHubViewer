#!/usr/bin/env python3
"""앱스토어 검색 전략을 재는 표. 기준선: 2026-11-30~12-27 첫 다운로드 1,117건.

  python3 scripts/search-check.py          앱마다 검색 노출 → 첫 다운로드 (최근 4주와 그 앞 4주)
  python3 scripts/search-check.py --pages  맞춤형 제품 페이지마다 조회 → 첫 다운로드 (기본 페이지와 나란히)
  python3 scripts/search-check.py --shots  스토어의 첫 세 장이 레포의 새 그림과 같은지 (미국 스토어)
"""
import collections, datetime as dt, glob, importlib.util, json, os, re, subprocess, sys, tempfile, urllib.request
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
else:
    funnel()
