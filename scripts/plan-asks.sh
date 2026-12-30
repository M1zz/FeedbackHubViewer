#!/bin/zsh
#
# 경영기획실이 조사시킬 일 — 이번 주 계획 가운데 고칠 일(빨간 표시)을 JSON 으로.
#   scripts/plan-asks.sh
# 허브를 화면 없이 한 번 띄워 계획 칸과 같은 셈으로 뽑는다(`PlanAsks+CommandLine.swift`).
# 소스가 빌드보다 새것이면 먼저 빌드한다. 사용자가 Xcode 에서 띄운 허브는 건드리지 않는다.
set -e
cd "$(dirname "$0")/.."
APP=build/Build/Products/Debug-Production/FeedbackHubViewer.app/Contents/MacOS/FeedbackHubViewer
if [[ ! -x $APP || -n "$(find FeedbackHubViewer -name '*.swift' -newer $APP -print -quit)" ]]; then
    xcodebuild -project FeedbackHubViewer.xcodeproj -scheme "FeedbackHubViewer (Production)" \
        -destination 'platform=macOS' -derivedDataPath build build > /tmp/plan-asks-build.log 2>&1 \
        || { echo "빌드 실패 — /tmp/plan-asks-build.log" >&2; exit 1; }
fi
# JSON 은 "# 조사시킬 일" 과 "# 끝" 사이 — 그 밖은 앱이 찍는 로그다.
$APP -NSAppSleepDisabled YES -ApplePersistenceIgnoreState YES --dump-plan-asks 2>/dev/null | sed -n '/^# 조사시킬 일/,/^# 끝/p' | sed '1d;$d'
