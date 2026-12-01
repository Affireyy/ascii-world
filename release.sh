#!/bin/bash
# Builds the version in the VERSION file and publishes it as a GitHub release.
# Installed copies of the app update from these releases.
set -euo pipefail
cd "$(dirname "$0")"

REPO="affireyy/ascii-world"
VERSION="$(tr -d '[:space:]' < VERSION)"
fail() { echo "Error: $1" >&2; exit 1; }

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

gh release create "$VERSION" "$TMP/AsciiWorld.dmg" \
  --repo "$REPO" \
  --target "$(git rev-parse HEAD)" \
  --title "Ascii World $VERSION" \
  --generate-notes \
  --latest
echo "Released $VERSION"