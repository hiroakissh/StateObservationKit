#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

scratch="$PWD/.build/compile-contract"
mkdir -p "$scratch/module-cache"
export CLANG_MODULE_CACHE_PATH="$scratch/module-cache"
args=(--build-system native --disable-sandbox --scratch-path "$scratch" --cache-path "$scratch/cache")
swift build "${args[@]}" --target StateObservationKit
bin_path="$(swift build "${args[@]}" --show-bin-path)"
swiftc -swift-version 6 -typecheck -I "$bin_path/Modules" Tests/CompileContract/Valid.swift

check_failure() {
    local fixture="$1"
    local expected="$2"
    if swiftc -swift-version 6 -typecheck -I "$bin_path/Modules" "$fixture" > "$scratch/diagnostic.log" 2>&1; then
        echo "Invalid fixture compiled: $fixture" >&2
        return 1
    fi
    if ! grep -F "$expected" "$scratch/diagnostic.log" >/dev/null; then
        cat "$scratch/diagnostic.log" >&2
        return 1
    fi
}

check_failure Tests/CompileContract/WrongInput.swift "cannot convert value of type 'Event'"
check_failure Tests/CompileContract/RejectWithEffect.swift "extra argument 'effect'"
check_failure Tests/CompileContract/RuntimePermissions.swift "cannot convert value of type 'ExportEvent'"
check_failure Tests/CompileContract/RuntimePermissions.swift "has no member 'close'"
check_failure Tests/CompileContract/RemovedRuntime.swift "cannot find type 'ObservationDrivenStateMachine'"
check_failure Tests/CompileContract/RemovedRuntime.swift "cannot find type 'TransitionDrivenStateMachine'"
