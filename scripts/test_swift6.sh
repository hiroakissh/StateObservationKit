#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
# The package manifest selects Swift 6 for all targets.
exec ./scripts/validate.sh
