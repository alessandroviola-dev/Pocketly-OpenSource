#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
src=NoraApp/NoraApp
# A known accessible baseline may be supplied for a cross-version check.
# By default, test a round trip without requiring Git history (Download ZIP works).
baseline=${POCKETLY_BASELINE_REF:-}
previous=$src
if [[ -n "$baseline" ]]; then
  git archive "$baseline" "$src/Models" "$src/Utilities" | tar -xf - -C "$work"
  previous="$work/$src"
fi
for version in previous candidate; do
  root=$src
  if [[ $version == previous ]]; then root=$previous; fi
  xcrun swiftc -module-name NoraApp -o "$work/$version" Tests/StoreCompatibility.swift "$root"/Models/*.swift "$root"/Utilities/{NoraDefaults,MoneyFormatter,GoalContribution}.swift
done
"$work/previous" create "$work/fixture.store"
"$work/candidate" verify "$work/fixture.store"
echo 'Synthetic schema fixture reopened successfully'
if [[ $# == 1 ]]; then
  # Only an isolated, checkpointed offline copy. No data printed or committed.
  cp "$1" "$work/offline.store"
  # A consolidated SQLite backup lacks the WAL sidecars required by read-only Core Data.
  python3 - "$work/candidate" "$work/offline.store" <<'PY'
import sqlite3, subprocess, sys
with sqlite3.connect(sys.argv[2]) as db:
    assert db.execute('pragma journal_mode=WAL').fetchone() == ('wal',)
    assert db.execute('pragma integrity_check').fetchall() == [('ok',)]
    result = subprocess.run([sys.argv[1], 'offline', sys.argv[2]],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if result.returncode:
        sys.exit('Offline compatibility check failed')
PY
  echo 'Read-only compatibility check succeeded'
fi
