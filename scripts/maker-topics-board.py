#!/usr/bin/env python3
"""만들 글 목록 — 커밋 기록에서 캔 글감을 앱마다 한 장으로 그린다.

    python3 scripts/maker-topics-board.py [나갈 파일.html]

읽는 곳: 글감(개발중/maker-notes/topics/<앱>.md), 이미 초안이 있는 글(개발중/maker-notes/<slug>/en.md).
나가는 그림(Blueprints/maker-topics.html)은 허브 마케팅 콘텐츠 칸의 "만들 글" 단추가 연다.
글감에는 아직 밖에 내지 않은 이야기가 들어 있어 이 그림은 레포에 올리지 않는다(.gitignore). 글감이 바뀌면 다시 돌리고 허브를 빌드한다.
"""
import html, re, sys
from datetime import date
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
DRAFTS = REPO.parent / "maker-notes"
e = html.escape
written = {p.parent.name for p in DRAFTS.glob("*/en.md")}
RANK = {"강": 0, "중": 1, "약": 2}

apps = []
for f in sorted((DRAFTS / "topics").glob("*.md")):
    items = []
    for block in re.split(r"(?m)^## ", f.read_text())[1:]:
        head, _, body = block.partition("\n")
        m = re.match(r"\d+\.\s*(.+?)\s*\|\s*(\S+)", head)
        if not m:
            continue   # "버린 것" 같은 절
        field = lambda k: (re.search(rf"(?m)^{k}: (.+)$", body) or [None, ""])[1].strip()
        items.append({"t": m[1], "slug": m[2], "s": field("세기")[:1], "plot": field("줄거리"), "ask": field("빈 곳"), "fig": field("그림"), "done": m[2] in written})
    items.sort(key=lambda x: RANK.get(x["s"], 3))
    apps.append((f.stem, items))
apps.sort(key=lambda a: (-sum(x["s"] == "강" for x in a[1]), -len(a[1])))
every = [x for _, items in apps for x in items]


def item(x):
    more = f'<p>{e(x["plot"])}</p>' + (f'<p class="ask"><b>물을 것</b> {e(x["ask"])}</p>' if x["ask"] else "") + (f'<p class="fig"><b>그림</b> {e(x["fig"])}</p>' if x["fig"] else "")
    tag = '<i class="done">초안 있음</i>' if x["done"] else ""
    return f'<details data-s="{x["s"]}"><summary><b class="s{RANK.get(x["s"], 3)}">{e(x["s"])}</b><span>{e(x["t"])}</span>{tag}</summary>{more}</details>'


def app(name, items):
    n = {k: sum(x["s"] == k for x in items) for k in RANK}
    if not items:
        return f'<section><h2>{e(name)}<small>새 글감 없음</small></h2></section>'
    return f'<section><h2>{e(name)}<small>{len(items)}편 · 강 {n["강"]} · 중 {n["중"]} · 약 {n["약"]}</small></h2>{"".join(map(item, items))}</section>'


count = {k: sum(x["s"] == k for x in every) for k in RANK}
tabs = f'<button data-s="" class="on">모두 {len(every)}</button>' + "".join(f'<button data-s="{k}">{k} {v}</button>' for k, v in count.items())
page = f"""<!doctype html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>만들 글</title><style>
:root{{--bg:#fbfaf6;--ink:#15181c;--soft:#5b6168;--line:#d9d6cc;--on:#1a7f4b;--w:#a8430f;--card:#fff}}
@media(prefers-color-scheme:dark){{:root{{--bg:#15181c;--ink:#f2f0ea;--soft:#a9afb6;--line:#343a41;--on:#5fd08f;--w:#ffab7a;--card:#1d2126}}}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--bg);color:var(--ink);font:15px/1.5 -apple-system,"Apple SD Gothic Neo",sans-serif;word-break:keep-all}}
main{{max-width:860px;margin:0 auto;padding:20px 14px 60px}}h1{{font-size:24px;margin:0 0 2px}}p{{margin:0;color:var(--soft)}}
.tabs{{display:flex;flex-wrap:wrap;gap:6px;margin:14px 0;position:sticky;top:0;background:var(--bg);padding:6px 0}}button{{font:inherit;min-height:40px;padding:0 14px;border-radius:20px;border:1px solid var(--line);background:none;color:var(--ink)}}button.on{{background:var(--ink);color:var(--bg);border-color:var(--ink)}}
section{{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:12px 14px;margin:0 0 10px}}h2{{font-size:17px;margin:0 0 4px}}h2 small{{font-weight:400;font-size:13px;color:var(--soft);margin-left:8px}}
details{{border-top:1px solid var(--line)}}summary{{display:flex;gap:10px;align-items:baseline;padding:9px 0;cursor:pointer;list-style:none}}summary::-webkit-details-marker{{display:none}}summary span{{flex:1}}
summary b{{flex:none;width:24px;height:24px;line-height:24px;text-align:center;border-radius:6px;font-size:13px}}.s0{{background:var(--ink);color:var(--bg)}}.s1{{border:1px solid var(--ink)}}.s2,.s3{{border:1px dashed var(--line);color:var(--soft)}}
.done{{font-style:normal;font-size:12px;color:var(--on);flex:none}}details p{{padding:0 0 10px 34px;color:var(--ink);font-size:14px}}details p.ask{{color:var(--w)}}details p.fig{{color:var(--soft)}}
</style></head><body><main><h1>만들 글 {len(every)}편</h1><p>{date.today():%Y-%m-%d} 기준 · 앱 {len(apps)}개의 커밋 기록에서 캔 글감 · 강한 글감이 많은 앱부터 · 누르면 줄거리와 물을 것</p>
<p>강 · 중 · 약은 글감의 세기입니다. <b>강</b> 기록만으로 한 편이 서는 이야기 (여러 번 틀리고 고친 과정과 숫자가 남아 있음) · <b>중</b> 쓸 수 있지만 근거가 얇거나 이미 쓴 글과 일부 겹침 · <b>약</b> 커밋 한두 개뿐이라 본인 이야기를 더 들어야 글이 됨</p>
<div class="tabs">{tabs}</div>{"".join(app(*a) for a in apps)}
</main><script>document.querySelectorAll("button").forEach(b=>b.onclick=()=>{{document.querySelectorAll("button").forEach(x=>x.classList.toggle("on",x==b));document.querySelectorAll("details").forEach(d=>d.hidden=b.dataset.s&&d.dataset.s!=b.dataset.s);document.querySelectorAll("section").forEach(s=>s.hidden=b.dataset.s&&!s.querySelector("details:not([hidden])"))}})</script></body></html>"""
out = Path(sys.argv[1]) if sys.argv[1:] else REPO / "FeedbackHubViewer/Blueprints/maker-topics.html"
out.write_text(page)
print(f"글감 {len(every)}편 · " + " · ".join(f"{k} {v}" for k, v in count.items()), "→", out)
