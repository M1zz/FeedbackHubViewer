#!/bin/zsh
# 배포 날 — 허브 '배포' 탭 캘린더(2주에 한 앱 하루)에서 오늘 앱을 찾아,
# Claude 가 ~/CLAUDE.md '배포 실행' 규칙대로 확인하고 DeployBar 로 심사 제출까지 낸다.
#
# launchd(com.leeo.deploy-day) 가 매일 밤 10시에 부른다. 하루에 한 번만 돈다(잠자다 깨어나도 다시 안 돈다).
#   scripts/deploy-day.sh          오늘 앱 배포
#   scripts/deploy-day.sh --dry    오늘 앱이 무엇인지만
#
# 자리 계산은 DeployCalendar.swift 와 같다: 기준 2026-11-16, 14일 주기, 자리는 허브가
# `deploy-calendar-daily`(번들ID<TAB>자리) 에 남긴 것.
set -u
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export LANG=ko_KR.UTF-8

today=$(date +%F)
days=$(( ( $(date -j -f %F "$today" +%s) - $(date -j -f %F 2026-11-16 +%s) ) / 86400 ))
slot=$(( (days % 14 + 14) % 14 ))
bundle=$(defaults export com.Ysoup.FeedbackHubViewer - 2>/dev/null \
  | plutil -extract deploy-calendar-daily raw -o - - 2>/dev/null \
  | awk -F'\t' -v s="$slot" '$2 == s { print $1; exit }')

if [[ ${1:-} == --dry ]]; then
  echo "$today · 자리 $slot · ${bundle:-쉬는 날}"; exit 0
fi

logs=~/Library/Logs/deploy-day; mkdir -p $logs
log=$logs/$today.log
[[ -e $log ]] && exit 0          # 오늘 이미 돌았다
notify() { osascript -e "display notification \"$2\" with title \"$1\" sound name \"Glass\"" }

if [[ -z $bundle ]]; then
  echo "$today · 자리 $slot · 쉬는 날" > $log; exit 0
fi

cd ~   # ~/CLAUDE.md 가 읽히게
claude -p --dangerously-skip-permissions > $log 2>&1 <<EOF
오늘($today)은 허브 배포 캘린더에서 번들 ID \`$bundle\` 앱의 배포 날이다. 사람은 이 Mac 앞에 없다 — 끝까지 혼자 한다.

0. 먼저 지난 배포 날 결과(\`~/Library/Logs/deploy-day/\` 의 최근 로그)에 나온 앱이 출시됐는지
   \`/Applications/DeployBar.app/Contents/MacOS/DeployBar --ready\` 로 보고, 거절됐으면 이유를 한 줄 적는다.
1. \`$bundle\` 의 레포와 DeployBar 앱 이름(\`--ready\` 에 나온 그대로)을 찾는다. 레포에서 \`git pull --ff-only\`.
2. 지난 배포 뒤 바뀐 것이 없으면 배포하지 않고 "변경 없음" 으로 끝낸다.
3. ~/CLAUDE.md 의 '배포 실행' 0 · 0-1 (LeeoKit 최신 · 모든 플랫폼 빌드)과 '버전 번호' · '릴리즈 노트 작성 규칙'을 지킨다.
   릴리즈노트는 \`DeployBar --todo <앱>\` 의 다음 번호 절에 지난 배포 뒤 커밋을 사용자 말로, LOCALES 모든 언어로.
   레포에서 고칠 수 있는 막힘은 묻지 않고 고쳐 커밋 · 푸시한다 — 사용자가 이 배포를 맡겼다.
   단, 앱 기능 코드를 새로 쓰거나 바꾸지는 않는다. 그런 게 필요하면 배포하지 않고 이유를 남긴다.
4. \`DeployBar --deploy <앱>\` 를 돌려 끝 코드까지 본다(길면 한 시간). 무거운 일은 하나씩 — 빌드를 동시에 띄우지 않는다.
5. 맨 마지막 줄은 결과 한 줄만: "<앱> · v<버전> · 빌드 <n> · <결과> · <사람이 할 일 또는 없음>"
EOF

result=$(grep -v '^\s*$' $log | tail -1)
notify "배포 날 · $today" "${result:0:200}"
