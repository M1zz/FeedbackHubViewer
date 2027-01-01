#!/bin/zsh
# 부서가 스스로 하는 일 — 사용자가 시킬 때만 돌던 부서 일을 제시간에 돌린다. (사용자, 2026-12-31)
#   아침 보고   매일 아침 8시. "보고서 줘" 를 기다리지 않고 어제의 부서 보고를 써서 허브 경영기획실 ▸ 보고서에 쌓는다.
#               월요일에는 지난 7일 주간 보고도. 새 경쟁 앱 보고서가 나온 날은 시장조사팀이 "우리 앱에 할 일" 을 선택지로 올린다
#               (경쟁 앱 재기는 competitor-watch.py 가 밤에 매주 한다).
#   주간 ASO    토요일 저녁 8시. "주간 ASO 해줘" 를 기다리지 않고 점검표를 만들어 판정대로 키워드를 고친다. 한 주에 앱 다섯까지.
#               고친 것은 레포의 APPSTORE.md 에만 남고, 그 앱의 다음 배포에 나간다. 배포하지 않는다.
# launchd(com.leeo.team-shift)가 두 시각에 부르고, 그때 아직 안 한 몫을 한다 — 맥이 자다 늦게 깨도 빠지지 않는다.
#
# 원본은 레포의 scripts/team-shift.sh, 도는 것은 ~/.claude/team-shift.sh 사본이다 —
# launchd 의 zsh 는 ~/Documents 를 못 읽는다(claude 는 읽는다). 고치면 다시 설치한다:
#   scripts/team-shift.sh --install      끄기: launchctl bootout gui/$(id -u)/com.leeo.team-shift
# 결과: 알림 한 줄, ~/Library/Logs/team-shift/<날짜>-<보고|ASO>.log
set -u
[[ ${1:-} == --install ]] || { caffeinate -is -w $$ & caffeinate -u -t 30 & }
export PATH=/opt/homebrew/bin:$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin
label=com.leeo.team-shift
if [[ ${1:-} == --install ]]; then
  cp "$0" ~/.claude/team-shift.sh && chmod +x ~/.claude/team-shift.sh
  cp "${0:A:h}/$label.plist" ~/Library/LaunchAgents/
  mkdir -p ~/Library/Logs/team-shift
  launchctl bootout gui/$(id -u)/$label 2>/dev/null
  # 알림만 띄우던 옛 토요일 ASO 는 이 작업이 대신한다.
  launchctl bootout gui/$(id -u)/com.leeo.aso-weekly 2>/dev/null; rm -f ~/Library/LaunchAgents/com.leeo.aso-weekly.plist
  launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/$label.plist && echo "설치함"; exit
fi

