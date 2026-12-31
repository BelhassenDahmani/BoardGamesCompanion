#!/usr/bin/env bash
# Does the app find an update, download it and hand it to Android?
set -uo pipefail
APP=com.belhassen.boardgamescompanion
DATA=/data/data/$APP/app_flutter
NEW=$(jq -r '.[0].version' board_games_companion/assets/patch_notes.json)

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
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS
echo "before: $(version)"

start 35
cat /tmp/requests.txt
grep -q version.json /tmp/requests.txt || fail "the app hasn't looked for an update"
picture update_offer
# The app never rests, so uiautomator can't find the button and its place is fixed
adb shell input tap 539 1811
for _ in $(seq 1 30); do grep -q 'app.apk' /tmp/requests.txt && break; sleep 2; done
grep -q 'app.apk' /tmp/requests.txt || fail "nothing was downloaded"
sleep 5; picture update_installing
for _ in $(seq 1 40); do [ "$(version)" = versionCode=2 ] && break; sleep 3; done
echo "after: $(version)"
[ "$(version)" = versionCode=2 ] || fail "not updated"

echo "--- back in the app, the way a user would"
sleep 5; picture update_done
adb shell dumpsys notification --noredact | grep -q "The update is done" || fail "no notification"
start 35; picture update_patch_notes
adb logcat -d | grep -E 'Force finishing|Killing .*boardgames' | tail -5
adb shell input tap 539 2168; sleep 5; picture update_home
adb shell cat $DATA/patch_notes.txt; echo
[ "$(adb shell cat $DATA/patch_notes.txt)" = "$NEW" ] || fail "the patch notes weren't closed, or weren't there"

adb logcat -d | grep -i 'AndroidRuntime.*FATAL' && fail "crash"
echo "ALL GOOD"
