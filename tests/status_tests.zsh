# Tests of status.sh, update.sh, preview.sh, the exit codes and the recorded version, and of the options for programs

status() { zsh "$ROOT/status.sh" "$@" }
update() { zsh "$ROOT/update.sh" "$@" }
preview() { zsh "$ROOT/preview.sh" "$@" }

# read_status: keeps the JSON answer in $T/status.json; json <path>: one value of it, json_keys <path>: its fields
read_status() { status --json > "$T/status.json" 2>/dev/null && /usr/bin/plutil -convert xml1 -o /dev/null "$T/status.json" }
json() { /usr/bin/plutil -extract "$1" raw -o - "$T/status.json" 2>/dev/null }
json_keys() { print -r -- ${(o)${(f)"$(json "$1")"}} }
json_list() { local i; for (( i = 0; i < $(json "$1"); i++ )); do json "$1.$i"; done }

# expect_code <code> <words in the message> <command...>
expect_code() {
  local want=$1 words=$2 got=0; shift 2
  "$@" >/dev/null 2>"$T/err" </dev/null || got=$?
  [[ $got == $want ]] || { fail_test "expected code $want, got $got: $* ($(<"$T/err"))"; return 1 }
  contains "$T/err" "$words" || fail_test "code $want without '$words': $(<"$T/err")"
}

VERSION_NOW() { print -r -- "$(<"$ROOT/VERSION")" }
set_version() { /usr/bin/plutil -replace SCLVersion -string "$2" "$1/Contents/Info.plist" }
# A fingerprint of every file and folder in the home folder
snapshot() { (cd "$HOME" && find . -exec stat -f '%N %z %m %p' {} + | sort) }

test_S1_status_has_every_field() {
  # no copy, no router
  expect read_status
  expect_eq "$(json format)" 1
  expect_eq "$(json version)" "$(VERSION_NOW)"
  expect_eq "$(json claude.installed)" true
  expect_eq "$(json claude.version)" ''    # the stand-in has no Info.plist yet
  expect_eq "$(json copies)" 0
  expect_eq "$(json router.installed)" false
  expect_eq "$(json router.running)" false
  local router_fields="installed links linksApp running signIn signInChoices update version"
  expect_eq "$(json_keys router)" "$router_fields"
  expect status >/dev/null 2>&1

  /usr/bin/plutil -create xml1 "$TOOLS/Claude.app/Contents/Info.plist"
  /usr/bin/plutil -insert CFBundleShortVersionString -string 9.8.7 "$TOOLS/Claude.app/Contents/Info.plist"
  install_app --no-icon --badge W --color '#112233' Work >/dev/null 2>&1
  install_app --no-icon --no-command --data "$HOME/My Data/play" Play >/dev/null 2>&1
  rm -rf -- "$HOME/My Data"
  make_secundoh; router install >/dev/null 2>&1
  expect read_status
  expect_eq "$(json claude.version)" 9.8.7
  expect_eq "$(json copies)" 2
  expect_eq "$(json_keys copies.0)" "app badge base color command data dataExists icon name reopen running signedIn update version"
  # in the order of ~/Applications
  expect_eq "$(json copies.0.name) $(json copies.1.name)" "Play Work"
  expect_eq "$(json copies.0.data)" "$HOME/My Data/play"
  expect_eq "$(json copies.0.dataExists) $(json copies.1.dataExists)" "false true"
  expect_eq "$(json copies.0.command) $(json copies.1.command)" "false true"
  expect_eq "$(json copies.1.app)" "$(app_of Work)"
  expect_eq "$(json copies.1.badge) $(json copies.1.color) $(json copies.1.icon)" "W #112233 false"
  expect_eq "$(json copies.1.version) $(json copies.1.update)" "$(VERSION_NOW) none"
  expect_eq "$(json_keys router)" "$router_fields"
  expect_eq "$(json router.installed) $(json router.running) $(json router.signIn)" "true true ask"
  expect_eq "$(json router.version) $(json router.update)" "$(VERSION_NOW) none"

  # stopped
  print stopped > "$TOOLS/agent"
  read_status
  expect_eq "$(json router.running)" false
  # the router made until 0.5.0
  router uninstall >/dev/null 2>&1
  make_old_router last
  read_status
  expect_eq "$(json router.installed) $(json router.running) $(json router.signIn) $(json router.links)" "true true last router"
  expect_eq "$(json router.version) $(json router.update)" "0.4.0 available"

  # the text says the same
  set_version "$(app_of Play)" 0.0.1
  out=$(status 2>/dev/null)
  local w
  for w in "Claude Work" "Claude Play" "My Data/play" "9.8.7" "0.0.1" "update" "router"; do
    [[ $out == *"$w"* ]] || { fail_test "no '$w' in: $out"; return 1 }
  done

  rm -rf -- "$TOOLS/Claude.app"
  expect read_status
  expect_eq "$(json claude.installed)" false
  expect_eq "$(json copies)" 2
}

