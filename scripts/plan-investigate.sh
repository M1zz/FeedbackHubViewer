#!/bin/zsh
# 경영기획실 조사 — 매일 아침 7시에 launchd(com.leeo.plan-investigate)가 부른다. (사용자, 2026-12-29)
# 허브 계획 칸의 고칠 일(빨간 표시)을 사용자가 손으로 Claude 에 옮기지 않게, 그 앱 레포에서 원인을 조사시켜
# 원인과 선택지를 허브 결재함에 올린다. **조사와 원인 보고까지만** 한다 — 코드는 고치지 않는다(사용자가 정함).
# 한 주에 한 번은 이번 주 계획 초안도 짜서 결재함에 올린다 — 할 일을 정해 와서 승인을 받는다(사용자, 2026-12-30).
#
# 원본은 레포의 scripts/plan-investigate.sh, 도는 것은 ~/.claude/plan-investigate.sh 사본이다 —
# launchd 의 zsh 는 ~/Documents 를 못 읽는다(claude 는 읽는다). 고치면 다시 설치한다:
#   scripts/plan-investigate.sh --install      끄기: launchctl bootout gui/$(id -u)/com.leeo.plan-investigate
# 결과: 알림 한 줄, ~/Library/Logs/plan-investigate/<날짜>.log
set -u
[[ ${1:-} == --install ]] || { caffeinate -is -w $$ & caffeinate -u -t 30 & }
export PATH=/opt/homebrew/bin:$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin
label=com.leeo.plan-investigate
if [[ ${1:-} == --install ]]; then
  cp "$0" ~/.claude/plan-investigate.sh && chmod +x ~/.claude/plan-investigate.sh
  cp "${0:A:h}/$label.plist" ~/Library/LaunchAgents/
  launchctl bootout gui/$(id -u)/$label 2>/dev/null
  launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/$label.plist && echo "설치함"; exit
fi

logs=~/Library/Logs/plan-investigate; mkdir -p $logs
today=$(date +%F)
log=$logs/$today.log
notify() { osascript -e 'on run argv' -e 'display notification (item 2 of argv) with title (item 1 of argv) sound name "Glass"' -e 'end run' -- "$1" "$2" >/dev/null }
grep -q '^완료' $log 2>/dev/null && exit 0      # 오늘 이미 했다

R=$HOME/Documents/workspace/자체라이브러리/FeedbackHubViewer
A=$HOME/Documents/workspace/Auto
mkdir -p /private/tmp/plan-investigate
# 읽기와 조사 결과 적기만 허락한다 — 앱 레포의 파일을 고칠 길이 없다.
allow=(Read Grep Glob
  "Bash($R/scripts/plan-asks.sh)" "Bash(python3 $R/scripts/plan-findings.py:*)"
  "Bash($R/scripts/git-read.sh:*)" "Bash(ls:*)" "Bash(date:*)"
  "Write(//private/tmp/plan-investigate/**)" "Edit(//private/tmp/plan-investigate/**)")
