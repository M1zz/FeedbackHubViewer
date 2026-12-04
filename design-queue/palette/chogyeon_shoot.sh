#!/bin/zsh
# 사용: chogyeon_shoot.sh <prefix> <suffix>
U=52983AB3-6A56-4D4A-AD7B-10C1CA3970E5; APP=com.devkoan.StaffSinger
OUT=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/초견
for scr in staff review piano; do
  xcrun simctl terminate $U $APP 2>/dev/null; sleep 1
  xcrun simctl launch $U $APP -AppleLanguages "(ko)" -AppleLocale ko_KR -screenshotScene $scr \
    -leeo.celebration.done '(welcome)' -leeo.engagement.launchCount 1 -leeo.sale.snoozedUntil 4102444800 >/dev/null
  sleep 9
  xcrun simctl io $U screenshot --type=png $OUT/$1-$scr-$2.png >/dev/null 2>&1
done
echo done $1 $2