test_S2_any_home_folder_comes_out_right() {
  local odd="$T/it's \"é\" \\ & <b>"
  # install takes no such folder (D17), so the app is copied there
  install_app --no-icon Work >/dev/null 2>&1
  mkdir -p "$odd"
  cp -R "$HOME/Applications" "$odd/"
  export HOME=$odd
  /usr/bin/plutil -replace SCLDataDir -string "$odd/.claude-instances/work" "$(app_of Work)/Contents/Info.plist"
  expect read_status
  expect_eq "$(json copies.0.app)" "$odd/Applications/Claude Work.app"
  expect_eq "$(json copies.0.data)" "$odd/.claude-instances/work"
}

test_S3_running_is_yes_no_or_unknown() {
  install_app --no-icon Work >/dev/null 2>&1
  add_proc 21 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/work2/desktop"
  expect read_status
  expect_eq "$(json copies.0.running)" no
  add_proc 22 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/work/desktop"
  read_status
  expect_eq "$(json copies.0.running)" yes
  : > "$TOOLS/ps.fail"
  expect read_status
  expect_eq "$(json copies.0.running)" unknown
  out=$(status 2>/dev/null)
  [[ $out != *"not running"* && $out == *"ouldn't check"* ]] || fail_test "text when ps fails: $out"
}

test_S4_who_has_the_links() {
  install_app --no-icon Work >/dev/null 2>&1
  expect read_status
  expect_eq "$(json router.links)" claude
  make_secundoh; router install >/dev/null 2>&1
  read_status
  expect_eq "$(json router.links)" router
  print -r -- com.example.other > "$TOOLS/scheme"
  read_status
  expect_eq "$(json router.links) $(json router.linksApp)" "other com.example.other"
  : > "$TOOLS/scheme"
  read_status
  expect_eq "$(json router.links)" none
  # it can't be read: the stand-in's cat fails
  rm -f -- "$TOOLS/scheme"
  expect read_status
  expect_eq "$(json router.links)" unknown
  expect_eq "$(json copies.0.name)" Work
}

test_S5_status_only_looks() {
  install_app --no-icon Work >/dev/null 2>&1
  make_secundoh; router install >/dev/null 2>&1
  mkdir -p "$(app_of Mine)/Contents"
  print -r -- '<?xml version="1.0"?><plist version="1.0"><dict></dict></plist>' > "$(app_of Mine)/Contents/Info.plist"
  : > "$TOOLS/tools.log"
  local before=$(snapshot) first
  expect read_status
  first=$(<"$T/status.json")
  status >/dev/null 2>&1
  expect_eq "$(snapshot)" "$before"
  expect_eq "$(<"$TOOLS/tools.log")" ""
  expect_eq "$(json copies)" 1

  chmod 000 "$HOME/.claude-instances/work"
  local ok=0; read_status || ok=1
  chmod 755 "$HOME/.claude-instances/work"
  expect_eq $ok 0
  expect_eq "$(<"$T/status.json")" "$first"

  expect_code 2 "" status --jsn
}

test_S6_the_choices_are_what_sign_in_accepts() {
  install_app --no-icon Work >/dev/null 2>&1
  expect read_status
  expect_eq "$(json router.signInChoices)" 0
  make_secundoh; router install >/dev/null 2>&1
  # copies made elsewhere: one with the short name of ours, one named as a setting, and an ordinary one
  add_proc 31 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/other/work"
  add_proc 32 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/other/last"
  add_proc 33 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/other/mine"
  expect read_status
  expect_eq "$(json_list router.signInChoices | sort)" "Claude
Claude Work
mine"
  local n
  for n in ${(f)"$(json_list router.signInChoices)"}; do
    expect router sign-in "$n" >/dev/null 2>&1
    expect_eq "$(background)" "--background links sign-in=$n"
  done
  expect_not router sign-in work >/dev/null 2>&1

  : > "$TOOLS/ps.fail"
  expect read_status
  expect_eq "$(json router.signInChoices)" 0
}

