#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
src=NoraApp/NoraApp
xcrun swiftc -o "$work/regression" Tests/PocketlyRegression.swift \
  "$src"/Models/*.swift NoraApp/NoraShared/NoraWidgetSnapshot.swift \
  "$src"/Utilities/{NoraDefaults,MoneyFormatter,DecimalInputParser,GoalContribution}.swift \
  "$src"/Calculators/BudgetCalculator.swift \
  "$src"/Services/{ManualTransactionService,TransactionBalanceService,PlannedExpensePostingService,MonthlySnapshotService,CalendarSafety,LocalReset}.swift
"$work/regression"
