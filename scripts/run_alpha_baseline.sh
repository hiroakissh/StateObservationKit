#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch="$PWD/.build/alpha-baseline"
mkdir -p "$scratch/clang"
export CLANG_MODULE_CACHE_PATH="$scratch/clang"
export SOK_ALPHA_BASELINE=1
swift --version
uname -m
swift test -c release --disable-sandbox --scratch-path "$scratch" --cache-path "$scratch/cache" --filter AlphaBaselineTests
