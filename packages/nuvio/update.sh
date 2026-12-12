#!/usr/bin/env bash
set -euo pipefail

PACKAGE_DIR="$(realpath "$(dirname "$0")")"
cd "$PACKAGE_DIR"

currentVersion=$(grep -oP 'version\s*=\s*"\K[^"]+' "$PACKAGE_DIR/default.nix")

# Nuvio publishes alpha builds as regular (non-prerelease) GitHub releases, so
# pick the newest release that actually ships a Linux x86_64 AppImage.
release=$(
    gh api --paginate --slurp repos/NuvioMedia/NuvioDesktop/releases |
        jq -r '
            (add // [])
            | map(select(.draft == false))
            | map(
                . as $release
                | ([.assets[] | select(.name | test("^Nuvio-Linux-x86_64-.*\\.AppImage$"))] | first) as $asset
                | select($asset != null)
                | { version: $release.tag_name, url: $asset.browser_download_url }
            )
            | first // empty
        '
)

latestVersion=$(echo "$release" | jq -r '.version // empty')
downloadUrl=$(echo "$release" | jq -r '.url // empty')

if [[ -z "$latestVersion" || -z "$downloadUrl" ]]; then
    echo "Could not determine the latest Nuvio version with a Linux AppImage"
    exit 1
fi

if [[ "$currentVersion" == "$latestVersion" ]]; then
    echo "nuvio is up-to-date: $currentVersion"
    exit 0
fi

echo "Updating nuvio: $currentVersion -> $latestVersion"

tmpFile=$(mktemp)
trap 'rm -f "$tmpFile"' EXIT
curl -fsSL "$downloadUrl" -o "$tmpFile"
newHash=$(nix hash file --type sha256 --sri "$tmpFile")

if [[ -z "$newHash" ]]; then
    echo "Failed to calculate hash for $downloadUrl"
    exit 1
fi

sed -i -E "s@(version\s*=\s*\")[^\"]+@\1${latestVersion}@" "$PACKAGE_DIR/default.nix"
sed -i -E "s@(hash\s*=\s*\")[^\"]+@\1${newHash}@" "$PACKAGE_DIR/default.nix"

if [[ -n "${GITHUB_ENV:-}" ]]; then
    echo "UPDATE_DETECTED=true" >> "$GITHUB_ENV"
    echo "LATEST_VERSION=$latestVersion" >> "$GITHUB_ENV"
fi

echo "nuvio updated to $latestVersion"
