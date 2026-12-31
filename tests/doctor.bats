#!/usr/bin/env bats
# dudu doctor and dudu uninstall on macOS and Linux. The Keychain and the Secret Service are
# stand-ins: a test never touches this machine's own.
# shellcheck disable=SC2317,SC2329 # the stubs are called by dudu's functions

load helpers

setup() {
  load_dudu
  # install.sh links the command there; Git Bash without Developer Mode copies instead, and
  # what Windows does is in windows.bats.
  ln -s "$DUDU_ROOT/dudu" "$BATS_TEST_TMPDIR/link" 2>/dev/null
  [ -L "$BATS_TEST_TMPDIR/link" ] || skip "no symlinks here"
  # Linux, with no Secret Service: a password goes to a file.
  is_macos() { return 1; }
  is_linux() { return 0; }
  is_windows() { return 1; }
  secret-tool() { return 1; }
  unset DBUS_SESSION_BUS_ADDRESS
  update_available() { return 1; }
  schedule_time() { return 1; }
  systemctl() { return 0; }
  export LANG=en_US.UTF-8
}

# The dudu command in a bin folder of the PATH, linked to DUDU_ROOT as install.sh does.
command_in_path() {
  mkdir -p "$HOME/.local/bin"
  ln -sf "$DUDU_ROOT/dudu" "$HOME/.local/bin/dudu"
  PATH="$HOME/.local/bin:$PATH"
}

@test "dudu doctor says what is there and what is missing" {
  command_in_path
  mkdir -p "$DUDU_CONFIG_DIR"
  printf 'destination=local\npath=%s\n' "$HOME/backups" > "$DUDU_CONFIG_FILE"
  run cmd_doctor
  [ "$status" -eq 0 ]
  [[ "$output" == *"~/.local/bin/dudu"* ]] || false
  [[ "$output" == *"a file only you can read"* ]] || false
  [[ "$output" == *"dudu is ready to use"* ]] || false
  # Looking is all it does: no backup folder, no password left behind.
  [ ! -e "$HOME/backups" ]
  [ ! -e "$DUDU_CONFIG_DIR/key" ]
}

@test "dudu doctor finds the macOS Keychain and leaves nothing in it" {
  is_macos() { return 0; }
  sw_vers() { echo 15.0; }
  brew() { :; }
  security() {
    local cmd
    case "$1" in
      -i) read -r cmd; case "$cmd" in add-generic-password*) echo probe > "$BATS_TEST_TMPDIR/keychain" ;; esac ;;
      find-generic-password) cat "$BATS_TEST_TMPDIR/keychain" 2>/dev/null ;;
      delete-generic-password) rm -f "$BATS_TEST_TMPDIR/keychain" ;;
    esac
  }
  run cmd_doctor
  [[ "$output" == *"macOS Keychain"* ]] || false
  [[ "$output" == *"Homebrew"* ]] || false
  [ ! -e "$BATS_TEST_TMPDIR/keychain" ]
}

@test "dudu doctor fails on a destination that is not there" {
  mkdir -p "$DUDU_CONFIG_DIR"
  printf 'destination=icloud\n' > "$DUDU_CONFIG_FILE"
  run cmd_doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"not available on this machine"* ]] || false
  [[ "$output" == *"1 problem keeps dudu from working"* ]] || false
}

@test "dudu doctor warns about the PATH, another dudu and a terminal that is not UTF-8" {
  PATH="/usr/bin:/bin"
  LANG=C LC_ALL="" LC_CTYPE=""
  run cmd_doctor
  [[ "$output" == *"the dudu command is not in the PATH"* ]] || false
  [[ "$output" == *"not set to UTF-8"* ]] || false
  mkdir -p "$HOME/other"
  printf '#!/bin/sh\n' > "$HOME/other/dudu"; chmod +x "$HOME/other/dudu"
  PATH="$HOME/other:$PATH"
  run cmd_doctor
  [[ "$output" == *"runs another dudu"* ]] || false
}

# A dudu installed in the test's HOME, as install.sh leaves it.
installed_copy() {
  DUDU_ROOT="$HOME/.local/share/dudu"
  mkdir -p "$DUDU_ROOT/lib/core" "$HOME/.local/bin" "$DUDU_CONFIG_DIR"
  touch "$DUDU_ROOT/dudu" "$DUDU_ROOT/lib/core/common.sh"
  ln -sf "$DUDU_ROOT/dudu" "$HOME/.local/bin/dudu"
  printf 'destination=local\n' > "$DUDU_CONFIG_FILE"
  mkdir -p "$HOME/dudu-backups/pc"
}

@test "dudu uninstall removes dudu and keeps settings and backups" {
  installed_copy
  run cmd_uninstall --yes
  [ "$status" -eq 0 ]
  [ ! -e "$HOME/.local/share/dudu" ]
  [ ! -L "$HOME/.local/bin/dudu" ]
  [ -f "$DUDU_CONFIG_FILE" ]
  [ -d "$HOME/dudu-backups/pc" ]
  [[ "$output" == *"Your backups were not touched"* ]] || false
}

@test "dudu uninstall --purge also deletes settings and the stored password" {
  installed_copy
  crypto_store_password secret
  [ -f "$DUDU_CONFIG_DIR/key" ]
  run cmd_uninstall -y --purge
  [ "$status" -eq 0 ]
  [ ! -e "$DUDU_CONFIG_DIR" ]
  [ -d "$HOME/dudu-backups/pc" ]
}

@test "dudu uninstall asks first, and needs -y without a terminal" {
  installed_copy
  run cmd_uninstall < /dev/null
  [ "$status" -eq 1 ]
  [ -f "$DUDU_ROOT/dudu" ]
}

@test "dudu uninstall points at the shell lines that would break" {
  installed_copy
  printf 'export X=1\neval "$(dudu completion bash)"\n' > "$HOME/.bashrc"
  printf 'source %s/completions/dudu.zsh\n' "$DUDU_ROOT" > "$HOME/.zshrc"
  run cmd_uninstall -y
  [ "$status" -eq 0 ]
  [[ "$output" == *"~/.bashrc:2:"* ]] || false
  [[ "$output" == *"~/.zshrc:1:"* ]] || false
  # They are the user's files: shown, not edited.
  grep -q 'dudu completion bash' "$HOME/.bashrc"
}

@test "dudu uninstall never deletes a folder that is not dudu's, or another dudu's command" {
  installed_copy
  mkdir -p "$HOME/other"; touch "$HOME/other/dudu"
  ln -sf "$HOME/other/dudu" "$HOME/.local/bin/dudu"
  uninstall_commands
  [ -L "$HOME/.local/bin/dudu" ]
  DUDU_ROOT="$HOME"
  run ! uninstall_program
  [ -d "$HOME/dudu-backups" ]
  DUDU_ROOT="$BATS_TEST_TMPDIR/not-dudu"; mkdir -p "$DUDU_ROOT"; touch "$DUDU_ROOT/keep"
  run ! uninstall_program
  [ -f "$DUDU_ROOT/keep" ]
}

@test "a git checkout or a Homebrew install is not deleted by dudu uninstall" {
  installed_copy
  mkdir "$DUDU_ROOT/.git"
  run cmd_uninstall -y
  [ "$status" -eq 0 ]
  [ -f "$DUDU_ROOT/dudu" ]
  [[ "$output" == *"git checkout"* ]] || false
  rmdir "$DUDU_ROOT/.git"
  installed_by_brew() { return 0; }
  run cmd_uninstall -y
  [ -f "$DUDU_ROOT/dudu" ]
  [[ "$output" == *"brew uninstall dudu"* ]] || false
}
