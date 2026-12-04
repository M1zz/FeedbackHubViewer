#!/bin/zsh
# 사용: sekki_shoot.sh <prefix> <suffix>
U=792FEA0F-54D6-4E0F-AB8C-A0C7C9ACC3D1; APP=com.ysoup.RoutineCamera
OUT=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/세끼
SEED=/Users/hyunholee/Documents/workspace/Auto/세끼/docs/screenshots/seed
L=(-AppleLanguages "(ko)" -AppleLocale ko_KR)
P=$(xcrun simctl get_app_container $U $APP data)/Library/Preferences/$APP
for scr in home stats; do
  xcrun simctl terminate $U $APP 2>/dev/null
  sleep 1
  xcrun simctl spawn $U defaults write $P leeo.engagement.launchCount -int 1
  xcrun simctl spawn $U defaults write $P tip.place.showCount -int 10
  xcrun simctl spawn $U defaults write $P tip.place.shownOn -string x
  xcrun simctl spawn $U defaults write $P hasConfiguredCaredMeals -bool YES
  xcrun simctl spawn $U defaults write $P leeo.sale.snoozedUntil -float 4102444800
  env=(SIMCTL_CHILD_SKIP_NOTIFICATION_PROMPT_FOR_TEST=1)
  [[ $scr == home ]] && env+=(SIMCTL_CHILD_SEED_SCREENSHOT_DIR=$SEED)
  [[ $scr == stats ]] && env+=(SIMCTL_CHILD_OPEN_SCREEN_FOR_TEST=stats)
  env $env xcrun simctl launch $U $APP $L >/dev/null; sleep 9
  xcrun simctl io $U screenshot --type=png $OUT/$1-$scr-$2.png >/dev/null 2>&1
done
echo done $1 $2
