#!/usr/bin/env bash
# dudu installer for macOS, Linux and Windows (there in Git Bash, or through install.ps1).
#   curl -fsSL https://raw.githubusercontent.com/fontnelle/dudu/main/install.sh | bash
#   ... | bash -s -- 0.1.0                 a specific version
#   ... | bash -s -- main                  the development branch
#   ... | bash -s -- --prefix ~/.local/bin install the command somewhere else
#   bash install.sh --source <folder>      install a copy of dudu already on this computer

set -euo pipefail

REPO="fontnelle/dudu"
BRANCH="main"

if [ -z "${NO_COLOR:-}" ] && [ -t 1 ]; then
  GREEN=$'\033[32m'; YELLOW=$'\033[33m'; RED=$'\033[31m'; BLUE=$'\033[34m'; NC=$'\033[0m'
else
  GREEN=""; YELLOW=""; RED=""; BLUE=""; NC=""
fi
step() { printf '%s•%s %s\n' "$BLUE" "$NC" "$*"; }
ok() { printf '%s✓%s %s\n' "$GREEN" "$NC" "$*"; }
warn() { printf '%s⚠%s %s\n' "$YELLOW" "$NC" "$*"; }
die() { printf '%s✗%s %s\n' "$RED" "$NC" "$*" >&2; exit 1; }

# Each version is released as vX.Y.Z (macOS, Linux) and win-vX.Y.Z (Windows).
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*) windows=1 TAG_PREFIX="win-v" RELEASES="releases?per_page=50" ;;
  *) windows="" TAG_PREFIX="v" RELEASES="releases/latest" ;;
esac
[ -z "$windows" ] && [ "$(id -u)" -eq 0 ] && die "Do not run the installer as root, dudu works on your user's files."
command -v curl >/dev/null || die "curl is required"
command -v tar >/dev/null || die "tar is required"

