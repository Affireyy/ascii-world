#!/bin/bash
# Builds the version in the VERSION file and publishes it as a GitHub release.
# Installed copies of the app update from these releases.
set -euo pipefail
cd "$(dirname "$0")"

REPO="affireyy/ascii-world"
VERSION="$(tr -d '[:space:]' < VERSION)"
fail() { echo "Error: $1" >&2; exit 1; }
MODE="${1:-}"
[[ $# -le 1 && ( -z "$MODE" || "$MODE" == "--prerelease" ) ]] ||
  fail "Usage: bash release.sh [--prerelease]"
if [[ "$MODE" == "--prerelease" ]]; then
  [[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)*-beta\.[1-9][0-9]*$ ]] ||
    fail "Prerelease VERSION must look like 1.2.0-beta.1."
  [[ "$(git branch --show-current)" == "prerelease" ]] ||
    fail "Publish prereleases from the prerelease branch."
else
  [[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]] || fail "Stable VERSION must be numeric."
  [[ "$(git branch --show-current)" == "main" ]] ||
    fail "Publish stable releases from the main branch."
fi

command -v gh >/dev/null || fail "GitHub CLI is missing. Run: brew install gh"
gh auth status >/dev/null 2>&1 || fail "Not signed in. Run: gh auth login"
[[ -z "$(git status --porcelain)" ]] || fail "Commit your changes first."
git fetch --quiet origin
[[ "$(git rev-parse HEAD)" == "$(git rev-parse '@{u}')" ]] || fail "Your branch and GitHub differ. Push or pull first."

# An existing tag would attach the release to old code.
if git ls-remote --exit-code --tags origin "refs/tags/$VERSION" >/dev/null 2>&1; then
  fail "Tag $VERSION already exists. Raise the number in VERSION."
fi

NO_OPEN=1 bash build.sh

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# The updater looks for exactly this file name.
cp "Ascii World.dmg" "$TMP/AsciiWorld.dmg"

RELEASE_FLAGS=(--latest)
if [[ "$MODE" == "--prerelease" ]]; then
  RELEASE_FLAGS=(--prerelease --latest=false)
fi
gh release create "$VERSION" "$TMP/AsciiWorld.dmg" \
  --repo "$REPO" \
  --target "$(git rev-parse HEAD)" \
  --title "Ascii World $VERSION" \
  --generate-notes \
  "${RELEASE_FLAGS[@]}"
echo "Released $VERSION"