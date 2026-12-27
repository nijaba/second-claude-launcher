# Tests of the link router: router.sh, the choice of a copy (lib/route.applescript, run with the stand-in services of
# router_services.applescript) and the list of copies (lib/copies.zsh)

ROUTER_ID=local.second-claude-launcher.link-router
CLAUDE_ID=com.anthropic.claudefordesktop

router() { zsh "$ROOT/router.sh" "$@" }
ROUTER_APP() { print -r -- "$HOME/Applications/Claude Link Router.app" }
AGENT() { print -r -- "$HOME/Library/LaunchAgents/$ROUTER_ID.plist" }
agent_get() { /usr/libexec/PlistBuddy -c "Print :$1" "$(AGENT)" }
router_get() { /usr/libexec/PlistBuddy -c "Print :$1" "$(ROUTER_APP)/Contents/Info.plist" }
line_of() { grep -nF -- "$1" "$TOOLS/tools.log" | tail -1 | cut -d: -f1 }

# copies <pid> <name> ...: the running copies the stand-ins report; starts with no call noted and nothing seen
copies() {
  SVC=$T/svc
  rm -rf -- "$SVC"; mkdir -p "$SVC"; : > "$SVC/calls"
  local p n
  for p n in "$@"; do print -r -- "$p"$'\t'"$n"; done > "$SVC/copies"
}
svc() { print -r -- "$2" > "$SVC/$1" }
decide() {
  { print -r -- "property SVC : \"$SVC\""; cat "$ROOT/tests/router_services.applescript" "$ROOT/lib/route.applescript" } \
    > "$T/route.applescript"
  /usr/bin/osascript "$T/route.applescript" "$@"
}
calls() { cat "$SVC/calls" }

test_R1_router_install_makes_the_app_and_its_agent() {
  out=$(router install 2>&1)
  app=$(ROUTER_APP)
  expect /usr/bin/plutil -lint -s "$app/Contents/Info.plist" "$(AGENT)"
  expect_eq "$(router_get CFBundleIdentifier)" $ROUTER_ID
  expect_eq "$(router_get SCLRouter)" true
  expect_eq "$(router_get LSUIElement)" true
  expect_eq "$(router_get CFBundleURLTypes:0:CFBundleURLSchemes:0)" claude
  expect_eq "$(router_get OSAAppletStayOpen)" true
  expect /usr/bin/codesign --verify --strict "$app"
  expect_eq "$(agent_get Label)" $ROUTER_ID
  expect_eq "$(agent_get RunAtLoad)" true
  program=$(agent_get ProgramArguments:0)
  [[ $program == "$app/Contents/MacOS/"* && -x $program ]] || fail_test "the agent starts: $program"
  expect test -f "$TOOLS/agent"
  expect_eq "$(cat "$TOOLS/scheme")" $ROUTER_ID
  [[ $out == *"background item"* ]] || fail_test "doesn't mention the background item: $out"

  # an update replaces the app, stopping it first, and leaves no temporary folder
  : > "$app/Contents/stale"
  router install >/dev/null 2>&1
  expect_not test -e "$app/Contents/stale"
  expect test -f "$TOOLS/agent"
  expect_eq "$(ls -A "$HOME/Applications")" "Claude Link Router.app"

  # an update that can't put the new app in place leaves the old one, running again
  : > "$app/Contents/old"; : > "$TOOLS/mv.fail"
  expect_not router install >/dev/null 2>&1
  expect test -e "$app/Contents/old"
  expect test -f "$TOOLS/agent"
  expect_eq "$(ls -A "$HOME/Applications")" "Claude Link Router.app"
  rm "$TOOLS/mv.fail"

  # it can't start: says so, and doesn't take the links
  router uninstall >/dev/null 2>&1
  : > "$TOOLS/launchctl.fail"
  expect_not router install >/dev/null 2>&1
  expect_eq "$(cat "$TOOLS/scheme")" $CLAUDE_ID

  # bad commands, and no Claude
  expect_not router 2>/dev/null
  expect_not router instal 2>/dev/null
  rm -rf -- "$TOOLS/Claude.app"
  expect_not router install >/dev/null 2>&1
}