test_S7_exit_codes() {
  local w="$HOME/.claude-instances/work"
  # 2: wrong command, option, name, badge or color
  expect_code 2 "option" install_app --frobnicate Work
  expect_code 2 "can't be used" install_app 'a b'
  expect_code 2 "one name" install_app
  expect_code 2 "badge" install_app --badge TOOLONG Work
  expect_code 2 "color" install_app --color teal Work
  expect_code 2 "option" uninstall_app --frobnicate Work
  expect_code 2 "can't be used" uninstall_app 'a b'
  expect_code 2 "command" router frobnicate
  expect_code 2 "Usage" router
  expect_code 2 "option" update --frobnicate
  expect_code 2 "option" preview --frobnicate
  # 1: any other failure
  expect_code 1 "isn't installed" uninstall_app Work
  expect_code 1 "isn't on" router uninstall
  expect_code 1 "home folder" install_app --data "$HOME" Work

  # 11: files in the folder
  mkdir -p "$HOME/Full"; : > "$HOME/Full/x"
  expect_code 11 "already has files" install_app --no-icon --data "$HOME/Full" Work

  # 10 and 14: running, or can't tell
  install_app --no-icon Work >/dev/null 2>&1
  make_secundoh; router install >/dev/null 2>&1
  add_proc 41 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$w/desktop"
  expect_code 10 "is running" uninstall_app Work
  : > "$TOOLS/ps.fail"
  expect_code 14 "ouldn't check" uninstall_app Work
  expect_code 14 "ouldn't check" router sign-in Work
  rm -f -- "$TOOLS/ps.fail"

  # 15: another app has the links
  print -r -- com.example.other > "$TOOLS/scheme"
  expect_code 15 "com.example.other" router install
  print -r -- $CLAUDE_ID > "$TOOLS/scheme"

  # 12: no Claude
  mv "$TOOLS/Claude.app" "$TOOLS/Gone.app"
  expect_code 12 "Claude.app" install_app Work
  expect_code 12 "Claude.app" router install
  expect_code 12 "Claude.app" update
  expect_code 12 "Claude.app" preview "$T/p.png"
  mv "$TOOLS/Gone.app" "$TOOLS/Claude.app"

  # 13: not ours
  /usr/bin/plutil -remove SecondClaudeLauncher "$(app_of Work)/Contents/Info.plist"
  expect_code 13 "left alone" install_app Work
  expect_code 13 "left alone" uninstall_app Work
  print -r -- theirs > "$(LOGIN_ITEM)"
  expect_code 13 "left alone" router install

  # 16: SecundOh.app is needed
  rm -f -- "$(LOGIN_ITEM)"
  mv "$HOME/Applications/SecundOh.app" "$T/gone.app"
  expect_code 16 "SecundOh" router install
}

test_S8_the_version_is_recorded() {
  expect_eq "$(VERSION_NOW)" "$(sed -nE 's/^## ([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' "$ROOT/CHANGELOG.md" | head -1)"
  [[ $(VERSION_NOW) == <->.<->.<-> ]] || fail_test "not a version: $(VERSION_NOW)"
  install_app --no-icon Work >/dev/null 2>&1
  expect_eq "$(plist_get Work SCLVersion)" "$(VERSION_NOW)"
  set_version "$(app_of Work)" 0.0.1
  install_app Work >/dev/null 2>&1
  expect_eq "$(plist_get Work SCLVersion)" "$(VERSION_NOW)"
}

test_S9_update_keeps_every_setting() {
  install_app --no-icon --no-command --badge W --color '#112233' --data "$HOME/My Data/work" Work >/dev/null 2>&1
  mkdir -p "$HOME/Full"; print -r -- kept > "$HOME/Full/x"
  in_terminal yes zsh "$ROOT/install.sh" --no-icon --data "$HOME/Full" Play >/dev/null 2>&1
  print -r -- "my chats" > "$HOME/My Data/work/desktop/keep.txt"
  make_secundoh; make_old_router "Claude Work"
  local a
  for a in "$(app_of Work)" "$(app_of Play)"; do
    /usr/bin/plutil -remove SCLVersion "$a/Contents/Info.plist"
    : > "$a/Contents/stale"
  done
  out=$(update 2>&1 </dev/null) || { fail_test "failed: $out"; return 1 }
  for a in "$(app_of Work)" "$(app_of Play)"; do expect_not test -e "$a/Contents/stale"; done
  [[ $out == *"Claude Work"* && $out == *"Claude Play"* && $out == *"Claude Link Router"* ]] || fail_test "not all named: $out"
  expect_eq "$(plist_get Work SCLVersion) $(plist_get Play SCLVersion)" "$(VERSION_NOW) $(VERSION_NOW)"
  expect_eq "$(plist_get Work SCLBadge) $(plist_get Work SCLColor) $(plist_get Work SCLIcon) $(plist_get Work SCLCommand)" \
    "W #112233 false false"
  expect_eq "$(plist_get Work SCLDataDir)" "$HOME/My Data/work"
  expect_not test -e "$(COMMAND work)"
  expect test -x "$(COMMAND play)"
  expect_eq "$(cat "$HOME/My Data/work/desktop/keep.txt")" "my chats"
  expect_eq "$(cat "$HOME/Full/x")" kept
  expect_not test -e "$HOME/Full/.second-claude-launcher"
  expect_eq "$(background)" "--background links sign-in=Claude Work"
  expect_not test -e "$(ROUTER_APP)"
  expect test -f "$TOOLS/agent"

  # without SecundOh the earlier router stays as it is, and that is no failure
  mv "$HOME/Applications/SecundOh.app" "$T/gone.app"
  make_old_router last
  out=$(update 2>&1 </dev/null) || { fail_test "failed without SecundOh: $out"; return 1 }
  [[ $out == *"Claude Link Router"*SecundOh* ]] || fail_test "doesn't say what it needs: $out"
  expect test -e "$(ROUTER_APP)"
  expect test -f "$TOOLS/agent.old"
}

