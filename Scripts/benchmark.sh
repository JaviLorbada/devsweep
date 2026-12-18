#!/usr/bin/env bash
#
# Times the tool's report on a large fake home in a temp folder: many
# DerivedData folders, git repositories with .build folders and worktrees
# with theirs, node_modules, simulators as plain folders, and project
# folders with as many sources as real ones, which every search walks. Stubs
# stand in for xcrun, brew, defaults, xcode-select, pgrep and osascript, so
# only the fake home is read. It only reports: never --run, never --yes.
#
# Usage: Scripts/benchmark.sh [runs] [tool ...]
#   runs     timed reports per tool, after one untimed; 5 if not given
#   tool     builds to time, taking turns on the same home; a release build
#            of this checkout if none is given
#   SCALE=n  multiplies the projects, DerivedData folders and simulators; 1
#   KEEP=1   keeps the temp folder and prints where it is

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
runs="${1:-5}"
scale="${SCALE:-1}"
tools=("${@:2}")
if [[ ${#tools[@]} -eq 0 ]]; then
  swift build --package-path "$root" -c release --product pengki >&2
  tools=("$(swift build --package-path "$root" -c release --product pengki --show-bin-path)/pengki")
fi

work="$(mktemp -d)"
if [[ -n "${KEEP:-}" ]]; then
  echo "Keeping $work" >&2
else
  trap 'rm -rf "$work"' EXIT
fi
home="$work/home"
projects="$home/Developer"

# files <folder> <count>: that many files, empty but for the first.
files() {
  mkdir -p "$1"
  (cd "$1" && seq -f 'f%.0f' 1 "$2" | xargs touch)
  printf x > "$1/f1"
}

# folders <folder> <count> <files>: that many folders of that many files.
folders() {
  local i
  for ((i = 0; i < $2; i++)); do
    files "$1/d$i" "$3"
  done
}

plist() { printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict>%s</dict></plist>\n' "$2" > "$1"; }

# package <folder>: a Swift package in a git repository that ignores .build,
# with sources as many as a real project's, most of them not committed. The
# commit skips the developer's signing and hooks.
package() {
  folders "$1/Sources" 5 10
  touch "$1/Package.swift"
  echo ".build/" > "$1/.gitignore"
  git -C "$1" init -q
  git -C "$1" add -A
  git -C "$1" -c user.name=Benchmark -c user.email=benchmark@example.com \
    -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -q --no-verify -m Sources
  folders "$1/Sources/More" 40 100
}

make_home() {
  local derived="$home/Library/Developer/Xcode/DerivedData" n tree version
  mkdir -p "$projects"

  # DerivedData: the shared caches and a folder per project.
  folders "$derived/CompilationCache.noindex" 50 400
  folders "$derived/ModuleCache.noindex" 40 200
  for ((n = 0; n < 60 * scale; n++)); do
    tree="$derived/App$n-abcdefghijklmnopqrstuvwxyz"
    mkdir -p "$projects/App$n/App$n.xcodeproj" "$tree"
    folders "$projects/App$n/App$n" 30 100
    plist "$tree/info.plist" "<key>WorkspacePath</key><string>$projects/App$n/App$n.xcodeproj</string>"
    folders "$tree/Build/Intermediates.noindex/App.build/Debug-iphonesimulator" 10 300
    files "$tree/Build/Products/Debug-iphonesimulator/App.app" 200
    folders "$tree/Index.noindex/DataStore/v5" 5 300
  done

  # Swift packages, every eighth with two worktrees, each with its own .build.
  for ((n = 0; n < 25 * scale; n++)); do
    tree="$projects/Package$n"
    package "$tree"
    folders "$tree/.build/checkouts" 20 200
    folders "$tree/.build/arm64-apple-macosx/debug" 20 300
    if ((n % 8 == 0)); then
      for version in 1 2; do
        git -C "$tree" -c core.hooksPath=/dev/null worktree add -q "$tree-worktree$version" 2> /dev/null
        folders "$tree-worktree$version/.build/arm64-apple-macosx/debug" 20 300
      done
    fi
  done

  # Old copies of big projects, with no build folder: the searches walk them all the same.
  for ((n = 0; n < 3 * scale; n++)); do
    folders "$projects/Archive$n" 800 100
  done

  # Xcode projects with a build folder, JavaScript projects with nested
  # node_modules, Gradle projects with theirs.
  for ((n = 0; n < 10 * scale; n++)); do
    mkdir -p "$projects/App$n/build/XCBuildData"
    folders "$projects/App$n/build/App.build" 10 300
  done
  for ((n = 0; n < 15 * scale; n++)); do
    mkdir -p "$projects/web$n"
    touch "$projects/web$n/package.json"
    folders "$projects/web$n/src" 40 100
    folders "$projects/web$n/node_modules" 300 50
    folders "$projects/web$n/node_modules/d0/node_modules" 100 50
  done
  for ((n = 0; n < 5 * scale; n++)); do
    mkdir -p "$projects/android$n/app"
    touch "$projects/android$n/app/build.gradle.kts"
    folders "$projects/android$n/app/build" 10 400
  done

  # Simulators as plain folders: simctl's stub says the first ten have no runtime.
  for ((n = 0; n < 30 * scale; n++)); do
    folders "$home/Library/Developer/CoreSimulator/Devices/$(printf '00000000-0000-0000-0000-%012d' "$n")/data" 30 100
  done

  # Caches, Device Support and an installed Xcode, which the report measures too.
  folders "$home/Library/Caches/org.swift.swiftpm/repositories" 40 500
  folders "$home/.npm/_cacache" 100 300
  folders "$home/Library/Caches/CocoaPods" 10 500
  for version in "27.0 (24A435)" "26.6.1 (23G80)" "26.0 (23A341)" "18.5 (22F76)"; do
    folders "$home/Library/Developer/Xcode/iOS DeviceSupport/iPhone17,1 $version" 20 500
  done
  mkdir -p "$home/Applications/Xcode.app/Contents"
  plist "$home/Applications/Xcode.app/Contents/Info.plist" "<key>CFBundleShortVersionString</key><string>27.0</string>"
  plist "$home/Applications/Xcode.app/Contents/version.plist" "<key>ProductBuildVersion</key><string>27A266a</string>"
  folders "$home/Applications/Xcode.app/Contents/Developer" 100 500
}

make_stubs() {
  local stubs="$work/stubs" n
  mkdir -p "$stubs"
  {
    echo "-- Unavailable: com.apple.CoreSimulator.SimRuntime.iOS-26-2 --"
    for ((n = 0; n < 10; n++)); do
      printf '    iPhone (00000000-0000-0000-0000-%012d) (Shutdown) (unavailable, runtime profile not found)\n' "$n"
    done
  } > "$work/unavailable.txt"
  cat > "$stubs/xcrun" << 'EOF'
#!/bin/bash
case "$*" in
  "simctl list devices unavailable") cat "$WORK/unavailable.txt" ;;
  "simctl runtime list -j") echo '{}' ;;
  "simctl list devices -j") echo '{ "devices": {} }' ;;
esac
EOF
  cat > "$stubs/brew" << 'EOF'
#!/bin/bash
case "$*" in
  *--dry-run*) echo "==> This operation would free approximately 1.5GB of disk space." ;;
esac
EOF
  printf '#!/bin/bash\nexit 1\n' > "$stubs/pgrep"
  printf '#!/bin/bash\nexit 1\n' > "$stubs/defaults"
  printf '#!/bin/bash\nexit 1\n' > "$stubs/osascript"
  # shellcheck disable=SC2016 # $HOME is for the stub to expand, when it runs.
  printf '#!/bin/bash\necho "$HOME/Applications/Xcode.app/Contents/Developer"\n' > "$stubs/xcode-select"
  chmod +x "$stubs"/*
}

# report <tool>: the tool's report on the fake home, nothing else.
report() {
  HOME="$home" WORK="$work" PATH="$work/stubs:$PATH" PENGKI_APPLICATIONS_DIRS="$home/Applications" \
    PENGKI_PROJECT_DIRS="$projects" "$1" > "$work/report.txt" 2> "$work/warnings.txt"
}

echo "Building the fake home..." >&2
make_home
make_stubs
echo "$(find "$home" | wc -l | tr -d ' ') entries" >&2

TIMEFORMAT=%3R
count=${#tools[@]}
for ((t = 0; t < count; t++)); do
  report "${tools[t]}"
  : > "$work/times$t"
done
# The tools take turns, each starting a round in turn, so none always goes first.
for ((n = 0; n < runs; n++)); do
  for ((i = 0; i < count; i++)); do
    t=$(((n + i) % count))
    { time report "${tools[t]}"; } 2>> "$work/times$t"
  done
done
for ((t = 0; t < count; t++)); do
  sort -n "$work/times$t" | awk -v tool="${tools[t]}" '
    { seconds[NR] = $1 }
    END {
      median = NR % 2 ? seconds[(NR + 1) / 2] : (seconds[NR / 2] + seconds[NR / 2 + 1]) / 2
      printf "%s: median %.2f s of %d, fastest %.2f s\n", tool, median, NR, seconds[1]
    }'
done
