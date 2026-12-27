#!/bin/bash
# Makes the App Store screenshots in AppStore/screenshots from the real game.
#
#   Tools/make_screenshots.sh            iPhone 6.3" (1206x2622) and iPad 13" (2064x2752)
#   Tools/make_screenshots.sh iphone     only one of them
#
# Uses its own temporary simulators and deletes them afterwards. Needs Python 3 with Pillow (made with 10.4.0).
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
sim=""
cleanup() { if [ -n "$sim" ]; then xcrun simctl delete "$sim" || true; fi; rm -rf "$work"; }
trap cleanup EXIT

xcodebuild -quiet -project OLYMPUS.xcodeproj -scheme OLYMPUS -destination 'generic/platform=iOS Simulator' \
	-derivedDataPath "$work/build" build-for-testing
for device in ${1:-iphone ipad}; do
	case "$device" in
		iphone) model="iPhone 17" ;;
		ipad) model="iPad Pro 13-inch (M5)" ;;
		*) echo "Use iphone or ipad." >&2; exit 1 ;;
	esac
	sim="$(xcrun simctl create "OLYMPUS screenshots" "$model")"
	xcrun simctl bootstatus "$sim" -b >/dev/null
	xcrun simctl status_bar "$sim" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
	TEST_RUNNER_STORE_SCREENSHOTS=1 xcodebuild -quiet -project OLYMPUS.xcodeproj -scheme OLYMPUS -destination "id=$sim" \
		-derivedDataPath "$work/build" -resultBundlePath "$work/$device.xcresult" -parallel-testing-enabled NO \
		-only-testing:OLYMPUSUITests/StoreScreenshots test-without-building
	xcrun xcresulttool export attachments --path "$work/$device.xcresult" --output-path "$work/$device" >/dev/null
	python3 Tools/frame_screenshots.py "$work/$device" "$device"
	xcrun simctl delete "$sim"
	sim=""
done
