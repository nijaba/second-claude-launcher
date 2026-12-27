# Tests of the installed app's program. Each installs with --no-icon, then runs the app's program directly.

INST() { print -r -- "$HOME/.claude-instances/$1" }
DESK() { print -r -- "$HOME/.claude-instances/$1/desktop" }

test_L1_fresh_start_execs_claude_with_its_folders() {
  install_app --no-icon Work >/dev/null
  launch Work work
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(INST work)/desktop"
  expect contains "$TOOLS/claude.log" "CLAUDE_CONFIG_DIR=$(INST work)/code"
  expect_eq "$(grep -c -- --user-data-dir "$TOOLS/claude.log")" 1

  # the whole instance folder gone: the launcher makes it again, and marks it as its own
  rm -rf -- "$(INST work)"
  launch Work work
  expect test -d "$(INST work)/desktop"
  expect test -d "$(INST work)/code"
  expect_eq "$(cat "$(INST work)/.second-claude-launcher")" "slug=work"

  # only code/ gone: made again, and the folder keeps its marker
  rm -rf -- "$(INST work)/code"
  launch Work work
  expect test -d "$(INST work)/code"
  expect_eq "$(cat "$(INST work)/.second-claude-launcher")" "slug=work"
}

test_L2_already_running_brings_it_forward() {
  install_app --no-icon Work >/dev/null
  add_proc 4242 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$(DESK work)"
  launch Work work
  expect_not test -f "$TOOLS/claude.log"
  expect contains "$TOOLS/osa.log" "-l JavaScript - 4242"
  expect contains "$TOOLS/osa.log" "0x72617070"
}

test_L3_only_main_claude_running_starts_a_new_one() {
  install_app --no-icon Work >/dev/null
  add_proc 100 /Applications/Claude.app/Contents/MacOS/Claude /Applications/Claude.app/Contents/MacOS/Claude
  launch Work work
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(DESK work)"
  expect_not contains "$TOOLS/osa.log" "JavaScript"
}

test_L4_similar_folder_name_is_not_the_same_copy() {
  install_app --no-icon Work >/dev/null
  install_app --no-icon Work2 >/dev/null
  add_proc 200 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$(DESK work2)"
  launch Work work
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(DESK work)"
  expect_not contains "$TOOLS/osa.log" "JavaScript"

  rm -f -- "$TOOLS/claude.log"
  : > "$TOOLS/procs"
  add_proc 300 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$(DESK work)"
  launch Work2 work2
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(DESK work2)"
  expect_not contains "$TOOLS/osa.log" "JavaScript"

  # a folder whose path only starts with its own, from another kind of setup, isn't it either
  rm -f -- "$TOOLS/claude.log"
  : > "$TOOLS/procs"
  add_proc 400 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$(DESK work)-old"
  launch Work work
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(DESK work)"
  expect_not contains "$TOOLS/osa.log" "JavaScript"
}

test_L5_helper_with_same_folder_is_ignored() {
  install_app --no-icon Work >/dev/null
  helper="$TOOLS/Claude.app/Contents/Frameworks/Claude Helper (Renderer).app/Contents/MacOS/Claude Helper (Renderer)"
  add_proc 500 "$helper" "$helper --type=renderer --user-data-dir=$(DESK work)"
  launch Work work
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(DESK work)"
}

test_L6_claude_missing_shows_an_alert() {
  install_app --no-icon Work >/dev/null
  rm -rf -- "$TOOLS/Claude.app"
  expect_not launch Work work
  expect contains "$TOOLS/osa.log" "display alert"
  expect contains "$TOOLS/osa.log" "Claude.app was not found"
}

test_L7_ps_failure_starts_nothing() {
  install_app --no-icon Work >/dev/null
  : > "$TOOLS/ps.fail"
  expect_not launch Work work
  expect_not test -f "$TOOLS/claude.log"
  expect contains "$TOOLS/osa.log" "display alert"
}

test_L8_reopen_failure_says_to_click_the_dock_icon() {
  install_app --no-icon Work >/dev/null
  add_proc 4242 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$(DESK work)"
  : > "$TOOLS/osa.fail"
  expect_not launch Work work
  expect_not test -f "$TOOLS/claude.log"
  expect contains "$TOOLS/osa.log" "Click its icon in the Dock"
}

test_L9_opening_the_app_starts_secundoh_in_the_background() {
  install_app --no-icon Work >/dev/null 2>&1
  launch Work work
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(DESK work)"
  expect_not contains "$TOOLS/tools.log" launchctl

  # not loaded
  make_secundoh; router install >/dev/null 2>&1
  rm "$TOOLS/agent" "$TOOLS/claude.log"
  launch Work work
  expect test -f "$TOOLS/agent"
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(DESK work)"

  # loaded but stopped, and this copy already runs
  print -r -- waiting > "$TOOLS/agent"
  add_proc 4242 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$(DESK work)"
  launch Work work
  expect_eq "$(cat "$TOOLS/agent")" ''
  expect contains "$TOOLS/osa.log" "-l JavaScript - 4242"

  # it can't be started: no message in the way, and Claude opens
  : > "$TOOLS/procs"; : > "$TOOLS/launchctl.fail"; rm "$TOOLS/agent" "$TOOLS/claude.log"
  out=$(launch Work work 2>&1)
  expect_eq "$out" ''
  expect contains "$TOOLS/claude.log" "--user-data-dir=$(DESK work)"
  expect_not contains "$TOOLS/osa.log" "display alert"
}
