#!/bin/bash

set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version_file="$root_dir/VERSION"
version_pattern='[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?'
release_branch_pattern="^feature/release-${version_pattern}$"

read_version_file() {
  if [[ ! -f "$version_file" ]]; then
    echo "VERSION file not found at $version_file" >&2
    return 1
  fi

  tr -d '[:space:]' < "$version_file"
}

validate_version() {
  local version="$1"

  if [[ -z "$version" ]]; then
    echo "VERSION must not be empty." >&2
    return 1
  fi

  if [[ ! "$version" =~ ^${version_pattern}$ ]]; then
    echo "VERSION must use semantic version format MAJOR.MINOR.PATCH or MAJOR.MINOR.PATCH-prerelease: $version" >&2
    return 1
  fi
}

is_release_branch_name() {
  local branch="$1"
  [[ "$branch" =~ $release_branch_pattern ]]
}

get_version_from_ref() {
  local ref="$1"
  git show "$ref:VERSION" 2>/dev/null | tr -d '[:space:]'
}

write_release_decision() {
  local previous_ref="$1"
  local target_ref="$2"
  local current previous reason changed tag_commit
  current="$(read_version_file)"
  validate_version "$current"
  git rev-parse --verify "$previous_ref^{commit}" >/dev/null
  target_ref="$(git rev-parse --verify "$target_ref^{commit}")"
  if git cat-file -e "$previous_ref:VERSION" 2>/dev/null; then
    previous="$(get_version_from_ref "$previous_ref")"
    validate_version "$previous"
    if [[ "$current" == "$previous" ]]; then
      changed=false
      reason=unchanged
    else
      changed=true
      reason=version-bumped
    fi
  elif tag_commit="$(git rev-parse -q --verify "refs/tags/$current^{commit}")"; then
    if [[ "$tag_commit" == "$target_ref" ]]; then
      changed=true
      reason=resume-bootstrap-release
    else
      changed=false
      reason=bootstrap-already-tagged
    fi
  else
    changed=true
    reason=bootstrap-new-version
  fi
  printf 'current=%s\nprevious=%s\nchanged=%s\nreason=%s\n' "$current" "${previous:-}" "$changed" "$reason"
}

command_name="${1:-}"

case "$command_name" in
  get)
    version="$(read_version_file)"
    validate_version "$version"
    printf '%s\n' "$version"
    ;;
  get-from-ref)
    ref="${2:?git ref is required}"
    version="$(get_version_from_ref "$ref")"
    validate_version "$version"
    printf '%s\n' "$version"
    ;;
  validate)
    version="$(read_version_file)"
    validate_version "$version"
    echo "[release-version] VERSION=$version"
    ;;
  release-decision)
    write_release_decision "${2:?previous commit is required}" "${3:?target commit is required}"
    ;;
  match-branch)
    branch="${2:?branch name is required}"
    prefix="feature/release-"

    if ! is_release_branch_name "$branch"; then
      echo "Release branch must use feature/release-<semver>: $branch" >&2
      exit 1
    fi

    version="$(read_version_file)"
    validate_version "$version"

    expected_version="${branch#${prefix}}"
    if [[ "$version" != "$expected_version" ]]; then
      echo "VERSION ($version) must match release branch suffix ($expected_version)." >&2
      exit 1
    fi

    echo "[release-version] branch=$branch VERSION=$version"
    ;;
  is-release-branch)
    branch="${2:?branch name is required}"
    if is_release_branch_name "$branch"; then
      echo "[release-version] release-branch=$branch"
      exit 0
    fi
    exit 1
    ;;
  *)
    echo "usage: $0 {get|get-from-ref|validate|release-decision|match-branch|is-release-branch}" >&2
    exit 1
    ;;
esac
