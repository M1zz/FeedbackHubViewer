#!/bin/zsh
# 배포 날 — 허브 '배포' 탭 캘린더에서 오늘 앱과, 이번 주기에 배포 날이 지났는데 아직 안 나간 앱을 찾아,
# Claude 가 ~/CLAUDE.md '배포 실행' 규칙대로 확인하고 DeployBar 로 심사 제출까지 하나씩 낸다.
# 모든 앱이 2주에 한 번 나가도록 하루에 여러 앱이 자리를 갖는다(사용자, 2026-11-30). 배포는 하나씩 차례로.
#
# launchd(com.leeo.deploy-day, scripts/com.leeo.deploy-day.plist)가 매일 밤 10시에 `DeployBar --deploy-day` 로 부른다.
# zsh 를 바로 부르면 macOS 가 ~/Documents 를 막으므로 문서 폴더 권한이 있는 DeployBar 를 거친다.
# 하루에 한 번만 돈다(잠자다 깨어나도 다시 안 돈다).
#   scripts/deploy-day.sh          오늘 앱 배포
#   scripts/deploy-day.sh --dry    오늘 앱이 무엇인지만
#
# 자리 계산은 DeployCalendar.swift 와 같다: 기준 2026-11-16, 14일 주기, 자리는 허브가
# `deploy-calendar-daily`(번들ID<TAB>자리) 에 남긴 것. 읽는 허브는 사용자가 늘 보는 Xcode 판(…Viewer.prod)이다(사용자, 2026-12-24). 플랫폼이 여럿인 앱은 `번들ID#MAC_OS` 처럼 플랫폼마다 자리가 따로다.
set -u
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export LANG=ko_KR.UTF-8

