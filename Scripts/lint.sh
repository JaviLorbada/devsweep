#!/usr/bin/env bash
#
# Lints or formats the Swift sources with the repository's .swiftformat and
# .swiftlint.yml, the scripts with shellcheck and the GitHub workflows with
# actionlint. Lint is strict: every warning fails.
#
# Usage: Scripts/lint.sh lint     swiftformat --lint, swiftlint --strict, shellcheck,
#                                 actionlint
#        Scripts/lint.sh format   rewrite Sources and Tests with swiftformat
#        Scripts/lint.sh analyze  build, then swiftlint analyze --strict (minutes)

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

need() {
  command -v "$1" >/dev/null 2>&1 || { echo "lint.sh: $1 is not installed; brew install $1" >&2; exit 1; }
}

# Only this checkout's .swiftformat: without --config, SwiftFormat also reads
# one in any parent folder, such as the main checkout's around a worktree.
config=(--config "$root/.swiftformat")

case "${1:-lint}" in
  lint)
    need swiftformat
    need swiftlint
    need shellcheck
    need actionlint
    swiftformat Sources Tests "${config[@]}" --lint
    swiftlint --strict --no-cache --baseline .swiftlint-baseline.json
    shellcheck Scripts/*.sh
    actionlint
    ;;
  format)
    need swiftformat
    swiftformat Sources Tests "${config[@]}"
    ;;
  analyze)
    need swiftlint
    # The analyzer takes each file's swiftc arguments from a verbose build's
    # log. An incremental build leaves files out, so this one starts clean, in
    # a folder of its own.
    scratch="$root/.build/analyze"
    log="$scratch/build.log"
    rm -rf "$scratch"
    mkdir -p "$scratch"
    swift build --build-tests -v --scratch-path "$scratch" >"$log" 2>&1 ||
      { grep 'error:' "$log" >&2 || tail -n 40 "$log" >&2; exit 1; }
    report="$scratch/analyze.log"
    swiftlint analyze --strict --compiler-log-path "$log" 2>&1 | tee "$report"
    # A file the log has no command for is skipped, and the run still passes.
    files="$(find Sources Tests -name '*.swift' ! -path '*/Fixtures/*' | wc -l | tr -d ' ')"
    grep -q " in $files files\.$" "$report" ||
      { echo "lint.sh: the analyzer didn't read all $files Swift files" >&2; exit 1; }
    ;;
  *)
    sed -n '3,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
    exit 2
    ;;
esac
