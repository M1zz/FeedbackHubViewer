#!/bin/zsh
# 사용: coaching_shoot.sh <prefix> <suffix> <light|dark> <enabled|disabled>
U=792FEA0F-54D6-4E0F-AB8C-A0C7C9ACC3D1; APP=com.leeo.KACCoachingLog
OUT=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/코칭일지
xcrun simctl ui $U appearance $3; xcrun simctl ui $U increase_contrast $4
for scr in home detail; do
  args=(-AppleLanguages "(ko)" -AppleLocale ko_KR -screenshotSeedWithError -screenshotCert kac
        -leeo.engagement.launchCount 1 -leeo.sale.snoozedUntil 4102444800 -leeo.celebration.done '(welcome)')
  [ $scr = detail ] && args+=(-screenshotScreen detail)
  xcrun simctl launch --terminate-running-process $U $APP "${args[@]}" >/dev/null
  sleep 9
  xcrun simctl io $U screenshot --type=png $OUT/$1-$scr-$2.png >/dev/null 2>&1
done
echo done $1 $2
