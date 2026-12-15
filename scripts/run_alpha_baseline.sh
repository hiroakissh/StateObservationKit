#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
scratch="$root/.build/alpha-baseline"
legacy_commit="84d75697074107094483764c3345d477e3c08665"
fixture="Tests/StateObservationKitTests/AlphaBaselineTests.swift"

if ! git diff --quiet HEAD -- "$fixture" scripts/run_alpha_baseline.sh Sources Package.swift; then
    echo "Commit the candidate and measurement changes before collecting evidence." >&2
    exit 1
fi

mkdir -p "$scratch/clang"
export CLANG_MODULE_CACHE_PATH="$scratch/clang"
export SOK_ALPHA_BASELINE=1
legacy_source="$(mktemp -d "$scratch/legacy.XXXXXXXX")"

if ! git cat-file -e "$legacy_commit^{commit}"; then
    echo "Fetch tag 0.4.0 to obtain the fixed comparison commit $legacy_commit." >&2
    exit 1
fi
git archive "$legacy_commit" | tar -xf - -C "$legacy_source"
cp "$root/$fixture" "$legacy_source/$fixture"

{
    printf 'SOK_BASELINE candidate_commit=%s\n' "$(git rev-parse HEAD)"
    swift --version
    uname -m
    swift test -c release --disable-sandbox --scratch-path "$scratch/candidate-build" \
        --cache-path "$scratch/cache" --filter AlphaBaselineTests
} 2>&1 | tee "$scratch/candidate.log"

(
    cd "$legacy_source"
    printf 'SOK_BASELINE legacy_commit=%s\n' "$legacy_commit"
    swift --version
    uname -m
    swift test -c release --disable-sandbox --scratch-path "$legacy_source/build" \
        --cache-path "$scratch/cache" -Xswiftc -DSOK_BASELINE_LEGACY --filter AlphaBaselineTests
) 2>&1 | tee "$scratch/legacy.log"
