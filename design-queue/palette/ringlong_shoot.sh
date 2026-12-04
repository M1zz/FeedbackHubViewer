#!/bin/zsh
# 사용: ringlong_shoot.sh <before|after> <light|lightHC|dark|darkHC>
U=52983AB3-6A56-4D4A-AD7B-10C1CA3970E5; APP=com.leeo.FindMe
OUT="/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/링롱"
case $2 in light|lightHC) xcrun simctl ui $U appearance light;; *) xcrun simctl ui $U appearance dark;; esac
case $2 in *HC) xcrun simctl ui $U increase_contrast enabled;; *) xcrun simctl ui $U increase_contrast disabled;; esac
for t in ${=SHOTS:-doorbells:home:x inbox:warn:noICloud inbox:ready:ready howto:howto:x}; do
  xcrun simctl terminate $U $APP 2>/dev/null; sleep 1
  xcrun simctl launch $U $APP -shotTab ${t%%:*} -shotStatus ${t##*:} -AppleLanguages "(ko)" -AppleLocale ko_KR >/dev/null
  sleep 6
  xcrun simctl io $U screenshot --type=png "$OUT/$1-$(echo $t|cut -d: -f2)-$2.png" >/dev/null 2>&1
done
echo done $1 $2