test_R2_files_it_did_not_make_are_left_alone() {
  app=$(ROUTER_APP)
  mkdir -p "$app/Contents"
  print -r -- '<?xml version="1.0"?><plist version="1.0"><dict></dict></plist>' > "$app/Contents/Info.plist"
  expect_not router install >/dev/null 2>&1
  expect_not router uninstall >/dev/null 2>&1
  expect_eq "$(ls "$app/Contents")" Info.plist
  expect_not test -e "$(AGENT)"
  rm -rf -- "$app"

  mkdir -p "$HOME/Library/LaunchAgents"
  print -r -- '<?xml version="1.0"?><plist version="1.0"><dict><key>ProgramArguments</key><array><string>/bin/ls</string></array></dict></plist>' > "$(AGENT)"
  expect_not router install >/dev/null 2>&1
  expect_not router uninstall >/dev/null 2>&1
  expect_eq "$(agent_get ProgramArguments:0)" /bin/ls
  expect_not test -e "$app"
  expect_not contains "$TOOLS/tools.log" "scheme set"

  # a link in its place is never followed
  rm -f -- "$(AGENT)"
  mkdir -p "$T/elsewhere"; ln -s "$T/elsewhere" "$app"
  expect_not router install >/dev/null 2>&1
  expect test -L "$app"
  rm -f -- "$app"
  router install >/dev/null 2>&1
}

test_R3_router_uninstall_stops_it_then_gives_the_links_back() {
  install_app --no-icon Work >/dev/null 2>&1
  print -r -- "my chats" > "$HOME/.claude-instances/work/desktop/keep.txt"
  router install >/dev/null 2>&1
  : > "$TOOLS/tools.log"
  router uninstall >/dev/null 2>&1
  expect_not test -e "$(ROUTER_APP)"
  expect_not test -e "$(AGENT)"
  expect_not test -e "$TOOLS/agent"
  expect_eq "$(cat "$TOOLS/scheme")" $CLAUDE_ID
  (( $(line_of "launchctl bootout") < $(line_of "scheme set $CLAUDE_ID") )) || fail_test "gave the links back before it stopped"
  expect test -x "$(app_of Work)/Contents/MacOS/claude-work"
  expect_eq "$(cat "$HOME/.claude-instances/work/desktop/keep.txt")" "my chats"

  # it doesn't stop: nothing is removed, as it would take the links back
  router install >/dev/null 2>&1
  : > "$TOOLS/bootout.fail"
  expect_not router uninstall >/dev/null 2>&1
  expect test -e "$(ROUTER_APP)"
  expect test -e "$(AGENT)"
}

test_R4_router_uninstall_leaves_another_apps_links() {
  router install >/dev/null 2>&1
  print -r -- com.example.other > "$TOOLS/scheme"
  router uninstall >/dev/null 2>&1
  expect_eq "$(cat "$TOOLS/scheme")" com.example.other
  expect_not test -e "$(ROUTER_APP)"

  # the app was deleted by hand
  print -r -- $CLAUDE_ID > "$TOOLS/scheme"
  router install >/dev/null 2>&1
  rm -rf -- "$(ROUTER_APP)"
  router uninstall >/dev/null 2>&1
  expect_not test -e "$(AGENT)"
  expect_not test -e "$TOOLS/agent"
  expect_eq "$(cat "$TOOLS/scheme")" $CLAUDE_ID

  # nothing there
  expect_not router uninstall >/dev/null 2>&1
}

test_R5_router_status_says_what_is_going_on() {
  out=$(router status 2>/dev/null)
  [[ $out == *"isn't installed"* ]] || fail_test "not installed: $out"
  router install >/dev/null 2>&1
  out=$(router status 2>/dev/null)
  [[ $out == *"is running"* && $out == *"goes to the router"* ]] || fail_test "running: $out"
  print -r -- com.example.other > "$TOOLS/scheme"
  out=$(router status 2>/dev/null)
  [[ $out == *"is running"* && $out == *com.example.other* && $out != *"goes to the router"* ]] || fail_test "other app: $out"
  print -r -- waiting > "$TOOLS/agent"
  out=$(router status 2>/dev/null)
  [[ $out == *"isn't running"* ]] || fail_test "loaded but stopped: $out"
  rm "$TOOLS/agent"
  out=$(router status 2>/dev/null)
  [[ $out == *"isn't running"* ]] || fail_test "stopped: $out"
}

