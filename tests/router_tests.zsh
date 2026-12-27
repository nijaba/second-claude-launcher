# router.sh, and the list of running copies that SecundOh reads (lib/copies.zsh). Which copy gets a link is decided in the
# app, and tested there (docs/app-test-plan.md).

OLD_ROUTER_ID=local.second-claude-launcher.link-router
CLAUDE_ID=com.anthropic.claudefordesktop

router() { zsh "$ROOT/router.sh" "$@" }
ROUTER_APP() { print -r -- "$HOME/Applications/Claude Link Router.app" }
OLD_AGENT() { print -r -- "$HOME/Library/LaunchAgents/$OLD_ROUTER_ID.plist" }
line_of() { grep -nF -- "$1" "$TOOLS/tools.log" | tail -1 | cut -d: -f1 }
scheme() { cat "$TOOLS/scheme" }

# make_old_router [sign-in setting]: the app and login item that router.sh made until 0.5.0, running
make_old_router() {
  local a=$(ROUTER_APP) f=$(OLD_AGENT)
  mkdir -p "$a/Contents/MacOS" "${f:h}"
  /usr/bin/plutil -create xml1 "$a/Contents/Info.plist"
  /usr/bin/plutil -insert SCLRouter -bool true "$a/Contents/Info.plist"
  /usr/bin/plutil -insert SCLVersion -string 0.4.0 "$a/Contents/Info.plist"
  [[ -z ${1:-} ]] || /usr/bin/plutil -insert SCLSignIn -string "$1" "$a/Contents/Info.plist"
  /usr/bin/plutil -create xml1 "$f"
  /usr/bin/plutil -insert ProgramArguments -json "[\"$a/Contents/MacOS/applet\"]" "$f"
  : > "$TOOLS/agent.old"
  print -r -- $OLD_ROUTER_ID > "$TOOLS/scheme"
}

test_R1_router_install_makes_the_login_item() {
  # it needs SecundOh
  expect_code 16 "SecundOh" router install
  expect_not test -e "$HOME/Library/LaunchAgents"
  expect_eq "$(scheme)" $CLAUDE_ID

  make_secundoh
  out=$(router install 2>&1) || { fail_test "failed: $out"; return 1 }
  expect /usr/bin/plutil -lint -s "$(LOGIN_ITEM)"
  expect_eq "$(login_get ProgramArguments:0)" "$HOME/Applications/SecundOh.app/Contents/MacOS/SecundOh"
  expect_eq "$(background)" "--background links sign-in=ask"
  expect_eq "$(login_get RunAtLoad) $(login_get KeepAlive:SuccessfulExit)" "true false"
  expect test -f "$TOOLS/agent"
  expect_eq "$(scheme)" $SECUNDOH_ID
  expect contains "$TOOLS/tools.log" "lsregister -f $HOME/Applications/SecundOh.app"
  [[ $out == *"background item"* ]] || fail_test "doesn't mention the background item: $out"

  # again: the same, and what runs isn't restarted
  expect router install >/dev/null 2>&1
  expect_eq "$(background)" "--background links sign-in=ask"
  expect_eq "$(grep -c bootstrap "$TOOLS/tools.log")" 1

  # it can't start: says so, and doesn't take the links
  router uninstall >/dev/null 2>&1
  : > "$TOOLS/launchctl.fail"
  expect_code 1 "start" router install
  expect_eq "$(scheme)" $CLAUDE_ID
  expect_not test -e "$(LOGIN_ITEM)"

  expect_not router 2>/dev/null
  expect_not router instal 2>/dev/null
}

test_R2_files_it_did_not_make_are_left_alone() {
  make_secundoh
  mkdir -p "$HOME/Library/LaunchAgents"
  print -r -- '<?xml version="1.0"?><plist version="1.0"><dict><key>ProgramArguments</key><array><string>/bin/ls</string></array></dict></plist>' > "$(LOGIN_ITEM)"
  local before=$(<"$(LOGIN_ITEM)")
  expect_code 13 "left alone" router install
  expect_code 13 "left alone" router uninstall
  expect_eq "$(<"$(LOGIN_ITEM)")" "$before"
  expect_not contains "$TOOLS/tools.log" "scheme set"

  # a link in its place is never followed
  rm -f -- "$(LOGIN_ITEM)"
  print -r -- theirs > "$T/theirs"; ln -s "$T/theirs" "$(LOGIN_ITEM)"
  expect_code 13 "left alone" router install
  expect_eq "$(<"$T/theirs")" theirs
  rm -f -- "$(LOGIN_ITEM)"

  # an app where the earlier router was, that isn't it
  mkdir -p "$(ROUTER_APP)/Contents"
  /usr/bin/plutil -create xml1 "$(ROUTER_APP)/Contents/Info.plist"
  expect router install >/dev/null 2>&1
  expect router uninstall >/dev/null 2>&1
  expect test -e "$(ROUTER_APP)/Contents/Info.plist"
}

