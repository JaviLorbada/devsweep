#!/usr/bin/env bash
#
# Packages the app from the PengkiApp executable: an Info.plist with the
# bundle id and version from version.env, the icon compiled from its Icon
# Composer file in docs/icon, the App Intents' metadata, Sparkle's
# framework, and a signature. Prints the bundle's path.
#
# Usage: Scripts/package_app.sh [release|debug]   default release
#
# What it packages is a development build, "Pengki Dev" with its own icon
# (docs/icon/development), its own bundle id (the released one's plus .dev,
# or .debug for a debug build) and so its own settings and last scan: it can
# run beside the released app and be told apart. FOR_RELEASE=1, as
# Scripts/build_release.sh sets it, packages the app people download:
# Pengki, its bundle id and icon.
# A release build goes to build/, a debug one to build/debug/; OUTPUT names
# another folder.
#
# Updates: the app people download looks for them at version.env's
# UPDATE_FEED_URL, and trusts those signed with UPDATE_PUBLIC_KEY's private
# half. A development build has no feed, so it never offers to replace
# itself with a release. FEED_URL and PUBLIC_KEY give a development build a
# feed and a key of its own, as Scripts/try_update.sh does to try an update
# from a local appcast; the app people download ignores them.
#
# Signing: ad hoc, unless DEVELOPER_ID_APPLICATION names a Developer ID
# Application identity in the keychain; then hardened runtime and a secure
# timestamp, ready for Scripts/sign-and-notarize.sh. Sparkle's helpers and
# framework are signed first, then the app around them. App Sandbox stays off.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
config="${1:-${CONFIG:-release}}"
# shellcheck source=../version.env
source "$root/version.env"
if [[ -n "${FOR_RELEASE:-}" && "$config" != debug ]]; then
  name="$PRODUCT_NAME"
  bundle_id="$BUNDLE_ID"
  icon="$root/docs/icon/AppIcon.icon"
  development="<false/>"
  feed="$UPDATE_FEED_URL"
  public_key="$UPDATE_PUBLIC_KEY"
else
  name="$PRODUCT_NAME Dev"
  bundle_id="$BUNDLE_ID.dev"
  icon="$root/docs/icon/development/AppIcon.icon"
  development="<true/>"
  feed="${FEED_URL:-}"
  public_key="${PUBLIC_KEY:-$UPDATE_PUBLIC_KEY}"
fi
destination="${OUTPUT:-$root/build}/$name.app"
if [[ "$config" == debug ]]; then
  destination="${OUTPUT:-$root/build/debug}/$name.app"
  bundle_id="$BUNDLE_ID.debug"
fi

# Package.swift's platform, which the App Intents' metadata is built for too.
minimum_system=26.0

swift build --package-path "$root" -c "$config" --product PengkiApp >&2
bin="$(swift build --package-path "$root" -c "$config" --product PengkiApp --show-bin-path)"

# The bundle is put together in a temp folder and replaces the one in build/
# only once it is signed, so a failed step leaves the previous bundle whole.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/$name.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
executable="$app/Contents/MacOS/$PRODUCT_NAME"
cp "$bin/PengkiApp" "$executable"

# Sparkle, which updates the app, goes in Contents/Frameworks, where the
# executable looks for it once it has that rpath; SwiftPM gives it only
# @loader_path, for running from the build folder. ditto keeps the
# framework's symlinks, which its signature covers. Left out: the XPC
# services, which only a sandboxed app uses, and the headers and module
# map, which only building against it does, as Xcode leaves them out.
sparkle="$app/Contents/Frameworks/Sparkle.framework"
ditto "$bin/Sparkle.framework" "$sparkle"
rm -rf "$sparkle/XPCServices" "$sparkle/Versions/B/XPCServices"
for part in Headers PrivateHeaders Modules; do
  rm -rf "${sparkle:?}/$part" "$sparkle/Versions/B/$part"
done
# The linker's signature goes first, as the rpath would break it; the
# executable is signed again with the app.
codesign --remove-signature "$executable"
install_name_tool -add_rpath @executable_path/../Frameworks "$executable"

# The icon, from docs/icon/AppIcon.icon or the development build's: its
# layers and appearances in Assets.car, and a flat AppIcon.icns.
"$root/Scripts/compile_icon.sh" "$icon" "$app/Contents/Resources"
# Its license travels with it, and so do those of the code it builds on.
cp "$root/LICENSE" "$root/THIRD_PARTY_NOTICES.txt" "$app/Contents/Resources/"

# Which build this is, so a bundle can say what it was built from: the
# commit, whether the tree had uncommitted changes, whether it is signed for
# release, and whether it is a development build. The app shows the commit in
# About, and in the overview's status line unless it is signed for release;
# a development build names itself Pengki Dev and keeps its own last scan.
commit="$(git -C "$root" rev-parse --short HEAD 2>/dev/null || echo unknown)"
dirty="<false/>"
[[ -z "$(git -C "$root" status --porcelain 2>/dev/null)" ]] || dirty="<true/>"
identity="${DEVELOPER_ID_APPLICATION:-}"
release_signed="<false/>"
[[ -z "$identity" ]] || release_signed="<true/>"

