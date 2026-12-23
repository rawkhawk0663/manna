#!/bin/bash
# Prüft die Sperre auf einem laufenden Android (Emulator oder Handy mit adb).
# Als gesperrte App dient «Einstellungen», die gibt es überall.
# Aufruf: tool/check_lock.sh <debug.apk>
set -u
APK=$1; PKG=app.manna.manna; APP=com.android.settings; FAILED=0

top() { adb shell dumpsys activity activities | grep -m1 -E 'topResumedActivity|mResumedActivity' | tr -d '\r'; }
wait_for() { # Text, Sekunden
  for _ in $(seq 1 "$2"); do top | grep -q "$1" && return 0; sleep 1; done; return 1; }
check() { if [ "$1" = 0 ]; then echo "OK      $2"; else echo "FEHLER  $2 (vorne: $(top))"; FAILED=1; fi; }

# Stand der Sperre setzen, Sprache Deutsch: freeUntil in Millisekunden, dazu weitere Einträge
setup() {
  adb shell am force-stop $PKG
  printf '%s' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?><map><boolean name=\"enabled\" value=\"true\" /><set name=\"blocked\"><string>$APP</string></set><long name=\"freeUntil\" value=\"$1\" /><int name=\"language\" value=\"1\" />${2:-}</map>" \
    | adb shell "run-as $PKG sh -c 'mkdir -p shared_prefs && cat > shared_prefs/sperre.xml'"
  adb shell am start -W -n $PKG/.MainActivity > /dev/null
  wait_for $PKG 30; sleep 3
}
open_app() { adb shell input keyevent HOME; sleep 2; adb shell am start -n $APP/.Settings > /dev/null; }
now() { adb shell date +%s | tr -d '\r'; }

adb install -r "$APK" > /dev/null || exit 1
adb shell appops set $PKG GET_USAGE_STATS allow
adb shell appops set $PKG SYSTEM_ALERT_WINDOW allow
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS

setup 0
adb shell dumpsys activity services $PKG | grep -q LockService; check $? "Dienst läuft"
open_app; wait_for $PKG 15; check $? "Gesperrte App: Manna kommt nach vorne"

adb shell input keyevent BACK; sleep 3
top | grep -q "$APP"; [ $? != 0 ]; check $? "Zurück führt nicht in die gesperrte App"

setup $(( ($(now) + 3600) * 1000 ))
open_app; wait_for $APP 10; sleep 6
top | grep -q $APP; check $? "Freie Zeit: App bleibt offen"

setup $(( ($(now) + 45) * 1000 ))
open_app; wait_for $APP 10; sleep 5
adb shell dumpsys notification --noredact | grep -q "Noch 1 Minute frei"; check $? "Hinweis vor dem Ablauf"
wait_for $PKG 60; check $? "Zeit abgelaufen: Manna kommt nach vorne"

# Andere Bibel-App: Als Ersatz dient irgendeine App, die es auf dem Emulator gibt.
READER=""
for p in com.google.android.deskclock com.android.deskclock com.google.android.contacts com.android.contacts com.google.android.calendar com.android.chrome; do
  adb shell pm path $p | grep -q package && { READER=$p; break; }
done
setup 0 "<set name=\"readers\"><string>$READER</string></set><int name=\"goalSec\" value=\"12\" />"
open_app; wait_for $PKG 15; check $? "Vor dem Lesen ist gesperrt"
adb shell input keyevent HOME; sleep 2
adb shell monkey -p "$READER" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
sleep 25
adb shell dumpsys notification --noredact | grep -q "Fertig gelesen"; check $? "Lesen in anderer App ($READER) zählt"
open_app; wait_for $APP 10; sleep 6
top | grep -q $APP; check $? "Danach ist die gesperrte App offen"
setup 0

adb shell input keyevent HOME; adb install -r "$APK" > /dev/null; sleep 6
adb shell dumpsys activity services $PKG | grep -q LockService; check $? "Nach einem Update läuft der Dienst wieder"
open_app; wait_for $PKG 15; check $? "Nach einem Update sperrt Manna weiter"

[ $FAILED = 0 ] || adb logcat -d | grep -iE "manna|ActivityTaskManager.*(block|BAL)|ForegroundService" | tail -60
exit $FAILED