cd ~   # ~/CLAUDE.md 가 읽히게
prompt=$(cat <<PROMPT
오늘($today) 경영기획실의 조사다. 사람은 이 Mac 앞에 없다 — 끝까지 혼자 한다.
허브 계획 칸이 "고칠 일" 로 올린 것의 원인을 그 앱 레포에서 찾아, 원인과 선택지를 허브 결재함에 올린다.

지킬 것
- **조사와 원인 보고까지만 한다. 어떤 레포의 파일도 고치지 않고, 커밋 · 푸시 · 빌드 · 배포도 하지 않는다.** 고치는 것은 사용자가 결재함에서 고른 뒤의 일이다.
- 확인한 것만 쓴다. 코드나 git 기록에서 근거를 못 찾았으면 "원인을 못 찾았다" 고 쓰고 무엇을 더 재야 알 수 있는지 적는다. 그럴듯한 추측을 원인처럼 쓰지 않는다.
- 숫자가 이번 버전에서 나빠진 것인지, 원래 그랬는지, 세는 법이 바뀐 것인지부터 가른다. 세는 법이 바뀐 것이면 그렇다고 쓴다.
- Bash 는 허락된 명령만, 하나씩, 전체 경로 그대로 부른다(cd · && 로 잇지 않는다). git 기록은 \`$R/scripts/git-read.sh $A/<레포> log|diff|show|tag …\` 로 읽는다(읽는 명령만 된다).

1. \`$R/scripts/plan-asks.sh\` 를 돌려 나온 JSON 을 /private/tmp/plan-investigate/asks.json 에 쓰고,
   \`python3 $R/scripts/plan-findings.py pending /private/tmp/plan-investigate/asks.json\` 로 아직 조사하지 않은 일만 추린다. 없으면 5번으로.
1-1. 추린 것에 "kind" 가 "week" 인 것이 있으면 그것부터 한다(아래 둘에는 세지 않는다). 이것은 레포를 조사하는 일이 아니라
   **이번 주 계획 초안을 짜서 승인을 받는 일**이다. "prompt" 에 허브가 뽑은 이번 주 할 일 전부가 먼저 할 순서로 있다.
   그 가운데 이번 주에 한 사람이 실제로 끝낼 만큼(셋 안쪽)을 골라 순서를 정하고, /private/tmp/plan-investigate/week.json 에 써서
   \`python3 $R/scripts/plan-findings.py add /private/tmp/plan-investigate/week.json\` 로 적는다:
   {"key": asks 의 key 그대로, "kind": "week", "app": asks 의 app 그대로, "what": 지금 형편 한 문장(숫자 포함, 40자 안쪽),
    "cause": 계획 — 한 문장에 일 하나씩 셋까지, 먼저 할 것부터, 왜 그것이 먼저인지 한마디씩(문장마다 60자 안쪽),
    "options": ["이대로 갑니다", 덜어 내거나 순서를 바꾼 다른 안 하나를 구체로("배포는 다음 주로 미루고 고치는 일만 합니다" 처럼), "이번 주는 급한 것 하나만 합니다 — <그 일>"], "pick": 0}
   "prompt" 에 없는 일을 지어내지 않는다. 문장은 "합니다 · 습니다" 로 끝낸다.
1-2. 추린 것에 "kind" 가 "ask" 인 것이 있으면 **앞의 셋까지** 한다(아래 둘에는 세지 않는다). 이것은 원인 조사가 아니라
   **사용자에게 물을 것을 형편에 맞게 지어 오는 일**이다. "what" 이 계획의 일, "prompt" 에 까닭 · 나갈 것 · 기본 물음과 기본 선택지가 있다.
   그 앱 레포("project" 번들 ID 로 찾는다)에서 그 일에 문제가 있는지 읽는다 — 배포면 지난 배포 뒤의 git log · RELEASE_NOTES.md · todo.md 에서
   덜 끝난 것 · 되돌린 것 · 확인 안 된 것이 나가는지, 키우기면 그 일이 이미 돼 있거나 막는 것이 있는지. 길어야 몇 분, 읽기만 한다.
   /private/tmp/plan-investigate/ask-<번호>.json 에 써서 \`python3 $R/scripts/plan-findings.py add <그 파일>\` 로 적는다:
   {"key": asks 의 key 그대로, "kind": "ask", "app": asks 의 app 그대로, "what": 물음 한 문장(30자 안쪽, "~할까요?"),
    "cause": 읽어 본 형편 — 첫 문장이 결론("문제는 없습니다" 또는 무엇이 걸리는지, 40자 안쪽), 이어서 근거를 한 문장에 하나씩 둘까지(60자 안쪽),
    "options": [그 형편에 맞춘 길 2~3개 — 첫째가 권하는 길. 길마다 고르면 무슨 일이 일어나는지 " — " 뒤에 한마디], "pick": 0}
   문제가 없으면 기본 선택지를 그대로 써도 된다. 배포의 길 가운데 내지 않는 길에는 "내지 않습니다" 를, 내는 길에는 "내보냅니다" 를 넣어
   배포 날 작업이 뜻을 읽을 수 있게 한다. 확인하지 않은 것을 문제라고 쓰지 않는다. 문장은 "합니다 · 습니다" 로 끝낸다.
2. 나머지 가운데 **앞의 둘까지만** 조사한다(하루에 조금씩). 하나씩 차례로.
3. 일마다: "project"(번들 ID)의 레포를 $A 아래에서 찾는다(\`*.xcodeproj/project.pbxproj\` 의 PRODUCT_BUNDLE_IDENTIFIER).
   "prompt" 가 무엇을 조사할지다 — 그대로 따르되 "고쳐 주세요" 는 하지 않는다. 최근 버전 태그 사이의 git log · diff, 그 신호를 보내는 코드 경로를 읽는다.
4. 일마다 결과를 /private/tmp/plan-investigate/<번호>.json 에 쓰고 \`python3 $R/scripts/plan-findings.py add <그 파일>\` 로 적는다:
   {"key": asks 의 key 그대로, "app": 앱 이름, "what": 무엇이 문제였나 한 문장(숫자 포함, 40자 안쪽),
    "cause": 첫 문장은 결론 한 문장(40자 안쪽 — 화면에는 이 문장만 먼저 보인다), 이어서 근거를 한 문장에 하나씩 셋까지(문장마다 60자 안쪽).
             파일 이름 · 줄 번호 · 괄호 속 덧말은 쓰지 않는다. 사용자는 표로 훑어본다 — 길면 읽지 않는다,
    "options": [선택지 2~3개 — 예: "원인 A 를 고쳐 다음 배포에 넣는다", "일주일 더 지켜본다", "세는 법을 바로잡는다"], "pick": 권하는 선택지 자리(0부터)}
   선택지는 사용자가 읽고 바로 고를 수 있는 말로, 기술 용어를 줄여 쓴다.
   what · cause 의 문장은 "합니다 · 습니다" 로 끝낸다("떴다 · 못 찾았다" 가 아니라 "떴습니다 · 못 찾았습니다").
5. 맨 마지막 줄은 결과 한 줄만: "완료 · 조사 n건 · <앱: 원인 한마디> / …" 또는 조사할 것이 없으면 "완료 · 조사할 것 없음"(주간 초안을 올렸으면 앞에 "주간 계획 초안 올림 · " 을 붙인다), 못 했으면 "미완 · <무엇이 왜>".
PROMPT
)
online() { curl -s -o /dev/null -m 8 https://api.anthropic.com/ }
for i in {1..20}; do online && break; sleep 30; done
print -r -- "$prompt" | claude -p --allowedTools "${(j:,:)allow}" > $log 2>&1
last=$(grep -v '^$' $log | tail -1)
notify "경영기획실 조사 · $today" "${last:-결과 없음 — $log}"
