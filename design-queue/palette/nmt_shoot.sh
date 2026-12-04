#!/bin/zsh
# 사용: nmt_shoot.sh <before|after> <light|lightHC|dark|darkHC>
U=6299ABC8-112E-4F30-8154-185DFD25B36A; APP=com.leeo.HandsFreeMetronome
OUT="/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/낫마템포"
case $2 in light|lightHC) xcrun simctl ui $U appearance light;; *) xcrun simctl ui $U appearance dark;; esac
case $2 in *HC) xcrun simctl ui $U increase_contrast enabled;; *) xcrun simctl ui $U increase_contrast disabled;; esac
for t in ${=SHOTS:-playing:home paywall:paywall}; do
  xcrun simctl terminate $U $APP 2>/dev/null; sleep 1
  xcrun simctl spawn $U defaults write $APP leeo.engagement.launchCount -int 1
  xcrun simctl spawn $U defaults write $APP leeo.sale.snoozedUntil -float 9999999999
  xcrun simctl launch $U $APP -shot ${t%%:*} -AppleLanguages "(ko)" -AppleLocale ko_KR >/dev/null
  sleep 7
  xcrun simctl io $U screenshot --type=png "$OUT/$1-${t##*:}-$2.png" >/dev/null 2>&1
done
echo done $1 $2
