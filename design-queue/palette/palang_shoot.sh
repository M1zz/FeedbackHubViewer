#!/bin/zsh
# 사용: palang_shoot.sh <prefix> <suffix>   예: before light
U=945FBC4B-C727-4822-B968-4AB04A480EF6; APP=com.leeo.RotoscopeiPad
OUT=/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/팔랑북
DOCS=$(xcrun simctl get_app_container $U $APP data)/Documents/Projects
rocket=$(python3 -c "import uuid;print(str(uuid.uuid5(uuid.NAMESPACE_URL,'palangbook-sample-rocket')).upper())")
L=(-AppleLanguages "(ko)" -AppleLocale ko_KR)
shot() { for t in 1 2 3 4 5; do rm -f $1; xcrun simctl io $U screenshot --type=png $1 >/dev/null 2>&1; (( $(stat -f %z $1) > 250000 )) && break; sleep 3; done; }
xcrun simctl terminate $U $APP 2>/dev/null
xcrun simctl launch $U $APP -ScreenshotHome $L >/dev/null; sleep 6
shot $OUT/$1-home-$2.png
xcrun simctl terminate $U $APP 2>/dev/null
touch $DOCS/$rocket/project.json
xcrun simctl launch $U $APP $L >/dev/null; sleep 7
shot $OUT/$1-canvas-$2.png
echo done $1 $2
