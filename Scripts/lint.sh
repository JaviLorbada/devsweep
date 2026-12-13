#!/usr/bin/env bash
#
# Lints or formats the Swift sources with the repository's .swiftformat and
# .swiftlint.yml, the scripts with shellcheck and the GitHub workflows with
# actionlint. Lint is strict: every warning fails.
#
# Usage: Scripts/lint.sh lint     swiftformat --lint, swiftlint --strict, shellcheck,
#                                 actionlint
#        Scripts/lint.sh format   rewrite Sources and Tests with swiftformat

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
    swiftlint --strict --no-cache
    shellcheck Scripts/*.sh
    actionlint
    ;;
  format)
    need swiftformat
    swiftformat Sources Tests "${config[@]}"
    ;;
  *)
    sed -n '3,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
    exit 2
    ;;
esac
