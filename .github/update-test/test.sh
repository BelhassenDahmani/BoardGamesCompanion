#!/usr/bin/env bash
# Does the app find an update, download it and hand it to Android?
set -uo pipefail
APP=com.belhassen.boardgamescompanion
DATA=/data/data/$APP/app_flutter

picture() {
  adb exec-out screencap -p > "/tmp/$1.png"
  echo "SCREEN-BEGIN $1.png"; base64 -w 2000 "/tmp/$1.png"; echo "SCREEN-END"
}
fail() {
  echo "FAILED: $1"
  adb logcat -d | grep -iE 'flutter|AndroidRuntime|FileProvider|PackageInstaller' | tail -60
  picture failed
  exit 1
}
version() { adb shell dumpsys package $APP | grep -oE 'versionCode=[0-9]+' | head -1; }
start() { adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null; sleep "$1"; }

(cd /tmp/server && python3 -m http.server 8000 > /tmp/requests.txt 2>&1) &
trap 'kill %1' EXIT
adb root; sleep 5; adb wait-for-device
adb install -r /tmp/old.apk || fail install
adb shell appops set $APP REQUEST_INSTALL_PACKAGES allow
echo "before: $(version)"

start 35
cat /tmp/requests.txt
grep -q version.json /tmp/requests.txt || fail "the app hasn't looked for an update"
picture update_offer
# The app never rests, so uiautomator can't find the button and its place is fixed
adb shell input tap 539 1811
for _ in $(seq 1 30); do grep -q 'app.apk' /tmp/requests.txt && break; sleep 2; done
grep -q 'app.apk' /tmp/requests.txt || fail "nothing was downloaded"
sleep 15; picture update_installer
tap() {
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null; adb pull /sdcard/ui.xml /tmp/ui.xml > /dev/null
  read -r X Y < <(python3 - <<'P'
import re
text = open('/tmp/ui.xml', encoding='utf8').read()
for node in re.finditer(r'text="(?:Update|Install|UPDATE|INSTALL)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', text):
    left, top, right, bottom = map(int, node.groups())
    print((left + right) // 2, (top + bottom) // 2)
    break
P
)
  [ -n "${X:-}" ] && adb shell input tap "$X" "$Y"
}
tap || fail "Android hasn't asked"
for _ in $(seq 1 30); do [ "$(version)" = versionCode=2 ] && break; sleep 3; done
echo "after: $(version)"
[ "$(version)" = versionCode=2 ] || fail "not updated"

echo "--- patch notes after the update"
# The window of Android stays until somebody closes it
adb shell input keyevent BACK; sleep 2; adb shell input keyevent HOME; sleep 2
adb shell am force-stop $APP
adb shell rm -f $DATA/patch_notes.txt
start 35; picture update_patch_notes
adb shell ls $DATA | grep patch_notes || fail "no patch notes"
echo "ALL GOOD"