version=""
bin_dir=""
source_dir=""
while [ $# -gt 0 ]; do
  case "$1" in
    --prefix) bin_dir=$2; shift ;;
    --prefix=*) bin_dir=${1#*=} ;;
    --source) source_dir=$2; shift ;;
    --source=*) source_dir=${1#*=} ;;
    -h|--help) sed -n '2,7p' "$0" 2>/dev/null; exit 0 ;;
    *) version=${1#v} ;;
  esac
  shift
done

if [ -z "$bin_dir" ] && [ -n "$windows" ]; then
  # Git Bash puts ~/bin in PATH by itself.
  bin_dir="$HOME/bin"
elif [ -z "$bin_dir" ]; then
  if [ -w /usr/local/bin ] && [ -w /usr/local/lib ]; then bin_dir=/usr/local/bin; else bin_dir="$HOME/.local/bin"; fi
fi
case "$bin_dir" in "~"/*) bin_dir="$HOME/${bin_dir#\~/}" ;; esac
if [ "$bin_dir" = /usr/local/bin ]; then
  lib_dir=/usr/local/lib/dudu
else
  lib_dir="${XDG_DATA_HOME:-$HOME/.local/share}/dudu"
fi

if [ -n "$source_dir" ]; then
  [ -f "$source_dir/dudu" ] || die "$source_dir is not a dudu folder (no dudu in it)"
  version=source
fi
if [ -z "$version" ]; then
  # On Windows, the newest win-v tag: the repository's "latest" release is the macOS/Linux one.
  version=$(curl -fsSL --max-time 10 "https://api.github.com/repos/$REPO/$RELEASES" 2>/dev/null |
    sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' |
    awk -v p="$TAG_PREFIX" 'index($0, p) == 1 { print substr($0, length(p) + 1); exit }' || true)
  # Never fall back to unreleased code on its own: the branch is only installed when asked for.
  [ -n "$version" ] || die "Could not find the latest release (offline, or GitHub rate limit). Retry later, or pass a version: bash -s -- 0.1.0"
fi

# "windows" was the branch of the Windows edition, now part of main.
[ "$version" = windows ] && version=$BRANCH
if [ -z "$source_dir" ] && [ "$version" != "$BRANCH" ] && [ -x "$lib_dir/dudu" ]; then
  installed=$(sed -n 's/^VERSION="\(.*\)"/\1/p' "$lib_dir/dudu" | head -1)
  if [ "$installed" = "$version" ]; then
    ok "Already on the latest version ($version)"
    exit 0
  fi
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ -n "$source_dir" ]; then
  step "Copying dudu from $source_dir"
  mkdir -p "$tmp/src"
  cp -R "$source_dir/." "$tmp/src/"
  rm -rf "$tmp/src/.git"
elif [ "$version" = "$BRANCH" ]; then
  step "Downloading dudu ($BRANCH)"
  curl -fsSL "https://github.com/$REPO/archive/refs/heads/$BRANCH.tar.gz" -o "$tmp/dudu.tar.gz"
else
  step "Downloading dudu $version"
  base="https://github.com/$REPO/releases/download/$TAG_PREFIX$version"
  curl -fsSL "$base/dudu-$version.tar.gz" -o "$tmp/dudu.tar.gz" || die "Version $version not found"
  curl -fsSL "$base/SHA256SUMS" -o "$tmp/SHA256SUMS" || die "Checksums not found for $version"
  expected=$(awk -v f="dudu-$version.tar.gz" '$2 == f || $2 == "*"f { print $1 }' "$tmp/SHA256SUMS")
  if command -v shasum >/dev/null; then
    actual=$(shasum -a 256 "$tmp/dudu.tar.gz" | awk '{ print $1 }')
  else
    actual=$(sha256sum "$tmp/dudu.tar.gz" | awk '{ print $1 }')
  fi
  { [ -n "$expected" ] && [ "$expected" = "$actual" ]; } || die "Checksum mismatch, aborting"
  ok "Checksum verified"
fi

if [ -z "$source_dir" ]; then
  mkdir -p "$tmp/src"
  tar -xzf "$tmp/dudu.tar.gz" -C "$tmp/src" --strip-components=1
fi
for f in dudu lib/core/common.sh lib/core/scrub.awk lib/core/secrets.sh bin/backup.sh; do
  [ -f "$tmp/src/$f" ] || die "Unexpected archive layout (missing $f)"
done
chmod +x "$tmp/src/dudu"
"$tmp/src/dudu" --version >/dev/null || die "The downloaded dudu does not run, nothing was changed"

# Swap in one step: a failed copy never leaves a half-installed dudu (or one without its
# secrets scrubber) behind.
mkdir -p "$bin_dir" "$(dirname "$lib_dir")"
rm -rf "$lib_dir.new" "$lib_dir.old"
cp -R "$tmp/src" "$lib_dir.new" || die "Could not copy dudu to $lib_dir"
if [ -n "$windows" ] && [ -d "$lib_dir" ] && ! mv "$lib_dir" "$lib_dir.old" 2>/dev/null; then
  # Windows does not rename a folder in use (dudu update runs from it): copy over it.
  cp -R "$lib_dir.new/." "$lib_dir/" || die "Could not install dudu (close other dudu windows and try again)"
  rm -rf "$lib_dir.new"
else
  if [ -z "$windows" ] && [ -d "$lib_dir" ]; then mv "$lib_dir" "$lib_dir.old"; fi
  mv "$lib_dir.new" "$lib_dir" || { [ -d "$lib_dir.old" ] && mv "$lib_dir.old" "$lib_dir"; die "Could not install dudu"; }
  rm -rf "$lib_dir.old"
fi
if [ "$bin_dir" = "$lib_dir" ]; then
  : # dudu's own folder is in PATH (dudu.cmd lives there): nothing to add.
elif [ -n "$windows" ]; then
  # Without Developer Mode, Git Bash's ln -s makes a copy, which would not find lib/.
  rm -f "$bin_dir/dudu"
  printf '#!/usr/bin/env bash\nexec "%s/dudu" "$@"\n' "$lib_dir" > "$bin_dir/dudu"
  chmod +x "$bin_dir/dudu"
else
  ln -sf "$lib_dir/dudu" "$bin_dir/dudu"
fi

ok "dudu $("$lib_dir/dudu" --version | awk '{ print $2 }') installed in $lib_dir"
# Git Bash adds ~/bin to the PATH of its terminals by itself, even when this run (started
# by install.ps1) does not have it.
[ -n "$windows" ] && [ "$bin_dir" = "$HOME/bin" ] && PATH="$PATH:$bin_dir"
case ":$PATH:" in
  *":$bin_dir:"*) ;;
  *) rc="~/.zshrc"; [ -n "$windows" ] && rc="~/.bashrc"
     warn "$bin_dir is not in your PATH. Add it: echo 'export PATH=\"$bin_dir:\$PATH\"' >> $rc" ;;
esac
echo
echo "Run ${GREEN}dudu${NC} to start, or ${GREEN}dudu backup${NC} to save your setup now."
