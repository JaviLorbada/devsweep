#!/usr/bin/env bash
#
# Draws the app's window into PNG files without touching the real home folder:
# it builds a debug DevSweep Dev.app, makes a fake home in a temp folder with
# something in every item, puts stubs for xcrun, brew, pgrep, defaults and
# xcode-select first on PATH, and launches the app with that HOME. The app
# scans, draws its window into a file and quits. Nothing is cleaned.
#
# Usage: Scripts/snapshot.sh [output folder] [screen...]
#   screens: overview scanning blocks runtimes xcodes remove-runtime cleaned putback,
#            about, menubar (the menu bar item over its panel),
#            any with -light (default: overview); with WIDTH also
#            simulators android-studios android-sdk gradle worktrees
#   cleaned and putback clean what starts marked, in the fake home only, with
#   the Trash pointed at a folder inside it, and list what that folder holds.
#   SELECT picks an item, and SNAPSHOT_WIDTH=900 lays the drawing out that wide.
#   UPDATE=available or ready, with or without WIDTH, shows an update waiting,
#   as after the automatic check found or downloaded one: the menu bar item's dot
#   and its panel's row.
#
#        WIDTH=1100 Scripts/snapshot.sh [output folder] [screen...]
#   opens the real window that wide instead and captures it as the screen
#   shows it, glass and all, for overview, runtimes and xcodes. With it:
#   SELECT=derived-data selects an item (or a runtime id, or an Xcode by its
#   folder's name), CHART=blocks picks the chart, SCROLL=200 scrolls the
#   center panel down that many points, SETTINGS=General captures that
#   Settings tab instead, scrolled by SCROLL too and made HEIGHT tall when
#   given, and ACTIVE=1 draws the window as active when it can't be, as
#   while the screen is locked. MENU=1
#   captures the menu bar item's panel instead, and MENU=Help, or any menu's
#   title, that menu of the menu bar, open over the window, in macOS's own
#   appearance whatever the screen's name asks for. CLICK="x,y;x,y"
#   clicks those points from the window's top-left, THEN_WIDTHS=900,1400
#   resizes to each in turn, and PROBE=1 writes <screen>-<width>.txt, whether
#   the content fits the window; SIDEBAR_TIMING=1 traces the sidebar's
#   width as it hides, SIDEBAR_WIDTH=298 sets the sidebar that wide, and
#   SIDEBAR=hidden or shown hides or shows it;
#   CAPTURE_LOG=file keeps the app's trace. RELEASE_LOOK=1 leaves out the
#   development build's "Built from" note, as a release build does, for the
#   README's screenshots. WORKTREES=none makes no
#   worktrees, and PROJECT_FOLDERS='("~/.agents/worktrees")' sets the
#   project folders, ~/Developer otherwise, where the repository is.
#   CLONE=1 clones a dependency with git into dashboard's node_modules, and
#   a build script's sources into ferris's target, repositories that keep
#   those folders. XCODE_CLONE=1 makes Compass, a package,
#   build into its .build as `xcodebuild -derivedDataPath .build` does, with
#   a package Xcode cloned into its SourcePackages, which doesn't.
#   NESTED_CLONE=1 makes Lantern, a package whose build script keeps Xcode's
#   DerivedData per branch deeper in its .build, with a clone there too,
#   which doesn't keep it either. NOTE=1
#   points Pebble's .git at a missing disk, so git can't say whether it
#   tracks site's node_modules: a note from the scan.
#   The debug build is build/debug/DevSweep Dev.app, apart from the one you open.
#   While you work in another app, macOS won't let the app activate itself,
#   and its window would draw inactive; so once the scan is done the script
#   activates it through Launch Services, as a Dock click would, and only
#   once it is listed running, so it never starts a second copy. ACTIVE=1 is
#   for when nothing can activate it, as while the screen is locked.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-$root/build/snapshots}"
shift || true
screens=("${@:-overview}")
mkdir -p "$out"
out="$(cd "$out" && pwd)"

