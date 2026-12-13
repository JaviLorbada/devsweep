#!/usr/bin/env bash
#
# Builds the release pengki and links it into ~/.local/bin as pengki. If
# something else was linked there, the link it replaces is remembered and
# --uninstall puts it back. The devsweep link this script made before the tool
# was renamed goes away. Only links in the bin folder change; the original
# bash script, devclean, is never touched.
#
# Usage: Scripts/install-cli.sh             build and link
#        Scripts/install-cli.sh --uninstall remove the link, restore the old one
#
# PENGKI_BIN_DIR picks another folder than ~/.local/bin; DEVSWEEP_BIN_DIR, its
# name before the rename, still does.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bin_dir="${PENGKI_BIN_DIR:-${DEVSWEEP_BIN_DIR:-$HOME/.local/bin}}"
link="$bin_dir/pengki"
# The target of the link this replaced, one line.
replaced="$bin_dir/.pengki-replaced"
# The link, and its record, this script made when the tool was devsweep.
former_link="$bin_dir/devsweep"
former_replaced="$bin_dir/.devsweep-replaced"

usage() {
  sed -n '3,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# Whether the link at $1 points into this checkout's build folder.
ours() {
  [[ -L "$1" && "$(readlink "$1")" == "$root"/.build/* ]]
}

# Removes the devsweep link and puts back the one it replaced, as
# --uninstall did when the tool had that name.
retire_former() {
  if ours "$former_link"; then
    rm -f "$former_link"
    echo "Removed $former_link, the tool's link from before it was renamed"
  fi
  if [[ -f "$former_replaced" ]]; then
    if [[ ! -e "$former_link" && ! -L "$former_link" ]]; then
      ln -s "$(cat "$former_replaced")" "$former_link"
      echo "Restored $former_link -> $(cat "$former_replaced")"
    fi
    rm -f "$former_replaced"
  fi
}

install() {
  swift build --package-path "$root" -c release --product pengki >&2
  local binary
  binary="$(swift build --package-path "$root" -c release --product pengki --show-bin-path)/pengki"
  [[ -x "$binary" ]] || { echo "install-cli.sh: no binary at $binary" >&2; exit 1; }

  mkdir -p "$bin_dir"
  if [[ -L "$link" ]] && ! ours "$link"; then
    readlink "$link" > "$replaced"
  elif [[ -e "$link" && ! -L "$link" ]]; then
    echo "install-cli.sh: $link is a file, not a link; move it away first." >&2
    exit 1
  fi
  ln -sfn "$binary" "$link"
  echo "Linked $link -> $binary"
  [[ -f "$replaced" ]] && echo "It replaces the link to $(cat "$replaced"); --uninstall puts that back."

  retire_former

  local found
  found="$(PATH="$PATH" command -v pengki || true)"
  if [[ "$found" != "$link" ]]; then
    echo "Note: pengki on your PATH is ${found:-not found}, not $link. Put $bin_dir first on PATH." >&2
  fi
}

uninstall() {
  retire_former
  if ours "$link"; then
    rm -f "$link"
    echo "Removed $link"
  elif [[ -e "$link" || -L "$link" ]]; then
    echo "install-cli.sh: $link isn't this build's link; leaving it." >&2
  fi
  if [[ -f "$replaced" ]]; then
    if [[ ! -e "$link" && ! -L "$link" ]]; then
      ln -s "$(cat "$replaced")" "$link"
      echo "Restored $link -> $(cat "$replaced")"
    fi
    rm -f "$replaced"
  fi
}

case "${1:-}" in
  "") install ;;
  --uninstall) uninstall ;;
  -h|--help) usage ;;
  *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
esac
