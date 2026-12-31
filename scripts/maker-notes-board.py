#!/usr/bin/env python3
"""만든 과정 글 현황판 — 앱 · 언어마다 원글과 블로그에 나갔는지 한 장으로 그린다.

    python3 scripts/maker-notes-board.py [나갈 파일.html]

읽는 곳: 초안(웹페이지/maker-notes/<slug>/<언어>.md), 원글(m1zz-site/notes/_content), 그 밖에 내보낸 기록(docs/maker-notes-shared.txt).
파일을 안 적으면 허브 유입 탭이 여는 그림(Blueprints/maker-notes.html)을 다시 그린다. 글을 내보낼 때마다 기록에 한 줄 더하고 다시 돌린다.
"""
import html, json, re, sys
from datetime import date
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
DRAFTS, SITE = REPO.parent.parent / "웹페이지/maker-notes", REPO.parent.parent / "웹페이지/m1zz-site/notes/_content"
WEB = "https://m1zz.github.io/notes/"
# 언어 → (이름, 그 언어의 블로그. 아직 못 정했으면 빈칸)
BLOG = {"en": ("영어", "Medium"), "ko": ("한국어", "티스토리"), "ja": ("일본어", "note"), "zh": ("중국어", "知乎"), "es": ("스페인어", "dev.to")}
e = html.escape
meta = lambda p, k: re.search(rf"(?m)^{k}: (.+)$", p.read_text().split("---\n", 2)[1])[1]

names = {l.split("\t")[2]: l.split("\t")[0] for l in (DRAFTS / "apps.tsv").read_text().splitlines()}
fix = {l.split(":")[0][2:].strip(): l.split(":", 1)[1].strip() for l in (DRAFTS / "FIX-FIRST.md").read_text().splitlines() if l.startswith("- ")}
order = {l.split(" | ")[0]: i for i, l in enumerate((REPO / "docs/maker-notes-topics.txt").read_text().splitlines()) if " | " in l and l[0] != "#"}
shared = {}
for l in (REPO / "docs/maker-notes-shared.txt").read_text().splitlines():
    if l.strip() and l[0] != "#":
        day, slug, lang, where, url = (x.strip() for x in l.split(" | "))
        if day > date.today().isoformat(): continue   # 예약해 둔 글 — 그날이 되면 저절로 칸이 찬다
        shared.setdefault((slug, lang), []).append({"d": day, "w": where, "u": url})

rows = []
for p in DRAFTS.glob("*/en.md"):
    slug, app = p.parent.name, names[meta(p, "store")]
    cells = {}
    for lang in BLOG:
        live = SITE / (f"{slug}.md" if lang == "en" else f"{lang}/{slug}.md")
        out = shared.get((slug, lang), [])
        blog = next((x for x in out if x["w"] == "blog"), None)
        cells[lang] = {"draft": (p.parent / f"{lang}.md").exists(), "site": WEB + ("" if lang == "en" else lang + "/") + slug + "/" if live.exists() else "",
                       "blog": blog["u"] if blog else "", "told": [x for x in out if x["w"] != "blog"]}
    title = meta(p.parent / "ko.md", "title") if (p.parent / "ko.md").exists() else meta(p, "title")
    rows.append({"app": app, "title": title, "fix": fix.get(app, ""), "c": cells, "o": order.get(app, 999)})
rows.sort(key=lambda r: r["o"])


def mark(c, k):
    if c[k]: return f'<a class="m on" href="{e(c[k])}" title="열기">●</a>'
    return '<span class="m ready">○</span>' if c["draft"] else '<span class="m none">·</span>'


def row(r):
    any_out = any(c["site"] or c["blog"] for c in r["c"].values())
    told = sum(len(c["told"]) for c in r["c"].values())
    kind = "out" if any_out else "fix" if r["fix"] else "not"
    cells = "".join(f'<td>{mark(c, "site")}{mark(c, "blog")}</td>' for c in r["c"].values())
    note = f'<small class="w">먼저 고칠 것: {e(r["fix"])}</small>' if r["fix"] else ""
    return f'<tr data-k="{kind}"><th><b>{e(r["app"])}</b><small>{e(r["title"])}</small>{note}</th>{cells}<td class="n">{told or ""}</td></tr>'


