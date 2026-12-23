#!/usr/bin/env bash
# Run one test group on the GitHub Actions simulator, which the workflow has already started.
# The machine is new for every run. Wiping the simulator between groups cost about six minutes each time,
# and every group then ran while the fresh simulator was still busy setting itself up.
set -euo pipefail

suite=${1:?test group required}
id=${SIMULATOR_ID:?simulator ID required}
ui=PharmacyFinderUITests/FinderUITests

case "$suite" in
  unit) selection=(-only-testing:PharmacyFinderTests) ;;
  exact-town) selection=("-only-testing:$ui/testSearchKeyPrefersExactTown") ;;
  functional)
    # The accessibility audits run separately; the text-scaling audit is local
    # because XCTest's own audit timeout has failed on hosted runners.
    selection=(-only-testing:PharmacyFinderUITests
      "-skip-testing:$ui/testSearchKeyPrefersExactTown"
      "-skip-testing:$ui/testAccessibilityAuditInLightMode"
      "-skip-testing:$ui/testAccessibilityAuditInDarkMode"
      "-skip-testing:$ui/testAccessibilityAuditWithTheLargestText"
      "-skip-testing:$ui/testAccessibilityAuditOfTextScaling")
    ;;
  light) selection=("-only-testing:$ui/testAccessibilityAuditInLightMode") ;;
  dark) selection=("-only-testing:$ui/testAccessibilityAuditInDarkMode") ;;
  largest-text) selection=("-only-testing:$ui/testAccessibilityAuditWithTheLargestText") ;;
  *) echo "Unknown suite: $suite" >&2; exit 1 ;;
esac

mkdir -p results
xcrun simctl bootstatus "$id" -b
xcodebuild test-without-building -project PharmacyFinder.xcodeproj -scheme PharmacyFinder \
  -destination "platform=iOS Simulator,id=$id" -derivedDataPath build \
  -parallel-testing-enabled NO -test-timeouts-enabled YES \
  -default-test-execution-time-allowance 1200 -maximum-test-execution-time-allowance 1200 \
  -resultBundlePath "results/$suite.xcresult" "${selection[@]}" \
  2>&1 | tee "results/$suite.log"
