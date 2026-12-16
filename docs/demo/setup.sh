#!/usr/bin/env bash
# Builds the two made-up Macs that docs/demo/demo.tape records: the old one, with tools and
# dotfiles, and a new one with nothing yet, sharing a backup folder. brew, node, npm, pipx
# and code are stand-ins, so the GIF shows no real machine, user or package list.
# Usage: docs/demo/setup.sh <folder>   (see docs/demo/README.md)

set -euo pipefail
demo=${1:?usage: setup.sh <folder>}
root=$(cd "$(dirname "$0")/../.." && pwd)
rm -rf "$demo"
mkdir -p "$demo/bin" "$demo/backups"

stub() { # <name> <body>
  printf '#!/bin/bash\n%s\n' "$2" > "$demo/bin/$1"
  chmod +x "$demo/bin/$1"
}

ln -s "$root/dudu" "$demo/bin/dudu"
stub scutil 'echo macbook-pro'
stub hostname 'echo macbook-pro'
# Installs take a moment, as real ones do, so the restore can be watched.
stub brew 'case "$1 $2" in
  "bundle dump")
    for a; do case "$a" in --file=*) f=${a#--file=} ;; esac; done
    : > "$f"
    [ -e "$HOME/.brew-done" ] || [ -e "$HOME/.old" ] || exit 0
    { for p in git gh jq ripgrep fd bat fzf starship neovim tmux rclone wget htop; do printf "brew \"%s\"\n" "$p"; done
      for c in visual-studio-code iterm2 docker raycast rectangle font-jetbrains-mono-nerd-font; do printf "cask \"%s\"\n" "$c"; done
    } > "$f" ;;
  "bundle check") [ -e "$HOME/.brew-done" ] && exit 0
    case " $* " in *" --verbose "*) for p in git gh jq ripgrep fd bat fzf starship neovim; do echo "→ Formula $p needs to be installed or updated."; done ;; esac
    exit 1 ;;
  "bundle install")
    for p in git gh jq ripgrep fd bat fzf starship neovim tmux rclone wget htop; do echo "Installing $p"; sleep 0.12; done
    for c in visual-studio-code iterm2 docker raycast rectangle font-jetbrains-mono-nerd-font; do echo "Installing $c"; sleep 0.15; done
    echo "\`brew bundle\` complete! 19 Brewfile dependencies now installed."
    touch "$HOME/.brew-done" ;;
  --prefix*) echo /opt/homebrew ;;
esac'
stub node 'echo v22.12.0'
stub npm 'case "$1" in
  root) echo "$HOME/.npm-global/lib/node_modules" ;;
  install) n=0; for a; do case "$a" in -*|install) ;; *) n=$((n + 1)); mkdir -p "$HOME/.npm-global/lib/node_modules/$a" ;; esac; done
    sleep 0.8; echo "added $n packages in 1s" ;;
esac'
stub pipx 'case "$1" in
  list) if [ -e "$HOME/.pipx-done" ] || [ -e "$HOME/.old" ]; then printf "%s\n" "httpie 3.2.4" "poetry 1.8.4" "ruff 0.8.2"; fi ;;
  install) sleep 0.3; echo "  installed package $2"; touch "$HOME/.pipx-done" ;;
esac'
stub code 'case "$1" in
  --list-extensions) [ -e "$HOME/.code-done" ] || [ -e "$HOME/.old" ] || exit 0; printf "%s\n" esbenp.prettier-vscode dbaeumer.vscode-eslint eamodio.gitlens github.copilot ms-python.python rust-lang.rust-analyzer golang.go vscodevim.vim ;;
  --install-extension) sleep 0.2; touch "$HOME/.code-done" ;;
esac'

# The old Mac: what gets backed up.
old="$demo/home-old"
mkdir -p "$old/.config/dudu" "$old/.ssh" "$old/Library/Application Support/Code/User"
touch "$old/.old"
for p in typescript pnpm vercel prettier eslint; do mkdir -p "$old/.npm-global/lib/node_modules/$p"; done
cat > "$old/.zshrc" <<'EOF'
export EDITOR=nvim
eval "$(starship init zsh)"
alias g=git
EOF
printf '[user]\n  name = Demo\n  email = demo@example.com\n[init]\n  defaultBranch = main\n' > "$old/.gitconfig"
printf 'Host *\n  AddKeysToAgent yes\n' > "$old/.ssh/config"
printf '{ "editor.fontSize": 14 }\n' > "$old/Library/Application Support/Code/User/settings.json"

# The new Mac: nothing yet, the same backup folder.
new="$demo/home-new"
mkdir -p "$new/.config/dudu"

for h in "$old" "$new"; do
  ln -s "$demo/backups" "$h/dudu-backups"
  printf 'destination=local\ninclude=brew,shell,git,node,npm,python,vscode\nlanguage=en\n' > "$h/.config/dudu/config"
done

# A clean shell on each Mac: nothing from the shell that runs the tape gets in.
for m in old new; do
  cat > "$demo/$m.rc" <<EOF
PS1='\[\e[1;36m\]$m-mac\[\e[0m\] \$ '
cd ~
clear
EOF
  printf '#!/bin/bash\nexec env -i HOME="%s" PATH="%s/bin:/usr/bin:/bin:/usr/sbin:/sbin" TERM=xterm-256color LANG=en_US.UTF-8 DUDU_NO_UPDATE_CHECK=1 USER=demo BASH_SILENCE_DEPRECATION_WARNING=1 bash --noprofile --rcfile "%s"\n' \
    "$demo/home-$m" "$demo" "$demo/$m.rc" > "$demo/$m"
  chmod +x "$demo/$m"
done
echo "$demo"
