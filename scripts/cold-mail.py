#!/usr/bin/env python3
"""콜드메일 목록 — 허브 마케팅팀 ▸ 콜드메일 칸이 읽는 <Auto>/docs/cold-mail.json 을 고친다.

    scripts/cold-mail.py add 후보.json        받는 사람을 더한다(이미 있는 사람이면 앱이 달라도 건너뜀)
    scripts/cold-mail.py set <id> 칸=값 ...   한 사람의 칸을 고친다 (stage=보냄 sentAt=2026-12-18 …)
    scripts/cold-mail.py list [단계]          지금 목록
    scripts/cold-mail.py next [--all]        (--all: 하루에 다 — 부를 때마다 60% 확률) 지금 한 통 보낼 차례면 "id gmailDraft" 를, 아니면 아무것도 찍지 않는다

next — 사용자가 "봇 차단 안 될 만큼, 비규칙적으로" 라고 정했다(2026-12-18). 하루에 보낼 수는 날짜마다
2~5통 사이에서 달라지고, 9시~21시 사이 매시간 남은 몫 / 남은 시간 확률로 한 통씩만 보낸다.

받는 사람 하나의 모양 (add 에 주는 배열의 원소):
    {"app": "장표스냅", "name": "", "org": "매체", "role": "편집자", "email": "공개된 주소", "contactURL": "",
     "country": "US", "lang": "en", "segment": "리뷰어", "why": "왜 이 사람인가 한 줄",
     "evidence": [{"url": "그 사람이 이 문제 · 비슷한 앱을 다룬 글", "note": "무엇을 했나 한 줄"}]}

들어오지 못하는 것 — 근거 없는 사람이 섞이지 않게:
    · 근거(evidence)가 없거나 주소가 http 로 시작하지 않으면
    · 메일 주소도 연락 양식도 없으면
    · 한국(KR) 받는 사람이 기자 · 편집자가 아니면 (한국은 광고 메일에 사전 동의가 필요하다)

단계: 찾음 → 초안 → 보냄 → 답장 → 소개됨 · 거절 · 그만.
한 사람에게는 평생 한 통만 — 앱이 달라도, 답장이 없어도 다시 보내지 않는다(사용자, 2026-12-19).
보내기는 사용자가 목록을 보고 허락한 뒤에만 한다. **보내기 직전에** stage=보냄 을 먼저 적고(sentAt 은 저절로),
이 명령이 거절하면 보내지 않는다. 그래야 두 세션이 함께 보내도 한 통만 나간다. 보내기에 실패하면 stage=초안 으로 되돌린다.
"""
import hashlib, json, os, sys
from datetime import date

PATH = os.path.expanduser("~/Documents/workspace/Auto/docs/cold-mail.json")
STAGES = ["찾음", "초안", "보냄", "답장", "소개됨", "거절", "그만"]
PRESS = ("기자", "편집", "editor", "reporter", "journalist", "writer", "작가")

STRATEGY = {
    "goal": "근거 있는 사람에게만, 한 사람에 한 통 — 비슷한 앱이나 그 문제를 이미 다룬 사람이 다음 글에 내 앱을 넣게",
    "segments": [
        {"name": "리뷰어 · 기자 · 뉴스레터", "evidence": "지난 12개월 안에 비슷한 앱(경쟁 앱)이나 이 앱이 푸는 문제를 다룬 글을 쓴 사람. 근거 = 그 글 주소"},
        {"name": "앱 소식 · 큐레이션", "evidence": "신규 · 할인 앱을 소개하는 곳 중 비슷한 앱을 실제로 소개한 곳. 스토어 유입에서 이미 사람을 보내 준 곳(AppRaven · 什么值得买 · 텔레그램 채널)이 먼저"},
        {"name": "그 문제를 다루는 직업 · 기관", "evidence": "대학 학습 지원실 · 발표 코치 · 교사 도구 큐레이터처럼 공개 글에서 이 문제의 도구를 추천한 곳. 근거 = 그 추천 글"},
    ],
    "rules": [
        "근거(그 사람이 공개된 곳에서 이 문제나 비슷한 앱을 다룬 글)가 없으면 목록에 넣지 않는다",
        "업무용으로 공개된 주소 · 연락 양식만 쓴다. 주소를 짐작해 만들지 않는다",
        "개인 소비자에게는 보내지 않는다. 한국 받는 사람은 기자 · 편집자에게 소식 제보만 (광고 메일은 사전 동의가 필요하다)",
        "한 통에 한 사람, 첫 줄은 그 사람의 글 이야기. 앱은 한 문장, 링크는 캠페인 표시(ct=mail-<앱>)를 단다",
        "한 사람에게는 평생 한 통만 — 앱이 달라도, 답장이 없어도 다시 보내지 않는다. 끝에 '원치 않으면 답장 한 줄이면 다시 보내지 않겠다' 를 적는다",
        "보내기는 사용자가 이 칸에서 목록을 본 뒤 허락할 때만. 하루 5통 넘게 보내지 않는다",
    ],
}