test_S10_update_goes_on_after_a_failure() {
  out=$(update 2>&1) || { fail_test "nothing to update, yet it failed: $out"; return 1 }
  install_app --no-icon Alpha >/dev/null 2>&1
  install_app --no-icon Beta >/dev/null 2>&1
  local code=0
  /usr/bin/plutil -replace SCLBadge -string TOOLONG "$(app_of Alpha)/Contents/Info.plist"
  : > "$(app_of Beta)/Contents/stale"
  out=$(update 2>&1) || code=$?
  expect_eq $code 1
  expect_not test -e "$(app_of Beta)/Contents/stale"
  [[ $out == *"Claude Alpha"*"badge"* ]] || fail_test "doesn't say what failed and why: $out"
  expect_not test -e "$(ROUTER_APP)"
  expect_not contains "$TOOLS/tools.log" launchctl
}

test_S11_update_restarts_the_dock_once() {
  : > "$TOOLS/osa.real"
  install_app Alpha >/dev/null 2>&1
  install_app Beta >/dev/null 2>&1
  : > "$TOOLS/tools.log"
  out=$(update 2>&1)
  expect_not contains "$TOOLS/tools.log" killall
  [[ $out != *Dock* && $out != *eopen* ]] || fail_test "nothing changed, nothing runs: $out"

  local a
  for a in Alpha Beta; do print x >> "$(app_of $a)/Contents/Resources/AppIcon.icns"; done
  add_proc 51 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/beta/desktop"
  out=$(update 2>&1)
  expect_eq "$(grep -c 'killall Dock' "$TOOLS/tools.log")" 1
  [[ $out == *"uit"*"Claude Beta"*"eopen"* ]] || fail_test "doesn't say to quit and reopen: $out"
  [[ $out != *"uit Claude Alpha"* ]] || fail_test "Alpha isn't running: $out"
}

test_S12_newer_versions_are_left_alone() {
  source "$ROOT/lib/common.zsh"
  local a b want
  for a b want in 0.10.0 0.9.0 newer  0.9.0 0.10.0 older  1.0.0 1.0.0 same  1.0.0 0.99.99 newer  0.4.1 0.4.10 older \
                  '' 0.5.0 older  junk 0.5.0 older; do
    expect_eq "$a $b $(scl_compare_versions "$a" "$b")" "$a $b $want"
  done

  install_app --no-icon Work >/dev/null 2>&1
  install_app --no-icon Play >/dev/null 2>&1
  a=$(app_of Work); set_version "$a" 999.0.0; : > "$a/Contents/theirs"
  set_version "$(app_of Play)" 0.0.1
  expect read_status
  expect_eq "$(json copies.0.update) $(json copies.1.update)" "available newer"
  out=$(update 2>&1) || { fail_test "failed: $out"; return 1 }
  expect test -e "$(app_of Work)/Contents/theirs"
  expect_eq "$(plist_get Play SCLVersion)" "$(VERSION_NOW)"
  [[ $out == *"Claude Work"*newer* ]] || fail_test "doesn't say why it was left alone: $out"
}

test_S13_preview_draws_and_changes_nothing_else() {
  : > "$TOOLS/osa.real"
  mkdir -p "$T/out"
  local before=$(snapshot) args
  expect preview --badge W --color '#112233' "$T/out/a.png" >/dev/null 2>&1
  expect_eq "$(/usr/bin/sips -g format "$T/out/a.png" | tail -1 | tr -d ' ')" format:png
  expect contains "$TOOLS/osa.log" "$ROOT/lib/icon.js"
  expect contains "$TOOLS/osa.log" " W #112233"
  expect_eq "$(snapshot)" "$before"

  # never over a file or a link
  print -r -- mine > "$T/out/b.png"
  ln -s "$T/out/nothing" "$T/out/c.png"
  expect_code 1 "exists" preview "$T/out/b.png"
  expect_code 1 "exists" preview "$T/out/c.png"
  expect_eq "$(<"$T/out/b.png")" mine
  expect_not test -e "$T/out/nothing"

  for args in "--badge TOOLONG" "--badge a!" "--color teal" "--color #12345"; do
    expect_code 2 "" preview ${(z)args} "$T/out/d.png"
  done
  expect_code 2 "" preview
  expect_eq "$(ls "$T/out")" "a.png
b.png
c.png"
  # nothing drawn: says so
  rm -f -- "$TOOLS/osa.real"
  expect_code 1 "ould not draw" preview "$T/out/d.png"
}

