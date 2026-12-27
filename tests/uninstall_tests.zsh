# Tests of uninstall.sh

test_U1_uninstall_removes_the_app_and_keeps_the_data() {
  install_app --no-icon Work >/dev/null
  print -r -- "my chats" > "$HOME/.claude-instances/work/desktop/keep.txt"
  out=$(uninstall_app Work 2>/dev/null)
  expect_not test -e "$(app_of Work)"
  expect_eq "$(cat "$HOME/.claude-instances/work/desktop/keep.txt")" "my chats"
  expect test -f "$HOME/.claude-instances/work/.second-claude-launcher"
  expect contains "$TOOLS/tools.log" "lsregister -u $(app_of Work)"
  [[ $out == *"$HOME/.claude-instances/work"* ]] || fail_test "doesn't say where the data is: $out"
  [[ $out == *"$ROOT/uninstall.sh --delete-data Work"* ]] || fail_test "no delete command: $out"
  [[ $out != *"--data "* ]] || fail_test "--data in the command for the default folder: $out"

  install_app --no-icon --data "$HOME/Custom/place" Alpha >/dev/null
  out=$(uninstall_app Alpha 2>/dev/null)
  [[ $out == *"$ROOT/uninstall.sh --delete-data --data $HOME/Custom/place Alpha"* ]] ||
    fail_test "no delete command with --data: $out"
}

test_U2_uninstall_refuses_what_it_cannot_safely_remove() {
  # not made by install
  mkdir -p "$(app_of Mine)/Contents"
  print -r -- '<?xml version="1.0"?><plist version="1.0"><dict></dict></plist>' > "$(app_of Mine)/Contents/Info.plist"
  expect_not uninstall_app Mine 2>/dev/null
  expect test -e "$(app_of Mine)"

  # running
  install_app --no-icon Work >/dev/null
  add_proc 4242 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/work/desktop"
  expect_not uninstall_app Work 2>/dev/null
  expect test -e "$(app_of Work)"

  # ps fails: it can't tell, so it refuses
  : > "$TOOLS/procs"
  : > "$TOOLS/ps.fail"
  expect_not uninstall_app Work 2>/dev/null
  expect test -e "$(app_of Work)"

  # not installed, and bad names
  expect_not uninstall_app Nothing 2>/dev/null
  expect_not uninstall_app 'a/b' 2>/dev/null
  expect_not uninstall_app 2>/dev/null
}

test_U3_delete_data_needs_the_name_typed() {
  install_app --no-icon Work >/dev/null
  print -r -- "my chats" > "$HOME/.claude-instances/work/desktop/keep.txt"
  in_terminal nope zsh "$ROOT/uninstall.sh" --delete-data Work >/dev/null || true
  expect test -e "$(app_of Work)"
  expect test -f "$HOME/.claude-instances/work/desktop/keep.txt"

  in_terminal Work zsh "$ROOT/uninstall.sh" --delete-data Work >/dev/null
  expect_not test -e "$(app_of Work)"
  expect_not test -e "$HOME/.claude-instances/work"

  # something else in the instance folder: only desktop/, code/ and the marker go, and it says what's kept
  install_app --no-icon Other >/dev/null
  print -r -- "notes" > "$HOME/.claude-instances/other/my-notes.txt"
  out=$(in_terminal Other zsh "$ROOT/uninstall.sh" --delete-data Other 2>&1)
  expect_not test -e "$(app_of Other)"
  expect_not test -e "$HOME/.claude-instances/other/desktop"
  expect_not test -e "$HOME/.claude-instances/other/code"
  expect_not test -e "$HOME/.claude-instances/other/.second-claude-launcher"
  expect_eq "$(cat "$HOME/.claude-instances/other/my-notes.txt")" notes
  [[ $out == *"my-notes.txt"* ]] || fail_test "doesn't say what it kept: $out"
}

test_U4_delete_data_without_a_terminal_refuses() {
  install_app --no-icon Work >/dev/null
  expect_not uninstall_app --delete-data Work </dev/null 2>/dev/null
  expect test -e "$(app_of Work)"
  expect test -d "$HOME/.claude-instances/work/desktop"
}

test_U5_delete_data_keeps_folders_that_are_not_provably_ours() {
  # used as it was, so never marked
  mkdir -p "$HOME/Documents"
  print -r -- "important" > "$HOME/Documents/report.txt"
  in_terminal yes zsh "$ROOT/install.sh" --no-icon --data "$HOME/Documents" Alpha >/dev/null
  in_terminal Alpha zsh "$ROOT/uninstall.sh" --delete-data Alpha >/dev/null || true
  expect_not test -e "$(app_of Alpha)"
  expect_eq "$(cat "$HOME/Documents/report.txt")" important

  # its marker now names another slug
  install_app --no-icon Beta >/dev/null
  print -r -- "slug=someone" > "$HOME/.claude-instances/beta/.second-claude-launcher"
  in_terminal Beta zsh "$ROOT/uninstall.sh" --delete-data Beta >/dev/null || true
  expect test -d "$HOME/.claude-instances/beta/desktop"

  # replaced by a symbolic link since: neither the link nor its target is deleted
  install_app --no-icon Gamma >/dev/null
  mkdir -p "$HOME/Elsewhere"
  print -r -- "slug=gamma" > "$HOME/Elsewhere/.second-claude-launcher"
  print -r -- "keep" > "$HOME/Elsewhere/file.txt"
  rm -rf -- "$HOME/.claude-instances/gamma"
  ln -s "$HOME/Elsewhere" "$HOME/.claude-instances/gamma"
  in_terminal Gamma zsh "$ROOT/uninstall.sh" --delete-data Gamma >/dev/null || true
  expect test -L "$HOME/.claude-instances/gamma"
  expect_eq "$(cat "$HOME/Elsewhere/file.txt")" keep
}

