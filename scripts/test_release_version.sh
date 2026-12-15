#!/bin/bash

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

mkdir -p "$tmp_dir/scripts"
cp "$repo_root/scripts/release_version.sh" "$tmp_dir/scripts/release_version.sh"
chmod +x "$tmp_dir/scripts/release_version.sh"

run_in_fixture() {
  local version="$1"
  shift

  printf '%s\n' "$version" > "$tmp_dir/VERSION"
  "$tmp_dir/scripts/release_version.sh" "$@"
}

echo "[test-release-version] validate stable semver"
run_in_fixture "1.2.3" validate

echo "[test-release-version] validate prerelease semver"
run_in_fixture "1.2.3-beta.1" validate

echo "[test-release-version] match release branch"
run_in_fixture "1.2.3-beta.1" match-branch "feature/release-1.2.3-beta.1"

echo "[test-release-version] detect release branch"
run_in_fixture "1.2.3" is-release-branch "feature/release-1.2.3"

echo "[test-release-version] reject non-release branch prefix"
if run_in_fixture "1.2.3" is-release-branch "feature/release-governance"; then
  echo "non-release branch unexpectedly matched the release branch pattern" >&2
  exit 1
fi

echo "[test-release-version] reject invalid prerelease"
if run_in_fixture "1.0.0-." validate; then
  echo "invalid prerelease format unexpectedly passed validation" >&2
  exit 1
fi

echo "[test-release-version] reject mismatched branch/version"
if run_in_fixture "1.2.3" match-branch "feature/release-1.2.4"; then
  echo "branch/version mismatch unexpectedly passed validation" >&2
  exit 1
fi

echo "[test-release-version] release decision and bootstrap recovery"
(
  cd "$tmp_dir"
  git init -q
  git -c user.name=Fixture -c user.email=fixture@example.invalid commit --allow-empty -qm pre-version
  base="$(git rev-parse HEAD)"
  printf '2.0.0\n' > VERSION
  git add VERSION
  git -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm version
  ./scripts/release_version.sh release-decision "$base" HEAD | grep -qx 'reason=bootstrap-new-version'
  git tag 2.0.0 "$base"
  ./scripts/release_version.sh release-decision "$base" HEAD | grep -qx 'reason=bootstrap-already-tagged'
  git tag -d 2.0.0 >/dev/null
  git tag 2.0.0 HEAD
  ./scripts/release_version.sh release-decision "$base" HEAD | grep -qx 'reason=resume-bootstrap-release'
  ./scripts/release_version.sh release-decision HEAD HEAD | grep -qx 'reason=unchanged'
  printf '2.0.1\n' > VERSION
  ./scripts/release_version.sh release-decision HEAD HEAD | grep -qx 'reason=version-bumped'
  if ./scripts/release_version.sh release-decision invalid-ref HEAD; then
    echo "missing previous commit was incorrectly treated as bootstrap" >&2
    exit 1
  fi
)

echo "[test-release-version] all checks passed"
