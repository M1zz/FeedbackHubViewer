#!/bin/zsh
# 사용: slidesnap_shoot.sh setup            빌드 · 새로 설치 · 데모 발표 만들기
#       slidesnap_shoot.sh shot <prefix> <suffix>   목록 · 상세 찍기
set -u
SCR=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad
W=$SCR/wt/장표스냅; OUT=$SCR/shots/장표스냅; DD=$SCR/wt/dd-slidesnap
U=792FEA0F-54D6-4E0F-AB8C-A0C7C9ACC3D1; B=com.leeo.slidesnap; G_ID=group.com.leeo.slidesnap
mkdir -p $OUT
cd $W
if [[ $1 == setup ]]; then
  xcrun simctl boot $U 2>/dev/null; xcrun simctl bootstatus $U -b >/dev/null
  xcrun simctl status_bar $U override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
  xcodebuild -project SlideSnap.xcodeproj -scheme SlideSnap -configuration Debug -destination "id=$U" -derivedDataPath $DD build -quiet 2>&1 | grep -E "error|BUILD" | head -20
  APP=$DD/Build/Products/Debug-iphonesimulator/SlideSnap.app
  [[ -d $APP ]] || { echo "빌드 실패"; exit 1; }
  rm -rf $SCR/wt/demo-slidesnap; python3 scripts/screenshots/make_demo_photos.py ko $SCR/wt/demo-slidesnap >/dev/null
  xcrun simctl uninstall $U $B 2>/dev/null; xcrun simctl install $U $APP
  xcrun simctl privacy $U grant camera $B 2>/dev/null
  G=$(xcrun simctl get_app_container $U $B $G_ID)
  rm -rf "$G/ShareInbox" "$G/DemoShare"; cp -R $SCR/wt/demo-slidesnap/ShareInbox $SCR/wt/demo-slidesnap/DemoShare "$G/"
  sleep 3
  xcrun simctl launch $U $B -AppleLanguages "(ko)" -AppleLocale ko_KR -onboardingSeen YES -leeo.sale.snoozedUntil 4102444800 >/dev/null
  D=$(xcrun simctl get_app_container $U $B data)
  for i in {1..90}; do
    [[ -z "$(ls "$G/ShareInbox" 2>/dev/null)" && -f $D/Documents/store.json ]] && break; sleep 2
  done
  sleep 10; echo setup done; exit 0
fi
MEMO_ARGS=("${(@f)$(python3 -c "
import sys; sys.path.insert(0, 'scripts/screenshots'); from slides import MEMOS
for i, m in MEMOS['ko'].items(): print(f'-SSDemoMemo{i}'); print(m)")}")
for scr in ${=SCREENS:-list detail}; do
  xcrun simctl terminate $U $B 2>/dev/null; sleep 1
  xcrun simctl launch $U $B -AppleLanguages "(ko)" -AppleLocale ko_KR -SSDemoScreen $scr "${MEMO_ARGS[@]}" \
    -onboardingSeen YES -leeo.engagement.launchCount 1 -leeo.sale.snoozedUntil 4102444800 -leeo.celebration.done '(welcome)' >/dev/null
  sleep 9
  xcrun simctl io $U screenshot --type=png $OUT/$2-$scr-$3.png >/dev/null 2>&1
done
echo shot $2 $3