test_R6_none_or_one_copy_running() {
  copies
  decide route 'claude://claude.ai/new?q=1'
  expect_eq "$(calls)" 'openmain claude://claude.ai/new?q=1'
  copies 11 Claude
  decide route 'claude://claude.ai/new?q=1'
  expect_eq "$(calls)" 'send 11 claude://claude.ai/new?q=1'
  copies 12 'Claude Work'
  decide route 'claude://claude.ai/magic-link#x:y'
  expect_eq "$(calls)" 'send 12 claude://claude.ai/magic-link#x:y'
}

test_R7_an_ordinary_link_goes_to_the_last_used_copy() {
  local u='claude://claude.ai/chat/1'
  copies 11 Claude 12 'Claude Work'; svc last 12; svc front 11
  decide route $u
  expect_eq "$(calls)" "send 12 $u"
  # the last used one has quit, or none was seen: the window in front decides
  copies 11 Claude 12 'Claude Work'; svc last 99; svc front 11
  decide route $u
  expect_eq "$(calls)" "send 11 $u"
  copies 11 Claude 12 'Claude Work'; svc front 12
  decide route $u
  expect_eq "$(calls)" "send 12 $u"
  # neither: it asks
  copies 11 Claude 12 'Claude Work'; svc choice 'Claude Work'
  decide route $u
  expect_eq "$(calls)" "ask [Claude|Claude Work] default [] about a link
send 12 $u"
}

test_R8_a_sign_in_link_asks_which_copy() {
  local u='claude://claude.ai/magic-link#secret'
  copies 11 Claude 12 'Claude Work' 13 'Claude Play'; svc last 12; svc choice Claude
  decide route $u
  expect_eq "$(calls)" "ask [Claude|Claude Work|Claude Play] default [Claude Work] about a sign-in link
send 11 $u"
  # Cancel
  copies 11 Claude 12 'Claude Work'; svc last 12
  decide route $u
  expect_eq "$(calls)" "ask [Claude|Claude Work] default [Claude Work] about a sign-in link"
}

test_R9_sign_in_links_are_recognized() {
  local u
  for u in 'claude://login/google-auth?code=1' 'claude://login' 'claude://claude.ai/magic-link#a' \
           'claude://claude.ai/sso-callback?code=1' 'claude://claude.ai/mcp-auth-callback/sdk?state=1' \
           'CLAUDE://Claude.AI/magic-link' 'claude://claude.ai//magic-link'; do
    copies 11 Claude 12 'Claude Work'; svc last 11
    decide route "$u"
    [[ "$(calls)" == "ask "* ]] || fail_test "not seen as sign-in: $u" || return 1
  done
  for u in 'claude://claude.ai/new' 'claude://claude.ai/magic-links' 'claude://claude.ai/new?next=/magic-link' \
           'claude://claude.ai/chat/magic-link' 'claude://code/login' 'claude://claude.ai' 'claude://' \
           'claude://claude.ai/new#/sso-callback'; do
    copies 11 Claude 12 'Claude Work'; svc last 11
    decide route "$u"
    expect_eq "$(calls)" "send 11 $u" || return 1
  done
}

test_R10_a_link_that_cannot_be_delivered_says_so() {
  local u='claude://claude.ai/new?q=secret'
  # it ended, or its process ID is now another copy, between choosing and sending
  copies 11 Claude 12 'Claude Work'; svc last 12; print -r -- $'11\tClaude' > "$SVC/copies.next"
  decide route $u
  [[ "$(calls)" == "alert "*"again"* && "$(calls)" != *send* ]] || fail_test "gone: $(calls)"
  copies 12 'Claude Work'; print -r -- $'12\tClaude' > "$SVC/copies.next"
  decide route $u
  [[ "$(calls)" == "alert "* && "$(calls)" != *send* ]] || fail_test "replaced: $(calls)"
  # sending fails: not tried on another copy
  copies 11 Claude 12 'Claude Work'; svc last 12; svc send.fail yes
  decide route $u
  expect_eq "$(grep -c '^send' "$SVC/calls")" 1
  expect_eq "$(grep -c '^alert' "$SVC/calls")" 1
  # the copies can't be listed
  copies 11 Claude; : > "$SVC/copies.fail"
  decide route $u
  [[ "$(calls)" == "alert "* && "$(calls)" != *send* && "$(calls)" != *openmain* ]] || fail_test "no list: $(calls)"
}

