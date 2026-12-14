#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
# Keep the published manifest compatible with 5.9. A global -Xswiftc
# -swift-version override also changes SwiftPM's generated XCTest runner.
mkdir -p .build
package="$(mktemp -d "$PWD/.build/swift6.XXXXXXXX")"
trap 'rm -rf -- "$package"' EXIT
cp -R Package.swift Sources Tests "$package/"
if [[ -d Examples ]]; then
    cp -R Examples "$package/"
fi
cd "$package"
swift package tools-version --set 6.0
swift test -Xswiftc -strict-concurrency=complete
