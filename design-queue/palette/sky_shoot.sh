#!/bin/zsh
# 사용: sky_shoot.sh <before|after> <light|lightHC|dark|darkHC>
U=52983AB3-6A56-4D4A-AD7B-10C1CA3970E5; APP=com.leeo.SkyDex
OUT="/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/하늘색"
case $2 in light|lightHC) xcrun simctl ui $U appearance light;; *) xcrun simctl ui $U appearance dark;; esac
case $2 in *HC) xcrun simctl ui $U increase_contrast enabled;; *) xcrun simctl ui $U increase_contrast disabled;; esac
for s in ${=SHOTS:-board plans}; do
  xcrun simctl terminate $U $APP 2>/dev/null; sleep 1
  xcrun simctl spawn $U defaults write $APP leeo.sale.snoozedUntil -date "2099-01-01 00:00:00 +0000"
  xcrun simctl spawn $U defaults write $APP leeo.engagement.launchCount -int 1
  xcrun simctl launch $U $APP -SkyDexDemo -SkyDexDemoScreen $s -AppleLanguages "(ko)" -AppleLocale ko_KR >/dev/null
  sleep ${WAIT:-10}
  n=$s; [ $s = board ] && n=home
  xcrun simctl io $U screenshot --type=png "$OUT/$1-$n-$2.png" >/dev/null 2>&1
done
echo done $1 $2
