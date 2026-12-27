# The one login item that starts SecundOh hidden (lib/background.zsh), with borders.sh and reminder.sh, and the list of
# marks that the borders are drawn from

borders() { zsh "$ROOT/borders.sh" "$@" }
reminder() { zsh "$ROOT/reminder.sh" "$@" }
shortcuts() { zsh "$ROOT/shortcuts.sh" "$@" }
marks() { zsh -f "$ROOT/lib/marks.zsh" }
windoh_says() { mkdir -p "$HOME/.config/hammerspoon2"; print -r -- "$1" > "$HOME/.config/hammerspoon2/windOh.json" }

test_W1_borders_on() {
  make_secundoh
  out=$(borders on 2>&1) || { fail_test "failed: $out"; return 1 }
  expect_eq "$(background)" "--background borders"
  expect test -f "$TOOLS/agent"
  expect_not contains "$TOOLS/tools.log" "scheme set"
  [[ $(borders status 2>/dev/null) == *"are on"* ]] || fail_test "status doesn't say on"
  expect_code 2 "Usage" borders
  expect_code 2 "" borders frobnicate
  expect_code 2 "" borders on more
}

test_W2_borders_off() {
  expect borders off >/dev/null 2>&1
  [[ $(borders status 2>/dev/null) == *"are off"* ]] || fail_test "status doesn't say off"
  make_secundoh
  borders on >/dev/null 2>&1
  expect borders off >/dev/null 2>&1
  expect_not test -e "$TOOLS/agent"
  expect_not test -e "$(LOGIN_ITEM)"
  expect_eq "$(ls -A "$HOME/Library/LaunchAgents")" ""
  borders on >/dev/null 2>&1
  mv "$HOME/Applications/SecundOh.app" "$T/gone.app"
  expect borders off >/dev/null 2>&1
  expect_not test -e "$(LOGIN_ITEM)"
}

test_W3_it_refuses_and_fails_cleanly() {
  local script
  for script in borders reminder; do expect_code 16 "SecundOh" $script on; done
  # one that is too old to run hidden
  make_secundoh
  /usr/bin/plutil -remove SCLBackground "$HOME/Applications/SecundOh.app/Contents/Info.plist"
  expect_code 16 "too old" borders on
  # another app of that name
  make_secundoh
  /usr/bin/plutil -replace CFBundleIdentifier -string com.example.other "$HOME/Applications/SecundOh.app/Contents/Info.plist"
  expect_code 16 "" borders on
  expect_not test -e "$HOME/Library/LaunchAgents"

  make_secundoh
  : > "$TOOLS/launchctl.fail"
  expect_code 1 "start" borders on
  expect_not test -e "$(LOGIN_ITEM)"
  rm "$TOOLS/launchctl.fail"

  mkdir -p "$HOME/Library/LaunchAgents"
  print -r -- theirs > "$(LOGIN_ITEM)"
  for script in borders reminder; do
    expect_code 13 "left alone" $script on
    expect_code 13 "left alone" $script off
  done
  expect_eq "$(<"$(LOGIN_ITEM)")" theirs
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
  make_secundoh
  out=$(borders on 2>&1)
  [[ $out != *windOh* ]] || fail_test "mentions windOh without it: $out"
  windoh_says '{"extras":{"ClaudeTint":{"enabled":true,"width":5}}}'
  local before=$(snapshot_of "$HOME/.config")
  out=$(borders on 2>&1) || { fail_test "failed: $out"; return 1 }
  [[ $out == *windOh*two* ]] || fail_test "doesn't say there will be two: $out"
  expect_eq "$(snapshot_of "$HOME/.config")" "$before"
}

test_W6_one_login_item_for_all() {
  make_secundoh
  borders on >/dev/null 2>&1
  router install >/dev/null 2>&1
  reminder on >/dev/null 2>&1
  expect_eq "$(background)" "--background borders links reminder sign-in=ask"
  expect_eq "$(ls -A "$HOME/Library/LaunchAgents")" "${$(LOGIN_ITEM):t}"
  # it runs already, and reads the change by itself
  expect_eq "$(grep -c bootstrap "$TOOLS/tools.log")" 1
  borders off >/dev/null 2>&1
  expect_eq "$(background)" "--background links reminder sign-in=ask"
  router uninstall >/dev/null 2>&1
  expect_eq "$(background)" "--background reminder"
  expect test -f "$TOOLS/agent"
  reminder off >/dev/null 2>&1
  expect_not test -e "$(LOGIN_ITEM)"
  expect_not test -e "$TOOLS/agent"

  # moved to the other Applications folder: the next change starts that one
  borders on >/dev/null 2>&1
  mv "$HOME/Applications/SecundOh.app" "$T/gone.app"
  make_secundoh "$TOOLS/Applications"
  : > "$TOOLS/tools.log"
  expect borders on >/dev/null 2>&1
  expect_eq "$(login_get ProgramArguments:0)" "$TOOLS/Applications/SecundOh.app/Contents/MacOS/SecundOh"
  expect contains "$TOOLS/tools.log" bootout
  expect contains "$TOOLS/tools.log" bootstrap
  # it had stopped: started again
  print -r -- waiting > "$TOOLS/agent"
  expect borders on >/dev/null 2>&1
  expect_eq "$(cat "$TOOLS/agent")" ''
}

