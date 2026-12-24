#!/usr/bin/env python3
"""예약한 홍보 글 장부. 글은 스레드 · X · 인스타 웹에서 예약해 두고 marketing-seed.json 에 '[예약됨 날짜 시각]' 으로 적는다.

  sns-queue.py --add queue.json   예약한 글을 장부에 적는다 ([{channel, project, title, date, time, text}])
  sns-queue.py                    예약 시각이 지난 글을 '올림' 으로 바꾼다 (밤 10시 작업이 부른다)
"""
import json, re, sys, uuid
from datetime import datetime
from pathlib import Path

SEED = Path(__file__).resolve().parent.parent / "FeedbackHubViewer/Marketing/marketing-seed.json"
seed = json.loads(SEED.read_text())
before = json.dumps(seed)

if sys.argv[1:2] == ["--add"]:
    have = {x["id"] for x in seed}
    for q in json.loads(Path(sys.argv[2]).read_text()):
        i = str(uuid.uuid5(uuid.NAMESPACE_URL, f'{q["channel"]}|{q["project"]}|{q["date"]}|{q["time"]}'))
        if i not in have:
            seed.append({"id": i, "project": q["project"], "kind": "post", "channel": q["channel"], "title": q["title"],
                         "angle": f'[예약됨 {q["date"]} {q["time"]}]' + q.get("note", ""), "plannedAt": q["date"] + "T00:00:00Z",
                         "stage": "ready", "body": "", "bodyEn": q["text"]})
out = 0
for x in seed:
    m = re.match(r"\[예약됨 (\S+ \S+)\]", x.get("angle") or "")
    if m and x["stage"] == "ready" and datetime.fromisoformat(m[1]) < datetime.now():
        x["stage"], x["angle"], out = "posted", x["angle"].replace("[예약됨", "[예약대로 올라감", 1), out + 1
if json.dumps(seed) != before:
    SEED.write_text(json.dumps(seed, ensure_ascii=False, indent=1) + "\n")
print("올라감", out, "· 예약 남음", sum((x.get("angle") or "").startswith("[예약됨") for x in seed))
