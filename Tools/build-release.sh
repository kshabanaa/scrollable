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

# A Finder-friendly distribution image: users drag the app to Applications.
ln -s /Applications "$staging_dir/Applications"
disk_image="$output_dir/Scrollable.dmg"
hdiutil create \
  -volname "Scrollable" \
  -srcfolder "$staging_dir" \
  -ov \
  -format UDZO \
  "$disk_image"

if [[ "$identity" != "-" ]]; then
  : "${APPLE_ID:?Set APPLE_ID for notarization}"
  : "${APPLE_TEAM_ID:?Set APPLE_TEAM_ID for notarization}"
  : "${APP_SPECIFIC_PASSWORD:?Set APP_SPECIFIC_PASSWORD for notarization}"
  xcrun notarytool submit "$disk_image" --wait \
    --apple-id "$APPLE_ID" \
    --team-id "$APPLE_TEAM_ID" \
    --password "$APP_SPECIFIC_PASSWORD"
  xcrun stapler staple "$disk_image"
  spctl --assess --type open --context context:primary-signature --verbose=4 \
    "$disk_image"
fi

shasum -a 256 "$disk_image" > "$disk_image.sha256"
echo "$disk_image"
cat "$disk_image.sha256"
