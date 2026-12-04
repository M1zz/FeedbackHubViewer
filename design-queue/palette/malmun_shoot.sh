#!/bin/zsh
# 사용: malmun_shoot.sh <prefix> <suffix>
U=792FEA0F-54D6-4E0F-AB8C-A0C7C9ACC3D1; APP=com.devkoan.IndonesianSmallTalk
OUT=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/말문
for scr in home practice; do
  xcrun simctl terminate $U $APP 2>/dev/null; sleep 1
  xcrun simctl launch $U $APP -hasSeenOnboarding YES -AppleLanguages "(ko)" -AppleLocale ko_KR \
    -ScreenshotScene $scr -ScreenshotLearning id -drive.voice NO -leeo.celebration.done '(welcome)' \
    -leeo.engagement.launchCount 1 -leeo.sale.snoozedUntil 4102444800 >/dev/null
  sleep 16
  xcrun simctl io $U screenshot --type=png $OUT/$1-$scr-$2.png >/dev/null 2>&1
done
echo done $1 $2
