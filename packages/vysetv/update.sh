#!/usr/bin/env bash
set -euo pipefail

PACKAGE_DIR="$(realpath "$(dirname "$0")")"
cd "$PACKAGE_DIR"

currentVersion=$(grep -oP 'version\s*=\s*"\K[^"]+' "$PACKAGE_DIR/default.nix")

# VyseTV publishes its Linux builds on GitLab. The API returns releases newest
# first, so take the first one that actually ships an x86_64 AppImage.
release=$(
    curl -fsSL "https://gitlab.com/api/v4/projects/ayman707-ux%2Fvysetvdownloads/releases?per_page=100" |
        jq -r '
            map(
                . as $release
                | ([.assets.links[] | select(.name == "VyseTV-x86_64.AppImage")] | first) as $asset
                | select($asset != null)
                | {
                    version: ($release.tag_name | ltrimstr("v")),
                    url: $asset.url
                }
            )
            | first // empty
        '
)

latestVersion=$(jq -r '.version // empty' <<<"$release")
downloadUrl=$(jq -r '.url // empty' <<<"$release")

if [[ -z "$latestVersion" || -z "$downloadUrl" ]]; then
    echo "Could not determine the latest VyseTV version with a Linux AppImage"
    exit 1
fi

if [[ "$currentVersion" == "$latestVersion" ]]; then
    echo "vysetv is up-to-date: $currentVersion"
    exit 0
fi

echo "Updating vysetv: $currentVersion -> $latestVersion"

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

echo "vysetv updated to $latestVersion"
