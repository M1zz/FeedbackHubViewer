#!/bin/sh
# 홍보 영상 원본 녹화 — UI 테스트 하나가 앱을 눌러 가는 동안 시뮬레이터 화면을 녹화한다.
#
#   sh record.sh <시뮬레이터 UDID> <테스트 (예: Shots/MyFiPromo/testNewWay)> <out.mov>
#
# 앱은 미리 그 시뮬레이터에 깔아 둔다. 결과 .mov 는 scripts/promo-video.py 의 source 로 쓴다.
# 테스트가 찍는 "MARK 이름 시각" 과 맨 끝의 "REC-START 시각" 으로 컷 위치를 잡는다.
set -e
UDID="$1"; TEST="$2"; OUT="$3"
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"
xcodegen generate >/dev/null   # 장면 파일이 늘면 프로젝트에도 들어가게 늘 새로
DD="${TMPDIR:-/tmp}/promo-recorder-dd"
xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcodebuild build-for-testing -project PromoRecorder.xcodeproj -scheme Shots \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$DD" -quiet
rm -f "$OUT"
xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT" &
REC=$!
sleep 2
START=$(python3 -c 'import time; print(time.time())')
xcodebuild test-without-building -project PromoRecorder.xcodeproj -scheme Shots \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$DD" -only-testing:"$TEST" 2>&1 \
  | grep -E "^MARK |PROBE|error:|Test Case.*(passed|failed)" || true
kill -INT $REC
wait $REC 2>/dev/null || true
echo "REC-START $START (녹화 명령을 내린 2초 뒤)"
