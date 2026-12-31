#!/bin/zsh
#
# 아침 보고의 재료 — 부서마다 손볼 것이 선 앱과 지난 24시간에 새로 들어온 것.
#
#   scripts/daily-report.sh                    # 지난 24시간
#   scripts/daily-report.sh --report-hours 72  # 주말을 건넜으면
#
# 허브를 화면 없이 한 번 띄워 사이드바와 같은 셈으로 뽑는다(`DailyReport.swift`, 10초쯤).
# 소스가 빌드보다 새것이면 먼저 빌드한다. 사용자가 Xcode 에서 띄운 허브는 건드리지 않는다.
#
# 이것은 재료다. 보고서는 이 재료를 읽고 쓴다 — 쓰는 법:
#   · 부서별로, 그 안에서 앱 · 항목 하나씩.
#   · 앱은 재료 맨 위에 적힌 상위 7개(한 달 사용 순)만 다룬다.
#   · 결정할 만한 것만. 숫자를 옮겨 적는 줄("유입이 10% 줄었다")은 보고가 아니다.
#   · 작은 수의 변화는 말하지 않는다 — 10명 이상 · 20% 이상 움직인 것만, 앞 숫자가 20 아래면 % 를 쓰지 않는다
#     (1명 → 3명은 "200% 증가" 가 아니다). 허브의 기준은 `MeaningfulChange`.
#   · 항목마다 무슨 일인지 한 줄 → 할 수 있는 선택지 2~3개와 권하는 것 하나.
#   · 할 말이 없는 부서는 "특이 없음" 한 줄. 전체는 한 화면에 읽히게.
#   · 일간은 어제(--report-hours 는 어제 0시부터), 주간은 지난 7일(--report-hours 168).
#   · 쓴 보고서는 scripts/team-report.py 로 허브의 경영기획실 ▸ 보고서에 쌓는다.
#
set -e
cd "$(dirname "$0")/.."
APP=build/Build/Products/Debug-Production/FeedbackHubViewer.app/Contents/MacOS/FeedbackHubViewer
if [[ ! -x $APP || -n "$(find FeedbackHubViewer -name '*.swift' -newer $APP -print -quit)" ]]; then
    xcodebuild -project FeedbackHubViewer.xcodeproj -scheme "FeedbackHubViewer (Production)" \
        -destination 'platform=macOS' -derivedDataPath build build > /tmp/daily-report-build.log 2>&1 \
        || { echo "빌드 실패 — /tmp/daily-report-build.log" >&2; exit 1; }
fi
# 재료는 "# 끝" 까지 — 그 뒤는 앱이 끝나며 찍는 로그다.
# `--dump-report` 는 맨 뒤에 둔다. 앞에 두면 macOS 가 그 뒤의 `--report-hours` 를 그 값으로 삼키고, 남은 숫자("25")를
# 열 파일로 받아들여 기본 창을 띄우지 않는다 — 창이 없으면 재료 뽑기가 시작되지 않아 끝없이 서 있었다(2026-12-31).
# 예약 작업처럼 뒤에서 뜰 때 잠들지 않게 -NSAppSleepDisabled, 지난번 창 상태에 기대지 않게 -ApplePersistenceIgnoreState.
$APP -NSAppSleepDisabled YES -ApplePersistenceIgnoreState YES "$@" --dump-report 2>/dev/null | sed '/^# 끝/q'
