#!/bin/zsh
set -euo pipefail

project_root=${0:A:h:h}
developer_dir=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
derived_data=$(mktemp -d /tmp/scrollable-release.XXXXXX)
staging_dir=$(mktemp -d /tmp/scrollable-staging.XXXXXX)
output_dir="$project_root/dist"
identity=${DEVELOPER_ID_APPLICATION:--}

cleanup() {
  rm -rf -- "$derived_data" "$staging_dir"
}
trap cleanup EXIT

mkdir -p "$output_dir"
export DEVELOPER_DIR="$developer_dir"

xcodebuild \
  -project "$project_root/Scrollable.xcodeproj" \
  -scheme Scrollable \
  -configuration Release \
  -destination "platform=macOS,arch=arm64" \
  -derivedDataPath "$derived_data" \
  -archivePath "$derived_data/Scrollable.xcarchive" \
  CODE_SIGN_IDENTITY="$identity" \
  CODE_SIGN_STYLE=Manual \
  clean archive

app="$derived_data/Scrollable.xcarchive/Products/Applications/Scrollable.app"
staged_app="$staging_dir/Scrollable.app"
ditto "$app" "$staged_app"
sign_args=(--force --deep --sign "$identity" --options runtime)
if [[ "$identity" != "-" ]]; then
  sign_args+=(--timestamp)
fi
codesign "${sign_args[@]}" "$staged_app"
codesign --verify --deep --strict --verbose=2 "$staged_app"

archive="$output_dir/Scrollable-1.0.0.zip"
ditto -c -k --keepParent "$staged_app" "$archive"

if [[ "$identity" != "-" ]]; then
  : "${APPLE_ID:?Set APPLE_ID for notarization}"
  : "${APPLE_TEAM_ID:?Set APPLE_TEAM_ID for notarization}"
  : "${APP_SPECIFIC_PASSWORD:?Set APP_SPECIFIC_PASSWORD for notarization}"
  xcrun notarytool submit "$archive" --wait \
    --apple-id "$APPLE_ID" \
    --team-id "$APPLE_TEAM_ID" \
    --password "$APP_SPECIFIC_PASSWORD"
  xcrun stapler staple "$staged_app"
  ditto -c -k --keepParent "$staged_app" "$archive"
  spctl --assess --type execute --verbose=4 "$staged_app"
fi

shasum -a 256 "$archive" > "$archive.sha256"
echo "$archive"
cat "$archive.sha256"
