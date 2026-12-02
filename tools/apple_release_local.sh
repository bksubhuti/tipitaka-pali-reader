#!/bin/bash
# Builds TPR for iOS and macOS on this Mac and uploads both to App Store
# Connect, then makes the DMG and attaches it to the GitHub release: the
# local stand-in for .github/workflows/apple.yml when GitHub has no Mac
# runner free. Signing is Xcode's automatic signing with the Apple account
# signed in to Xcode (Settings › Accounts); no keys from GitHub.
#
#   tools/apple_release_local.sh [ios|macos|both] [--no-dmg]
set -euo pipefail
cd "$(dirname "$0")/.."
WHAT="${1:-both}"
TEAM=4456F3J27A
TMP=$(mktemp -d)

export_plist() {   # $1 = extra keys
  cat > "$TMP/export.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>${TEAM}</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
  $1
</dict>
</plist>
EOF
}

flutter pub get >/dev/null
VERSION=$(awk '/^version:/ {print $2}' pubspec.yaml)
echo "TPR $VERSION"

if [ "$WHAT" = both ] || [ "$WHAT" = ios ]; then
  echo "== iOS: archive"
  flutter build ios --release --config-only
  xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Release \
    -destination 'generic/platform=iOS' -archivePath build/ios/Runner.xcarchive \
    -allowProvisioningUpdates archive | tail -3
  echo "== iOS: export and upload to App Store Connect"
  export_plist ""
  xcodebuild -exportArchive -archivePath build/ios/Runner.xcarchive \
    -exportOptionsPlist "$TMP/export.plist" -exportPath build/ios/upload \
    -allowProvisioningUpdates | tail -5
fi

if [ "$WHAT" = both ] || [ "$WHAT" = macos ]; then
  echo "== macOS: archive"
  flutter build macos --release --config-only
  xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
    -destination 'generic/platform=macOS' -archivePath build/macos/Runner.xcarchive \
    -allowProvisioningUpdates archive | tail -3
  echo "== macOS: export and upload to App Store Connect"
  export_plist ""
  xcodebuild -exportArchive -archivePath build/macos/Runner.xcarchive \
    -exportOptionsPlist "$TMP/export.plist" -exportPath build/macos/upload \
    -allowProvisioningUpdates | tail -5
fi

# The CLI builds rewrite the Xcode projects' signing settings; put them back.
git checkout -- ios/Runner.xcodeproj/project.pbxproj macos/Runner.xcodeproj/project.pbxproj 2>/dev/null || true

if [ "${2:-}" != "--no-dmg" ] && { [ "$WHAT" = both ] || [ "$WHAT" = macos ]; }; then
  echo "== DMG"
  tools/make_dmg.sh --attach
fi
echo "Done."