test_R3_router_uninstall_stops_it_then_gives_the_links_back() {
  make_secundoh
  install_app --no-icon Work >/dev/null 2>&1
  print -r -- "my chats" > "$HOME/.claude-instances/work/desktop/keep.txt"
  router install >/dev/null 2>&1
  : > "$TOOLS/tools.log"
  expect router uninstall >/dev/null 2>&1
  expect_not test -e "$(LOGIN_ITEM)"
  expect_not test -e "$TOOLS/agent"
  expect_eq "$(scheme)" $CLAUDE_ID
  expect test -x "$(app_of Work)/Contents/MacOS/claude-work"
  expect test -x "$HOME/Applications/SecundOh.app/Contents/MacOS/SecundOh"
  expect_eq "$(cat "$HOME/.claude-instances/work/desktop/keep.txt")" "my chats"

  # with the borders on, SecundOh goes on running
  borders on >/dev/null 2>&1
  router install >/dev/null 2>&1
  : > "$TOOLS/tools.log"
  expect router uninstall >/dev/null 2>&1
  expect_eq "$(background)" "--background borders"
  expect test -f "$TOOLS/agent"
  expect_not contains "$TOOLS/tools.log" launchctl
  expect_eq "$(scheme)" $CLAUDE_ID
}

test_R4_router_uninstall_leaves_another_apps_links() {
  make_secundoh
  router install >/dev/null 2>&1
  print -r -- com.example.other > "$TOOLS/scheme"
  expect router uninstall >/dev/null 2>&1
  expect_eq "$(scheme)" com.example.other
  expect_not test -e "$(LOGIN_ITEM)"

  # SecundOh was deleted by hand
  print -r -- $CLAUDE_ID > "$TOOLS/scheme"
  router install >/dev/null 2>&1
  mv "$HOME/Applications/SecundOh.app" "$T/gone.app"
  expect router uninstall >/dev/null 2>&1
  expect_not test -e "$(LOGIN_ITEM)"
  expect_not test -e "$TOOLS/agent"
  expect_eq "$(scheme)" $CLAUDE_ID

  # nothing there
  expect_code 1 "isn't on" router uninstall
}

test_R5_router_status_says_what_is_going_on() {
  make_secundoh
  out=$(router status 2>/dev/null)
  [[ $out == *"is off"* ]] || fail_test "off: $out"
  router install >/dev/null 2>&1
  out=$(router status 2>/dev/null)
  [[ $out == *"is on"* && $out == *"goes to SecundOh"* ]] || fail_test "on: $out"
  print -r -- com.example.other > "$TOOLS/scheme"
  out=$(router status 2>/dev/null)
  [[ $out == *"is on"* && $out == *com.example.other* && $out != *"goes to SecundOh"* ]] || fail_test "other app: $out"
  print -r -- waiting > "$TOOLS/agent"
  out=$(router status 2>/dev/null)
  [[ $out == *"isn't running"* ]] || fail_test "loaded but stopped: $out"
  rm "$TOOLS/agent"
  out=$(router status 2>/dev/null)
  [[ $out == *"isn't running"* ]] || fail_test "stopped: $out"
}

test_R11_links_are_never_taken_from_another_app() {
  make_secundoh
  print -r -- com.example.other > "$TOOLS/scheme"
  expect_code 15 "com.example.other" router install
  expect_eq "$(scheme)" com.example.other
  expect_not test -e "$(LOGIN_ITEM)"
}

test_R13_the_list_of_running_copies() {
  make_secundoh
  router install >/dev/null 2>&1
  # an install beside it, with the same words as a name, and an uninstall
  install_app --no-icon SecundOhBackground >/dev/null 2>&1
  uninstall_app SecundOhBackground >/dev/null 2>&1
  expect test -e "$(LOGIN_ITEM)"
  expect_eq "$(scheme)" $SECUNDOH_ID

  # named as their apps are, without helpers, each with its data folder
  install_app --no-icon Work >/dev/null 2>&1
  install_app --no-icon --data "$HOME/My Data/play" Play >/dev/null 2>&1
  local d=$HOME/.claude-instances list=$ROOT/lib/copies.zsh
  list_copies() { zsh -f "$ROOT/lib/copies.zsh" 2>/dev/null }
  add_proc 11 "$(CLAUDE_BIN)" "$(CLAUDE_BIN)"
  add_proc 12 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$d/work/desktop"
  add_proc 13 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/My Data/play/desktop --flag"
  add_proc 14 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$d/work2/desktop --flag"
  add_proc 16 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/Old Copies/mine --flag"
  add_proc 15 "$TOOLS/Claude.app/Contents/Frameworks/Claude Helper.app/Contents/MacOS/Claude Helper" \
    "Claude Helper --user-data-dir=$d/work/desktop"
  expect_eq "$(list_copies)" "11	Claude	$HOME/Library/Application Support/Claude
12	Claude Work	$d/work/desktop
13	Claude Play	$HOME/My Data/play/desktop
14	work2	$d/work2/desktop
16	mine	$HOME/Old Copies/mine"
  # two that would have the same name show their whole folder, so the question can't mix them up
  add_proc 17 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/other/work2"
  add_proc 18 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/other/claude"
  expect_eq "$(list_copies | grep -E '^1[1478]' | cut -f 1,2)" "11	Claude
14	$d/work2/desktop
17	$HOME/other/work2
18	$HOME/other/claude"
  : > "$TOOLS/procs"
  expect_eq "$(list_copies)" ''
  : > "$TOOLS/ps.fail"
  expect_not list_copies
}