logs=~/Library/Logs/team-shift; mkdir -p $logs /private/tmp/team-shift
today=$(date +%F)
R=$HOME/Documents/workspace/자체라이브러리/FeedbackHubViewer
A=$HOME/Documents/workspace/Auto
notify() { osascript -e 'on run argv' -e 'display notification (item 2 of argv) with title (item 1 of argv) sound name "Glass"' -e 'end run' -- "$1" "$2" >/dev/null }
online() { curl -s -o /dev/null -m 8 https://api.anthropic.com/ }

# 한 몫을 돌린다: run <이름> <허락할 도구들…> — 지시는 표준 입력으로. 오늘 이미 끝낸 몫은 건너뛴다.
run() {
  local name=$1; shift
  local log=$logs/$today-$name.log
  grep -q '^완료' $log 2>/dev/null && return      # 못 끝낸 몫(미완)은 다음에 불릴 때 다시 한다
  local prompt=$(cat)
  for i in {1..20}; do online && break; sleep 30; done
  ( cd ~ && print -r -- "$prompt" | claude -p --allowedTools "${(j:,:)@}" > $log 2>&1 )   # ~ 에서 — ~/CLAUDE.md 가 읽히게
  local result=$(grep -E '^(완료|미완)' $log | tail -1)
  notify "$name · $today" "${${result:-미완 · 중간에 끊겼습니다. $log}:0:200}"
}

common="사람은 이 Mac 앞에 없다 — 끝까지 혼자 한다.
- Bash 는 허락된 명령만, 하나씩, 전체 경로 그대로 부른다(cd · && 로 잇지 않는다).
- 확인한 것만 쓴다. 재료 · 코드 · 기록에 없는 숫자나 사실을 지어내지 않는다.
- 빌드 · 배포 · 앱 코드 고치기는 하지 않는다. 앱을 내리거나 정리하자고 권하지 않는다."

# ── 아침 보고 ──────────────────────────────────────────────────────────────
weekly=""
(( $(date +%u) == 1 )) && weekly="
4. 오늘은 월요일이다. 같은 방법으로 주간 보고도 쓴다: 재료는 --report-hours 168, kind 는 weekly, id 는 \"$(date -v-1d +%G-W%V)\", period 는 지난 7일.
   하루하루의 일이 아니라 한 주의 흐름에서 결정할 것만."
run 보고 Read Grep Glob \
  "Bash($HOME/.claude/locks/heavy.sh --share $R/scripts/daily-report.sh:*)" \
  "Bash(python3 $R/scripts/team-report.py:*)" "Bash($R/scripts/git-read.sh:*)" "Bash(date:*)" "Bash(ls:*)" \
  "Bash(python3 $R/scripts/search-check.py --countries --fetch)" \
  "Bash(python3 $R/scripts/beta-testers.py --apply)" "Edit(//private/tmp/team-shift/**)" <<PROMPT
오늘($today) 아침 부서 보고를 쓴다. $common

1. \`$HOME/.claude/locks/heavy.sh --share $R/scripts/daily-report.sh --report-hours <시간>\` 으로 재료를 받는다.
   <시간> 은 어제 0시부터 지금까지의 시간 수다(\`date\` 로 지금 시각을 보고 셈한다). 재료 머리말의 쓰는 법을 그대로 따른다.
   소스가 바뀐 날은 빌드부터 해서 몇 분 걸린다 — Bash 의 timeout 을 600000 으로 주고 끝까지 기다린다(백그라운드로 넘기지 않는다).
   이미 물은 것을 다시 묻지 않는다: $A/docs/team-reports.json 의 지난 보고서 셋과 $A/docs/report-outcomes.json(끝낸 결정)을 읽고,
   거기 있는 항목은 형편이 달라졌을 때만 다시 넣는다. (사용자가 고른 결정 자체는 허브 안에 있어 여기서는 못 읽는다.)
2. 어제 하루의 보고서를 쓴다. 모양과 규칙은 $R/scripts/team-report.py 머리말에 있다.
   - 부서별로, 앱 · 항목 하나씩. 앱은 재료 맨 위 상위 7개만. 결정할 만한 것만 — 숫자를 옮겨 적는 항목은 넣지 않는다.
   - 항목마다 무슨 일인지 한 줄과 선택지 2~3개, 권하는 것 하나(pick). 사용자가 읽고 바로 고를 수 있는 말로.
   - 재료만으로 원인을 모르겠으면 그 앱 레포($A 아래)를 읽고(\`$R/scripts/git-read.sh\` · Read) 낸다. 짐작으로 선택지를 만들지 않는다.
   - 릴리즈에서 핵심 기능까지 못 간 것은 버그 · 크래시가 아니면 문제로 다루지 않는다. 할 말 없는 부서는 뺀다.
3. 시장조사팀: $A/docs/competitor-report.json 의 "until" 이 어제나 오늘이면(새 조사가 나온 날) 그 보고서를 읽고,
   상위 7개 앱의 경쟁 앱에서 일어난 변화(새 버전 · 가격 · 설명 · 평점 흐름) 가운데 **우리 앱이 할 일이 생기는 것만** 시장조사팀 항목으로 넣는다(셋까지).
   "경쟁 앱이 무엇을 했다" 가 아니라 "그래서 우리 앱은 무엇을 할까" 를 선택지로. 할 일이 없으면 넣지 않는다. 새 조사가 없는 날은 이 단계를 건너뛴다.
   보고서를 /private/tmp/team-shift/daily.json 에 쓰고 \`python3 $R/scripts/team-report.py /private/tmp/team-shift/daily.json\` 로 쌓는다.$weekly
5. 베타 테스터: \`python3 $R/scripts/beta-testers.py --apply\` 로 모집 중인 앱의 초대 링크 · 심사 · 만료를 보고, 낼 수 있는 새 빌드는 심사에 낸다(사용자 허락 2027-01-01).
   테스터가 보낸 보고는 재료의 피드백에서 본다. "다음 배포 때 냄" 은 정상이다 — 결정거리로 올리지 않는다. 그 밖의 ⚠️ 만 결과 줄에 적는다. 테스터에게 메시지는 보내지 않는다.
6. 검색 유입(사용자가 가장 먼저 챙기라고 했다, 2027-01-01): \`python3 $R/scripts/search-check.py --countries --fetch\` 를 돌린다(Bash timeout 600000).
   "되돌릴 칸" 이나 하루 30 넘게 보이던 나라의 "꺾인 나라" 가 **새로** 나왔으면 2의 보고서에 그로스팀 항목으로 넣는다(쌓기 전에 먼저 돌린다).
   지난 보고서에 이미 있거나 레포에서 되돌려 배포를 기다리는 칸은 다시 넣지 않는다. 키워드는 아침에 고치지 않는다 — 토요일 주간 ASO 의 일이다.
맨 마지막 줄은 결과 한 줄만: "완료 · 결정할 것 n건 · <가장 급한 것 한마디 또는 특이 없음>" 또는 "미완 · <무엇이 왜>".
PROMPT

# ── 주간 ASO ───────────────────────────────────────────────────────────────
if (( $(date +%u) == 6 && $(date +%H) >= 20 )); then
  S=$HOME/Documents/workspace/Web/app-portfolio
  run ASO Read Grep Glob "Edit(/$A/*/APPSTORE.md)" \
    "Bash(python3 $S/scripts/aso_weekly.py)" "Bash(python3 $R/scripts/search-check.py --countries --fetch)" \
    "Bash(python3 $R/scripts/search-check.py --ranks)" "Bash($R/scripts/aso-commit.sh:*)" "Bash($R/scripts/git-read.sh:*)" \
    "Bash(/Applications/DeployBar.app/Contents/MacOS/DeployBar --prepare:*)" "Bash(date:*)" "Bash(ls:*)" <<PROMPT
오늘($today) 토요일 주간 ASO 다. 사용자가 앱스토어 검색을 맡겼고, 이 점검을 스스로 돌리라고 했다(2026-12-31). $common

1. \`python3 $S/scripts/aso_weekly.py\` 로 점검표를 만든다($S/reports/aso/$today.md). 그 표를 읽는다.
   그다음 \`python3 $R/scripts/search-check.py --countries --fetch\` 로 나라별 성적을 본다(Bash timeout 600000). 지난번에 고친 것이 통했는지가 여기 나온다.
   - **"되돌릴 칸" 을 맨 먼저 한다.** 그 언어의 키워드를 바꾸기 전 말로 되돌린다(\`git-read.sh\` 로 APPSTORE.md 의 옛 글을 찾는다. 부제도 그때 같이 바뀌었으면 부제도).
     이 표의 판정은 노출과 다운로드로 확인한 것이라 아래 14일 규칙보다 앞선다. 레포에서 이미 되돌려 배포를 기다리면 건너뛴다.
   - "잘된 칸" 은 건드리지 않는다. 거기서 통한 말의 모양(구체적인 상황 · 두 낱말)을 다른 칸을 짤 때 본으로 삼는다.
   - 대만 · 태국 · 러시아처럼 허브가 순위를 재지 않는 나라는 \`python3 $R/scripts/search-check.py --ranks\` 로 본다. 한 번에 1분만 재고 멈추니
     "다 쟀다" 가 나올 때까지 하나씩 이어 부른다(동시에 부르지 않는다). 다운로드가 많은데 50위 안이 적은 칸이 다시 짤 후보다.
   - "꺾인 나라" 는 까닭을 모르는 것이다. 바로 고치지 말고 결과 줄에 적는다.
2. 판정대로 고친다. 규칙:
   - **새로 넣은 지 14일이 안 된 말은 건드리지 않는다.** 표의 "다시 짤 칸" 이 많고 50위 밖인 말이 많은 앱부터, 그 칸들만 다시 짠다.
     이 목록은 허브 키워드 탭의 "키워드 다시 짜기" 와 같다 — 사용자에게 맡길 글로 넘기지 않는다, 네 일이다(사용자, 2027-01-01).
   - 10위 밖으로 밀린 말 · 50위 안이 적은 앱은 키워드를 다시 짠다. 이름 · 부제와 겹치는 말은 뺀다. 순위가 있는 말은 지킨다.
   - 키워드는 그 나라 사람이 검색창에 칠 말로, 언어마다 따로(직역 금지), 칸은 100자 안. 앱에 없는 기능은 넣지 않는다.
   - "아직 안 나감" 인 칸은 고치지 않는다(배포가 먼저다) — 결과 줄에 적는다.
   - 노출 대비 다운로드가 1% 미만인 앱은 키워드가 아니라 아이콘 · 첫 그림 · 부제의 문제다. 고치지 않고 결과 줄에 "그림 볼 앱" 으로 적는다.
   - **한 주에 앱 다섯까지**, 가장 나쁜 앱부터. 무엇이 효과였는지 알 수 있게 조금씩 바꾼다.
3. 고치는 것은 그 앱 레포($A/<앱>)의 APPSTORE.md 키워드 칸(필요하면 부제)뿐이다. 다른 파일 · App Store Connect 는 건드리지 않는다.
   앱마다 고친 뒤 \`$R/scripts/aso-commit.sh $A/<앱> "<무엇을 왜 바꿨나 한 줄>"\` 로 남긴다. 고친 말은 그 앱의 다음 배포에 나간다 — 배포하지 않는다.
맨 마지막 줄은 결과 한 줄만: "완료 · 고친 앱 n · <앱: 뺀 말 → 넣은 말> / … · 그림 볼 앱 <이름들 또는 없음> · 푸시 안 한 앱 <이름들 또는 없음>" 또는 "미완 · <무엇이 왜>".
PROMPT
fi
