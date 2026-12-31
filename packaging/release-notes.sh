#!/usr/bin/env bash
# The GitHub release of a version, from CHANGELOG.md:
#   packaging/release-notes.sh --title 0.2.2   ->  v0.2.2 · dudu update with Homebrew
#   packaging/release-notes.sh 0.2.2           ->  the notes, then how to install
# With --windows first, the same for the Windows release (win-v0.2.2) of that version.
# Exits 1 when CHANGELOG.md has no "## v<version>" section, so a release cannot go out
# without notes.

set -o pipefail
cd "$(dirname "$0")/.." || exit 1

windows="" title="" P=v
[ "${1:-}" = --windows ] && { windows=1; P=win-v; shift; }
[ "${1:-}" = --title ] && { title=1; shift; }
v=${1#v}
[ -n "$v" ] || { echo "usage: $0 [--windows] [--title] <version>" >&2; exit 2; }

heading=$(grep -m1 -E "^## v${v//./\\.}( |$)" CHANGELOG.md) || {
  echo "CHANGELOG.md has no \"## v$v\" section: write the release notes first" >&2
  exit 1
}

if [ -n "$title" ]; then
  heading=${heading#\#\# v}
  printf '%s%s%s\n' "$P" "$heading" "${windows:+ (Windows)}"
  exit 0
fi

# The section body, without the blank lines around it.
awk -v h="$heading" '
  $0 == h { on = 1; next }
  on && /^## / { exit }
  on { lines[++n] = $0 }
  END {
    s = 1; while (s <= n && lines[s] == "") s++
    e = n; while (e >= s && lines[e] == "") e--
    for (i = s; i <= e; i++) print lines[i]
  }' CHANGELOG.md

prev=$(git tag --list "$P*" --sort=-v:refname 2>/dev/null | grep -v "^$P$v$" | awk -v v="$v" -v p="$P" '
  BEGIN { split(v, a, ".") }
  { split(substr($0, length(p) + 1), b, "."); if (b[1] < a[1] || (b[1] == a[1] && (b[2] < a[2] || (b[2] == a[2] && b[3] < a[3])))) { print; exit } }')

if [ -n "$windows" ]; then
cat <<NOTES

## Install or update

Download \`dudu-setup.cmd\` below and double-click it, or in PowerShell (installs Git for Windows first if needed):

\`\`\`powershell
irm https://raw.githubusercontent.com/fontnelle/dudu/main/install.ps1 | iex
\`\`\`

Or in Git Bash:

\`\`\`bash
curl -fsSL https://raw.githubusercontent.com/fontnelle/dudu/main/install.sh | bash
\`\`\`

Already installed: \`dudu update\`.

NOTES
else
cat <<NOTES

## Install or update

\`\`\`bash
brew install fontnelle/tap/dudu            # new install
brew update && brew upgrade dudu           # update
curl -fsSL https://raw.githubusercontent.com/fontnelle/dudu/main/install.sh | bash   # without Homebrew
\`\`\`

NOTES
fi
if [ -n "$prev" ]; then
  printf '**Full Changelog**: https://github.com/fontnelle/dudu/compare/%s...%s%s\n' "$prev" "$P" "$v"
else
  printf '**Full Changelog**: https://github.com/fontnelle/dudu/commits/%s%s\n' "$P" "$v"
fi
