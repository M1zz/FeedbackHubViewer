#!/bin/zsh
# 보고서에서 사용자가 고른 것 — 허브 ▸ 보고서의 버튼으로 고른 것(맥 허브가 남긴 값)을 읽는다.
# 고르면 Claude 가 바로 그 일을 한다(사용자, 2026-12-18): Claude 세션이 몇 분마다 --new 를 보고,
# 새로 고른 것이 있으면 그 일을 하고 --done 으로 표시한다. 같은 결정을 다시 하지 않는다.
#   scripts/report-decisions.sh            고른 것 모두, 새것부터
#   scripts/report-decisions.sh --new      아직 하지 않은 것만 (없으면 아무것도 찍지 않는다)
#   scripts/report-decisions.sh --done <키>  했다고 표시한다 (키는 --new 줄 맨 앞)
plist=~/Library/Containers/com.Ysoup.FeedbackHubViewer.prod/Data/Library/Preferences/com.Ysoup.FeedbackHubViewer.prod.plist
done_file=~/.claude/report-decisions-done.json
python3 - "$plist" "$done_file" "$@" <<'PY'
import hashlib, json, os, plistlib, sys
plist, done_file, args = sys.argv[1], sys.argv[2], sys.argv[3:]
done = json.load(open(done_file)) if os.path.exists(done_file) else {}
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
    key = hashlib.sha1(f"{item_id}|{c['index']}".encode()).hexdigest()[:10]
    if new_only:
        if key in done:
            continue
        print(f"{key} | {c['report']} · {c['team']} · {c['app']}\n   무슨 일: {c['what']}\n   고른 것: {c['option']}")
    else:
        print(f"{c['decidedAt']} · {c['team']} · {c['app']} → {c['option']}{'  (함)' if key in done else ''}")
PY