# 내일 QA 할 목록(허브 배포 탭 QA 칩), 앱마다 플랫폼(품질 탭), QA 차례(QARotation 메인 · 서브)를 새로 만든다. 가볍다 - 파일만 읽는다.
if [[ ${1:-} != --dry ]]; then
  python3 "${0:A:h}/qa-todo.py" >/dev/null 2>&1
  python3 "${0:A:h}/app-platforms.py" >/dev/null 2>&1
  # 허브가 그리는 앱 로고 — 레포의 지금 아이콘(스토어보다 먼저). 아이콘을 바꾼 앱이 다음 날 허브에 보인다.
  python3 "${0:A:h}/app-icons.py" >/dev/null 2>&1
  # 사람이 QA 할 차례 — 결제 · 유입 순 메인 · 서브. 바뀌었을 때만 QARotation 레포에 올린다.
  python3 "${0:A:h}/qa-focus.py" >/dev/null 2>&1
  # 품질 탭 '내가 가꿀 것' — 기본 · 권장 피처(소스 · 스토어 영어 소개 · 소개 페이지를 다시 재어 몇 분), 낼 이유, 디자인 · 접근성 색, QA 체크, 커버리지.
  # 모두 읽기만 한다. 기기 테스트(device-qa.py)는 빌드하고 폰에 깔아 무거워 여기서 돌리지 않는다.
  python3 "${0:A:h}/service-maturity.py" --sync >/dev/null 2>&1
  python3 "${0:A:h}/buyer-odds.py" >/dev/null 2>&1
  python3 "${0:A:h}/design-audit.py" >/dev/null 2>&1
  python3 "${0:A:h}/qa-checklist.py" >/dev/null 2>&1
  python3 "${0:A:h}/test-coverage.py" >/dev/null 2>&1
  # 만든 과정 글 — 예약한 날짜가 된 글을 사이트 목록 · 검색에 공개한다(m1zz-site build_notes.py --queue 로 예약).
  ( cd "${0:A:h}/../../../웹페이지/m1zz-site" && git pull -q --ff-only && python3 scripts/build_notes.py && git add index.html feed.rss notes \
    && ! git diff --cached --quiet && git commit -qm "notes: 오늘 글 공개" && git push -q ) >/dev/null 2>&1
  python3 "${0:A:h}/maker-notes-board.py" >/dev/null 2>&1   # 오늘 블로그에 올라가는 글을 그림에
  # 예약해 둔 홍보 글 — 시각이 지난 것을 장부에 '올림' 으로 바꾸고 그 파일만 올린다.
  ( cd "${0:A:h}/.." && f=FeedbackHubViewer/Marketing/marketing-seed.json && git diff --quiet -- $f && python3 scripts/sns-queue.py \
    && ! git diff --quiet -- $f && git commit -qm "마케팅: 예약한 글 올라감" -- $f && git push -q ) >/dev/null 2>&1
  python3 "${0:A:h}/sns-log.py" sync >/dev/null 2>&1   # 허브 소통 칸 — 오늘 올라간 것 · 남은 예약
  # 허브 성과 칸 — 모든 앱의 스토어 방문 · 다운로드를 받아 올린 글과 견준다(1분쯤).
  python3 "${0:A:h}/marketing-results.py" --fetch >/dev/null 2>&1
  # 맞춤형 제품 페이지 — 레포(docs/custom-pages)와 스토어가 다르면 맞추고 심사에 낸다. 앱이 심사 중이면
  # DeployBar 가 건드리지 않고 지나가니 다음 날 밤에 다시 본다. 바뀐 게 없으면 아무 일도 하지 않는다.
  mkdir -p ~/Library/Logs/custom-pages
  for d in ~/Documents/workspace/Auto/*/docs/custom-pages(N/); do
    /Applications/DeployBar.app/Contents/MacOS/DeployBar --cpp "${d:h:h:t}" --sync --submit
  done > ~/Library/Logs/custom-pages/$(date +%F).log 2>&1
  # 경쟁사 보고서 — 스스로 한 주(6일)에 한 번만 돈다. 허브 마케팅 ▸ 경쟁사.
  mkdir -p ~/Library/Logs/competitor-watch
  python3 "${0:A:h}/competitor-watch.py" >> ~/Library/Logs/competitor-watch/run.log 2>&1
fi

today=$(date +%F)
# 시각을 정오로 못 박는다 — 안 적으면 `date` 가 지금 시각을 채워, 두 번 부르는 사이 초가 넘어가면 하루가 밀렸다.
days=$(( ( $(date -j -f '%F %T' "$today 12:00:00" +%s) - $(date -j -f '%F %T' '2026-11-16 12:00:00' +%s) ) / 86400 ))
slot=$(( (days % 14 + 14) % 14 ))
slots=$(defaults export com.Ysoup.FeedbackHubViewer.prod - 2>/dev/null \
  | plutil -extract deploy-calendar-daily raw -o - - 2>/dev/null)
# 더 관리하지 않는 앱은 내지 않는다(허브 FeedbackStore.retiredProjects 와 같게).
slots=$(print -r -- "$slots" | grep -v -F -e com.devkoan.ScheduleDensityApp)
# 맥 · 비전 자리가 따로 있는 앱의 번들 ID 자리는 아이폰만의 날이다 — `#IOS` 를 붙여 그 플랫폼만 내게 한다.
slots=$(print -r -- "$slots" | awk -F'\t' '{ line[NR] = $0; split($1, k, "#"); if ($1 ~ /#/) split_app[k[1]] = 1 }
  END { for (i = 1; i <= NR; i++) { split(line[i], f, "\t"); print f[1] ((f[1] in split_app) ? "#IOS" : "") "\t" f[2] } }')
# 오늘 자리의 앱들 — 하루에 여럿일 수 있다(모든 앱이 2주에 한 번 나가게).
bundle=$(print -r -- "$slots" | awk -F'\t' -v s="$slot" '$2 == s { print $1 }' | paste -sd' ' -)
# 이번 주기에서 오늘보다 앞 자리의 앱 — 놓쳤으면 오늘 함께 낸다
earlier=$(print -r -- "$slots" | awk -F'\t' -v s="$slot" '$2 != "" && $2 < s { print $2 "\t" $1 }' | sort -n | cut -f2 | paste -sd' ' -)
cycle_start=$(date -j -v-${slot}d -f %F "$today" +%F)
# 2주 배포는 11-30 주기부터 — 그 전 주기의 '놓침' 은 정하기 전 일이라 따라잡지 않는다.
[[ $cycle_start < 2026-11-30 ]] && earlier=""

if [[ ${1:-} == --dry ]]; then
  echo "$today · 자리 $slot · 오늘: ${bundle:-쉬는 날} · 놓쳤으면 함께: ${earlier:-없음}"; exit 0
fi

logs=~/Library/Logs/deploy-day; mkdir -p $logs
log=$logs/$today.log
[[ -e $log ]] && exit 0          # 오늘 이미 돌았다
# 글은 인자로 넘긴다 — 결과 글에 따옴표가 있으면 AppleScript 문장이 깨져 알림이 안 떴다.
notify() { osascript -e 'on run argv' -e 'display notification (item 2 of argv) with title (item 1 of argv) sound name "Glass"' -e 'end run' -- "$1" "$2" >/dev/null }

# 토요일 밤에는 배포가 다 끝난 뒤(쉬는 날이어도) 품질 탭 '기기 테스트' 를 모든 앱에 다시 잰다(사용자, 2026-12-11).
# 빌드 · 설치를 하니 몇 시간 걸린다 — 배포와 겹치지 않게 맨 끝에, 앱 하나씩 차례로.
# 아이폰은 선으로 이어진(connected) 실기기 중 가장 새 모델. 없으면 device-qa.py 가 시뮬레이터로 돈다.
weekly_device_qa() {
  [[ $(date +%u) == 6 ]] || return
  local qa=~/Library/Logs/device-qa; mkdir -p $qa
  [[ -e $qa/$today.log ]] && return
  local udid=$(xcrun devicectl list devices 2>/dev/null | awk '/ connected / && /physical/' \
    | sed -nE 's/.* ([0-9A-F]{8}-[0-9A-F]{16}) .*\(iPhone([0-9]+),([0-9]+)\).*/\2 \3 \1/p' \
    | sort -k1,1n -k2,2n | tail -1 | cut -d' ' -f3)
  python3 "${0:A:h}/device-qa.py" ${udid:+--device $udid} > $qa/$today.log 2>&1
  python3 "${0:A:h}/test-coverage.py" >/dev/null 2>&1
  notify "기기 테스트 · $today" "$(grep -c '결과: 빌드 O · 켜짐 True' $qa/$today.log)곳 켜짐 · 로그 ~/Library/Logs/device-qa/$today.log"
}
trap weekly_device_qa EXIT

