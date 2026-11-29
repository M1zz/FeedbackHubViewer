#!/usr/bin/env python3
# 앱마다 "설계 캔버스" HTML 을 만든다 (문제 정의 → 리서치 → 페르소나 → 저니맵 → 솔루션 → 결산).
#
#   python3 scripts/build-canvases.py
#
# 원본은 `scripts/canvases/<번들 ID>.json` 이고, 결과는 앱 안
# `FeedbackHubViewer/Canvases/canvas-<번들 ID>.html` 이다. 허브가 앱에 든 이 사본을 열기 때문에
# 맥 · 폰 · 패드에서도, 오프라인에서도 보인다. 글을 고칠 때는 JSON 을 고치고 다시 돌린다.
# Xcode 프로젝트는 폴더 동기화(PBXFileSystemSynchronizedRootGroup)라 `FeedbackHubViewer/` 아래
# 새 폴더 · 새 파일은 pbxproj 를 고치지 않아도 번들에 들어간다(`Mindmaps/` 와 같다).
#
# 모양은 클립키보드 설계 캔버스(`Auto/클립키보드/docs/product/process/design-canvas.html`)
# 그대로다. CSS · JS 는 옆의 `canvases-template.html` 에 있고, 여기서는 판 위의 글만 JSON 으로
# 채운다. 글 길이가 앱마다 달라서 단계의 자리 · 너비 · 판 크기는 페이지가 그린 뒤 재서 정한다.
# 스키마: 스크래치패드의 canvas-schema.md (필드 이름 · 모양은 고정).
#
# 글꼴은 본보기처럼 Google Fonts 를 부르지만, 오프라인이면 기본 글꼴로 그대로 열린다.

import html
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "scripts" / "canvases"
TEMPLATE = ROOT / "scripts" / "canvases-template.html"
OUTPUT = ROOT / "FeedbackHubViewer" / "Canvases"

# 단계별 처음 너비(px). 넘치면 페이지가 넓힌다.
WIDTHS = {"s1": 700, "s2": 800, "s3": 720, "s4": 1060, "s5": 880, "s6": 1200}
# 문제 정의 메모: (기울기, 색) 을 돌려 쓴다
NOTE_STYLE = [("-1.5deg", ""), ("1.2deg", "var(--note-r)"), (".8deg", "var(--note-b)"), ("-1deg", "")]
AVATAR_BG = ["var(--note-p)", "var(--note-b)", "var(--note-g)", "var(--note-y)"]
PAIN_STATUS = {"해결": ("ok", "✓"), "일부 해결": ("part", "△"), "미해결": ("no", "✕")}


def e(text):
    return html.escape(str(text if text is not None else ""), quote=True)


def rich(text):
    """이스케이프한 뒤 {이름} 같은 자리 표시만 고정폭 글꼴로."""
    return re.sub(r"\{[^{}\s<>&]{1,24}\}",
                  lambda m: f'<code style="font-family:var(--f-mono)">{m.group(0)}</code>', e(text))


def quoted(text):
    t = str(text or "").strip()
    if not t or t[0] in "“\"'‘":
        return rich(t)
    return f"“{rich(t)}”"


def lst(v):
    return v if isinstance(v, list) else []


def dct(v):
    return v if isinstance(v, dict) else {}


def num(v, default=0.0):
    try:
        return float(v)
    except (TypeError, ValueError):
        return default


def clamp(v, lo=0.0, hi=1.0):
    return max(lo, min(hi, v))


def head(n, name, title, intro, extra=""):
    p = f"<p>{rich(intro)}</p>" if intro else ""
    return (f'<div class="sec-head"><div class="eyebrow"><b>{n}</b>{name}</div>'
            f"<h2>{rich(title)}</h2>{p}{extra}</div>")


def section(sid, color, body):
    return (f'<section class="sec" id="{sid}" data-w="{WIDTHS[sid]}" '
            f'style="left:0;width:{WIDTHS[sid]}px;--c:{color}">\n{body}\n</section>\n')


