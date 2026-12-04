#!/bin/zsh
# 사용: worry_shoot.sh <before|after> <light|lightHC|dark|darkHC>
U=52983AB3-6A56-4D4A-AD7B-10C1CA3970E5; APP=com.devkoan.worryparking
OUT="/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/걱정주차장"
case $2 in light|lightHC) xcrun simctl ui $U appearance light;; *) xcrun simctl ui $U appearance dark;; esac
case $2 in *HC) xcrun simctl ui $U increase_contrast enabled;; *) xcrun simctl ui $U increase_contrast disabled;; esac
for s in ${=SCENES:-lot log gate}; do
  xcrun simctl terminate $U $APP 2>/dev/null; sleep 1
  xcrun simctl spawn $U defaults write $APP leeo.sale.snoozedUntil -float 4102444800
  xcrun simctl spawn $U defaults write $APP leeo.engagement.launchCount -int 1
  xcrun simctl launch $U $APP -screenshotScene $s -AppleLanguages "(ko)" -AppleLocale ko_KR >/dev/null
  sleep 6
  xcrun simctl io $U screenshot --type=png "$OUT/$1-$s-$2.png" >/dev/null 2>&1
done
echo done $1 $2