test_R11_the_links_are_taken_back_only_from_claude() {
  copies; svc handler $CLAUDE_ID
  decide keep
  expect_eq "$(calls)" take
  local other
  for other in $ROUTER_ID com.example.other ''; do
    copies; svc handler "$other"
    decide keep
    expect_eq "$(calls)" '' || return 1
  done
  # install doesn't take them from another app either, and makes nothing
  print -r -- com.example.other > "$TOOLS/scheme"
  expect_not router install >/dev/null 2>&1
  expect_eq "$(cat "$TOOLS/scheme")" com.example.other
  expect_not test -e "$(ROUTER_APP)"
  expect_not test -e "$(AGENT)"
}

test_R12_a_link_is_never_shown_or_written() {
  local u='claude://claude.ai/magic-link#SECRET' n
  # every way it can end: chosen, canceled, gone, not sent, not listed. Only send and openmain may get the link
  for n in choice cancel gone fail list; do
    copies 11 Claude 12 'Claude Work'; svc last 12
    [[ $n == cancel ]] || svc choice Claude
    [[ $n == gone ]] && print -r -- $'12\tClaude Work' > "$SVC/copies.next"
    [[ $n == fail ]] && svc send.fail yes
    [[ $n == list ]] && : > "$SVC/copies.fail"
    out=$(decide route $u 2>&1)
    [[ $out != *SECRET* ]] || fail_test "$n: printed: $out" || return 1
    hits=$(grep -vE '^(send|openmain) ' "$SVC/calls" | grep SECRET || true)
    expect_eq "$hits" '' || return 1
  done
  # in the router itself, no command line, dialog or alert is built from the link (u)
  router install >/dev/null 2>&1
  [[ -s $ROOT/lib/router.applescript ]] || fail_test "no router source"
  hits=$(grep -hE 'do shell script|display |choose from|log ' "$ROOT/lib/router.applescript" "$ROOT/lib/route.applescript" |
         grep -E '(^|[^A-Za-z])u([^A-Za-z]|$)' || true)
  expect_eq "$hits" ''
}

test_R13_copies_and_the_router_do_not_mix() {
  router install >/dev/null 2>&1
  # an install beside it, with the same words as a name, and an uninstall
  install_app --no-icon LinkRouter >/dev/null 2>&1
  uninstall_app LinkRouter >/dev/null 2>&1
  expect test -e "$(ROUTER_APP)"
  expect_eq "$(cat "$TOOLS/scheme")" $ROUTER_ID

  # the router's list of copies: named as their apps are, without helpers
  install_app --no-icon Work >/dev/null 2>&1
  install_app --no-icon --data "$HOME/My Data/play" Play >/dev/null 2>&1
  local d=$HOME/.claude-instances
  add_proc 11 "$(CLAUDE_BIN)" "$(CLAUDE_BIN)"
  add_proc 12 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$d/work/desktop"
  add_proc 13 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/My Data/play/desktop --flag"
  add_proc 14 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$d/work2/desktop --flag"
  add_proc 16 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/Old Copies/mine --flag"
  add_proc 15 "$TOOLS/Claude.app/Contents/Frameworks/Claude Helper.app/Contents/MacOS/Claude Helper" \
    "Claude Helper --user-data-dir=$d/work/desktop"
  list=$(ROUTER_APP)/Contents/Resources/copies.zsh
  expect zsh -n "$list"
  expect_eq "$(zsh "$list")" "11"$'\t'"Claude
12"$'\t'"Claude Work
13"$'\t'"Claude Play
14"$'\t'"work2
16"$'\t'"mine"
  # two that would have the same name show their whole folder, so the question can't mix them up
  add_proc 17 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/other/work2"
  add_proc 18 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/other/claude"
  expect_eq "$(zsh "$list" | grep -E '^1[1478]')" "11"$'\t'"Claude
14"$'\t'"$d/work2/desktop
17"$'\t'"$HOME/other/work2
18"$'\t'"$HOME/other/claude"
  : > "$TOOLS/procs"
  expect_eq "$(zsh "$list")" ''
  : > "$TOOLS/ps.fail"
  expect_not zsh "$list" 2>/dev/null
}