# ---------- 1 문제 정의 ----------
def problem(p):
    out = [head(1, "문제 정의", p.get("title"), p.get("summary"))]
    obs = lst(p.get("observations"))
    if obs:
        notes = []
        for i, o in enumerate(obs):
            r, bg = NOTE_STYLE[i % len(NOTE_STYLE)]
            style = f"--r:{r}" + (f";--bg:{bg}" if bg else "")
            notes.append(f'<div class="note" style="{style}"><small>관찰</small>{rich(o)}</div>')
        out.append(f'<div class="notes" style="grid-template-columns:1fr 1fr">{"".join(notes)}</div>')
    flow = dct(p.get("flow"))
    if flow:
        steps = "<em>→</em>".join(f"<span>{rich(s)}</span>" for s in lst(flow.get("steps")))
        card = [f'<span class="label">{rich(flow.get("label", ""))}</span>'] if flow.get("label") else []
        if steps:
            card.append(f'<div class="flow">{steps}</div>')
        if flow.get("stat") or flow.get("statNote"):
            card.append(f'<div class="stat"><strong>{rich(flow.get("stat", ""))}</strong>'
                        f'<span>{rich(flow.get("statNote", ""))}</span></div>')
        out.append(f'<div class="card">{"".join(card)}</div>')
    if p.get("hmw"):
        text = rich(p["hmw"])
        marks = p.get("hmwMark")
        for m in ([marks] if isinstance(marks, str) else lst(marks)):
            if m and rich(m) in text:
                text = text.replace(rich(m), f"<mark>{rich(m)}</mark>", 1)
        out.append(f'<div class="hmw"><span class="label">How might we</span><p>{text}</p></div>')
    return section("s1", "var(--p1)", "\n".join(out))


# ---------- 2 리서치 ----------
def research(r):
    out = [head(2, "리서치", r.get("title"), r.get("intro"))]
    cmp_ = dct(r.get("compare"))
    cols, rows = lst(cmp_.get("columns")), [lst(x) for x in lst(cmp_.get("rows"))]
    if cols and rows:
        # 첫 열과 마지막 열이 아니고 칸이 모두 짧으면 숫자 칸처럼 가운데 고정폭으로
        ncol = {j for j in range(1, len(cols) - 1)
                if all(len(str(row[j])) <= 6 for row in rows if j < len(row))}
        me = cmp_.get("meRow")
        body = []
        for i, row in enumerate(rows):
            cells = "".join(f'<td class="n">{rich(c)}</td>' if j in ncol else f"<td>{rich(c)}</td>"
                            for j, c in enumerate(row))
            cls = ' class="me"' if i == me else ""
            body.append(f"<tr{cls}>{cells}</tr>")
        th = "".join(f"<th>{rich(c)}</th>" for c in cols)
        out.append(f'<div class="card"><span class="label">{rich(cmp_.get("caption", ""))}</span>'
                   f'<table class="cmp"><thead><tr>{th}</tr></thead><tbody>{"".join(body)}</tbody></table></div>')
    con = dct(r.get("constraints"))
    items = [dct(x) for x in lst(con.get("items"))]
    if items:
        lim = "".join(f'<code>{rich(i.get("tag", ""))}</code><p>{rich(i.get("text", ""))}</p>' for i in items)
        out.append(f'<div class="card"><span class="label">{rich(con.get("caption", ""))}</span>'
                   f'<div class="lim">{lim}</div></div>')
    ins = [dct(x) for x in lst(r.get("insights"))]
    if ins:
        rows = "".join(f'<div class="insight"><b>{rich(i.get("id", ""))}</b><p>{rich(i.get("text", ""))}</p></div>'
                       for i in ins)
        out.append(f'<div class="card" style="gap:14px"><span class="label">핵심 인사이트</span>{rows}</div>')
    return section("s2", "var(--p2)", "\n".join(out))


# ---------- 3 페르소나 ----------
def personas(ps):
    out = [head(3, "페르소나", ps.get("title"), ps.get("intro"))]
    for i, p in enumerate(dct(x) for x in lst(ps.get("people"))):
        title = " · ".join(rich(x) for x in (p.get("name"), p.get("role")) if x)
        meta = "".join(f"<span>{rich(m)}</span>" for m in lst(p.get("meta")))
        quote = f'<p class="quote">{quoted(p.get("quote"))}</p>' if p.get("quote") else ""
        bars = "".join(
            f'<span>{rich(dct(b).get("text", ""))}</span>'
            f'<div style="--v:{round(clamp(num(dct(b).get("level"))) * 100)}%"></div>'
            for b in lst(p.get("repeats")))
        wants = "".join(f"<li>{rich(w)}</li>" for w in lst(p.get("wants")))
        split = []
        if bars:
            split.append(f'<div><h4>{rich(p.get("repeatsLabel") or "하루 반복 입력")}</h4><div class="bars">{bars}</div></div>')
        if wants:
            split.append(f"<div><h4>원하는 것</h4><ul>{wants}</ul></div>")
        out.append(
            f'<div class="card"><div class="persona">'
            f'<div class="avatar" style="--bg:{AVATAR_BG[i % len(AVATAR_BG)]}">{rich(p.get("initial", ""))}</div>'
            f'<div style="display:flex;flex-direction:column;gap:10px;min-width:0">'
            f'<h3>{title}</h3><div class="meta">{meta}</div>{quote}</div></div>'
            + (f'<div class="split">{"".join(split)}</div>' if split else "") + "</div>")
    if ps.get("contrast"):
        out.append(f'<p class="hand">→ {rich(ps["contrast"])}</p>')
    return section("s3", "var(--p3)", "\n".join(out))


