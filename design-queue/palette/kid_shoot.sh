#!/bin/zsh
# usage: kid_shoot.sh <screen events|calendar> <appearance> <hc enabled|disabled> <outfile>
U=52983AB3-6A56-4D4A-AD7B-10C1CA3970E5; B=com.devkoan.CalendarSnap
xcrun simctl terminate $U $B 2>/dev/null
xcrun simctl ui $U appearance $2
xcrun simctl ui $U increase_contrast $3
xcrun simctl spawn $U defaults write $B leeo.sale.snoozedUntil -date "2030-01-01 00:00:00 +0000"
xcrun simctl spawn $U defaults write $B leeo.engagement.launchCount -int 1
xcrun simctl launch $U $B -AppleLanguages "(ko)" -AppleLocale ko_KR -demoLang ko -demoScreen $1 >/dev/null
sleep 6
xcrun simctl io $U screenshot $4 >/dev/null 2>&1
