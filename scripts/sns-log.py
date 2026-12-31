#!/usr/bin/env python3
"""소통 기록 — 허브 마케팅팀 ▸ 소통 칸이 읽는 <Auto>/docs/sns-log.json 을 고친다.

    scripts/sns-log.py add 대화.json     대화를 더하거나 이어 붙인다(같은 말은 주소로 알아본다). 한국어 뜻은 저절로 붙는다
    scripts/sns-log.py skip <주소>...    그 말에는 답하지 않아도 된다고 적는다(인사 · 답이 끝난 말)
    scripts/sns-log.py fill              뜻이 빠진 말에 이어서 붙인다
    scripts/sns-log.py act <날짜> <곳> <종류> <내용> [주소]   글 · 댓글이 아닌 활동 한 줄 (팔로우 · 좋아요 · 정리)
    scripts/sns-log.py sync              인스타 · 유튜브 · 예약(marketing-seed.json), 블로그(maker-notes-shared.txt), 콜드메일을 활동에 옮긴다
    scripts/sns-log.py platform <곳> 칸=값 ...   그곳의 지금 상황 (followers=109 url=… state="초대 코드 기다림", 빈 값이면 지움)
    scripts/sns-log.py list              아직 답 안 한 말

대화 하나의 모양 (add 에 주는 배열의 원소, 말한 순서대로):
    {"channel": "스레드", "mine": true, "messages": [
        {"who": "lee25_ios", "me": true, "text": "원문", "date": "2026-12-24T09:40", "url": "https://…"},
        {"who": "someone", "me": false, "text": "댓글 원문", "date": "…(한국 시각)", "url": "https://…"}]}
    channel 은 스레드 · X. mine 은 내가 올린 글인가(남의 글에 단 댓글이면 false — 첫 말은 그 원글).
    이미 있는 대화면 그 안의 말 하나와 새 말만 주어도 된다 — 새 말은 앞에 적힌 말 바로 뒤에 들어간다.

받은 댓글은 threads.com/activity/replies 와 x.com/notifications/mentions 에 모여 있다.
X · 스레드에 올라간 글은 대화에서 세니 act 로 적지 않는다. 하루 일이 끝나면 sync 와 platform 을 한 번씩.
프로필에 뜨는 답글 수는 늦게 바뀌니 믿지 않는다.
"""
import json, os, re, subprocess, sys
from datetime import date, datetime

PATH = os.path.expanduser("~/Documents/workspace/Auto/docs/sns-log.json")
TRANSLATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sns-translate.swift")
# 올린 글을 대화에서 세는 곳 — 나머지는 장부(sync)에서 온다.
CHANNELS = ("스레드", "X")
HERE = os.path.dirname(os.path.abspath(__file__))
SEED = os.path.join(HERE, "../FeedbackHubViewer/Marketing/marketing-seed.json")
SHARED = os.path.join(HERE, "../docs/maker-notes-shared.txt")
DOCS = os.path.dirname(PATH)
SITE = os.path.join(HERE, "../../../웹페이지/m1zz-site")
BLOGS = {"en": "Medium", "ko": "티스토리", "es": "dev.to", "ja": "note"}
PLACES = {"인스타그램 릴스": "인스타그램", "유튜브 쇼츠": "유튜브"}


def load():
    if os.path.exists(PATH):
        return json.load(open(PATH))
    return {"updated": "", "conversations": []}


def save(log):
    log["updated"] = date.today().isoformat()
    tmp = PATH + ".tmp"
    with open(tmp, "w") as f:
        json.dump(log, f, ensure_ascii=False, indent=1)
    os.replace(tmp, PATH)


def is_korean(text):
    letters = [c for c in text if c.isalpha()]
    return not letters or sum("가" <= c <= "힣" for c in letters) > len(letters) * 0.3


def waiting(talk):
    """내가 말한 뒤에 온 남의 말 가운데 바로 뒤에 내 답이 없는 것."""
    out, spoke = [], False
    messages = talk["messages"]
    for i, m in enumerate(messages):
        if m["me"]:
            spoke = True
        elif spoke and not m.get("skip") and not (i + 1 < len(messages) and messages[i + 1]["me"]):
            out.append(m)
    return out


def add(log, talks):
    fresh = 0
    for talk in talks:
        known = [p["name"] for p in log.get("platforms", [])]
        assert talk["channel"] in known, f"채널은 {known} 중 하나 (새 곳이면 platform 먼저)"
        assert talk["messages"], "말이 하나도 없다"
        for m in talk["messages"]:
            assert m["url"].startswith("https://") and len(m["date"]) == 16, f"주소 · 날짜를 확인: {m}"
        urls = {m["url"] for m in talk["messages"]}
        # 같은 원글에 댓글을 두 번 달 수 있으니 내 말이나 그 뒤의 말로 이어 붙일 대화를 찾는다.
        old = next((t for t in log["conversations"]
                    if any(m["url"] in urls for m in t["messages"][0 if t["mine"] else 1:])), None)
        if old is None:
            log["conversations"].append({"id": next((m["url"] for m in talk["messages"] if m["me"]), talk["messages"][0]["url"]),
                                         "channel": talk["channel"], "mine": talk["mine"], "messages": talk["messages"]})
            fresh += len(talk["messages"])
            continue
        at = 0
        for m in talk["messages"]:
            found = next((i for i, x in enumerate(old["messages"]) if x["url"] == m["url"]), None)
            if found is None:
                old["messages"].insert(at, m)
                fresh += 1
                at += 1
            else:
                at = found + 1
    return fresh