# Sparkle's settings. Without SUEnableAutomaticChecks, it asks on the second
# launch whether to check automatically, so nothing is turned on unasked; it
# never sends a profile of the Mac. Automatic checks look every six hours,
# not Sparkle's once a day, so a release reaches the menu bar item soon.
# Without a feed, the app starts no updater.
updates="  <key>SUPublicEDKey</key><string>$public_key</string>
  <key>SUEnableSystemProfiling</key><false/>
  <key>SUScheduledCheckInterval</key><integer>21600</integer>"
[[ -z "$feed" ]] || updates+="
  <key>SUFeedURL</key><string>$feed</string>"

cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleDisplayName</key><string>$name</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleIdentifier</key><string>$bundle_id</string>
  <key>CFBundleExecutable</key><string>$PRODUCT_NAME</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIconName</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$MARKETING_VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>LSMinimumSystemVersion</key><string>$minimum_system</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>PengkiCommit</key><string>$commit</string>
  <key>PengkiTreeDirty</key>$dirty
  <key>PengkiReleaseSigned</key>$release_signed
  <key>PengkiDevelopment</key>$development
$updates
</dict>
</plist>
EOF

# The App Intents, which Shortcuts, Spotlight and Siri offer: the system
# reads them from Metadata.appintents in Contents/Resources, not from the
# code. Xcode makes it with two tools after linking. SwiftPM compiles what
# they read, the list of sources and the constant values, and runs neither,
# so they run here, with the flags Xcode passes them. The inputs are in
# SwiftPM's intermediates folder, which a new Xcode can move: then the build
# fails, as an app without its intents would still run, and ship.
case "$config" in
  debug) intermediates=Debug ;;
  *) intermediates=Release ;;
esac
arch="$(uname -m)"
objects="$(dirname "$(dirname "$bin")")/Intermediates.noindex/pengki.build/$intermediates/PengkiApp-p.build/Objects-normal/$arch"
constvalues=("$objects"/*.swiftconstvalues)
if [[ ! -f "$objects/PengkiApp.SwiftFileList" || ! -f "${constvalues[0]}" ]]; then
  echo "error: the App Intents' inputs aren't in $objects" >&2
  exit 1
fi
printf '%s\n' "${constvalues[@]}" > "$work/constvalues.list"
resources="$app/Contents/Resources"
metadata="$resources/Metadata.appintents"
toolchain="$(dirname "$(dirname "$(dirname "$(xcrun --find swift)")")")"
xcrun appintentsmetadataprocessor --module-name PengkiApp --toolchain-dir "$toolchain" \
  --sdk-root "$(xcrun --sdk macosx --show-sdk-path)" \
  --xcode-version "$(xcodebuild -version | awk '/Build version/ { print $3 }')" \
  --platform-family macOS --deployment-target "$minimum_system" \
  --target-triple "$arch-apple-macos$minimum_system" --bundle-identifier "$bundle_id" \
  --binary-file "$executable" --source-file-list "$objects/PengkiApp.SwiftFileList" \
  --swift-const-vals-list "$work/constvalues.list" --compile-time-extraction \
  --deployment-aware-processing --no-app-shortcuts-localization --output "$resources" >&2
if [[ ! -f "$metadata/extract.actionsdata" ]]; then
  echo "error: no App Intents metadata in $metadata" >&2
  exit 1
fi
# The second trains Siri on the App Shortcuts' phrases, in the Info.plist's
# development region. It exits 0 when it fails, so its output is the check.
xcrun appintentsnltrainingprocessor --infoplist-path "$app/Contents/Info.plist" \
  --temp-dir-path "$work/phrases" --bundle-id "$bundle_id" --product-path "$resources" \
  --extracted-metadata-path "$metadata" --archive-ssu-assets >&2
if [[ ! -d "$metadata/nlu" ]]; then
  echo "error: no App Shortcuts phrases in $metadata" >&2
  exit 1
fi

# Inside out, as nested code has to be: Sparkle's helpers, its framework,
# then the app. Each gets the hardened runtime, and none keeps the
# entitlements Sparkle's own ad hoc signature gave them.
sign() {
  if [[ -n "$identity" ]]; then
    codesign --force --sign "$identity" --options runtime --timestamp "$@" >&2
  else
    codesign --force --sign - --options runtime "$@" >&2
  fi
}
sign "$sparkle/Versions/B/Autoupdate"
sign "$sparkle/Versions/B/Updater.app"
sign "$sparkle"
if [[ -n "$identity" ]]; then
  sign "$app"
else
  # The hardened runtime loads only frameworks signed by the app's own team,
  # and an ad hoc signature has none, so an ad hoc build would refuse
  # Sparkle; it turns that check off, as Sparkle's docs suggest for
  # development. Signed with a Developer ID, one team signs both and the
  # check stays.
  cat > "$work/adhoc.entitlements" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.security.cs.disable-library-validation</key><true/>
</dict>
</plist>
EOF
  sign --entitlements "$work/adhoc.entitlements" "$app"
fi
codesign --verify --deep --strict "$app" >&2

mkdir -p "$(dirname "$destination")"
rm -rf "$destination"
mv "$app" "$destination"
echo "$destination"