test_R14_a_session_link_goes_to_the_copy_that_has_it() {
  local id=local_01234567-89ab-cdef-0123-456789abcdef u
  for u in "claude://claude.ai/epitaxy/$id" "claude://code/$id?x=1" "claude://code/continue?a=b&session=$id#c"; do
    copies 11 Claude 12 'Claude Work'; svc last 11; svc has 12
    decide route "$u"
    expect_eq "$(grep -v '^look for' "$SVC/calls")" "send 12 $u" || return 1
    expect contains "$SVC/calls" "look for $id in 12" || return 1
  done
  u="claude://claude.ai/epitaxy/$id"
  # no running copy has it
  copies 11 Claude 12 'Claude Work'; svc last 11; svc choice 'Claude Work'
  decide route $u
  expect_eq "$(grep -v '^look for' "$SVC/calls")" "ask [Claude|Claude Work] default [Claude] about a link to a session that no running copy has
send 12 $u"
  copies 11 Claude; svc last 11
  decide route $u
  expect_eq "$(grep -v '^look for' "$SVC/calls")" "ask [Claude] default [Claude] about a link to a session that no running copy has"
  # nothing running
  copies; svc mainhas yes
  decide route $u
  expect_eq "$(calls)" "openmain $u"
  copies
  decide route $u
  [[ "$(calls)" == "alert "*"session"* && "$(calls)" != *01234567* ]] || fail_test "none running: $(calls)"
  # not a session's ID, or only text in the link: the last used copy, without looking
  for u in "claude://claude.ai/new?q=$id" 'claude://claude.ai/epitaxy/local_../../x' "claude://claude.ai/epitaxy/${id}0" \
           'claude://claude.ai/epitaxy/local_0123456789abcdef0123456789abcdef0123' 'claude://claude.ai/local_sessions/new'; do
    copies 11 Claude 12 'Claude Work'; svc last 11; svc has 12
    decide route "$u"
    expect_eq "$(calls)" "send 11 $u" || return 1
  done
  # a sign-in link stays one
  copies 11 Claude 12 'Claude Work'; svc last 11; svc has 12
  decide route "claude://claude.ai/mcp-auth-callback/sdk?session=$id"
  [[ "$(calls)" == "ask "*"about a sign-in link" ]] || fail_test "sign-in: $(calls)"
}