test_I22_a_folder_with_files_can_be_named_again() {
  mkdir -p "$HOME/Full" "$HOME/Else"
  print -r -- kept > "$HOME/Full/x"
  expect_code 11 "already has files" install_app --no-icon --data "$HOME/Full" Work
  expect_code 11 "already has files" install_app --no-icon --data "$HOME/Full" --accept-files-in "$HOME/Else" Work
  expect_code 11 "already has files" install_app --no-icon --data "$HOME/Full" --accept-files-in "$HOME" Work
  expect_code 11 "already has files" install_app --no-icon --data "$HOME/Full" --accept-files-in "" Work
  expect_not test -e "$(app_of Work)"

  out=$(install_app --no-icon --data "$HOME/Full" --accept-files-in "$HOME/Full" Work 2>&1 </dev/null) ||
    { fail_test "refused: $out"; return 1 }
  expect test -e "$(app_of Work)"
  expect_not test -e "$HOME/Full/.second-claude-launcher"
  expect_eq "$(<"$HOME/Full/x")" kept
  [[ $out == *"--delete-data will never remove"* ]] || fail_test "no warning: $out"
}

test_I23_naming_it_again_overrides_nothing_else() {
  install_app --no-icon --data "$HOME/Shared/work" Work >/dev/null 2>&1
  mkdir -p "$HOME/.claude" "$HOME/Library/Application Support/Claude" "$HOME/Real" "$HOME/Taken" "$HOME/Fine"
  local d
  for d in "$HOME/.claude" "$HOME/Library/Application Support/Claude" "$HOME/Real" "$HOME/Taken" "$HOME/Fine"; do : > "$d/x"; done
  ln -s "$HOME/Real" "$HOME/Link"
  print -r -- "slug=someone" > "$HOME/Taken/.second-claude-launcher"
  for d in "$HOME" "$HOME/.claude" "$HOME/Library/Application Support/Claude" "$HOME/Shared/work" "$HOME/Shared" \
           "$HOME/Link" "$HOME/Taken"; do
    expect_not install_app --no-icon --data "$d" --accept-files-in "$d" Other >/dev/null 2>&1 </dev/null ||
      { fail_test "accepted: $d"; return 1 }
    expect_not test -e "$(app_of Other)"
  done
  # and it was the folders that were refused
  expect install_app --no-icon --data "$HOME/Fine" --accept-files-in "$HOME/Fine" Other >/dev/null 2>&1 </dev/null
}

test_I24_no_path_check() {
  out=$(install_app --no-icon --no-path-check Work 2>&1) || { fail_test "refused: $out"; return 1 }
  expect test -x "$(COMMAND work)"
  [[ $out == *"If Terminal doesn't find it"*'.local/bin'* ]] || fail_test "no neutral advice: $out"
  # also when it is on the PATH given, which says nothing about Terminal's
  out=$(PATH=$HOME/.local/bin:$PATH install_app --no-icon --no-path-check Work 2>&1)
  [[ $out == *"If Terminal doesn't find it"* ]] || fail_test "depends on the PATH: $out"
  print -r -- mine > "$(COMMAND work)"
  install_app --no-path-check Work >/dev/null 2>&1
  expect_eq "$(<"$(COMMAND work)")" mine
}

test_S14_sizes_are_given_when_asked() {
  install_app --no-icon Work >/dev/null 2>&1
  local d="$HOME/.claude-instances/work"
  /usr/bin/head -c 3000000 /dev/urandom > "$d/desktop/big"
  expect read_status
  [[ "$(json_keys copies.0)" != *dataBytes* ]] || fail_test "the size was given unasked"
  expect_not contains <(status 2>/dev/null) "MB"

  sizes() { status --json --sizes > "$T/status.json" 2>/dev/null }
  expect sizes
  local n=$(json copies.0.dataBytes)
  (( n >= 3000000 && n < 3300000 )) || fail_test "size: $n"
  [[ "$(status --sizes 2>/dev/null)" == *"$d (3."<0-9>" MB)"* ]] || fail_test "not in the text: $(status --sizes 2>/dev/null)"

  # only partly readable: a smaller number would be wrong
  mkdir "$d/code/closed"; chmod 000 "$d/code/closed"
  local ok=0; sizes || ok=1
  [[ "$(json_keys copies.0)" != *dataBytes* ]] || ok=2
  chmod 755 "$d/code/closed"
  expect_eq $ok 0

  rm -rf -- "$d"
  expect sizes
  [[ "$(json_keys copies.0)" != *dataBytes* ]] || fail_test "a missing folder has a size"
}

MAIN_DATA() { print -r -- "$HOME/Library/Application Support/Claude" }