test_R18_router_sign_in_records_the_setting() {
  recorded() { expect_eq "$(background)" "--background links sign-in=$1" }
  make_secundoh
  expect_code 1 "isn't on" router sign-in last
  expect_not test -e "$(LOGIN_ITEM)"
  router install >/dev/null 2>&1
  recorded ask
  install_app --no-icon Work >/dev/null 2>&1

  expect router sign-in last >/dev/null 2>&1
  recorded last
  expect test -f "$TOOLS/agent"
  expect_eq "$(scheme)" $SECUNDOH_ID
  out=$(router status 2>/dev/null)
  [[ $out == *ign-in*last* ]] || fail_test "status, last: $out"

  # a copy: made by install and not running, by either name; the main one; one made elsewhere, while it runs
  local n
  for n in Work work 'Claude Work'; do
    router sign-in ask >/dev/null 2>&1
    expect router sign-in $n >/dev/null 2>&1
    recorded 'Claude Work' || return 1
  done
  router install >/dev/null 2>&1
  recorded 'Claude Work'
  out=$(router status 2>/dev/null)
  [[ $out == *ign-in*"Claude Work"* ]] || fail_test "status, copy: $out"
  expect router sign-in claude >/dev/null 2>&1
  recorded Claude
  expect_not router sign-in mine >/dev/null 2>&1
  add_proc 16 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/Old Copies/mine --flag"
  expect router sign-in mine >/dev/null 2>&1
  recorded mine

  # refused, and nothing changes: unknown, empty, too many, none, or a name that fits two copies
  add_proc 17 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/other/work"
  for n in Nobody lst '' work; do
    expect_not router sign-in "$n" >/dev/null 2>&1 || return 1
  done
  expect_not router sign-in >/dev/null 2>&1
  expect_not router sign-in last more >/dev/null 2>&1
  expect_not router install last >/dev/null 2>&1
  : > "$TOOLS/ps.fail"
  expect_not router sign-in mine >/dev/null 2>&1
  rm "$TOOLS/ps.fail"
  recorded mine

  # what runs reads it by itself: never restarted for it
  expect_eq "$(grep -c bootstrap "$TOOLS/tools.log")" 1

  # forgotten once the links are off
  router uninstall >/dev/null 2>&1
  router install >/dev/null 2>&1
  recorded ask
}

test_R20_the_earlier_router_is_replaced() {
  # without SecundOh it is left as it was
  make_old_router "Claude Work"
  expect_code 16 "SecundOh" router install
  expect test -f "$TOOLS/agent.old"
  expect_eq "$(scheme)" $OLD_ROUTER_ID

  # SecundOh can't start: the same
  make_secundoh
  : > "$TOOLS/launchctl.fail"
  expect_code 1 "" router install
  rm "$TOOLS/launchctl.fail"
  expect test -f "$TOOLS/agent.old"
  expect test -e "$(ROUTER_APP)"
  expect_eq "$(scheme)" $OLD_ROUTER_ID

  # replaced, with its setting
  expect router install >/dev/null 2>&1
  expect_eq "$(background)" "--background links sign-in=Claude Work"
  expect_eq "$(scheme)" $SECUNDOH_ID
  expect_not test -e "$(ROUTER_APP)"
  expect_not test -e "$(OLD_AGENT)"
  expect_not test -e "$TOOLS/agent.old"
  # SecundOh was there before the earlier one went, so a link always had somewhere to go
  (( $(line_of bootstrap) < $(line_of "bootout gui/$UID/$OLD_ROUTER_ID") )) || fail_test "a gap without any router"
  router uninstall >/dev/null 2>&1

  # turned off without ever being replaced
  make_old_router
  expect router uninstall >/dev/null 2>&1
  expect_not test -e "$(ROUTER_APP)"
  expect_not test -e "$(OLD_AGENT)"
  expect_eq "$(scheme)" $CLAUDE_ID
}