test_R15_a_copy_has_a_session_if_its_folder_has_the_file() {
  local id=local_01234567-89ab-cdef-0123-456789abcdef d="$HOME/My Data/desktop"
  has() {
    { print -r -- 'use framework "Foundation"
use scripting additions
on run argv
	return my scl_folder_has(item 1 of argv, item 2 of argv)
end run'; cat "$ROOT/lib/sessions.applescript" } > "$T/has.applescript"
    /usr/bin/osascript "$T/has.applescript" "$1" "$2"
  }
  expect_eq "$(has "$d" $id)" false
  mkdir -p "$d/claude-code-sessions/a/b" "$d/local-agent-mode-sessions/c/e"
  : > "$d/claude-code-sessions/a/b/${id}0.json"; : > "$d/claude-code-sessions/$id.json"; : > "$d/claude-code-sessions/file"
  expect_eq "$(has "$d" $id)" false
  : > "$d/claude-code-sessions/a/b/$id.json"
  expect_eq "$(has "$d" $id)" true
  rm "$d/claude-code-sessions/a/b/$id.json"; : > "$d/local-agent-mode-sessions/c/e/$id.json"
  expect_eq "$(has "$d" $id)" true

  # each running copy's data folder
  router install >/dev/null 2>&1
  add_proc 11 "$(CLAUDE_BIN)" "$(CLAUDE_BIN)"
  add_proc 12 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$d --flag"
  expect_eq "$(zsh "$(ROUTER_APP)/Contents/Resources/copies.zsh" folders)" \
    "11"$'\t'"$HOME/Library/Application Support/Claude
12"$'\t'"$d"
}

test_R16_the_copy_that_got_the_link_is_shown() {
  local u='claude://claude.ai/new' s='claude://claude.ai/epitaxy/local_01234567-89ab-cdef-0123-456789abcdef'
  shown() { [[ ! -f $SVC/shown ]] || cat "$SVC/shown" }
  copies 11 Claude 12 'Claude Work'; svc last 12
  decide route $u
  expect_eq "$(shown)" 'show 12 after send 12'
  copies 11 Claude 12 'Claude Work'; svc last 11; svc has 12
  decide route $s
  expect_eq "$(shown)" 'show 12 after send 12'
  # showing it fails: the link has arrived, so no alert and no second send
  copies 11 Claude; svc last 11; svc show.fail yes
  decide route $u
  expect_eq "$(shown)" 'show 11 after send 11'
  expect_eq "$(calls)" "send 11 $u"
  # not sent, or canceled
  copies 11 Claude; svc last 11; svc send.fail yes
  decide route $u
  expect_eq "$(shown)" ''
  copies 11 Claude 12 'Claude Work'; svc last 11
  decide route 'claude://login/x'
  expect_eq "$(shown)" ''
}

test_R17_the_sign_in_setting_chooses_the_copy() {
  local u='claude://claude.ai/magic-link#x' o='claude://claude.ai/new'
  # last
  copies 11 Claude 12 'Claude Work'; svc signin last; svc last 12
  decide route $u
  expect_eq "$(calls)" "send 12 $u"
  copies 11 Claude 12 'Claude Work'; svc signin last; svc front 11
  decide route $u
  expect_eq "$(calls)" "send 11 $u"
  copies 11 Claude 12 'Claude Work'; svc signin last
  decide route $u
  expect_eq "$(calls)" "ask [Claude|Claude Work] default [] about a sign-in link"
  copies 12 'Claude Work'; svc signin last
  decide route $u
  expect_eq "$(calls)" "send 12 $u"
  copies; svc signin last
  decide route $u
  expect_eq "$(calls)" "openmain $u"

  # one copy, whichever was used last
  copies 11 Claude 12 'Claude Work' 13 'Claude Work2'; svc signin 'Claude Work'; svc last 13
  decide route $u
  expect_eq "$(calls)" "send 12 $u"
  copies 11 Claude 12 'Claude Work'; svc signin Claude; svc last 12
  decide route $u
  expect_eq "$(calls)" "send 11 $u"
  # it isn't running: ask, even with one copy
  copies 11 Claude 13 'Claude Work2'; svc signin 'Claude Work'; svc last 13; svc choice Claude
  decide route $u
  [[ "$(calls)" == "ask [Claude|Claude Work2] default [Claude Work2] about a sign-in link"*"send 11 $u" ]] || fail_test "two others: $(calls)"
  copies 11 Claude; svc signin 'Claude Work'
  decide route $u
  [[ "$(calls)" == "ask [Claude] default "*"about a sign-in link"* && "$(calls)" != *send* ]] || fail_test "one other: $(calls)"
  # none running
  copies; svc signin 'Claude Work'
  decide route $u
  [[ "$(calls)" == "alert "*"Claude Work"* && "$(calls)" != *openmain* ]] || fail_test "none: $(calls)"
  copies; svc signin Claude
  decide route $u
  expect_eq "$(calls)" "openmain $u"

  # other links aren't changed by it
  copies 11 Claude 12 'Claude Work'; svc signin 'Claude Work'; svc last 11
  decide route $o
  expect_eq "$(calls)" "send 11 $o"
  copies; svc signin 'Claude Work'
  decide route $o
  expect_eq "$(calls)" "openmain $o"
}

test_R18_router_sign_in_records_the_setting() {
  # in the app, and in the program it runs
  recorded() {
    expect_eq "$(router_get SCLSignIn)" "$1" &&
      expect_eq "$(/usr/bin/osascript -e 'on run argv' -e 'return (load script (POSIX file (item 1 of argv)))'"'s SIGN_IN" -e 'end run' \
        "$(ROUTER_APP)/Contents/Resources/Scripts/main.scpt")" "$1"
  }
  expect_not router sign-in last >/dev/null 2>&1
  expect_not test -e "$(ROUTER_APP)"
  router install >/dev/null 2>&1
  recorded ask
  install_app --no-icon Work >/dev/null 2>&1

  expect router sign-in last >/dev/null 2>&1
  recorded last
  expect test -f "$TOOLS/agent"
  expect_eq "$(cat "$TOOLS/scheme")" $ROUTER_ID
  expect /usr/bin/codesign --verify --strict "$(ROUTER_APP)"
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
  : > "$(ROUTER_APP)/Contents/untouched"
  for n in Nobody lst '' work; do
    expect_not router sign-in "$n" >/dev/null 2>&1 || return 1
  done
  expect_not router sign-in >/dev/null 2>&1
  expect_not router sign-in last more >/dev/null 2>&1
  expect_not router install last >/dev/null 2>&1
  : > "$TOOLS/ps.fail"
  expect_not router sign-in mine >/dev/null 2>&1
  rm "$TOOLS/ps.fail"
  expect test -e "$(ROUTER_APP)/Contents/untouched"
  recorded mine

  # forgotten with the router
  router uninstall >/dev/null 2>&1
  router install >/dev/null 2>&1
  recorded ask
}