test_U6_delete_data_once_the_app_is_gone() {
  # default folder
  install_app --no-icon Work >/dev/null
  uninstall_app Work >/dev/null 2>&1
  in_terminal nope zsh "$ROOT/uninstall.sh" --delete-data Work >/dev/null || true
  expect test -d "$HOME/.claude-instances/work/desktop"
  print -r -- "notes" > "$HOME/.claude-instances/work/my-notes.txt"
  out=$(in_terminal Work zsh "$ROOT/uninstall.sh" --delete-data Work 2>&1)
  expect_not test -e "$HOME/.claude-instances/work/desktop"
  expect_not test -e "$HOME/.claude-instances/work/code"
  expect_not test -e "$HOME/.claude-instances/work/.second-claude-launcher"
  expect_eq "$(cat "$HOME/.claude-instances/work/my-notes.txt")" notes
  [[ $out == *"my-notes.txt"* ]] || fail_test "doesn't say what it kept: $out"

  # custom folder: found only with --data
  install_app --no-icon --data "$HOME/Custom/place" Alpha >/dev/null
  uninstall_app Alpha >/dev/null 2>&1
  out=$(in_terminal Alpha zsh "$ROOT/uninstall.sh" --delete-data Alpha 2>&1) && fail_test "no folder, yet it succeeded"
  [[ $out == *"$HOME/.claude-instances/alpha"* ]] || fail_test "doesn't say which folder is missing: $out"
  expect test -d "$HOME/Custom/place/desktop"
  in_terminal Alpha zsh "$ROOT/uninstall.sh" --delete-data --data "$HOME/Custom/place" Alpha >/dev/null
  expect_not test -e "$HOME/Custom/place"

  # a Claude still uses it, or ps fails: refused before asking
  install_app --no-icon Beta >/dev/null
  uninstall_app Beta >/dev/null 2>&1
  add_proc 4242 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/beta/desktop"
  expect_not in_terminal Beta zsh "$ROOT/uninstall.sh" --delete-data Beta >/dev/null
  expect test -d "$HOME/.claude-instances/beta/desktop"
  : > "$TOOLS/procs"
  : > "$TOOLS/ps.fail"
  expect_not in_terminal Beta zsh "$ROOT/uninstall.sh" --delete-data Beta >/dev/null
  expect test -d "$HOME/.claude-instances/beta/desktop"
  rm -f -- "$TOOLS/ps.fail"

  # another installed copy uses that folder
  install_app --no-icon Delta >/dev/null
  /usr/libexec/PlistBuddy -c "Set :SCLDataDir $HOME/.claude-instances/beta" "$(app_of Delta)/Contents/Info.plist"
  expect_not in_terminal Beta zsh "$ROOT/uninstall.sh" --delete-data Beta >/dev/null
  expect test -d "$HOME/.claude-instances/beta/desktop"

  # unmarked, marked for another slug, or a link: nothing deleted, and it says why
  mkdir -p "$HOME/.claude-instances/gamma/desktop"
  out=$(in_terminal Gamma zsh "$ROOT/uninstall.sh" --delete-data Gamma 2>&1) && fail_test "unmarked, yet it succeeded"
  [[ $out == *"install.sh"* ]] || fail_test "doesn't say why: $out"
  expect test -d "$HOME/.claude-instances/gamma/desktop"
  print -r -- "slug=other" > "$HOME/.claude-instances/gamma/.second-claude-launcher"
  expect_not in_terminal Gamma zsh "$ROOT/uninstall.sh" --delete-data Gamma >/dev/null
  expect test -d "$HOME/.claude-instances/gamma/desktop"
  mkdir -p "$HOME/Target/desktop"
  print -r -- "slug=eps" > "$HOME/Target/.second-claude-launcher"
  ln -s "$HOME/Target" "$HOME/.claude-instances/eps"
  expect_not in_terminal Eps zsh "$ROOT/uninstall.sh" --delete-data Eps >/dev/null
  expect test -d "$HOME/Target/desktop"

  # --data only goes with --delete-data
  expect_not uninstall_app --data "$HOME/Target" Eps 2>/dev/null
}

test_U7_uninstall_removes_only_our_command() {
  # refused while running, and canceled: kept
  install_app --no-icon Work >/dev/null
  expect test -x "$(COMMAND work)"
  add_proc 4242 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/work/desktop"
  expect_not uninstall_app Work 2>/dev/null
  expect test -x "$(COMMAND work)"
  : > "$TOOLS/procs"
  out=$(in_terminal nope zsh "$ROOT/uninstall.sh" --delete-data Work 2>&1) || true
  [[ $out == *claude-work* ]] || fail_test "doesn't say to close terminal sessions: $out"
  expect test -x "$(COMMAND work)"

  cp "$(COMMAND work)" "$T/saved"
  uninstall_app Work >/dev/null 2>&1
  expect_not test -e "$(COMMAND work)"

  # the app gone, a command left behind
  cp "$T/saved" "$(COMMAND work)"
  in_terminal Work zsh "$ROOT/uninstall.sh" --delete-data Work >/dev/null
  expect_not test -e "$(COMMAND work)"

  # not ours
  install_app --no-icon Alpha >/dev/null
  print -r -- "mine" > "$(COMMAND alpha)"
  uninstall_app Alpha >/dev/null 2>&1
  expect_not test -e "$(app_of Alpha)"
  expect_eq "$(<"$(COMMAND alpha)")" mine
}
