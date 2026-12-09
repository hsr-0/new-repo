#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
device="${IOS_TEST_DEVICE_ID:-}"
if [[ -z "$device" ]]; then
  device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
phones = []
for runtime, group in devices.items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(map(int, runtime.split(".iOS-")[-1].split("-")))
    for device in group:
        if device["isAvailable"] and device["name"].startswith("iPhone"):
            phones.append((device["state"] == "Booted", version, device["udid"]))
if not phones:
    sys.exit("No available iPhone Simulator runtime")
print(max(phones)[2])
')
  xcrun simctl bootstatus "$device" -b
fi
flutter pub get
flutter test integration_test/taxi_destination_ios_test.dart -d "$device" --reporter expanded