test_S15_the_main_claude_is_told_from_the_copies() {
  install_app --no-icon Work >/dev/null 2>&1
  expect read_status
  expect_eq "$(json claude.app)" "$TOOLS/Claude.app"
  expect_eq "$(json claude.data)" "$(MAIN_DATA)"
  expect_eq "$(json claude.running)" no

  # a copy, and the main one's helper, aren't it
  add_proc 31 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/work/desktop"
  add_proc 32 "/x/Claude Helper.app/Contents/MacOS/Claude Helper" "/x/Claude Helper.app/Contents/MacOS/Claude Helper --type=gpu"
  add_proc 33 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$(MAIN_DATA)2"
  read_status
  expect_eq "$(json claude.running)" no
  expect_eq "$(json copies.0.running)" yes

  add_proc 34 "$(CLAUDE_BIN)" "$(CLAUDE_BIN)"
  read_status
  expect_eq "$(json claude.running)" yes
  print -r -- "34"$'\t'"$(CLAUDE_BIN)"$'\t'"$(CLAUDE_BIN) --user-data-dir=$(MAIN_DATA)" > "$TOOLS/procs"
  read_status
  expect_eq "$(json claude.running)" yes
  expect_eq "$(json copies.0.running)" no
  : > "$TOOLS/ps.fail"
  read_status
  expect_eq "$(json claude.running)" unknown

  mkdir -p "$(MAIN_DATA)"
  /usr/bin/head -c 2000000 /dev/urandom > "$(MAIN_DATA)/big"
  read_status
  [[ "$(json_keys claude)" != *dataBytes* ]] || fail_test "the size was given unasked"
  status --json --sizes > "$T/status.json" 2>/dev/null
  local n=$(json claude.dataBytes)
  (( n >= 2000000 && n < 2300000 )) || fail_test "size: $n"
}

test_S16_open_main_never_opens_a_copy_instead() {
  open_main() { zsh "$ROOT/open-main.sh" "$@" }
  # only a copy runs: a new one is started, and the copy isn't touched
  add_proc 41 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/work/desktop"
  expect open_main 2>/dev/null
  expect_eq "$(<"$TOOLS/tools.log")" "open -n $TOOLS/Claude.app"
  expect_not test -s "$TOOLS/osa.log"

  # it runs too: that process comes forward, and nothing is started
  : > "$TOOLS/tools.log"
  add_proc 42 "$(CLAUDE_BIN)" "$(CLAUDE_BIN)"
  expect open_main 2>/dev/null
  expect_eq "$(<"$TOOLS/tools.log")" ""
  [[ "$(<"$TOOLS/osa.log")" == *" 42" ]] || fail_test "not process 42: $(<"$TOOLS/osa.log")"
  : > "$TOOLS/osa.fail"
  expect_code 1 "Dock" open_main
  expect_eq "$(<"$TOOLS/tools.log")" ""

  : > "$TOOLS/ps.fail"
  expect_code 14 "check" open_main
  rm "$TOOLS/ps.fail" "$TOOLS/Claude.app/Contents/MacOS/Claude"
  : > "$TOOLS/procs"
  expect_code 12 "Claude.app" open_main
  expect_code 2 "" open_main Work
  expect_eq "$(<"$TOOLS/tools.log")" ""
}

test_S17_whether_a_copy_was_signed_in() {
  install_app --no-icon Work >/dev/null 2>&1
  local d=$HOME/.claude-instances/work/desktop id=0a1b2c3d-1111-4222-8333-444455556666 kind
  read_status
  expect_eq "$(json copies.0.signedIn)" no
  # what Claude makes before anyone signs in, and a folder that isn't an account's
  mkdir -p "$d/claude-code-sessions" "$d/local-agent-mode-sessions/skills-plugin" "$d/blob_storage/$id"
  : > "$d/claude-code-sessions/$id"
  read_status
  expect_eq "$(json copies.0.signedIn)" no
  rm "$d/claude-code-sessions/$id"
  for kind in claude-code-sessions local-agent-mode-sessions; do
    mkdir "$d/$kind/$id"
    read_status
    expect_eq "$(json copies.0.signedIn)" yes
    expect_not contains "$T/status.json" "$id"
    expect_not eval '[[ "$(status)" == *$id* ]]'
    rmdir "$d/$kind/$id"
  done
  chmod 000 "$d"
  read_status
  chmod 700 "$d"
  expect_eq "$(json copies.0.signedIn)" unknown
}