test_W7_the_window_stays_when_all_is_turned_off() {
  make_secundoh
  borders on >/dev/null 2>&1
  : > "$TOOLS/window.open"; : > "$TOOLS/tools.log"
  expect borders off >/dev/null 2>&1
  expect_not test -e "$(LOGIN_ITEM)"
  expect test -f "$TOOLS/agent"
  # and on again, the same one goes on
  expect borders on >/dev/null 2>&1
  expect_eq "$(background)" "--background borders"
  expect_not contains "$TOOLS/tools.log" launchctl
}

test_S20_the_notifications_can_be_turned_on_and_off() {
  make_secundoh
  expect read_status; expect_eq "$(json reminder)" false
  expect reminder on >/dev/null 2>&1
  expect_eq "$(background)" "--background reminder"
  expect read_status; expect_eq "$(json reminder)" true
  [[ $(status 2>/dev/null) == *"Notifications: on"* ]] || fail_test "the text doesn't say it is on"
  expect reminder on >/dev/null 2>&1
  expect reminder off >/dev/null 2>&1
  expect_not test -e "$(LOGIN_ITEM)"
  expect read_status; expect_eq "$(json reminder)" false
  expect reminder off >/dev/null 2>&1
  expect_code 2 "" reminder
  expect_code 2 "" reminder maybe
  expect_code 2 "" reminder on more
}

test_W8_the_shortcuts_can_be_turned_on_and_off() {
  local out
  expect_code 16 "SecundOh" shortcuts on
  make_secundoh
  expect read_status; expect_eq "$(json shortcuts)" false
  out=$(shortcuts on 2>&1) || { fail_test "failed: $out"; return 1 }
  [[ $out != *windOh* ]] || fail_test "speaks of windOh without it"
  expect_eq "$(background)" "--background shortcuts"
  expect read_status; expect_eq "$(json shortcuts)" true
  [[ $(status 2>/dev/null) == *"Shortcuts: on"* ]] || fail_test "the text doesn't say they are on"
  # beside the others, which stay as they are
  borders on >/dev/null 2>&1
  expect_eq "$(background)" "--background borders shortcuts"
  windoh_says '{"extras":{"ClaudeTint":{"enabled":true}}}'
  out=$(shortcuts on 2>&1)
  [[ $out == *windOh* ]] || fail_test "doesn't say that windOh has them too: $out"
  borders off >/dev/null 2>&1
  expect shortcuts off >/dev/null 2>&1
  expect_not test -e "$(LOGIN_ITEM)"
  expect shortcuts off >/dev/null 2>&1
  expect_code 2 "" shortcuts
  expect_code 2 "" shortcuts maybe
  expect_code 2 "" shortcuts on more
}

test_S22_status_of_the_borders() {
  expect read_status
  expect_eq "$(json_keys borders)" "on running windOh"
  expect_eq "$(json borders.on) $(json borders.running) $(json borders.windOh)" "false false false"
  make_secundoh
  # SecundOh runs for something else: the borders are still off
  reminder on >/dev/null 2>&1
  expect read_status
  expect_eq "$(json borders.on) $(json borders.running)" "false false"
  borders on >/dev/null 2>&1
  windoh_says '{"extras":{"ClaudeTint":{"enabled":true}}}'
  expect read_status
  expect_eq "$(json borders.on) $(json borders.running) $(json borders.windOh)" "true true true"
  rm "$TOOLS/agent"
  local said
  for said in '{"extras":{"ClaudeTint":{"enabled":false}}}' '{"extras":{}}' 'not json {'; do
    windoh_says "$said"
    expect read_status
    expect_eq "$(json borders.on) $(json borders.running) $(json borders.windOh)" "true false false"
  done
  [[ $(status 2>/dev/null) == *"Colored borders"* ]] || fail_test "the text says nothing of the borders"
}
