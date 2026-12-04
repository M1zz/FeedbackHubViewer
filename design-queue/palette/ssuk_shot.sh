#!/bin/zsh
# usage: ssuk_shot.sh <prefix> <mode...>   mode = light|lightHC|dark|darkHC
DEV=52983AB3-6A56-4D4A-AD7B-10C1CA3970E5
W=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/wt/쑥쑥용돈
OUT=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/쑥쑥용돈
B=com.family.FamilyBank
pre=$1; shift
xcrun simctl boot $DEV 2>/dev/null; xcrun simctl bootstatus $DEV -b >/dev/null
xcrun simctl status_bar $DEV override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState charged --batteryLevel 100 >/dev/null 2>&1
xcrun simctl install $DEV $W/build/dd/Build/Products/Debug-iphonesimulator/FamilyBank.app
FUT=$(( $(date +%s) + 86400*30 ))
for mode in $@; do
  case $mode in light|lightHC) xcrun simctl ui $DEV appearance light;; *) xcrun simctl ui $DEV appearance dark;; esac
  case $mode in *HC) xcrun simctl ui $DEV increase_contrast enabled;; *) xcrun simctl ui $DEV increase_contrast disabled;; esac
  for scr in dashboard child; do
    xcrun simctl launch --terminate-running-process $DEV $B -ScreenshotDemo YES -DemoScreen $scr \
      -AppleLanguages "(ko)" -AppleLocale ko_KR -leeo.celebration.done "(welcome)" \
      -leeo.engagement.launchCount 1 -leeo.sale.snoozedUntil $FUT >/dev/null
    sleep 7
    xcrun simctl io $DEV screenshot $OUT/$pre-$scr-$mode.png >/dev/null 2>&1 && echo $OUT/$pre-$scr-$mode.png
  done
done
xcrun simctl ui $DEV increase_contrast disabled