test_S18_a_claude_from_before_an_update_must_be_reopened() {
  install_app --no-icon Work >/dev/null 2>&1
  read_status
  expect_eq "$(json claude.reopen) $(json copies.0.reopen)" "false false"
  add_proc 51 "$(CLAUDE_BIN)" "$(CLAUDE_BIN)"
  add_proc 52 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$HOME/.claude-instances/work/desktop"
  read_status
  expect_eq "$(json claude.reopen) $(json copies.0.reopen)" "false false"
  print 52 > "$TOOLS/old"
  read_status
  expect_eq "$(json claude.reopen) $(json copies.0.reopen)" "false true"
  [[ "$(status 2>/dev/null)" == *"Claude Work: running"*"quit and reopen"* ]] || fail_test "the text doesn't say so"
  print 51 > "$TOOLS/old"
  read_status
  expect_eq "$(json claude.reopen) $(json copies.0.reopen)" "true false"
  : > "$TOOLS/lsof.fail"
  read_status
  expect_eq "$(json claude.reopen) $(json copies.0.reopen)" "false false"
}

test_U8_no_option_replaces_the_typed_name() {
  install_app --no-icon Work >/dev/null 2>&1
  local d="$HOME/.claude-instances/work"
  local -a more
  for more in "" "--data $d" "--accept-files-in $d" "--yes" "--no-path-check"; do
    expect_not uninstall_app --delete-data ${(z)more} Work >/dev/null 2>&1 </dev/null
    print -r -- Work | uninstall_app --delete-data ${(z)more} Work >/dev/null 2>&1 && fail_test "a piped name was accepted: $more"
    expect test -d "$d/desktop"
    expect test -e "$(app_of Work)"
  done
}

test_U9_a_program_can_pass_the_typed_name() {
  install_app --no-icon Work >/dev/null 2>&1
  local d="$HOME/.claude-instances/work" typed code
  for typed in work "Work " Wor "" --delete-data '*' "W*"; do
    code=0; uninstall_app --delete-data --typed-name "$typed" -- Work >/dev/null 2>&1 </dev/null || code=$?
    [[ $code == 2 ]] || fail_test "'$typed' gave $code"
    expect test -d "$d/desktop"
    expect test -e "$(app_of Work)"
  done
  # only with --delete-data
  code=0; uninstall_app --typed-name Work Work >/dev/null 2>&1 </dev/null || code=$?
  [[ $code == 2 ]] || fail_test "without --delete-data it gave $code"
  expect test -e "$(app_of Work)"

  # as if typed: the app and its data go, or the data alone once the app is gone
  uninstall_app --delete-data --data "$d" --typed-name Work -- Work >/dev/null </dev/null
  expect_not test -e "$(app_of Work)"
  expect_not test -e "$d"
  install_app --no-icon Work >/dev/null 2>&1
  uninstall_app Work >/dev/null 2>&1
  uninstall_app --delete-data --data "$d" --typed-name Work -- Work >/dev/null </dev/null
  expect_not test -e "$d"

  # a folder that isn't ours is still kept
  mkdir -p "$HOME/.claude-instances/beta/desktop"
  expect_not uninstall_app --delete-data --typed-name Beta -- Beta >/dev/null 2>&1 </dev/null
  expect test -d "$HOME/.claude-instances/beta/desktop"
}

test_U9_a_running_copy_is_still_kept() {
  install_app --no-icon Work >/dev/null 2>&1
  local d="$HOME/.claude-instances/work" code=0
  add_proc 4242 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$d/desktop"
  uninstall_app --delete-data --typed-name Work -- Work >/dev/null 2>&1 </dev/null || code=$?
  [[ $code == 10 ]] || fail_test "it gave $code"
  expect test -d "$d/desktop"
  expect test -e "$(app_of Work)"
}

test_R19_the_downloaded_flag_is_not_passed_on() {
  mkdir "$T/copy"
  cp -R "$ROOT"/{install.sh,router.sh,launcher.zsh,VERSION,lib} "$T/copy/"
  make_secundoh
  xattr -rw com.apple.quarantine '0081;00000000;Test;' "$T/copy"
  expect test -n "$(xattr -p com.apple.quarantine "$T/copy/lib/router.js")"
  : > "$TOOLS/osa.real"
  zsh "$T/copy/install.sh" Work >/dev/null 2>&1
  rm -f -- "$TOOLS/osa.real"
  zsh "$T/copy/router.sh" install >/dev/null 2>&1
  expect test -e "$(app_of Work)/Contents/Resources/AppIcon.icns"
  expect test -e "$(LOGIN_ITEM)"
  local found=$(xattr -r "$HOME" 2>/dev/null | grep com.apple.quarantine)
  expect_eq "$found" ""
}

