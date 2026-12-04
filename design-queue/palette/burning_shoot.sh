#!/bin/zsh
# 사용: burning_shoot.sh <before|after> <light|lightHC|dark|darkHC>
U=6299ABC8-112E-4F30-8154-185DFD25B36A; APP=com.burningparchment.app
SCR=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad
OUT="$SCR/shots/불타는내인생"
case $2 in light|lightHC) xcrun simctl ui $U appearance light;; *) xcrun simctl ui $U appearance dark;; esac
case $2 in *HC) xcrun simctl ui $U increase_contrast enabled;; *) xcrun simctl ui $U increase_contrast disabled;; esac
xcrun simctl status_bar $U override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3
for s in ${=SCENES:-home paywall}; do
  case $s in
    home) ARGS=(-demoProgress 0.45 -parchmentStyle classic);;
    paywall) ARGS=(-debugScreen paywall);;
    urn) ARGS=(-debugScreen urn);;
  esac
  xcrun simctl terminate $U $APP 2>/dev/null; sleep 1
  xcrun simctl spawn $U defaults write $APP leeo.sale.snoozedUntil -date "2099-01-01 00:00:00 +0000"
  xcrun simctl spawn $U defaults write $APP leeo.engagement.launchCount -int 1
  perl -e 'alarm 120; exec @ARGV' xcrun simctl launch $U $APP -skipNotifications YES -skipOnboarding YES -hideTips YES -seedDemo YES \
    -AppleLanguages "(ko)" -AppleLocale ko_KR $ARGS >/dev/null
  sleep 10
  rm -f "$OUT/$1-$s-$2.png"
  perl -e 'alarm 150; exec @ARGV' xcrun simctl io $U screenshot --type=png "$OUT/$1-$s-$2.png" >/dev/null 2>&1 || echo "fail $s"
done
echo done $1 $2