def draft(slug, lang):
    """만든 과정 글 초안 한 편 — 제목과 본문. 그림과 앱 주소는 바로 쓸 수 있게 채운다."""
    page = os.path.join(SITE, "notes/_content", slug + ".md")
    store = re.search(r"^store: (\S+)", open(page).read(), re.M) if os.path.exists(page) else None
    path = os.path.join(HERE, "../../../웹페이지/maker-notes", slug, lang + ".md")
    if not os.path.exists(path):
        return ""
    _, head, body = open(path).read().split("---\n", 2)
    title = re.search(r"^title: (.+)", head, re.M)[1]
    body = body.replace("{img}", f"https://m1zz.github.io/notes/{slug}/img")
    body = body.replace("{app}", f"https://apps.apple.com/app/id{store[1] if store else ""}?pt=121139664&ct=blog-{lang}&mt=8")
    return title + "\n\n" + body.strip()


def sync(log):
    """다른 장부에 이미 있는 활동을 옮긴다. auto 줄은 매번 새로 만들고, act 로 적은 줄은 그대로 둔다."""
    now = datetime.now().isoformat()[:16]
    rows = {}

    def put(when, channel, kind, text, url="", planned=False, body="", ko=""):
        """body 는 글 전문, ko 는 한국어판. 예약에 body 를 주면 '허브 예약' — 허브에서 읽고 복사해 직접 올린다."""
        rows[(when, channel, text)] = {"date": when, "channel": channel, "kind": kind, "text": text, "url": url,
                                       "planned": planned, "auto": True} | ({"body": body} if body else {}) \
            | ({"ko": ko} if body and ko and ko != body else {})

    for item in json.load(open(SEED)):
        about = item.get("angle", "")
        channel = PLACES.get(item["channel"], item["channel"])
        held = re.search(r"\[허브 예약 (\d{4}-\d\d-\d\d) (\d\d:\d\d)\]", about)
        booked = re.search(r"\[예약(?:됨|함)[: ]+(\d{4}-\d\d-\d\d) (\d\d:\d\d)", about)
        links = re.findall(r"https?://[^\s\])]+", item.get("postURL", "") + " " + about)
        url = links[0] if links else ""
        kind = "영상" if item.get("kind") == "video" or channel == "유튜브" or "릴스" in item["channel"] + about or "영상" in about[:40] else "글"
        if item["stage"] == "ready" and held:
            put("T".join(held.groups()), channel, kind, item["title"], planned=True, body=item["bodyEn"], ko=item["body"])
        elif item["stage"] == "ready" and booked:
            when = "T".join(booked.groups())
            if when > now or channel not in CHANNELS:
                put(when, channel, kind, item["title"], url, planned=True)
        elif item["stage"] == "posted" and channel not in CHANNELS:
            when = (item.get("postedAt") or item.get("plannedAt") or next(iter(re.findall(r"\d{4}-\d\d-\d\d", about)), ""))[:10]
            if when:
                put(when, channel, "내려간 글" if "내려간 글" in about else kind, item["title"], url,
                    body=item.get("bodyEn") or item.get("body", ""), ko=item.get("body", ""))

    titles = {}
    notes = os.path.join(DOCS, "maker-notes.json")
    if os.path.exists(notes):
        for app in json.load(open(notes))["apps"]:
            for topic in app["topics"]:
                version = topic.get("versions", {}).get("ko") or next(iter(topic.get("versions", {}).values()), {})
                titles[topic["slug"]] = version.get("title") or topic["topic"]
    noted = set()
    for line in open(SHARED):
        parts = [p.strip() for p in line.split(" | ")]
        if line.startswith("#") or len(parts) < 5:
            continue
        day, slug, lang, place, url = parts[:5]
        if lang == "ja":
            noted.add(slug)
        # 블로그 예약은 매일 22:30 에 나간다. note(일본어)만 그날 손으로 올린 뒤에 적는다.
        when = day if lang == "ja" else day + "T22:30"
        planned = lang != "ja" and when > now
        put(when, BLOGS.get(lang, lang) if place == "blog" else place, "블로그",
            titles.get(slug, slug), url, planned=planned,
            **({} if planned else {"body": draft(slug, lang), "ko": draft(slug, "ko")}))

    # 홈페이지 — 만든 과정 글은 앞머리의 날짜에, 사용법 글은 레포에 처음 들어온 날에 나갔다.
    for name in sorted(os.listdir(os.path.join(SITE, "notes/_content"))):
        if not name.endswith(".md"):  # 언어 폴더
            continue
        slug = name[:-3]
        head = open(os.path.join(SITE, "notes/_content", name)).read()
        day = re.search(r"^date: (\S+)", head, re.M)
        if day and day[1] >= "2026":
            # note 는 웹에 예약이 없다. 원글과 같은 날을 차례로 잡아 두고 글을 허브에 들고 있는다.
            ja, ko = draft(slug, "ja"), draft(slug, "ko")
            if ja and slug not in noted:
                put(day[1], "note", "블로그", titles.get(slug, slug), planned=True, body=ja, ko=ko)
            put(day[1], "홈페이지", "블로그", titles.get(slug, slug), f"https://m1zz.github.io/notes/ko/{slug}/", planned=day[1] > now[:10])
    added = subprocess.run(["git", "-C", SITE, "log", "--diff-filter=A", "--format=@%ad", "--date=short", "--name-only",
                            "--", "howto/_content"], capture_output=True, text=True, check=True).stdout
    day = ""
    for line in filter(None, added.splitlines()):
        path = os.path.join(SITE, line)
        if line[0] == "@":
            day = line[1:]
        elif os.path.exists(path) and "langs" in (guide := json.load(open(path))):
            slug = os.path.basename(line)[:-5]
            langs = guide["langs"]
            lang = "ko" if "ko" in langs else next(iter(langs))
            put(day, "홈페이지", "사용법 글", langs[lang]["title"], f"https://m1zz.github.io/howto/{lang}/{slug}/")

    for contact in json.load(open(os.path.join(DOCS, "cold-mail.json")))["contacts"]:
        if contact.get("sentAt"):
            put(contact["sentAt"], "메일", "메일", f"{contact['app']} 소개 — {contact['org'] or contact['name']}")

    kept = [a for a in log.get("activities", []) if not a.get("auto")]
    log["activities"] = sorted(kept + list(rows.values()), key=lambda a: a["date"], reverse=True)


