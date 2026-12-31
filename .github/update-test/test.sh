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
# The app never rests, so uiautomator can't find anything. The buttons are the widest golden areas.
tap_golden_button() {
  # The home screen of the emulator sometimes hangs, and Android says so on top of our app
  adb shell am force-stop com.google.android.apps.nexuslauncher; sleep 3
  adb exec-out screencap > /tmp/raw.bin
  read -r X Y < <(python3 - <<'P'
import struct
data = open('/tmp/raw.bin', 'rb').read()
width, height = struct.unpack('<II', data[:8])
start = len(data) - width * height * 4
rows = []
for y in range(0, height, 4):
    line = data[start + y * width * 4:start + (y + 1) * width * 4]
    golden = sum(
        abs(line[x * 4] - 216) + abs(line[x * 4 + 1] - 178) + abs(line[x * 4 + 2] - 94) < 24
        for x in range(0, width, 8)
    )
    if golden * 8 > width * .55:
        rows.append(y)
if rows:
    print(width // 4, rows[len(rows) // 2])
P
)
  echo "golden button: ${X:-none} ${Y:-}"
  [ -n "${X:-}" ] && adb shell input tap "$X" "$Y"
}
start() { adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null; sleep "$1"; }

(cd /tmp/server && python3 -m http.server 8000 > /tmp/requests.txt 2>&1) &
trap 'kill %1' EXIT
adb root; sleep 5; adb wait-for-device
adb shell settings put global hide_error_dialogs 1
adb install -r /tmp/old.apk || fail install
adb shell appops set $APP REQUEST_INSTALL_PACKAGES allow
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS
echo "before: $(version)"

start 35
cat /tmp/requests.txt
grep -q version.json /tmp/requests.txt || fail "the app hasn't looked for an update"
picture update_offer
tap_golden_button || fail "no button"
for _ in $(seq 1 30); do grep -q 'app.apk' /tmp/requests.txt && break; sleep 2; done
grep -q 'app.apk' /tmp/requests.txt || fail "nothing was downloaded"
sleep 5; picture update_installing
for _ in $(seq 1 40); do [ "$(version)" = versionCode=2 ] && break; sleep 3; done
echo "after: $(version)"
[ "$(version)" = versionCode=2 ] || fail "not updated"

echo "--- back in the app, the way a user would"
sleep 5; picture update_done
# Android tells the app about its update when it has time for it
for _ in $(seq 1 30); do
  adb shell dumpsys notification --noredact | grep -q "The update is done" && break; sleep 3
done
adb shell dumpsys notification --noredact | grep -q "The update is done" || fail "no notification"
start 35; picture update_patch_notes
adb logcat -d | grep -E 'Force finishing|Killing .*boardgames' | tail -5
tap_golden_button || fail "no patch notes"; sleep 5; picture update_home
adb shell cat $DATA/patch_notes.txt; echo
[ "$(adb shell cat $DATA/patch_notes.txt)" = "$NEW" ] || fail "the patch notes weren't closed, or weren't there"

adb logcat -d | grep -i 'AndroidRuntime.*FATAL' && fail "crash"
echo "ALL GOOD"