def load():
    if os.path.exists(PATH):
        return json.load(open(PATH))
    return {"updated": "", "strategy": STRATEGY, "contacts": []}


def save(data):
    data["updated"] = date.today().isoformat()
    data["strategy"] = STRATEGY
    os.makedirs(os.path.dirname(PATH), exist_ok=True)
    with open(PATH, "w") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)


def check(c):
    for key in ("app", "org", "segment", "why", "evidence"):
        assert c.get(key), f"{key} 가 비었다: {c.get('org')}"
    assert c.get("email") or c.get("contactURL"), f"메일 주소도 연락 양식도 없다: {c['org']}"
    assert all(e.get("url", "").startswith("http") and e.get("note") for e in c["evidence"]), f"근거 주소가 이상하다: {c['org']}"
    if c.get("country") == "KR":
        assert any(w in (c.get("role", "") + c.get("segment", "")).lower() for w in PRESS), f"한국은 기자 · 편집자만: {c['org']}"


def same_person(a, b):
    """주소가 같거나, 같은 곳의 같은 이름이면 한 사람이다."""
    def norm(c, k):
        return (c.get(k) or "").strip().lower().rstrip("/")
    return any(norm(a, k) and norm(a, k) == norm(b, k) for k in ("email", "contactURL")) \
        or bool(norm(a, "name") and (norm(a, "name"), norm(a, "org")) == (norm(b, "name"), norm(b, "org")))


def add(path):
    data = load()
    added = 0
    for c in json.load(open(path)):
        check(c)
        key = (c["app"], c.get("email") or c.get("contactURL"))
        if any(same_person(c, old) for old in data["contacts"]):
            print(f"건너뜀 — 이미 있는 사람: {c.get('name') or c['org']}")
            continue
        c = {"name": "", "role": "", "email": "", "contactURL": "", "country": "", "lang": "en", **c}
        c["id"] = hashlib.sha1("|".join(key).encode()).hexdigest()[:10]
        c.setdefault("stage", "찾음")
        assert c["stage"] in STAGES
        data["contacts"].append(c)
        added += 1
    save(data)
    print(f"{added}명 더함 — 모두 {len(data['contacts'])}명")


def set_fields(cid, pairs):
    data = load()
    c = next((c for c in data["contacts"] if c["id"] == cid), None)
    assert c, f"없는 id: {cid}"
    for pair in pairs:
        k, v = pair.split("=", 1)
        if k == "stage":
            assert v in STAGES, f"단계는 {STAGES}"
            if v == "보냄":
                before = next((o for o in data["contacts"] if o.get("sentAt") and same_person(c, o)), None)
                if before:
                    sys.exit(f"거절 — {before['sentAt']} 에 이미 보낸 사람이다. 보내지 않는다: {c['name'] or c['org']}")
                c["sentAt"] = date.today().isoformat()
            elif v in ("찾음", "초안"):
                c.pop("sentAt", None)
        c[k] = v
    save(data)
    print(f"{cid} {c['org']} → {c['stage']}")


def show(stage=None):
    for c in load()["contacts"]:
        if stage and c["stage"] != stage:
            continue
        print(f"{c['id']} | {c['stage']} | {c['app']} | {c['org']} | {c['email'] or c['contactURL']}")


def next_all():
    """하루에 다 보내기 — 시간 · 하루 몫 없이, 부를 때마다 60% 확률로 한 통."""
    import random
    queue = [c for c in load()["contacts"] if c["stage"] == "초안" and c.get("gmailDraft") and not c.get("sentAt")]
    if queue and random.random() < 0.6:
        c = random.choice(queue)
        print(c["id"], c["gmailDraft"])


def next_up():
    import random
    from datetime import datetime
    now = datetime.now()
    today = now.date().isoformat()
    data = load()
    queue = [c for c in data["contacts"] if c["stage"] == "초안" and c.get("gmailDraft") and not c.get("sentAt")]
    if not queue or not 9 <= now.hour <= 21:
        return
    cap = random.Random(today).randint(2, 5)
    sent = sum(1 for c in data["contacts"] if c.get("sentAt") == today)
    if sent >= cap or any(c.get("sentAt") == today and c.get("sentHour") == str(now.hour) for c in data["contacts"]):
        return
    if random.random() < (cap - sent) / (22 - now.hour):
        c = random.choice(queue)
        print(c["id"], c["gmailDraft"])


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "add":
        add(sys.argv[2])
    elif cmd == "next":
        next_all() if "--all" in sys.argv else next_up()
    elif cmd == "set":
        set_fields(sys.argv[2], sys.argv[3:])
    else:
        show(sys.argv[2] if len(sys.argv) > 2 else None)