# ---------- 4 유저 저니맵 ----------
def emotion_svg(steps, key, low_label):
    """감정 곡선. 다섯 칸 가운데에 점을 찍고 Catmull-Rom 으로 부드럽게 잇는다."""
    n = len(steps)
    if not n:
        return ""
    w, h = 930, 170
    # 3(보통)이 가운데 점선, 1 이 맨 아래, 5 가 맨 위
    pts = [((i + .5) * w / n, 85 - (clamp(num(st.get("emotion"), 3), 1, 5) - 3) * 32.5)
           for i, st in enumerate(steps)]
    d = f"M{pts[0][0]:.0f} {pts[0][1]:.0f}"
    for i in range(n - 1):
        p0, p1, p2 = pts[max(i - 1, 0)], pts[i], pts[i + 1]
        p3 = pts[min(i + 2, n - 1)]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f" C {c1[0]:.0f} {c1[1]:.0f}, {c2[0]:.0f} {c2[1]:.0f}, {p2[0]:.0f} {p2[1]:.0f}"
    dots = "".join(
        f'<circle class="emo-dot" cx="{x:.0f}" cy="{y:.0f}" r="9" style="stroke:var(--p1)"/>' if i == key
        else f'<circle class="emo-dot" cx="{x:.0f}" cy="{y:.0f}" r="8"/>'
        for i, (x, y) in enumerate(pts))
    label = ""
    if low_label and 0 <= key < n:
        kx, ky = pts[key]
        lx = clamp(kx, 130, w - 130)
        ly = 40 if ky > 80 else 158
        label = f'<text class="emo-lbl" x="{lx:.0f}" y="{ly}" text-anchor="middle">{rich(low_label)}</text>'
    names = ", ".join(f'{st.get("name", "")} {st.get("emotion", "")}' for st in steps)
    return (f'<svg viewBox="0 0 {w} {h}" preserveAspectRatio="none" aria-label="감정 곡선: {e(names)}">'
            f'<line class="emo-base" x1="0" y1="85" x2="{w}" y2="85"/>'
            f'<path class="emo-line" d="{d}"/>{dots}{label}</svg>')


def journey(j):
    out = [head(4, "유저 저니맵", j.get("title"), j.get("intro"))]
    steps = [dct(x) for x in lst(j.get("steps"))]
    if steps:
        n = len(steps)
        key = j.get("keyStep") if isinstance(j.get("keyStep"), int) else -1
        cells = ['<div class="corner rh"></div>']
        cells += [f'<div class="stage"><small>{i + 1:02d}</small>{rich(st.get("name", ""))}</div>'
                  for i, st in enumerate(steps)]
        cells.append('<div class="rh">행동</div>')
        cells += [f'<div>{rich(st.get("action", ""))}</div>' for st in steps]
        cells.append('<div class="rh">생각</div>')
        cells += [f'<div>{quoted(st.get("thought", ""))}</div>' for st in steps]
        cells.append('<div class="rh">감정</div>')
        cells.append(f'<div class="emo" style="grid-column:2 / span {n}">'
                     f'{emotion_svg(steps, key, j.get("lowLabel"))}</div>')
        cells.append('<div class="rh">페인</div>')
        for i, st in enumerate(steps):
            moment = '<span class="moment">KEY MOMENT</span><br>' if i == key else ""
            status = ""
            if st.get("painStatus") in PAIN_STATUS:
                cls, g = PAIN_STATUS[st["painStatus"]]
                status = f'<br><span class="st {cls}" data-g="{g}">{e(st["painStatus"])}</span>'
            cells.append(f'<div class="pain">{moment}{rich(st.get("pain", ""))}{status}</div>')
        cells.append('<div class="rh">기회</div>')
        cells += [f'<div class="opp">{rich(st.get("opportunity", ""))}</div>' for st in steps]
        out.append(f'<div class="jm" style="grid-template-columns:130px repeat({n},1fr)">'
                   + "\n".join(cells) + "</div>")
    return section("s4", "var(--p4)", "\n".join(out))


