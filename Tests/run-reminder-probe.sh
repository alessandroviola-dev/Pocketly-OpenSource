#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
src=NoraApp/NoraApp
app="$work/Probe.app"
mkdir "$app"
id=dev.pocketly.syntheticprobe
sim=${1:?Pass the UDID of a dedicated booted test simulator}
python3 - "$app/Info.plist" "$id" <<'PY'
import sys, plistlib
with open(sys.argv[1], 'wb') as f:
    plistlib.dump(dict(CFBundleIdentifier=sys.argv[2], CFBundleExecutable='Probe', CFBundleName='Probe',
        CFBundlePackageType='APPL', CFBundleVersion='1', CFBundleShortVersionString='1.0',
        UILaunchScreen={}, NSCalendarsFullAccessUsageDescription='Create, edit and remove synthetic simulator events only.'), f)
PY
xcrun --sdk iphonesimulator swiftc -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  -target "$(uname -m)-apple-ios26.0-simulator" -o "$app/Probe" Tests/ReminderProbe.swift \
  "$src"/Models/*.swift "$src"/Utilities/{NoraDefaults,MoneyFormatter,GoalContribution}.swift \
  "$src"/Services/{CalendarSafety,CalendarEventService,LocalNotificationService,PlannedExpensePostingService,TransactionBalanceService}.swift
codesign -s - "$app"
xcrun simctl install "$sim" "$app"
result="$(xcrun simctl get_app_container "$sim" "$id" data)/Documents/result"
for action in revoke grant; do
  xcrun simctl privacy "$sim" "$action" calendar "$id"
  rm -f "$result"
  xcrun simctl launch --terminate-running-process "$sim" "$id" >/dev/null
  for _ in {1..30}; do [[ -f $result ]] && break; sleep 1; done
  test -f "$result"
  echo "$(<"$result")"
  if [[ $action == grant ]]; then grep -q '^PASS full' "$result"; else grep -q '^PASS denied' "$result"; fi
done
