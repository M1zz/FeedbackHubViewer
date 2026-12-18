#!/bin/zsh
# 보고서에서 사용자가 고른 것 — 허브 ▸ 보고서의 버튼으로 고른 것(맥 허브가 남긴 값)을 읽는다.
# Claude 는 아침 보고 · 일을 시작할 때 이것을 보고 고른 대로 일한다. 같은 결정을 다시 묻지 않는다.
#   scripts/report-decisions.sh          고른 것 모두, 새것부터
plist=~/Library/Containers/com.Ysoup.FeedbackHubViewer.prod/Data/Library/Preferences/com.Ysoup.FeedbackHubViewer.prod.plist
python3 - "$plist" <<'PY'
import json, plistlib, sys
try:
    data = plistlib.load(open(sys.argv[1], "rb")).get("reports.decisions")
except FileNotFoundError:
    data = None
if not data:
    print("고른 것 없음"); sys.exit()
for c in sorted(json.loads(data).values(), key=lambda c: c["decidedAt"], reverse=True):
    print(f"{c['decidedAt']} · {c['team']} · {c['app']} → {c['option']}")
PY