def fill():
    """한국어가 아닌 말에 뜻(ko)을 붙인다. 한 문장에 1~2초라 20개씩 옮기고 그때마다 저장한다 — 끊겨도 이어서 하면 된다."""
    tried = set()
    while True:
        log = load()
        messages = [m for t in log["conversations"] for m in waiting(t)]
        messages += sorted((m for t in log["conversations"] for m in t["messages"]), key=lambda m: m["date"], reverse=True)
        todo = {m["url"]: m["text"] for m in messages
                if not m.get("ko") and m["url"] not in tried and not is_korean(m["text"])}
        if not todo:
            return
        urls = list(todo)[:20]
        tried.update(urls)
        run = subprocess.run(["swift", TRANSLATE], input=json.dumps([todo[u] for u in urls]), capture_output=True, text=True)
        if run.returncode != 0:
            sys.exit(f"뜻을 못 붙였다(원문은 저장됨): {run.stderr.strip()[-300:]}")
        meaning = dict(zip(urls, json.loads(run.stdout)))
        log = load()  # 옮기는 사이 다른 명령이 고쳤을 수 있다
        for t in log["conversations"]:
            for m in t["messages"]:
                if meaning.get(m["url"]):
                    m["ko"] = "\n".join(l for l in meaning[m["url"]].splitlines() if l.strip())
        save(log)
        print(f"뜻 {len(urls)}개 · 남은 것 {len(todo) - len(urls)}", flush=True)


def main(args):
    log = load()
    if args[:1] == ["add"] and len(args) == 2:
        count = add(log, json.load(open(args[1])))
        save(log)
        print(f"새 말 {count} · 대화 {len(log['conversations'])} · 답할 것 {sum(len(waiting(t)) for t in log['conversations'])}")
        fill()
    elif args[:1] == ["act"] and len(args) in (5, 6):
        row = dict(zip(("date", "channel", "kind", "text", "url"), args[1:] + [""]))
        rows = log.setdefault("activities", [])
        if row not in rows:
            rows.append(row)
        rows.sort(key=lambda a: a["date"], reverse=True)
        save(log)
    elif args == ["sync"]:
        sync(log)
        save(log)
        print(f"활동 {len(log['activities'])} · 예약 {sum(bool(a.get('planned')) for a in log['activities'])}")
    elif args[:1] == ["platform"] and len(args) > 2:
        rows = log.setdefault("platforms", [])
        row = next((r for r in rows if r["name"] == args[1]), None)
        if row is None:
            row = {"name": args[1]}
            rows.append(row)
        for pair in args[2:]:
            key, value = pair.split("=", 1)
            assert key in ("followers", "url", "state"), "칸은 followers · url · state"
            row.pop(key, None)
            if value:
                row[key] = int(value) if key == "followers" else value
        save(log)
    elif args == ["fill"]:
        fill()
    elif args[:1] == ["skip"] and len(args) > 1:
        left = set(args[1:])
        for talk in log["conversations"]:
            for m in talk["messages"]:
                if m["url"] in left:
                    m["skip"] = True
                    left.discard(m["url"])
        save(log)
        if left:
            sys.exit(f"못 찾은 주소: {' '.join(left)}")
    elif args == ["list"]:
        for talk in log["conversations"]:
            for m in waiting(talk):
                print(f"{m['date'][:10]} {talk['channel']} @{m['who']}\n  {m['text']}\n  {m.get('ko', '')}\n  {m['url']}\n")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