app="$("$root/Scripts/package_app.sh" debug)"
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")"
# Resolved, /private/var rather than /var, so the fake home matches the
# paths the scan finds under it and the window shows them with a ~.
work="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$work"' EXIT

# A copy that looks released: signed for release, which drops the status
# line's "Built from" note, named DevSweep, with its icon. The build in
# build/debug stays as it is.
if [[ -n "${RELEASE_LOOK:-}" ]]; then
  ditto "$app" "$work/DevSweep.app"
  app="$work/DevSweep.app"
  for set in "DevSweepReleaseSigned true" "DevSweepDevelopment false" "CFBundleName DevSweep" \
    "CFBundleDisplayName DevSweep"; do
    /usr/libexec/PlistBuddy -c "Set :$set" "$app/Contents/Info.plist"
  done
  "$root/Scripts/compile_icon.sh" "$root/docs/icon/AppIcon.icon" "$app/Contents/Resources"
  codesign --force --sign - "$app" 2>/dev/null
fi

blob() { mkdir -p "$(dirname "$1")"; dd if=/dev/zero of="$1" bs=1048576 count="$2" 2>/dev/null; }
plist() { mkdir -p "$(dirname "$1")"; printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict>%s</dict></plist>\n' "$2" > "$1"; }

# make_home <folder>: a fake home with something in every item.
make_home() {
  local home="$1" ws="$1/Developer" dd project pkg app_dir ds name size day folder app version build
  dd="$home/Library/Developer/Xcode/DerivedData"
  blob "$dd/CompilationCache.noindex/cache" 46
  blob "$dd/ModuleCache.noindex/cache" 9
  blob "$home/Library/Caches/Acme/CompilationCache.noindex/cache" 67
  local source_packages="$home/Library/Caches/Acme/SourcePackages"
  blob "$source_packages/checkouts/TrailKit/source" 12
  blob "$source_packages/repositories/TrailKit/pack" 18
  blob "$source_packages/artifacts/TrailKit/archive" 12
  for project in "Atlas 25 2026-10-19" "Fieldwork 9 2026-09-02" "Recipes 4 2026-03-11" "Pebble 2 2026-08-21" "Ledger 2 2026-07-14" "Notes 1 2026-05-02"; do
    read -r name size day <<< "$project"
    mkdir -p "$ws/$name/$name.xcodeproj"
    blob "$dd/$name-abcdefghijklmnop/Build/blob" "$size"
    plist "$dd/$name-abcdefghijklmnop/info.plist" \
      "<key>LastAccessedDate</key><date>${day}T10:00:00Z</date><key>WorkspacePath</key><string>$ws/$name/$name.xcodeproj</string>"
  done
  blob "$dd/WeatherDemo-abcdefghijklmnop/Build/blob" 6
  plist "$dd/WeatherDemo-abcdefghijklmnop/info.plist" \
    "<key>LastAccessedDate</key><date>2026-01-10T10:00:00Z</date><key>WorkspacePath</key><string>$ws/WeatherDemo/WeatherDemo.xcodeproj</string>"

  blob "$home/Library/Caches/org.swift.swiftpm/repositories/pack" 24
  ds="$home/Library/Developer/Xcode/iOS DeviceSupport"
  blob "$ds/iPhone17,1 27.0 (24A435)/Symbols/blob" 2
  blob "$ds/iPhone17,1 26.4 (23E244)/Symbols/blob" 9
  blob "$ds/iPhone15,2 26.6.1 (23G80)/Symbols/blob" 7
  blob "$ds/iPhone15,2 25.0 (22A100)/Symbols/blob" 3
  blob "$home/Library/Developer/CoreSimulator/Devices/F3062B90-F7DB-4DBF-A21D-9AF6BC6EC06D/data/blob" 8
  blob "$home/Library/Developer/CoreSimulator/Devices/0CD98AA9-475F-4336-BCD7-383B43BC4DBA/data/blob" 5
  for pkg in Core Networking Design Storage; do
    touch "$ws/Atlas/Packages/$pkg/Package.swift" 2>/dev/null || { mkdir -p "$ws/Atlas/Packages/$pkg"; touch "$ws/Atlas/Packages/$pkg/Package.swift"; }
    blob "$ws/Atlas/Packages/$pkg/.build/debug/blob" 3
  done
  blob "$ws/Fieldwork/build/Fieldwork.build/blob" 5
  mkdir -p "$ws/Fieldwork/build/XCBuildData"
  blob "$ws/Ledger/build/Ledger.build/blob" 2
  blob "$home/.npm/_cacache/content/blob" 11
  blob "$home/.npm/_npx/blob" 2
  blob "$home/Library/Containers/com.apple.CoreDevice.CoreDeviceService/Data/Library/Caches/AppInstallationBinaryDeltas/blob" 7
  blob "$home/Library/Caches/CocoaPods/blob" 5
  blob "$home/Library/Caches/ms-playwright/blob" 3
  blob "$home/Library/Caches/JetBrains/Toolbox/download/blob" 1
  mkdir -p "$ws/android/app"; touch "$ws/android/app/build.gradle.kts"
  blob "$ws/android/app/build/intermediates/blob" 4
  for project in "Atlas/web 24" "Pebble/site 5" "dashboard 3"; do
    read -r folder size <<< "$project"
    blob "$ws/$folder/node_modules/react/blob" "$size"
    printf '{ "private": true }\n' > "$ws/$folder/package.json"
  done
  if [[ -n "${CLONE:-}" ]]; then
    blob "$ws/dashboard/node_modules/chart-kit/blob" 2
    HOME="$home" git -C "$ws/dashboard/node_modules/chart-kit" init -q
    blob "$ws/ferris/target/debug/build/zlib-sys/out/zlib/blob" 1
    HOME="$home" git -C "$ws/ferris/target/debug/build/zlib-sys/out/zlib" init -q
  fi
  if [[ -n "${XCODE_CLONE:-}" ]]; then
    touch "$ws/Compass/Package.swift" 2>/dev/null || { mkdir -p "$ws/Compass"; touch "$ws/Compass/Package.swift"; }
    blob "$ws/Compass/.build/Build/Intermediates.noindex/blob" 8
    blob "$ws/Compass/.build/SourcePackages/checkouts/swift-collections/blob" 1
    HOME="$home" git -C "$ws/Compass/.build/SourcePackages/checkouts/swift-collections" init -q
    HOME="$home" git init -q --bare "$ws/Compass/.build/SourcePackages/repositories/swift-collections-1a2b3c"
  fi
  if [[ -n "${NESTED_CLONE:-}" ]]; then
    mkdir -p "$ws/Lantern"; touch "$ws/Lantern/Package.swift"
    local derived="$ws/Lantern/.build/DerivedData/main/Lantern-dqhkzvxnbaeolfrw"
    blob "$derived/Build/Intermediates.noindex/blob" 12
    blob "$derived/SourcePackages/checkouts/swift-collections/blob" 1
    HOME="$home" git -C "$derived/SourcePackages/checkouts/swift-collections" init -q
    HOME="$home" git init -q --bare "$derived/SourcePackages/repositories/swift-collections-1a2b3c"
  fi
  if [[ -n "${NOTE:-}" ]]; then
    ln -s "$home/Volumes/Missing/Pebble.git" "$ws/Pebble/.git"
  fi
  blob "$ws/Recipes/Pods/Alamofire/blob" 4
  touch "$ws/Recipes/Podfile.lock"
  blob "$ws/ferris/target/debug/deps/blob" 7
  touch "$ws/ferris/Cargo.toml"

  plist "$home/Applications/Android Studio.app/Contents/Info.plist" \
    "<key>CFBundleShortVersionString</key><string>2025.2</string><key>CFBundleVersion</key><string>AI-252.25557.131</string>"
  blob "$home/Applications/Android Studio.app/Contents/MacOS/studio" 14
  local sdk="$home/Library/Android/sdk" img avd="$home/.android/avd" api tag abi size tag_display
  for img in "android-36 google_apis_playstore arm64-v8a 18 Google_Play" "android-33 google_apis arm64-v8a 11 Google_APIs"; do
    read -r api tag abi size tag_display <<< "$img"
    mkdir -p "$sdk/system-images/$api/$tag/$abi"
    printf 'AndroidVersion.ApiLevel=%s\nSystemImage.TagDisplay=%s\nSystemImage.Abi=%s\n' "${api#android-}" "${tag_display//_/ }" "$abi" \
      > "$sdk/system-images/$api/$tag/$abi/source.properties"
    blob "$sdk/system-images/$api/$tag/$abi/system.img" "$size"
  done
  touch -t 202505010900 "$sdk/system-images/android-33/google_apis/arm64-v8a"
  mkdir -p "$sdk/platforms/android-36" "$sdk/platforms/android-33"
  printf 'Platform.Version=16\nAndroidVersion.ApiLevel=36\n' > "$sdk/platforms/android-36/source.properties"
  printf 'Platform.Version=13\nAndroidVersion.ApiLevel=33\n' > "$sdk/platforms/android-33/source.properties"
  blob "$sdk/platforms/android-36/android.jar" 3
  blob "$sdk/platforms/android-33/android.jar" 2
  blob "$sdk/build-tools/36.0.0/aapt2" 2
  blob "$sdk/emulator/qemu" 5
  blob "$sdk/platform-tools/adb" 1
  mkdir -p "$avd/Pixel_9.avd" "$avd/Old_Tablet.avd"
  printf 'avd.ini.displayname=Pixel 9\nimage.sysdir.1=system-images/android-36/google_apis_playstore/arm64-v8a/\ntarget=android-36\ntag.display=Google Play\n' \
    > "$avd/Pixel_9.avd/config.ini"
  blob "$avd/Pixel_9.avd/userdata-qemu.img" 6
  printf 'avd.ini.displayname=Old Tablet\nimage.sysdir.1=system-images/android-33/google_apis/arm64-v8a/\ntarget=android-33\ntag.display=Google APIs\n' \
    > "$avd/Old_Tablet.avd/config.ini"
  blob "$avd/Old_Tablet.avd/userdata-qemu.img" 4
  touch -t 202505010900 "$avd/Old_Tablet.avd/config.ini" "$avd/Old_Tablet.avd/userdata-qemu.img" "$avd/Old_Tablet.avd"
  blob "$home/.gradle/caches/modules-2/blob" 9
  blob "$home/.gradle/wrapper/dists/gradle-9.1.0-bin/blob" 4
  blob "$home/.gradle/daemon/9.1.0/blob" 1

  for app_dir in "Xcode.app 27.1 27B48" "Xcode-26.4.app 26.4 17E192"; do
    read -r app version build <<< "$app_dir"
    plist "$home/Applications/$app/Contents/Info.plist" "<key>CFBundleShortVersionString</key><string>$version</string>"
    plist "$home/Applications/$app/Contents/version.plist" "<key>ProductBuildVersion</key><string>$build</string>"
    blob "$home/Applications/$app/Contents/Developer/blob" 12
  done

  [[ "${WORKTREES:-}" == none ]] || make_worktrees "$home" "$ws/Atlas"
}

# make_worktrees <home> <repository>: makes the repository a git repository
# with three worktrees, one in each state the app shows: one with nothing to
# lose, kept in a hidden folder outside the project folders the way a tool
# keeps them, one with a change not committed, and one detached with a commit
# on no branch. Git runs with the fake home as HOME, and a fixed identity.
make_worktrees() {
  local home="$1" repo="$2" wt="$1/.agents/worktrees"
  fake_git() { HOME="$home" git -c user.name=Snapshot -c user.email=snapshot@example.com -c commit.gpgsign=false "$@" >/dev/null; }
  printf 'node_modules/\n.build/\nbuild/\n' > "$repo/.gitignore"
  fake_git -C "$repo" init -q -b main
  fake_git -C "$repo" add .gitignore
  fake_git -C "$repo" commit -q -m "Start Atlas"
  fake_git -C "$repo" worktree add -q -b fix-login "$wt/fix-login"
  blob "$wt/fix-login/node_modules/react-dom/blob" 41
  fake_git -C "$repo" worktree add -q -b new-onboarding "$repo/.tool/worktrees/new-onboarding"
  blob "$repo/.tool/worktrees/new-onboarding/node_modules/blob" 6
  printf 'Draft copy for the welcome screen\n' > "$repo/.tool/worktrees/new-onboarding/NOTES.md"
  fake_git -C "$repo" worktree add -q --detach "$wt/try-cache"
  blob "$wt/try-cache/.build/blob" 3
  fake_git -C "$wt/try-cache" commit -q --allow-empty -m "Try a shared cache"
}

# Today's default preferences, as launch arguments: they win over whatever
# the Settings window saved, and nothing is written.
defaults_args=(-scanOnLaunch YES -skippedItems "()" -staleDays 90 -moveToTrash YES
  -projectFolders "${PROJECT_FOLDERS:-(\"~/Developer\")}")

stubs="$work/stubs"
mkdir -p "$stubs"
now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
# iOS 18.5 lives in the Cryptex folder and has a download of its own, as an
# older runtime can, both in this run's temp folder, laid out as macOS lays
# them out. The download is as big as a real one: 9.1 GB in APFS clones of one
# 64 MB file, which share their blocks on disk, yet each counts, as du counts
# them.
download="$work/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/ios-18-5.asset"
mkdir -p "$download/AssetData"
dd if=/dev/zero of="$download/AssetData/download.dmg" bs=1048576 count=64 2>/dev/null
for part in $(seq 1 135); do
  cp -c "$download/AssetData/download.dmg" "$download/AssetData/part-$part"
done
cat > "$work/runtimes.json" <<EOF
{
  "6A1B2C3D-0000-4000-8000-000000000001": { "build": "24B5055e", "version": "27.1", "sizeBytes": 9019431321,
    "runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-1", "lastUsedAt": "$now" },
  "4C1F2B8E-0D3A-4F6B-9C21-7E5A1B2C3DA2": { "build": "22F77", "version": "18.5", "sizeBytes": 8160437862,
    "runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-18-5", "lastUsedAt": "2026-05-30T09:00:00Z",
    "path": "$work/Cryptex/ios-18-5/runtime.dmg",
    "parentImagePath": "$download/AssetData/download.dmg" },
  "9E8D7C6B-0000-4000-8000-000000000003": { "build": "23R61", "version": "26.1", "sizeBytes": 4187593113,
    "runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-1", "lastUsedAt": "2026-09-01T09:00:00Z" }
}
EOF
# Simulators in each of simctl's device sets: booted, used days ago, never
# used, unused for months, and the two whose runtime is gone, which the
# Simulators item deletes; the previews and testing sets hold what Xcode
# made there on its own.
recent="$(date -u -v-3d +%Y-%m-%dT%H:%M:%SZ)"
# simulator <udid> <name> <state> <bytes> [<last used>] [<available>]
simulator() {
  printf '{ "udid": "%s", "name": "%s", "state": "%s", "dataPathSize": %s, "isAvailable": %s%s }' "$1" "$2" "$3" \
    "$4" "${6:-true}" "${5:+, \"lastUsedAt\": \"$5\"}"
}
cat > "$work/devices.json" <<EOF
{ "devices": {
  "com.apple.CoreSimulator.SimRuntime.iOS-27-1": [
    $(simulator 79CDB9F9-4BD5-4272-A90E-ADDD1FB2A156 "iPhone 18 Pro Max" Booted 10322960384 "$now"),
    $(simulator 2E4F6A8C-0B1D-4E3F-9A5C-7D9E1F3A5B7C "iPhone 17" Shutdown 6012345344 "$recent"),
    $(simulator 5B0C5E2A-0D7E-4F7B-8C9A-3E1F2A4B6C8D "iPad Pro 13-inch (M5)" Shutdown 18452480),
    $(simulator C2D4E6F8-1A3B-4C5D-9E7F-0A2B4C6D8E0F "iPhone Air" Shutdown 6432124928 2026-08-07T22:41:49Z) ],
  "com.apple.CoreSimulator.SimRuntime.iOS-26-2": [
    $(simulator F3062B90-F7DB-4DBF-A21D-9AF6BC6EC06D "iPad Pro (M5)" Shutdown 8388608 2026-03-02T10:00:00Z false),
    $(simulator 0CD98AA9-475F-4336-BCD7-383B43BC4DBA "iPhone 17" Shutdown 5242880 2026-03-02T10:00:00Z false) ],
  "com.apple.CoreSimulator.SimRuntime.watchOS-26-1": [
    $(simulator 9A1B3C5D-7E9F-4A1B-8C3D-5E7F9A1B3C5D "Apple Watch Series 11 (46mm)" Shutdown 2147483648 \
      2026-09-01T09:00:00Z) ] } }
EOF
cat > "$work/devices-previews.json" <<EOF
{ "devices": { "com.apple.CoreSimulator.SimRuntime.iOS-27-1": [
  $(simulator 8E6A4C2B-7D5F-4E3A-B1C9-2F4D6E8A0B1C "iPhone 17 Pro" Shutdown 3460000000 2026-07-20T09:00:00Z),
  $(simulator 3C5E7A9B-1D3F-4B5D-8F1A-3C5E7A9B1D3F "iPhone 18 Pro" Shutdown 1200000000 "$recent") ] } }
EOF
cat > "$work/devices-testing.json" <<EOF
{ "devices": { "com.apple.CoreSimulator.SimRuntime.iOS-27-1": [
  $(simulator 4A6C8E0B-2D4F-4A6C-8E0B-2D4F6A8C0E2B "Clone 1 of iPhone 17" Shutdown 1073741824 "$recent") ] } }
EOF
cat > "$stubs/xcrun" <<EOF
#!/bin/bash
case "\$*" in
  "simctl list devices unavailable")
    echo "-- Unavailable: com.apple.CoreSimulator.SimRuntime.iOS-26-2 --"
    echo "    iPad Pro (M5) (F3062B90-F7DB-4DBF-A21D-9AF6BC6EC06D) (Shutdown) (unavailable, runtime profile not found)"
    echo "    iPhone 17 (0CD98AA9-475F-4336-BCD7-383B43BC4DBA) (Shutdown) (unavailable, runtime profile not found)"
    ;;
  "simctl runtime list -j") cat "$work/runtimes.json" ;;
  "simctl list devices -j") cat "$work/devices.json" ;;
  "simctl --set previews list devices -j") cat "$work/devices-previews.json" ;;
  "simctl --set testing list devices -j") cat "$work/devices-testing.json" ;;
  *) exit 1 ;;
