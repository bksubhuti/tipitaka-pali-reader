#!/bin/bash
# Builds the macOS DMG for people who do not use the App Store, on this Mac,
# as the "Build macOS DMG" step of .github/workflows/apple.yml does: the app
# is signed only to run (no team, no secrets), so macOS asks once to allow
# it (Privacy & Security > Open Anyway).
#
#   tools/make_dmg.sh            builds build/dmg/TipitakaPaliReader-<version>.dmg
#   tools/make_dmg.sh --attach   and attaches it to the GitHub release v<version>
#
# Run it after the App Store build, not at the same time (both use build/).
set -euo pipefail
cd "$(dirname "$0")/.."

flutter build macos --release --config-only
ENT="$(mktemp -d)/dmg.entitlements"
cp macos/Runner/Release.entitlements "$ENT"
# Without a provisioning profile this entitlement stops the app from opening.
/usr/libexec/PlistBuddy -c 'Delete :com.apple.developer.associated-domains' "$ENT" 2>/dev/null || true
xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath build/macos/dd \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- \
  DEVELOPMENT_TEAM= \
  PROVISIONING_PROFILE_SPECIFIER= CODE_SIGN_ENTITLEMENTS="$ENT" build | tail -3
APP=$(find build/macos/dd/Build/Products/Release -maxdepth 1 -name '*.app' | head -1)
codesign -dv "$APP" 2>&1 | grep -E "Identifier|Signature"

VERSION=$(awk '/^version:/ {print $2}' pubspec.yaml)
# '+' in a release file name is changed by GitHub, so '_'.
DMG="build/dmg/TipitakaPaliReader-${VERSION/+/_}.dmg"
rm -rf build/dmg && mkdir -p build/dmg/src
cp -R "$APP" build/dmg/src/
ln -s /Applications build/dmg/src/Applications
hdiutil create -volname 'Tipitaka Pali Reader' -srcfolder build/dmg/src -format UDZO "$DMG" >/dev/null
rm -rf build/dmg/src
echo "Built $DMG ($(du -h "$DMG" | cut -f1))"

# The CLI build rewrites the Xcode project's signing settings; put them back.
git checkout -- macos/Runner.xcodeproj/project.pbxproj 2>/dev/null || true

if [ "${1:-}" = "--attach" ]; then
  gh release upload "v${VERSION}" "$DMG" --clobber
  echo "Attached to release v${VERSION}"
fi