if [[ -z $bundle && -z $earlier ]]; then
  echo "$today · 자리 $slot · 쉬는 날" > $log; exit 0
fi

cd ~   # ~/CLAUDE.md 가 읽히게
claude -p --dangerously-skip-permissions > $log 2>&1 <<EOF
오늘($today)은 허브 배포 캘린더에서 번들 ID \`${bundle:-없음}\` 앱들의 배포 날이다(여럿이면 공백으로 나뉜다). 사람은 이 Mac 앞에 없다 — 끝까지 혼자 한다.
배포는 하루에 여러 개 해도 된다. 이번 주기(시작 $cycle_start)에 배포 날이 이미 지난 앱 \`${earlier:-없음}\` 중
이번 주기에 아직 안 나간 앱(레포의 \`deploy-*\` 태그 날짜가 $cycle_start 보다 앞이고, 심사 중도 아닌 앱)이 있으면 그 앱들도 오늘 낸다.
번들 ID 뒤에 \`#IOS\` · \`#MAC_OS\` · \`#VISION_OS\` 가 붙은 것은 **그 플랫폼만의** 배포 날이다(심사 속도가 달라 날을 갈랐다, 사용자 2026-12-23).
그런 것은 \`--platform ios|macos|visionos\` 를 붙여 그 플랫폼만 내고, 같은 앱의 다른 플랫폼은 제 날에 맡긴다.
\`deploy-*\` 태그는 플랫폼을 가리지 않으므로, 이번 주기에 나갔는지 · 심사 중인지 · 바뀐 것이 있는지는 태그가 아니라
그 플랫폼의 App Store 버전(\`DeployBar --todo <앱> --platform <플랫폼>\`)으로 본다. 다른 플랫폼이 먼저 낸 변경도 이 플랫폼에는 아직 안 나간 변경이다.
먼저 \`${0:A:h}/report-decisions.sh\` 로 사용자가 고른 것을 읽는다. 경영기획실의 "나가기 전 확인" 물음에 내지 말라는 뜻의 답("먼저 써 보겠습니다" · "건너뜁니다" · "내지 않습니다" 등)을 고른 앱은
이번에 내지 않고 결과 줄에 "사용자가 보류" 라고 남긴다(그 답을 고른 주에만).
오늘 앱들을 먼저, 그다음 놓친 앱을 자리 순서대로 — 한 번에 하나씩(빌드 · 배포를 겹치지 않는다). 아래 1~4 를 앱마다 한다.

0. 먼저 지난 배포 날 결과(\`~/Library/Logs/deploy-day/\` 의 최근 로그)에 나온 앱이 출시됐는지
   \`/Applications/DeployBar.app/Contents/MacOS/DeployBar --ready\` 로 보고, 거절됐으면 이유를 한 줄 적는다.
1. 그 번들 ID 의 레포와 DeployBar 앱 이름(\`--ready\` 에 나온 그대로)을 찾는다. 레포에서 \`git pull --ff-only\`.
2. 지난 배포 뒤 바뀐 것이 없으면 배포하지 않고 "변경 없음" 으로 끝낸다.
   LeeoKit 버전만 올라간 것(Package.resolved · pbxproj 의 LeeoKit 줄뿐인 커밋)과 문서 · 소개 페이지 · 스크린샷만 바뀐 것도
   "변경 없음" 으로 친다(사용자, 2026-12-17). 앱 화면 · 기능 코드나 아이콘이 바뀌었을 때만 낸다.
3. ~/CLAUDE.md 의 '배포 실행' 0 · 0-1 (LeeoKit 최신 · 모든 플랫폼 빌드)과 '버전 번호' · '릴리즈 노트 작성 규칙'을 지킨다.
   릴리즈노트는 \`DeployBar --todo <앱>\` 의 다음 번호 절에 지난 배포 뒤 커밋을 사용자 말로, LOCALES 모든 언어로.
   레포에서 고칠 수 있는 막힘은 묻지 않고 고쳐 커밋 · 푸시한다 — 사용자가 이 배포를 맡겼다.
   단, 앱 기능 코드를 새로 쓰거나 바꾸지는 않는다. 그런 게 필요하면 배포하지 않고 이유를 남긴다.
   로드맵에 \`.building\` + \`preview: true\` 항목(다다음 버전 미리 써 보기, ~/CLAUDE.md '다다음 버전은 미리 써 보기로')이
   없으면 배포는 하되 결과 줄의 사람이 할 일에 "미리 써 보기 없음" 을 적는다.
4. \`DeployBar --deploy <앱>\`(플랫폼이 붙은 것은 \`--platform\` 까지)를 돌려 끝 코드까지 본다(길면 한 시간). 무거운 일은 하나씩 — 빌드를 동시에 띄우지 않는다.
5. 맨 마지막 줄은 결과 한 줄만, 앱마다 " / " 로 이어서: "<앱>(플랫폼이 붙었으면 그 이름) · v<버전> · 빌드 <n> · <결과> · <사람이 할 일 또는 없음>"
EOF

# 오늘 배포까지 끝난 뒤의 LeeoKit 배포 현황(허브 홈 LeeoKit 탭). 파일만 읽는다.
python3 "${0:A:h}/leeokit-status.py" >/dev/null 2>&1
python3 "${0:A:h}/price-table.py" >/dev/null 2>&1

result=$(grep -v '^\s*$' $log | tail -1)
notify "배포 날 · $today" "${result:0:200}"
