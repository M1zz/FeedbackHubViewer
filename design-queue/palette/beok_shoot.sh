#!/bin/zsh
# 사용: beok_shoot.sh <prefix> <suffix>
U=001678B3-9E97-4B3D-AB16-E788313AA011; APP=com.leeo.FootprintDiary
OUT="/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/벅뚜벅뚜"
xcrun simctl location $U set 37.5563,126.9236 >/dev/null 2>&1
for scr in map stamps; do
  xcrun simctl terminate $U $APP 2>/dev/null; sleep 1
  extra=(); [[ $scr != map ]] && extra=(-demoScreen $scr)
  xcrun simctl launch $U $APP -demoSeed $extra -AppleLanguages "(ko)" -AppleLocale ko_KR \
    -leeo.celebration.done '(welcome)' -leeo.engagement.launchCount 1 -leeo.sale.snoozedUntil 4102444800 >/dev/null
  [[ $scr == map ]] && sleep 30 || sleep 14
  xcrun simctl io $U screenshot --type=png "$OUT/$1-$scr-$2.png" >/dev/null 2>&1
done
echo done $1 $2