count = lambda lang, k: sum(bool(r["c"][lang][k]) for r in rows)
have = lambda lang: sum(r["c"][lang]["draft"] for r in rows)
tiles = "".join(f'<div><b>{count(l, "site")}<i>/{have(l)}</i></b><span>{n} 원글</span><em>{b or "블로그 미정"} {count(l, "blog")}</em></div>' for l, (n, b) in BLOG.items())
kinds = {"all": len(rows), "out": sum(any(c["site"] or c["blog"] for c in r["c"].values()) for r in rows)}
kinds["fix"] = sum(bool(r["fix"]) and not any(c["site"] or c["blog"] for c in r["c"].values()) for r in rows)
kinds["not"] = kinds["all"] - kinds["out"] - kinds["fix"]
tabs = "".join(f'<button data-k="{k}"{" class=on" if k == "all" else ""}>{t} {kinds[k]}</button>' for k, t in (("all", "모두"), ("out", "공개함"), ("not", "아직"), ("fix", "먼저 고칠 것")))
heads = "".join(f"<th>{n}<small>{b or '미정'}</small></th>" for n, b in BLOG.values())
page = f"""<!doctype html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>만든 과정 글 현황</title><style>
:root{{--bg:#fbfaf6;--ink:#15181c;--soft:#5b6168;--line:#d9d6cc;--on:#1a7f4b;--w:#a8430f;--card:#fff}}
@media(prefers-color-scheme:dark){{:root{{--bg:#15181c;--ink:#f2f0ea;--soft:#a9afb6;--line:#343a41;--on:#5fd08f;--w:#ffab7a;--card:#1d2126}}}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--bg);color:var(--ink);font:15px/1.45 -apple-system,"Apple SD Gothic Neo",sans-serif;word-break:keep-all}}
main{{max-width:980px;margin:0 auto;padding:20px 14px 60px}}h1{{font-size:24px;margin:0 0 2px}}p{{margin:0;color:var(--soft)}}
.tiles{{display:grid;grid-template-columns:repeat(auto-fit,minmax(120px,1fr));gap:8px;margin:16px 0}}.tiles div{{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:10px 12px}}
.tiles b{{font-size:26px;display:block}}.tiles i{{font-style:normal;font-size:15px;color:var(--soft);font-weight:400}}.tiles span,.tiles em{{display:block;font-style:normal;font-size:13px;color:var(--soft)}}
.tabs{{display:flex;flex-wrap:wrap;gap:6px;margin:0 0 10px}}button{{font:inherit;min-height:40px;padding:0 14px;border-radius:20px;border:1px solid var(--line);background:none;color:var(--ink)}}button.on{{background:var(--ink);color:var(--bg);border-color:var(--ink)}}
.wrap{{overflow-x:auto}}table{{border-collapse:collapse;width:100%}}th,td{{border-top:1px solid var(--line);padding:8px 4px;text-align:center;vertical-align:middle}}
thead th{{border:0;font-size:13px;font-weight:600;position:sticky;top:0;background:var(--bg)}}tbody th{{text-align:left;font-weight:400;min-width:150px}}th small{{display:block;color:var(--soft);font-size:12px;font-weight:400}}th small.w{{color:var(--w)}}
td{{white-space:nowrap}}.m{{display:inline-block;width:22px;font-size:17px;text-decoration:none}}.on{{color:var(--on)}}.ready{{color:var(--soft)}}.none{{color:var(--line)}}.n{{color:var(--soft);font-size:13px}}
.key{{display:flex;flex-wrap:wrap;gap:4px 16px;font-size:13px;color:var(--soft);margin:12px 0 0}}
</style></head><body><main><h1>만든 과정 글 현황</h1><p>{date.today():%Y-%m-%d} 기준 · 앱 {len(rows)}개 · 칸마다 왼쪽은 원글(내 사이트), 오른쪽은 그 언어의 블로그</p>
<div class="tiles">{tiles}</div><div class="tabs">{tabs}</div>
<div class="wrap"><table><thead><tr><th></th>{heads}<th>알림</th></tr></thead><tbody>{"".join(map(row, rows))}</tbody></table></div>
<div class="key"><span><b class="on">●</b> 공개함 (누르면 열림)</span><span><b class="ready">○</b> 글은 있고 아직 안 냄</span><span><b class="none">·</b> 글 없음</span><span>알림: SNS 등에 알린 횟수</span></div>
</main><script>document.querySelectorAll("button").forEach(b=>b.onclick=()=>{{document.querySelectorAll("button").forEach(x=>x.classList.toggle("on",x==b));document.querySelectorAll("tbody tr").forEach(r=>r.hidden=b.dataset.k!="all"&&r.dataset.k!=b.dataset.k)}})</script></body></html>"""
out = Path(sys.argv[1]) if sys.argv[1:] and not sys.argv[1].startswith("-") else REPO / "FeedbackHubViewer/Blueprints/maker-notes.html"
out.write_text(page)
print(f"{len(rows)}편 · 원글 " + " ".join(f"{l} {count(l, 'site')}/{have(l)}" for l in BLOG), "→", out)