# ---------- 5 솔루션 도출 ----------
def solution(s):
    out = [head(5, "솔루션 도출", s.get("title"), s.get("intro"))]
    chain = [dct(x) for x in lst(s.get("chain"))]
    if chain:
        n = len(chain)
        cells = []
        for col, (label, field, cls) in enumerate(
                [("인사이트", "insight", ""), ("HMW", "hmw", " hmw2"), ("기능", "feature", " feat")]):
            c = col * 2 + 1
            cells.append(f'<span class="label" style="grid-column:{c};grid-row:1">{label}</span>')
            # 알약은 flex 라서 글 · {자리} 가 따로 놓이지 않게 span 하나로 감싼다
            cells += [f'<div class="pill{cls}" style="grid-column:{c};grid-row:{i + 2}"><span>{rich(x.get(field, ""))}</span></div>'
                      for i, x in enumerate(chain)]
        cells += [f'<div class="arrow" style="grid-column:{c};grid-row:1 / span {n + 1}">→</div>' for c in (2, 4)]
        out.append(f'<div class="card"><div class="map3">{"".join(cells)}</div></div>')
    pri = [dct(x) for x in lst(s.get("priority"))]
    dropped = [dct(x) for x in lst(s.get("dropped"))]
    side = []
    if pri:
        dots = "".join(
            f'<div class="dot{" v2" if num(p.get("effort")) >= .6 else ""}" '
            f'style="left:{clamp(num(p.get("effort"))) * 100:g}%;bottom:{clamp(num(p.get("value"))) * 100:g}%">'
            f'{rich(p.get("name", ""))}</div>' for p in pri)
        side.append('<div class="card"><span class="label">우선순위 · 효용 × 난이도</span><div class="matrix">'
                    '<span class="ax q">먼저 할 것</span><span class="ax y">효용 →</span>'
                    f'<span class="ax x">구현 난이도 →</span>{dots}</div></div>')
    if dropped or s.get("risk"):
        body = ""
        if dropped:
            rows = "".join(f'<div><s>{rich(d.get("idea", ""))}</s><span>{rich(d.get("why", ""))}</span></div>'
                           for d in dropped)
            body += f'<span class="label">버린 아이디어</span><div class="dropped">{rows}</div>'
        if s.get("risk"):
            gap = ' style="margin-top:8px"' if dropped else ""
            body += f'<span class="label"{gap}>남은 리스크</span><p>{rich(s["risk"])}</p>'
        side.append(f'<div class="card">{body}</div>')
    if side:
        one = "" if len(side) == 2 else ' style="grid-template-columns:1fr"'
        out.append(f'<div class="cols2"{one}>' + "".join(side) + "</div>")
    note = f'<p class="draftnote">{rich(s["disclaimer"])}</p>' if s.get("disclaimer") else ""
    launch = dct(s.get("launch"))
    if launch:
        before = str(launch.get("before", ""))
        big, _, small = before.partition(" ")
        small_html = f'<span style="font-size:16px"> {rich(small)}</span>' if small else ""
        arrow = f'<div class="hand" style="padding-bottom:6px">→ {rich(launch["arrow"])} →</div>' if launch.get("arrow") else '<div class="hand" style="padding-bottom:6px">→</div>'
        lnote = f'<p style="margin:0;font:400 17px/1.55 var(--f-body)">{rich(launch["note"])}</p>' if launch.get("note") else ""
        out.append(
            '<div class="result"><span class="label" style="color:var(--p5)">출시와 검증</span><div class="row">'
            f'<div><div class="from">{rich(big)}{small_html}</div>'
            f'<small style="font:400 15px var(--f-body);color:var(--ink-soft)">{rich(launch.get("beforeLabel", ""))}</small></div>'
            f'{arrow}<div class="num">{rich(launch.get("after", ""))}<small>{rich(launch.get("afterLabel", ""))}</small></div>'
            f"</div>{lnote}{note}</div>")
    elif note:
        out.append(note)
    return section("s5", "var(--p5)", "\n".join(out))


