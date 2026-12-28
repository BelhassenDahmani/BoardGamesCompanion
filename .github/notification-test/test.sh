#!/usr/bin/env bash
# Runs the real app on an emulator: does an invitation arrive while the app is closed?
set -uo pipefail
APP=com.belhassen.boardgamescompanion
DATA=/data/data/$APP/app_flutter

fail() {
  echo "FAILED: $1"
  adb logcat -d | grep -iE 'flutter|workm|AndroidRuntime' | tail -60
  picture failed
  exit 1
}
picture() {
  adb exec-out screencap -p > "/tmp/$1.png"
  echo "SCREEN-BEGIN $1.png"; base64 -w 2000 "/tmp/$1.png"; echo "SCREEN-END"
}
requests() { wc -l < /tmp/requests.txt 2>/dev/null || echo 0; }

python3 .github/notification-test/server.py > /dev/null 2>&1 &
trap 'kill %1' EXIT
adb root; sleep 5; adb wait-for-device
adb install -r board_games_companion/build/app/outputs/flutter-apk/app-release.apk || fail install
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null; sleep 25
adb shell am force-stop $APP
OWNER=$(adb shell stat -c %u:%g $DATA | tr -d '\r')
echo '{"userId":"alex","accessToken":"a","refreshToken":"r","expiresAt":"2099-01-01T00:00:00.000"}' > /tmp/session.txt
adb push /tmp/session.txt $DATA/community_session.txt
adb shell chown "$OWNER" $DATA/community_session.txt
adb shell restorecon -R $DATA

echo "--- open, without news"
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null; sleep 30
echo "requests: $(requests)"; [ "$(requests)" -gt 0 ] || fail "the app has not asked the server"
picture open
adb shell ls -la $DATA | grep community_news || fail "no state was stored"
adb shell dumpsys notification --noredact | grep "pkg=$APP" && fail "news too early"

echo "--- community as the home page"
find_text() {
  python3 - "$1" <<'P'
import re, sys
for node in re.findall(r'<node [^>]*>', open('/tmp/ui.xml', encoding='utf8').read()):
    if sys.argv[1] in node:
        left, top, right, bottom = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node).groups())
        print((left + right) // 2, (top + bottom) // 2)
        break
P
}
tap() {
  # The first tries only wake up the accessibility tree of the app
  for _ in 1 2 3 4 5 6 7 8; do
    adb shell uiautomator dump /sdcard/ui.xml || true
    adb pull /sdcard/ui.xml /tmp/ui.xml && grep -q "$1" /tmp/ui.xml && break
    # The launcher of the emulator is slow and its warning covers the app
    grep -q "responding" /tmp/ui.xml && adb shell input tap $(find_text 'text="Wait"')
    sleep 3
  done
  POINT=$(find_text "$1")
  [ -n "$POINT" ] || return 1
  adb shell input tap $POINT
}
tap "Show TNDice here" || fail "the community is not offered"
sleep 12; picture home_community
adb shell am force-stop $APP
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null; sleep 25
picture home_again
tap "Collections" || fail "the own collections are gone"
sleep 4; picture home_collections

echo "--- closed, with an invitation"
adb shell input keyevent HOME; sleep 5
adb shell am kill $APP; sleep 3
adb shell pidof $APP && fail "the app is still running"
touch /tmp/invite
BEFORE=$(requests)
adb shell settings put global auto_time 0
adb shell "date @$(( $(date +%s) + 1200 ))" > /dev/null
for JOB in $(adb shell dumpsys jobscheduler | grep -oE "JOB #u0a[0-9]+/[0-9]+: [0-9a-f]+ $APP" | grep -oE '/[0-9]+' | tr -d / | sort -u); do
  echo "job $JOB"; adb shell cmd jobscheduler run -f $APP "$JOB"
done
for _ in $(seq 1 30); do
  adb shell dumpsys notification --noredact | grep -q "blake invites you to play" && break; sleep 3
done
echo "requests in the background: $(( $(requests) - BEFORE ))"
adb shell dumpsys notification --noredact | grep -E "pkg=$APP|android.title|android.text=|android.bigText" | head
adb shell dumpsys notification --noredact | grep -q "blake invites you to play" || fail "no notification"

echo "--- tap"
adb shell cmd statusbar expand-notifications; sleep 3
picture notification
adb shell uiautomator dump /sdcard/ui.xml > /dev/null; adb pull /sdcard/ui.xml /tmp/ui.xml > /dev/null
read -r X Y < <(python3 - <<'P'
import re
text = open('/tmp/ui.xml', encoding='utf8').read()
node = re.search(r'text="blake invites you to play"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', text)
if node:
    left, top, right, bottom = map(int, node.groups())
    print((left + right) // 2, (top + bottom) // 2)
P
)
[ -n "${X:-}" ] || fail "the notification is not on the screen"
adb shell input tap "$X" "$Y"; sleep 25
picture tapped
echo "ALL GOOD"