test_S19_the_base_icon_in_status_and_preview() {
  : > "$TOOLS/osa.real"
  give_claude_an_icon 0000FF
  make_picture "$HOME/p.png" FF0000 FF0000
  install_app --base orange Alpha >/dev/null 2>&1
  install_app --picture "$HOME/p.png" Beta >/dev/null 2>&1
  install_app Gamma >/dev/null 2>&1
  /usr/bin/plutil -remove SCLBase "$(app_of Gamma)/Contents/Info.plist"
  expect read_status
  expect_eq "$(json copies.0.base) $(json copies.1.base) $(json copies.2.base)" "orange picture claude"

  mkdir -p "$T/out"
  expect preview --base orange "$T/out/a.png" >/dev/null 2>&1
  expect preview --picture "$HOME/p.png" "$T/out/b.png" >/dev/null 2>&1
  local seen=(${=$(pixels "$T/out/a.png" 300,300)})
  expect looks_like $seen[1] 0000FF
  seen=(${=$(pixels "$T/out/b.png" 300,300)})
  expect looks_like $seen[1] FF0000
  expect_code 2 "--base" preview --base teal "$T/out/c.png"
  expect_code 1 "picture" preview --picture "$HOME/none.png" "$T/out/c.png"
  expect_not test -e "$T/out/c.png"
}

test_S23_a_claude_update_that_waits() {
  local folder="$HOME/Library/Caches/com.anthropic.claudefordesktop.ShipIt" new
  local shipit="$TOOLS/Claude.app/Contents/Frameworks/Squirrel.framework/Resources/ShipIt"
  # an_app <app> <version> [app ID]
  an_app() {
    mkdir -p "$1/Contents"
    /usr/bin/plutil -create xml1 "$1/Contents/Info.plist"
    /usr/bin/plutil -insert CFBundleShortVersionString -string "$2" "$1/Contents/Info.plist"
    /usr/bin/plutil -insert CFBundleIdentifier -string "${3:-com.anthropic.claudefordesktop}" "$1/Contents/Info.plist"
  }
  # names <address of the app that the updater's file names>
  names() { /usr/bin/plutil -create xml1 "$folder/ShipItState.plist"; /usr/bin/plutil -insert updateBundleURL -string "$1" "$folder/ShipItState.plist" }
  waiting() { expect read_status; expect_eq "$(json claudeUpdate.version)|$(json claudeUpdate.installing)" "$1" }

  an_app "$TOOLS/Claude.app" 20.9.1
  waiting "|no"
  expect_eq "$(json_keys claudeUpdate)" "installing version"

  # as Claude's updater writes it; a number is compared as a number
  new="$folder/update.a b/Claude.app"
  an_app "$new" 20.10.0
  names "file://${folder}/update.a%20b/Claude.app/"
  waiting "20.10.0|no"
  local before=$(snapshot)
  [[ "$(status 2>/dev/null)" == *"update to 20.10.0 is waiting"* ]] || fail_test "the text doesn't say so"
  expect_eq "$(snapshot)" "$before"

  # the installer, but not one of another app
  add_proc 61 "/Applications/Other.app/Contents/Frameworks/Squirrel.framework/Resources/ShipIt" "x"
  waiting "20.10.0|no"
  add_proc 62 "$shipit" "$shipit com.anthropic.claudefordesktop.ShipIt"
  waiting "20.10.0|yes"
  : > "$TOOLS/ps.fail"
  waiting "20.10.0|unknown"
  rm "$TOOLS/ps.fail"; : > "$TOOLS/procs"

  # the same, older or odd version
  local v
  for v in 20.9.1 20.8.99 20.11 beta "" '20.10.0<x>'; do an_app "$new" "$v"; waiting "|no"; done
  # another app, or one in another place
  an_app "$new" 20.10.0 org.example.other
  waiting "|no"
  an_app "$HOME/Elsewhere/Claude.app" 20.10.0
  names "file://$HOME/Elsewhere/Claude.app/"
  waiting "|no"
  names "file://$folder/update.a%20b/../../../../Elsewhere/Claude.app/"
  waiting "|no"
  # the app is gone, as after an update; a damaged file; no version in Claude.app
  names "file://$folder/update.gone/Claude.app/"
  waiting "|no"
  print damaged > "$folder/ShipItState.plist"
  waiting "|no"
  an_app "$new" 20.10.0
  names "file://${folder}/update.a%20b/Claude.app/"
  waiting "20.10.0|no"
  rm "$TOOLS/Claude.app/Contents/Info.plist"
  waiting "|no"
}

test_S24_something_to_copy() {
  expect read_status; expect_eq "$(json claude.setup)" false
  mkdir -p "$HOME/.claude/skills/synced/a" "$HOME/.claude/skills/.trash" "$HOME/.claude/projects" "$HOME/.claude/agents"
  print x > "$HOME/.claude/settings.json"
  expect read_status; expect_eq "$(json claude.setup)" false
  mkdir "$HOME/.claude/skills/mine"
  expect read_status; expect_eq "$(json claude.setup)" true
  rm -r "$HOME/.claude/skills"; print x > "$HOME/.claude/CLAUDE.md"; chmod 000 "$HOME/.claude/CLAUDE.md"
  expect read_status; expect_eq "$(json claude.setup)" true
}
