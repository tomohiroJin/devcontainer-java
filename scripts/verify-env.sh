#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
java -version 2>&1 | grep -E 'version "25[.]'
./gradlew --version | grep -Fx 'Gradle 9.9.4'
test "${LANG:-}" = ja_JP.UTF-8
# TZ follows the host (devcontainer.json, default Asia/Tokyo); it must be a known zone.
test -n "${TZ:-}" && test -f "/usr/share/zoneinfo/$TZ"
./gradlew --no-daemon clean build
