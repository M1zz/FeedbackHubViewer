#!/bin/zsh
# 보고서에서 사용자가 고른 것 — 허브 ▸ 보고서의 버튼으로 고른 것(맥 허브가 남긴 값)을 읽는다.
# 고르면 Claude 가 바로 그 일을 한다(사용자, 2026-12-18): Claude 세션이 몇 분마다 --new 를 보고,
# 새로 고른 것이 있으면 그 일을 하고 --done 으로 표시한다. 같은 결정을 다시 하지 않는다.
#   scripts/report-decisions.sh            고른 것 모두, 새것부터
#   scripts/report-decisions.sh --new      아직 하지 않은 것만 (없으면 아무것도 찍지 않는다)
#   scripts/report-decisions.sh --done <키>  맡았다고 표시한다 (키는 --new 줄 맨 앞) — 다시 시작하지 않게
#   scripts/report-decisions.sh --finish <키> "결과 한 줄"  끝내고 확인했다 — 허브 보고서가 취소선을 긋는다
#       (<Auto>/docs/report-outcomes.json). Claude 쪽 일이 끝나고 확인했을 때만. 실기기 확인처럼 남은 것은 결과 줄에 적는다.
plist=~/Library/Containers/com.Ysoup.FeedbackHubViewer.prod/Data/Library/Preferences/com.Ysoup.FeedbackHubViewer.prod.plist
done_file=~/.claude/report-decisions-done.json
python3 - "$plist" "$done_file" "$@" <<'PY'
import hashlib, json, os, plistlib, sys
plist, done_file, args = sys.argv[1], sys.argv[2], sys.argv[3:]
done = json.load(open(done_file)) if os.path.exists(done_file) else {}
def key_of(item_id, c):
    return hashlib.sha1(f"{item_id}|{c['index']}".encode()).hexdigest()[:10]
if args[:1] == ["--finish"]:
    from datetime import date
    raw = plistlib.load(open(plist, "rb")).get("reports.decisions")
    choices = json.loads(raw) if raw else {}
    item_id = next((i for i, c in choices.items() if key_of(i, c) == args[1]), None)
    assert item_id, f"없는 키: {args[1]}"
    out = os.path.expanduser("~/Documents/workspace/Auto/docs/report-outcomes.json")
    data = json.load(open(out)) if os.path.exists(out) else {"items": {}}
    data["items"][item_id] = {"result": args[2], "at": date.today().isoformat()}
    json.dump(data, open(out, "w"), ensure_ascii=False, indent=1)
    done[args[1]] = True
    json.dump(done, open(done_file, "w"), ensure_ascii=False)
    print(f"처리됨: {choices[item_id]['app']} → {args[2]}")
    sys.exit()
if args[:1] == ["--done"]:
    done[args[1]] = True
    json.dump(done, open(done_file, "w"), ensure_ascii=False)
    sys.exit()
try:
    raw = plistlib.load(open(plist, "rb")).get("reports.decisions")
except FileNotFoundError:
    raw = None
choices = json.loads(raw) if raw else {}
new_only = args[:1] == ["--new"]
if not choices and not new_only:
    print("고른 것 없음")
for item_id, c in sorted(choices.items(), key=lambda kv: kv[1]["decidedAt"], reverse=True):
    key = key_of(item_id, c)
    if new_only:
        if key in done:
            continue
        print(f"{key} | {c['report']} · {c['team']} · {c['app']}\n   무슨 일: {c['what']}\n   고른 것: {c['option']}")
    else:
        print(f"{key} | {c['decidedAt']} · {c['team']} · {c['app']} → {c['option']}{'  (맡음)' if key in done else ''}")
PY
