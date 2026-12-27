# borders.sh, and the list of marks that the helper reads (design, "Colored borders")

borders() { zsh "$ROOT/borders.sh" "$@" }
marks() { zsh -f "$ROOT/lib/marks.zsh" }
BORDERS_AGENT() { print -r -- "$HOME/Library/LaunchAgents/local.second-claude-launcher.borders.plist" }
agent_program() { /usr/bin/plutil -extract ProgramArguments.0 raw -o - "$(BORDERS_AGENT)" }
# make_borders_app <Applications folder>: a stand-in for the installed app
make_borders_app() {
  local m="$1/SecundOh.app/Contents/Helpers/SecundOhBorders.app/Contents/MacOS"
  mkdir -p "$m"; print '#!/bin/zsh' > "$m/SecundOhBorders"; chmod 755 "$m/SecundOhBorders"
}
windoh_says() { mkdir -p "$HOME/.config/hammerspoon2"; print -r -- "$1" > "$HOME/.config/hammerspoon2/windOh.json" }

test_W1_borders_on() {
  make_borders_app "$HOME/Applications"
  out=$(borders on 2>&1) || { fail_test "failed: $out"; return 1 }
  expect_eq "$(agent_program)" "$HOME/Applications/SecundOh.app/Contents/Helpers/SecundOhBorders.app/Contents/MacOS/SecundOhBorders"
  expect /usr/bin/plutil -lint -s "$(BORDERS_AGENT)"
  expect_eq "$(/usr/bin/plutil -extract RunAtLoad raw -o - "$(BORDERS_AGENT)")" true
  expect test -f "$TOOLS/agent.borders"
  expect_not contains "$TOOLS/tools.log" "link-router"
  [[ $(borders status 2>/dev/null) == *"are on"* ]] || fail_test "status doesn't say on"

  # moved to the other Applications folder: the next on follows it
  mv "$HOME/Applications/SecundOh.app" "$T/gone.app"
  make_borders_app "$TOOLS/Applications"
  expect borders on >/dev/null 2>&1
  expect_eq "$(agent_program)" "$TOOLS/Applications/SecundOh.app/Contents/Helpers/SecundOhBorders.app/Contents/MacOS/SecundOhBorders"
  expect test -f "$TOOLS/agent.borders"

  expect_code 2 "Usage" borders
  expect_code 2 "" borders frobnicate
  expect_code 2 "" borders on more
}

test_W2_borders_off() {
  expect borders off >/dev/null 2>&1
  [[ $(borders status 2>/dev/null) == *"are off"* ]] || fail_test "status doesn't say off"
  make_borders_app "$HOME/Applications"
  borders on >/dev/null 2>&1
  expect test -e "$(BORDERS_AGENT)"
  expect borders off >/dev/null 2>&1
  expect_not test -e "$TOOLS/agent.borders"
  expect_not test -e "$(BORDERS_AGENT)"
  borders on >/dev/null 2>&1
  mv "$HOME/Applications/SecundOh.app" "$T/gone.app"
  expect borders off >/dev/null 2>&1
  expect_not test -e "$(BORDERS_AGENT)"
}

test_W3_borders_refuses_and_fails_cleanly() {
  expect_code 16 "SecundOh.app" borders on
  expect_not test -e "$HOME/Library/LaunchAgents"
  make_borders_app "$HOME/Applications"

  : > "$TOOLS/launchctl.fail"
  expect_code 1 "start" borders on
  expect_not test -e "$(BORDERS_AGENT)"
  mv "$TOOLS/launchctl.fail" "$T/used"

  borders on >/dev/null 2>&1
  : > "$TOOLS/bootout.fail"
  expect_code 1 "stop" borders off
  expect test -e "$(BORDERS_AGENT)"
  mv "$TOOLS/bootout.fail" "$T/used"
  borders off >/dev/null 2>&1

  /usr/bin/plutil -create xml1 "$(BORDERS_AGENT)"
  /usr/bin/plutil -insert ProgramArguments -json '["/usr/bin/true"]' "$(BORDERS_AGENT)"
  local mine=$(<"$(BORDERS_AGENT)")
  expect_code 13 "left alone" borders on
  expect_code 13 "left alone" borders off
  expect_eq "$(<"$(BORDERS_AGENT)")" "$mine"
}

test_W4_the_list_of_marks() {
  expect_eq "$(marks 2>/dev/null)" ""
  install_app --no-icon --color '#112233' Work >/dev/null 2>&1
  install_app --no-icon --color '#445566' Work2 >/dev/null 2>&1
  install_app --no-icon Stopped >/dev/null 2>&1
  local bin=$(CLAUDE_BIN) d=$HOME/.claude-instances
  add_proc 50 "$bin" "$bin"
  add_proc 51 "$bin" "$bin --user-data-dir=$d/work2/desktop"
  add_proc 52 "$bin" "$bin --user-data-dir=$d/work/desktop"
  add_proc 53 "$TOOLS/Claude.app/Contents/Frameworks/Claude Helper" "Claude Helper --type=gpu --user-data-dir=$d/stopped/desktop"
  add_proc 54 "$bin" "$bin --user-data-dir=$d/byhand/desktop"
  expect_eq "$(marks 2>/dev/null)" "52	Claude Work	#112233
51	Claude Work2	#445566"
  : > "$TOOLS/ps.fail"
  expect_not marks >/dev/null 2>&1
}

test_W5_windoh_marks_too() {
  make_borders_app "$HOME/Applications"
  out=$(borders on 2>&1)
  [[ $out != *windOh* ]] || fail_test "mentions windOh without it: $out"
  windoh_says '{"extras":{"ClaudeTint":{"enabled":true,"width":5}}}'
  local before=$(snapshot_of "$HOME/.config")
  out=$(borders on 2>&1) || { fail_test "failed: $out"; return 1 }
  [[ $out == *windOh*two* ]] || fail_test "doesn't say there will be two: $out"
  expect_eq "$(snapshot_of "$HOME/.config")" "$before"
}

test_S22_status_of_the_borders() {
  expect read_status
  expect_eq "$(json_keys borders)" "on running windOh"
  expect_eq "$(json borders.on) $(json borders.running) $(json borders.windOh)" "false false false"
  make_borders_app "$HOME/Applications"
  borders on >/dev/null 2>&1
  windoh_says '{"extras":{"ClaudeTint":{"enabled":true}}}'
  expect read_status
  expect_eq "$(json borders.on) $(json borders.running) $(json borders.windOh)" "true true true"
  mv "$TOOLS/agent.borders" "$T/used"
  local said
  for said in '{"extras":{"ClaudeTint":{"enabled":false}}}' '{"extras":{}}' 'not json {'; do
    windoh_says "$said"
    expect read_status
    expect_eq "$(json borders.on) $(json borders.running) $(json borders.windOh)" "true false false"
  done
  [[ $(status 2>/dev/null) == *"Colored borders"* ]] || fail_test "the text says nothing of the borders"
}