# ---------- 6 문제 결산 ----------
def tag(t):
    t = str(t)
    if t == "실제 기록":
        return f'<span class="real">{e(t)}</span>'
    if t in ("해결", "해결됨"):
        return f'<span class="st ok" data-g="✓" style="padding:1px 7px">{e(t)}</span>'
    if t in ("일부", "일부 해결") or t.endswith(" 중"):
        return f'<span class="st part" data-g="△" style="padding:1px 7px">{e(t)}</span>'
    return f"<span>{rich(t)}</span>"


def wrapup(w):
    legend = ('<div class="legend"><span class="st ok" data-g="✓">해결</span>'
              '<span class="st part" data-g="△">일부 해결</span>'
              '<span class="st new" data-g="+">새로 생김</span>'
              '<span class="st no" data-g="✕">미해결</span></div>')
    out = [head(6, "문제 결산", w.get("title"), w.get("intro"), legend)]
    cols = []
    for key, color, label in (("solved", "var(--p5)", "✓ 해결한 문제"),
                              ("created", "var(--p4)", "+ 새로 생긴 문제"),
                              ("unsolved", "var(--p1)", "✕ 해결 못 한 문제")):
        c = dct(w.get(key))
        items = [dct(x) for x in lst(c.get("items"))]
        body = [f'<div class="lhead"><h3>{label}</h3><span>{len(items)}</span></div>']
        if c.get("intro"):
            body.append(f'<p>{rich(c["intro"])}</p>')
        for it in items:
            tags = "".join(tag(t) for t in lst(it.get("tags")))
            body.append(f'<div class="item"><h4>{rich(it.get("title", ""))}</h4><p>{rich(it.get("text", ""))}</p>'
                        + (f'<div class="src">{tags}</div>' if tags else "") + "</div>")
        cols.append(f'<div class="lcol" style="--sc:{color}">' + "\n".join(body) + "</div>")
    out.append('<div class="ledger">' + "\n".join(cols) + "</div>")
    if w.get("next") or w.get("disclaimer"):
        body = ""
        if w.get("next"):
            body += ('<span class="label">다음 루프의 문제 정의</span>'
                     f'<p style="font:700 22px/1.45 var(--f-display)">{rich(w["next"])}</p>')
        if w.get("disclaimer"):
            body += f'<p class="draftnote" style="margin:0">{rich(w["disclaimer"])}</p>'
        out.append(f'<div class="card">{body}</div>')
    return section("s6", "var(--ink)", "\n".join(out))


def page(d, template):
    if not isinstance(d, dict) or not d.get("name"):
        raise ValueError("name 이 없다")
    board = "".join([problem(dct(d.get("problem"))), research(dct(d.get("research"))),
                     personas(dct(d.get("personas"))), journey(dct(d.get("journey"))),
                     solution(dct(d.get("solution"))), wrapup(dct(d.get("wrapup")))])
    heading = f'{d["name"]} 설계 캔버스'
    return (template.replace("{{TITLE}}", e(heading)).replace("{{HEADING}}", e(heading))
            .replace("{{SUBTITLE}}", e(d.get("subtitle", ""))).replace("{{BOARD}}", board))


def main(args):
    out_dir = OUTPUT
    if "--out" in args:  # 시험용: 다른 폴더에 쓴다
        i = args.index("--out")
        out_dir = pathlib.Path(args[i + 1]).resolve()
        args = args[:i] + args[i + 2:]
    template = TEMPLATE.read_text(encoding="utf-8")
    out_dir.mkdir(parents=True, exist_ok=True)
    files = [pathlib.Path(p) for p in args] or sorted(SOURCE.glob("*.json"))
    failed = 0
    for src in files:
        try:
            d = json.loads(src.read_text(encoding="utf-8"))
            if not isinstance(d, dict):
                raise ValueError("맨 바깥이 { } 객체가 아니다")
            project = d.get("project") or src.stem
            out = out_dir / f"canvas-{project}.html"
            out.write_text(page(d, template), encoding="utf-8")
            print(f"✓ {out}")
        except Exception as err:  # 한 파일이 깨져도 나머지는 만든다
            failed += 1
            print(f"✕ {src.name}: {err}", file=sys.stderr)
    return 1 if failed else 0


if __name__ == "__main__":
    # 인자로 JSON 경로를 주면 그것만, 없으면 scripts/canvases/*.json 전부. --out <폴더> 로 다른 곳에 쓴다.
    sys.exit(main(sys.argv[1:]))