esac
EOF
cat > "$stubs/brew" <<'EOF'
#!/bin/bash
case "$*" in
  *--dry-run*) echo "==> This operation would free approximately 38.2MB of disk space." ;;
  *) exit 1 ;;
esac
EOF
printf '#!/bin/bash\nexit 1\n' > "$stubs/pgrep"
printf '#!/bin/bash\nexit 1\n' > "$stubs/defaults"
# shellcheck disable=SC2016 # $HOME is for the stub to expand, when it runs.
printf '#!/bin/bash\necho "$HOME/Applications/Xcode.app/Contents/Developer"\n' > "$stubs/xcode-select"
chmod +x "$stubs"/*

for screen in "${screens[@]}"; do
  appearance=dark
  name="$screen"
  case "$screen" in
    *-light) appearance=light; screen="${screen%-light}" ;;
  esac
  # Every screen gets its own fresh home: cleaning changes it.
  home="$work/home-$name"
  make_home "$home"
  select=""
  [[ "$screen" == runtimes || "$screen" == remove-runtime ]] && select="4C1F2B8E-0D3A-4F6B-9C21-7E5A1B2C3DA2"
  log=/dev/null
  if [[ -n "${WIDTH:-}" ]]; then
    name="$name-$WIDTH"
    # The app's trace, which says when the scan is done.
    log="${CAPTURE_LOG:-$work/$name.log}"
    HOME="$home" PATH="$stubs:/usr/bin:/bin:/usr/sbin:/sbin" DEVSWEEP_APPLICATIONS_DIRS="$home/Applications" \
      DEVSWEEP_CAPTURE="$out/$name.png" DEVSWEEP_SCREEN="$screen" DEVSWEEP_APPEARANCE="$appearance" \
      DEVSWEEP_SELECT="${SELECT:-$select}" DEVSWEEP_ACTIVE="${ACTIVE:-}" DEVSWEEP_CHART="${CHART:-}" DEVSWEEP_SCROLL="${SCROLL:-}" \
      DEVSWEEP_PRESS="${PRESS:-}" DEVSWEEP_PERFORM="${PERFORM:-}" DEVSWEEP_SETTINGS="${SETTINGS:-}" DEVSWEEP_HEIGHT="${HEIGHT:-}" DEVSWEEP_MENU="${MENU:-}" \
      DEVSWEEP_CLICK="${CLICK:-}" DEVSWEEP_THEN_WIDTHS="${THEN_WIDTHS:-}" DEVSWEEP_PROBE="${PROBE:+$out/$name.txt}" \
      DEVSWEEP_SIDEBAR_TIMING="${SIDEBAR_TIMING:-}" DEVSWEEP_SIDEBAR_WIDTH="${SIDEBAR_WIDTH:-}" DEVSWEEP_SIDEBAR="${SIDEBAR:-}" \
      DEVSWEEP_UPDATE="${UPDATE:-}" \
      "$app/Contents/MacOS/DevSweep" "${defaults_args[@]}" -"NSWindow Frame main" "100 200 $WIDTH ${HEIGHT:-860} 0 0 2560 1409 " >/dev/null 2>"$log" &
  else
    HOME="$home" PATH="$stubs:/usr/bin:/bin:/usr/sbin:/sbin" DEVSWEEP_TRASH_FOLDER="$work/trash-$name" \
      DEVSWEEP_APPLICATIONS_DIRS="$home/Applications" \
      DEVSWEEP_SNAPSHOT="$out/$name.png" DEVSWEEP_SNAPSHOT_SCREEN="$screen" \
      DEVSWEEP_SNAPSHOT_APPEARANCE="$appearance" DEVSWEEP_SNAPSHOT_SELECT="${SELECT:-$select}" \
      DEVSWEEP_SNAPSHOT_WIDTH="${SNAPSHOT_WIDTH:-}" DEVSWEEP_UPDATE="${UPDATE:-}" \
      "$app/Contents/MacOS/DevSweep" "${defaults_args[@]}" >/dev/null 2>&1 &
  fi
  pid=$!
  activated=""
  for _ in $(seq 1 120); do
    kill -0 "$pid" 2>/dev/null || break
    if [[ -z "$activated" && "$log" != /dev/null ]] && grep -q "scan done" "$log" 2>/dev/null \
      && [[ -n "$(lsappinfo info -only pid "$bundle_id")" ]]; then
      # By path: the bundle id would open the build Launch Services knows,
      # which with RELEASE_LOOK is not the copy running.
      open -a "$app"
      activated=1
    fi
    sleep 0.5
  done
  kill "$pid" 2>/dev/null || true
  [[ -f "$out/$name.png" ]] && echo "$out/$name.png" || echo "snapshot.sh: no image for $name" >&2
  if [[ -d "$work/trash-$name" ]]; then
    echo "  in the fake Trash after $name: $(find "$work/trash-$name" -mindepth 1 -maxdepth 1 -exec basename {} \; | sort | tr '\n' ',' | sed 's/,$//')" >&2
  fi
done
