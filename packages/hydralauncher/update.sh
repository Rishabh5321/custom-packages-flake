#!/usr/bin/env bash
set -euo pipefail

# Hydralauncher Update Script

PACKAGE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_FILE="$PACKAGE_DIR/default.nix"

CURRENT_VERSION=$(grep -oP 'version\s*=\s*"\K[^"]+' "$PACKAGE_FILE" || echo "0.0.0")
CURRENT_APPIMAGE_NAME=$(grep -oP 'appimageName\s*=\s*"\K[^"]+' "$PACKAGE_FILE" || echo "")
echo "Current version: $CURRENT_VERSION"

echo "Fetching releases from GitHub API..."
RELEASES=$(gh api --paginate --slurp repos/hydralauncher/hydra/releases)

# Upstream changed the AppImage asset naming in 5.x (Hydra-Neo-X.Y.Z-<commit>-x86_64.AppImage),
# so resolve the asset from the release instead of constructing its name. Skip releases that
# do not ship a Linux x86_64 AppImage (for example, v5.0.1).
LATEST_RELEASE=$(echo "$RELEASES" | jq -c '
  (add // [])
  | map(select(.prerelease == false and .draft == false))
  | map(
      . as $release
      | ([.assets[] | select(.name | test("x86_64\\.AppImage$"; "i"))] | first) as $asset
      | select($asset != null)
      | {
          tag: $release.tag_name,
          assetName: $asset.name,
          downloadUrl: $asset.browser_download_url
        }
    )
  | first // empty
')

LATEST_TAG=$(echo "$LATEST_RELEASE" | jq -r '.tag // empty')
LATEST_VERSION=$(echo "$LATEST_TAG" | sed 's/^v//')
LATEST_APPIMAGE_NAME=$(echo "$LATEST_RELEASE" | jq -r '.assetName // empty')
DOWNLOAD_URL=$(echo "$LATEST_RELEASE" | jq -r '.downloadUrl // empty')

if [ -z "$LATEST_VERSION" ] || [ -z "$LATEST_APPIMAGE_NAME" ] || [ -z "$DOWNLOAD_URL" ]; then
    echo "Could not find a stable release with a Linux x86_64 AppImage."
    exit 1
fi

echo "Latest version: $LATEST_VERSION"
echo "Latest AppImage: $LATEST_APPIMAGE_NAME"

if [ "$CURRENT_VERSION" = "$LATEST_VERSION" ] && [ "$CURRENT_APPIMAGE_NAME" = "$LATEST_APPIMAGE_NAME" ]; then
    echo "Hydralauncher is up-to-date."
    if [ -n "${GITHUB_ENV:-}" ]; then
        echo "UPDATE_DETECTED=false" >> "$GITHUB_ENV"
    fi
    exit 0
fi

echo "Update needed: $CURRENT_VERSION -> $LATEST_VERSION"
if [ -n "${GITHUB_ENV:-}" ]; then
    echo "UPDATE_DETECTED=true" >> "$GITHUB_ENV"
    echo "LATEST_VERSION=$LATEST_VERSION" >> "$GITHUB_ENV"
fi

# Calculate Hash
echo "Download URL: $DOWNLOAD_URL"

TEMP_FILE=$(mktemp)
trap 'rm -f "$TEMP_FILE"' EXIT
curl -fsSL "$DOWNLOAD_URL" -o "$TEMP_FILE"
NEW_HASH=$(nix hash file --type sha256 --sri "$TEMP_FILE")

if [ -z "$NEW_HASH" ]; then
    echo "Failed to calculate hash."
    exit 1
fi

echo "New Hash: $NEW_HASH"

# Update version, asset name and hash only after the download succeeded
sed -i -E "s@(version\s*=\s*\")[^\"]+@\1${LATEST_VERSION}@" "$PACKAGE_FILE"
sed -i -E "s@(appimageName\s*=\s*\")[^\"]+@\1${LATEST_APPIMAGE_NAME}@" "$PACKAGE_FILE"
sed -i -E "s|(hash\s*=\s*\")[^\"]+(\";)|\1${NEW_HASH}\2|" "$PACKAGE_FILE"

echo "Hydralauncher updated to $LATEST_VERSION."
