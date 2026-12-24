#!/usr/bin/env python3
"""소통 기록 — 허브 마케팅팀 ▸ 소통 칸이 읽는 <Auto>/docs/sns-log.json 을 고친다.

    scripts/sns-log.py add 대화.json     대화를 더하거나 이어 붙인다(같은 말은 주소로 알아본다). 한국어 뜻은 저절로 붙는다
    scripts/sns-log.py skip <주소>...    그 말에는 답하지 않아도 된다고 적는다(인사 · 답이 끝난 말)
    scripts/sns-log.py fill              뜻이 빠진 말에 이어서 붙인다
    scripts/sns-log.py list              아직 답 안 한 말

대화 하나의 모양 (add 에 주는 배열의 원소, 말한 순서대로):
    {"channel": "스레드", "mine": true, "messages": [
        {"who": "lee25_ios", "me": true, "text": "원문", "date": "2026-12-24T09:40", "url": "https://…"},
        {"who": "someone", "me": false, "text": "댓글 원문", "date": "…(한국 시각)", "url": "https://…"}]}
    channel 은 스레드 · X. mine 은 내가 올린 글인가(남의 글에 단 댓글이면 false — 첫 말은 그 원글).
    이미 있는 대화면 그 안의 말 하나와 새 말만 주어도 된다 — 새 말은 앞에 적힌 말 바로 뒤에 들어간다.

받은 댓글은 threads.com/activity/replies 와 x.com/notifications/mentions 에 모여 있다.
프로필에 뜨는 답글 수는 늦게 바뀌니 믿지 않는다.
"""
import json, os, subprocess, sys
from datetime import date

PATH = os.path.expanduser("~/Documents/workspace/Auto/docs/sns-log.json")
TRANSLATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sns-translate.swift")
CHANNELS = ("스레드", "X")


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
        assert talk["channel"] in CHANNELS, f"채널은 {CHANNELS} 중 하나"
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
