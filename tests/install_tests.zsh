# Tests of install.sh

INSTANCES() { print -r -- "$HOME/.claude-instances" }

nothing_created() {
  [[ -z "$(ls -A "$HOME/Applications")" ]] || fail_test "something was created in ~/Applications" || return 1
  [[ ! -e "$HOME/.claude-instances" ]] || fail_test "~/.claude-instances was created"
}

program_of() { print -r -- "$(app_of "$1")/Contents/MacOS/claude-$2" }

test_I1_install_makes_the_app_and_its_folders() {
  out=$(install_app --no-icon Work 2>&1)
  app=$(app_of Work)
  expect test -x "$(program_of Work work)"
  expect /usr/bin/plutil -lint -s "$app/Contents/Info.plist"
  expect_eq "$(plist_get Work CFBundleIdentifier)" local.second-claude-launcher.work
  expect_eq "$(plist_get Work CFBundleName)" "Claude Work"
  expect_eq "$(plist_get Work CFBundleExecutable)" claude-work
  expect_eq "$(plist_get Work SecondClaudeLauncher)" true
  expect_eq "$(plist_get Work SCLName)" Work
  expect_eq "$(plist_get Work SCLSlug)" work
  expect_eq "$(plist_get Work SCLDataDir)" "$(INSTANCES)/work"
  expect_eq "$(plist_get Work SCLBadge)" C2
  expect_eq "$(plist_get Work SCLColor)" "#009E94"
  expect_eq "$(plist_get Work SCLIcon)" false
  expect test -d "$(INSTANCES)/work/desktop"
  expect test -d "$(INSTANCES)/work/code"
  expect_eq "$(cat "$(INSTANCES)/work/.second-claude-launcher")" "slug=work"
  expect contains "$TOOLS/tools.log" "lsregister -f $app"
  # a first install doesn't restart the Dock
  expect_not contains "$TOOLS/tools.log" "killall"
}

test_I2_names_other_than_letters_and_digits_are_refused() {
  local bad
  for bad in '' 'Big Work' 'Work-2' 'Work_2' 'a"b' "a'b" 'a/b' 'a.b' ' Work' 'Work ' $'Wo\nrk' 'Wörk' 'a$b' \
             '*' 'abcdefghijklmnopqrstuvwxyzabcde'; do
    expect_not install_app --no-icon "$bad" 2>/dev/null || { fail_test "accepted: [$bad]"; return 1 }
    nothing_created
  done
  expect_not install_app --no-icon 2>/dev/null
  expect_not install_app --no-icon One Two 2>/dev/null
  nothing_created
  # and a good name still works, so the refusals above came from the name
  install_app --no-icon Work >/dev/null
}

test_I3_valid_names_keep_their_case() {
  install_app --no-icon MyWork2 >/dev/null
  expect test -x "$(program_of MyWork2 mywork2)"
  expect_eq "$(plist_get MyWork2 CFBundleName)" "Claude MyWork2"
  expect_eq "$(plist_get MyWork2 CFBundleIdentifier)" local.second-claude-launcher.mywork2
  expect test -d "$(INSTANCES)/mywork2/code"
  # 30 characters is the longest allowed
  install_app --no-icon abcdefghijklmnopqrstuvwxyzabcd >/dev/null
}

test_I4_reinstall_updates_the_app_and_keeps_the_data() {
  install_app --no-icon Work >/dev/null
  print -r -- "# stale" >> "$(program_of Work work)"
  print -r -- "my chats" > "$(INSTANCES)/work/desktop/keep.txt"
  print -r -- "my settings" > "$(INSTANCES)/work/code/keep.txt"
  install_app --no-icon Work >/dev/null
  expect_not contains "$(program_of Work work)" "# stale"
  expect_eq "$(cat "$(INSTANCES)/work/desktop/keep.txt")" "my chats"
  expect_eq "$(cat "$(INSTANCES)/work/code/keep.txt")" "my settings"
}

test_I5_an_app_it_did_not_make_is_left_alone() {
  app=$(app_of Work)
  mkdir -p "$app/Contents/MacOS"
  print -r -- '<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleName</key><string>Claude Work</string></dict></plist>' > "$app/Contents/Info.plist"
  print -r -- "theirs" > "$app/Contents/MacOS/claude-work"
  expect_not install_app --no-icon Work 2>/dev/null
  expect_eq "$(cat "$app/Contents/MacOS/claude-work")" theirs
  expect_not test -e "$(INSTANCES)"
  # the refusal came from the app being someone else's: another name installs
  install_app --no-icon Other >/dev/null
}

test_I6_claude_missing_is_refused() {
  rm -rf -- "$TOOLS/Claude.app"
  expect_not install_app --no-icon Work 2>/dev/null
  nothing_created
  # with Claude back, the same install works
  make_fakes
  install_app --no-icon Work >/dev/null
}

test_I7_options_are_respected_and_bad_values_refused() {
  install_app --no-icon --data "$HOME/Other/place" Work >/dev/null
  expect_eq "$(plist_get Work SCLDataDir)" "$HOME/Other/place"
  expect contains "$(program_of Work work)" "$HOME/Other/place/desktop"
  expect test -d "$HOME/Other/place/code"
  expect_not test -e "$(app_of Work)/Contents/Resources/AppIcon.icns"
  expect_not contains "$TOOLS/osa.log" "icon.js"

  # bad values: nothing more is created
  local args
  for args in "--data relative/path" "--data /tmp/elsewhere" "--data $HOME/a/../b" "--data $HOME/a/./b" \
              "--data $HOME/a//b" "--data $HOME/a/" "--data $HOME/a*b" "--data" \
              "--badge TOOLONG" "--badge" "--badge a!" "--badge a-b" "--color teal" "--color #12345" "--color" \
              "--frobnicate"; do
    expect_not install_app --no-icon ${(z)args} Other 2>/dev/null || { fail_test "accepted: $args"; return 1 }
    expect_not test -e "$(app_of Other)"
  done

  # osascript says it drew the icon, but no picture came out: stopped there, with nothing changed
  expect_not install_app Blank 2>"$T/err"
  expect contains "$T/err" "Could not draw the icon"
  expect_not contains "$T/err" "sips"
  expect_not test -e "$(app_of Blank)"

  # the icon: drawn by the real osascript with the badge and color asked for
  : > "$TOOLS/osa.real"
  install_app --badge W --color '#112233' Icon >/dev/null
  expect test -s "$(app_of Icon)/Contents/Resources/AppIcon.icns"
  expect_eq "$(plist_get Icon SCLIcon)" true
  expect contains "$TOOLS/osa.log" "icon.js"
  expect contains "$TOOLS/osa.log" " W "
  expect contains "$TOOLS/osa.log" "#112233"
}

test_I8_reinstall_keeps_the_recorded_choices() {
  install_app --no-icon --badge W --color '#112233' --data "$HOME/Other/place" Work >/dev/null
  install_app Work >/dev/null
  expect_eq "$(plist_get Work SCLDataDir)" "$HOME/Other/place"
  expect_eq "$(plist_get Work SCLBadge)" W
  expect_eq "$(plist_get Work SCLColor)" "#112233"
  expect_eq "$(plist_get Work SCLIcon)" false
  expect_not test -e "$(app_of Work)/Contents/Resources/AppIcon.icns"
  expect_not test -e "$(INSTANCES)/work"

  # options still change them
  install_app --badge X Work >/dev/null 2>&1 || true
  expect_eq "$(plist_get Work SCLBadge)" X
  expect_eq "$(plist_get Work SCLColor)" "#112233"

  # a new folder: says where the old data still is
  out=$(install_app --no-icon --data "$HOME/New/place" Work 2>&1)
  expect_eq "$(plist_get Work SCLDataDir)" "$HOME/New/place"
  [[ $out == *"$HOME/Other/place"* ]] || fail_test "doesn't say where the old data is: $out"
  expect test -d "$HOME/Other/place/desktop"
}

test_I9_same_slug_under_another_name_is_refused() {
  install_app --no-icon Work >/dev/null
  expect_not install_app --no-icon WORK 2>/dev/null
  expect_not install_app --no-icon work 2>/dev/null
  expect_eq "$(plist_get Work SCLName)" Work
  # an app under another file name with the same slug (as on a case-sensitive disk) is found too
  mv "$(app_of Work)" "$HOME/Applications/Renamed.app"
  expect_not install_app --no-icon WoRk 2>/dev/null
  # also with a folder of its own, so it's the name that is refused
  expect_not install_app --no-icon --data "$HOME/Elsewhere" WoRk 2>/dev/null
  expect_not test -e "$(app_of WoRk)"
}

test_I10_every_script_passes_zsh_n() {
  local f
  for f in "$ROOT"/*.sh "$ROOT"/launcher.zsh "$ROOT"/lib/*.zsh "$ROOT"/tests/*.zsh; do
    expect zsh -n "$f"
  done
  install_app --no-icon Work >/dev/null
  expect zsh -n "$(program_of Work work)"
  expect_eq "$(head -1 "$(program_of Work work)")" "#!/bin/zsh"
}

test_I11_data_folders_that_overlap_are_refused() {
  install_app --no-icon --data "$HOME/Shared/work" Work >/dev/null
  local dir
  for dir in "$HOME" "$HOME/.claude" "$HOME/.claude/sub" \
             "$HOME/Library/Application Support/Claude" "$HOME/Library/Application Support/Claude/x" \
             "$HOME/Library/Application Support" "$HOME/Library" \
             "$HOME/Shared/work" "$HOME/Shared/work/desktop" "$HOME/Shared"; do
    expect_not install_app --no-icon --data "$dir" Other 2>/dev/null || { fail_test "accepted: $dir"; return 1 }
    expect_not test -e "$(app_of Other)"
  done
  # a folder whose name only starts the same is not an overlap
  install_app --no-icon --data "$HOME/Shared/workshop" Other >/dev/null
  # and the default instance folder's parent is refused once an instance lives in it
  install_app --no-icon Third >/dev/null
  expect_not install_app --no-icon --data "$(INSTANCES)" Fourth 2>/dev/null

  # compared by inode when the folder exists: another case is the same folder on a disk that ignores case
  mkdir -p "$HOME/.claude" "$HOME/Library/Application Support/Claude"
  for dir in "$HOME/.Claude" "$HOME/.CLAUDE/sub" "$HOME/library/application support/claude" \
             "$HOME/Shared/WORK" "$HOME/shared"; do
    expect_not install_app --no-icon --data "$dir" Other2 2>/dev/null || { fail_test "accepted: $dir"; return 1 }
  done
  # and ignoring case when it doesn't exist (yet, or any more)
  rm -rf -- "$HOME/.claude" "$HOME/Shared/work"
  for dir in "$HOME/.Claude" "$HOME/Shared/Work/x"; do
    expect_not install_app --no-icon --data "$dir" Other2 2>/dev/null || { fail_test "accepted: $dir"; return 1 }
  done
  expect_not test -e "$(app_of Other2)"
}

test_I12_only_folders_it_created_or_found_empty_are_marked() {
  # found empty: marked
  mkdir -p "$HOME/Empty"
  install_app --no-icon --data "$HOME/Empty" Alpha >/dev/null
  expect_eq "$(cat "$HOME/Empty/.second-claude-launcher")" "slug=alpha"

  # has content: refused without a terminal, or with another answer
  mkdir -p "$HOME/Documents"
  print -r -- "important" > "$HOME/Documents/report.txt"
  expect_not install_app --no-icon --data "$HOME/Documents" Beta </dev/null 2>/dev/null
  expect_not test -e "$(app_of Beta)"
  in_terminal no zsh "$ROOT/install.sh" --no-icon --data "$HOME/Documents" Beta >/dev/null || true
  expect_not test -e "$(app_of Beta)"
  # confirmed: used, never marked, and warned that --delete-data won't remove it
  out=$(in_terminal yes zsh "$ROOT/install.sh" --no-icon --data "$HOME/Documents" Beta 2>&1)
  expect test -e "$(app_of Beta)"
  expect_not test -e "$HOME/Documents/.second-claude-launcher"
  expect test -d "$HOME/Documents/desktop"
  [[ $out == *"--delete-data"* ]] || fail_test "no warning that --delete-data won't remove it: $out"
  expect_eq "$(cat "$HOME/Documents/report.txt")" important
  # a reinstall doesn't ask again
  install_app --no-icon Beta </dev/null >/dev/null

  # a marker for another slug: refused
  mkdir -p "$HOME/Taken"
  print -r -- "slug=someone" > "$HOME/Taken/.second-claude-launcher"
  expect_not in_terminal yes zsh "$ROOT/install.sh" --no-icon --data "$HOME/Taken" Gamma >/dev/null
  expect_not test -e "$(app_of Gamma)"

  # a symbolic link, or a folder below one: refused, and its target untouched
  mkdir -p "$HOME/Real"
  ln -s "$HOME/Real" "$HOME/Link"
  expect_not install_app --no-icon --data "$HOME/Link" Delta 2>/dev/null
  expect_not install_app --no-icon --data "$HOME/Link/below" Delta 2>/dev/null
  expect_eq "$(ls -A "$HOME/Real")" ""
  expect_not test -e "$(app_of Delta)"
}

test_I13_a_failed_move_puts_the_old_app_back() {
  install_app --no-icon Work >/dev/null
  print -r -- "# old copy" >> "$(program_of Work work)"
  : > "$TOOLS/mv.fail"
  expect_not install_app --no-icon Work 2>/dev/null
  expect contains "$(program_of Work work)" "# old copy"
  expect test -f "$(app_of Work)/Contents/Info.plist"
  expect_eq "$(ls -A "$HOME/Applications")" "Claude Work.app"
  expect contains "$TOOLS/tools.log" "/new/"
}

test_I14_reinstall_while_running_says_to_quit_and_reopen() {
  install_app --no-icon Work >/dev/null
  add_proc 4242 "$(CLAUDE_BIN)" "$(CLAUDE_BIN) --user-data-dir=$(INSTANCES)/work/desktop"
  out=$(install_app --no-icon Work 2>&1)
  [[ $out == *"Quit Claude Work"*"reopen"* ]] || fail_test "no quit-and-reopen advice: $out"

  : > "$TOOLS/procs"
  out=$(install_app --no-icon Work 2>&1)
  [[ $out != *"Quit Claude Work"* ]] || fail_test "advice given when it isn't running: $out"

  : > "$TOOLS/ps.fail"
  out=$(install_app --no-icon Work 2>&1)
  [[ $out == *"Couldn't check"* ]] || fail_test "doesn't say it couldn't check: $out"
}

test_I15_test_tools_warn_and_a_normal_install_uses_real_paths() {
  out=$(install_app --no-icon Work 2>&1 >/dev/null)
  [[ $out == *"WARNING: SCL_TEST_TOOLS is set"* ]] || fail_test "install doesn't warn: $out"
  out=$(uninstall_app Work 2>&1 >/dev/null)
  [[ $out == *"WARNING: SCL_TEST_TOOLS is set"* ]] || fail_test "uninstall doesn't warn: $out"

  # Without SCL_TEST_TOOLS, the settings install writes into the program are the real system paths only.
  # (A real install would register an app with macOS, so this asks lib/common.zsh for the settings instead.)
  settings=$(env -u SCL_TEST_TOOLS zsh -c 'source "$1/lib/common.zsh" && scl_tools && scl_launcher_settings Work work "$HOME/x"' \
             _ "$ROOT")
  expect_eq "$(print -r -- "$settings" | grep -E '^(PS|OSASCRIPT|CLAUDE)=')" \
"PS=/bin/ps
OSASCRIPT=/usr/bin/osascript
CLAUDE=/Applications/Claude.app/Contents/MacOS/Claude"
  [[ $settings != *"$TOOLS"* && $settings != *SCL_TEST_TOOLS* ]] || fail_test "stand-in paths in: $settings"
  expect_not grep -q SCL_TEST_TOOLS "$ROOT/launcher.zsh" "$ROOT/lib/find.zsh"
}

test_I16_a_home_folder_given_through_a_link_is_resolved() {
  real=$HOME
  ln -s "$real" "$T/homelink"
  HOME=$T/homelink install_app --no-icon Work >/dev/null
  expect test -e "$real/Applications/Claude Work.app"
  expect_eq "$(plist_get Work SCLDataDir)" "$real/.claude-instances/work"
  expect contains "$(program_of Work work)" "$real/.claude-instances/work/desktop"
  expect_not contains "$(program_of Work work)" homelink

  HOME=$T/homelink install_app --no-icon --data "$T/homelink/Other/place" Other >/dev/null
  expect_eq "$(plist_get Other SCLDataDir)" "$real/Other/place"

  # and the launcher, started with either HOME, uses the real folders
  HOME=$T/homelink launch Work work
  expect contains "$TOOLS/claude.log" "--user-data-dir=$real/.claude-instances/work/desktop"
}

test_I17_the_dock_restarts_only_when_the_icon_changed() {
  : > "$TOOLS/osa.real"
  install_app Work >/dev/null
  out=$(install_app Work 2>&1)
  expect_not contains "$TOOLS/tools.log" "killall"
  [[ $out != *Dock* ]] || fail_test "mentions the Dock with the same icon: $out"

  out=$(install_app --badge X Work 2>&1)
  expect contains "$TOOLS/tools.log" "killall Dock"
  [[ $out == *"Restarting the Dock"* ]] || fail_test "doesn't say it restarts the Dock: $out"

  : > "$TOOLS/tools.log"
  out=$(install_app --no-dock-restart --color '#112233' Work 2>&1)
  expect_not contains "$TOOLS/tools.log" "killall"
  [[ $out == *"old icon"* ]] || fail_test "doesn't say the old icon may show: $out"
}

COMMAND() { print -r -- "$HOME/.local/bin/claude-$1" }

# make_claude_code <folder>: a stand-in for Claude Code that records its folder and arguments, and exits with 7
make_claude_code() {
  mkdir -p "$1"
  cat > "$1/claude" <<EOF
#!/bin/zsh
{ print -r -- "\$0"; print -r -- "CLAUDE_CONFIG_DIR=\${CLAUDE_CONFIG_DIR-unset}"; print -rl -- "\$@" } > "$TOOLS/code.log"
exit 7
EOF
  chmod +x "$1/claude"
}

test_I18_install_makes_a_terminal_command() {
  local system=/usr/bin:/bin:/usr/sbin:/sbin code=0
  make_claude_code "$T/bin"
  out=$(PATH=$T/bin:$system install_app --no-icon --data "$HOME/My Data/work" Work 2>&1)
  [[ $out == *claude-work* ]] || fail_test "doesn't mention the command: $out"
  [[ $out == *'.zshrc'* && $out == *'.local/bin'* ]] || fail_test "doesn't say how to put it on the PATH: $out"
  expect_not test -e "$HOME/.zshrc"
  expect_eq "$(plist_get Work SCLCommand)" true
  expect /bin/zsh -n "$(COMMAND work)"

  PATH=$T/bin:$system CLAUDE_CONFIG_DIR=/elsewhere "$(COMMAND work)" -p 'two  words' '' '$x' || code=$?
  expect_eq $code 7
  expect_eq "$(<"$TOOLS/code.log")" "$T/bin/claude
CLAUDE_CONFIG_DIR=$HOME/My Data/work/code
-p
two  words

\$x"

  # the user's own variables reach Claude Code unchanged
  print -r -- '#!/bin/zsh -f
print -r -- "$NAME|$CODE|$OWN"' > "$T/bin/claude"
  out=$(PATH=$T/bin:$system NAME=a CODE=b OWN=c "$(COMMAND work)")
  expect_eq "$out" "a|b|c"

  # not on the PATH: the one in ~/.local/bin
  make_claude_code "$HOME/.local/bin"
  PATH=$system "$(COMMAND work)" || true
  expect_eq "$(head -1 "$TOOLS/code.log")" "$HOME/.local/bin/claude"

  # an update makes it again, also for an app made before there was one, and is silent about a PATH that is fine
  rm -f -- "$(COMMAND work)"
  /usr/libexec/PlistBuddy -c "Delete :SCLCommand" "$(app_of Work)/Contents/Info.plist"
  out=$(PATH=$HOME/.local/bin:$system install_app --no-icon Work 2>&1)
  expect test -x "$(COMMAND work)"
  [[ $out != *'.zshrc'* ]] || fail_test "PATH advice when it is already there: $out"
}

test_I19_the_command_can_be_turned_off() {
  install_app --no-icon --no-command Work >/dev/null
  expect_not test -e "$(COMMAND work)"
  expect_eq "$(plist_get Work SCLCommand)" false
  install_app Work >/dev/null
  expect_not test -e "$(COMMAND work)"
  install_app --command Work >/dev/null
  expect test -x "$(COMMAND work)"
  install_app --no-command Work >/dev/null
  expect_not test -e "$(COMMAND work)"
}

test_I20_a_command_that_is_not_ours_is_left_alone() {
  mkdir -p "$HOME/.local/bin"
  print -r -- "mine" > "$(COMMAND work)"
  out=$(install_app --no-icon Work 2>&1)
  expect test -e "$(app_of Work)"
  expect_eq "$(<"$(COMMAND work)")" mine
  [[ $out == *"$(COMMAND work)"* && $out == *"left alone"* ]] || fail_test "doesn't say it was left alone: $out"
  install_app --no-command Work >/dev/null
  expect_eq "$(<"$(COMMAND work)")" mine

  # a link, even to a file of ours, and a folder
  install_app --no-icon Alpha >/dev/null
  mv "$(COMMAND alpha)" "$HOME/kept"
  before=$(<"$HOME/kept")
  ln -s "$HOME/kept" "$(COMMAND alpha)"
  install_app Alpha >/dev/null 2>&1
  expect test -L "$(COMMAND alpha)"
  expect_eq "$(<"$HOME/kept")" "$before"
  mkdir "$(COMMAND beta)"
  install_app --no-icon Beta >/dev/null 2>&1
  expect_eq "$(ls -A "$(COMMAND beta)")" ""

  # another copy's command
  install_app --no-icon Gamma >/dev/null
  cp "$(COMMAND gamma)" "$(COMMAND delta)"
  install_app --no-icon Delta >/dev/null 2>&1
  expect cmp -s "$(COMMAND gamma)" "$(COMMAND delta)"

  # one elsewhere on the PATH
  mkdir -p "$T/bin"
  print -r -- '#!/bin/zsh' > "$T/bin/claude-eps"
  chmod +x "$T/bin/claude-eps"
  out=$(PATH=$T/bin:$PATH install_app --no-icon Eps 2>&1)
  expect test -e "$(app_of Eps)"
  expect_not test -e "$(COMMAND eps)"
  [[ $out == *"$T/bin/claude-eps"* ]] || fail_test "doesn't name the other command: $out"
}

test_I21_the_command_says_what_is_missing() {
  local system=/usr/bin:/bin:/usr/sbin:/sbin
  install_app --no-icon Work >/dev/null
  out=$(PATH=$system "$(COMMAND work)" 2>&1) && fail_test "no Claude Code, yet it succeeded"
  [[ $out == *"Claude Code"* ]] || fail_test "doesn't say what is missing: $out"

  make_claude_code "$T/bin"
  rm -rf -- "$(INSTANCES)/work"
  out=$(PATH=$T/bin:$system "$(COMMAND work)" 2>&1) && fail_test "no folder, yet it succeeded"
  [[ $out == *"$(INSTANCES)/work/code"* ]] || fail_test "doesn't name the folder: $out"
  expect_not test -e "$(INSTANCES)/work"
  expect_not test -e "$TOOLS/code.log"
}

test_I25_the_base_icon_can_be_chosen() {
  : > "$TOOLS/osa.real"
  give_claude_an_icon 0000FF
  # wide, with a green edge that the crop to a square leaves out
  make_picture "$HOME/my picture.png" FF0000 FFFF00 600 300
  install_app Usual >/dev/null 2>&1
  expect_eq "$(plist_get Usual SCLBase)" claude
  expect_not test -e "$(base_file Usual)"

  install_app --base orange Orange >/dev/null 2>&1
  expect_eq "$(plist_get Orange SCLBase)" orange
  local seen=(${=$(pixels "$(icon_file Orange)" 300,300)})
  expect looks_like $seen[1] 0000FF

  install_app --picture "$HOME/my picture.png" Mine >/dev/null 2>&1
  expect_eq "$(plist_get Mine SCLBase)" picture
  seen=(${=$(pixels "$(icon_file Mine)" 200,400 800,300)})
  expect looks_like $seen[1] FF0000
  expect looks_like $seen[2] FFFF00
  expect_eq $seen[3] inside

  # the last one counts; a path may be relative
  install_app --picture "$HOME/my picture.png" --base orange Last >/dev/null 2>&1
  expect_eq "$(plist_get Last SCLBase)" orange
  ( cd "$HOME" && install_app --base orange --picture "my picture.png" Last2 >/dev/null 2>&1 )
  expect_eq "$(plist_get Last2 SCLBase)" picture

  print -r -- "not a picture" > "$HOME/notes.png"
  local before=$(snapshot_of "$(app_of Mine)")
  expect_code 2 "--base" install_app --base teal Mine
  expect_code 2 "--base" install_app --base
  expect_code 2 "--picture" install_app --picture
  expect_code 1 "nothing.png" install_app --picture "$HOME/nothing.png" Mine
  expect_code 1 "picture" install_app --picture "$HOME/notes.png" Mine
  expect_code 1 "picture" install_app --picture "$HOME" Mine
  expect_eq "$(snapshot_of "$(app_of Mine)")" "$before"
}

test_I26_the_base_icon_is_kept() {
  : > "$TOOLS/osa.real"
  give_claude_an_icon 0000FF
  make_picture "$HOME/plain.png" FF0000 FF0000
  /usr/bin/sips -s format jpeg -s description "taken at home" "$HOME/plain.png" --out "$HOME/pic.jpg" >/dev/null
  expect contains "$HOME/pic.jpg" "taken at home"
  install_app --picture "$HOME/pic.jpg" Work >/dev/null 2>&1
  expect_not contains "$(base_file Work)" "taken at home"
  expect_not contains "$(base_file Work)" pic.jpg
  rm -f -- "$HOME/pic.jpg"
  local kept=$(/usr/bin/cksum < "$(base_file Work)")

  # nothing changed, so the Dock isn't restarted
  : > "$TOOLS/tools.log"
  update >/dev/null 2>&1
  expect_not contains "$TOOLS/tools.log" killall
  install_app --badge X Work >/dev/null 2>&1
  install_app --no-icon Work >/dev/null 2>&1
  install_app --icon Work >/dev/null 2>&1
  expect_eq "$(plist_get Work SCLBase)" picture
  expect_eq "$(/usr/bin/cksum < "$(base_file Work)")" "$kept"
  local seen=(${=$(pixels "$(icon_file Work)" 300,300)})
  expect looks_like $seen[1] FF0000

  # the copy is gone: says so, and changes nothing
  mv "$(base_file Work)" "$T/base.png"
  expect_code 1 "--picture" install_app Work
  mv "$T/base.png" "$(base_file Work)"

  install_app --base orange Work >/dev/null 2>&1
  expect_not test -e "$(base_file Work)"
  install_app Work >/dev/null 2>&1
  expect_eq "$(plist_get Work SCLBase)" orange

  # made before there was a choice
  /usr/bin/plutil -remove SCLBase "$(app_of Work)/Contents/Info.plist"
  install_app Work >/dev/null 2>&1
  expect_eq "$(plist_get Work SCLBase)" claude
}

test_I27_nothing_is_drawn_outside_the_shape() {
  : > "$TOOLS/osa.real"
  make_picture "$HOME/p.png" FF0000 FF0000
  local b seen
  for b in 1 C2 WWW; do
    install_app --picture "$HOME/p.png" --color '#0000FF' --badge $b Work >/dev/null 2>&1
    # the badge is there, in its color, and left of it the picture
    seen=(${=$(pixels "$(icon_file Work)" 696,560 300,300)})
    expect looks_like $seen[1] 0000FF
    expect looks_like $seen[2] FF0000
    expect_eq "$b $seen[3]" "$b inside"
  done
}

test_I28_the_badge_text_can_be_read_on_a_light_color() {
  : > "$TOOLS/osa.real"
  # The disc's middle, which the letter I covers
  local seen
  install_app --badge I --color '#FFFF00' Work >/dev/null 2>&1
  seen=(${=$(pixels "$(icon_file Work)" 696,696)})
  expect looks_like $seen[1] 000000
  install_app --badge I --color '#000080' Work >/dev/null 2>&1
  seen=(${=$(pixels "$(icon_file Work)" 696,696)})
  expect looks_like $seen[1] FFFFFF
}

# make_setup: a main Claude with things to copy and things never to copy
make_setup() {
  local m=$HOME/.claude d
  mkdir -p "$m"/{skills/{mine/scripts,synced/theirs,Other,.trash/gone},rules/more,agents,commands,output-styles,projects/p,sessions,plugins,hooks,later}
  print "instructions XSECRETX" > "$m/CLAUDE.md"
  print "skill XSECRETX" > "$m/skills/mine/SKILL.md"
  print '#!/bin/zsh' > "$m/skills/mine/scripts/go.sh"; chmod 755 "$m/skills/mine/scripts/go.sh"
  print other > "$m/skills/Other/SKILL.md"
  print theirs > "$m/skills/synced/theirs/SKILL.md"
  print x > "$m/skills/.DS_Store"
  print rule > "$m/rules/more/r.md"; print agent > "$m/agents/a b.md"; print command > "$m/commands/c.md"; print style > "$m/output-styles/s.md"
  for d in .claude.json .credentials.json history.jsonl settings.json settings.local.json projects/p/chat.jsonl sessions/1.json plugins/p.json hooks/h.sh later/new; do
    print "never XSECRETX" > "$m/$d"
  done
}
CODE() { print -r -- "$HOME/.claude-instances/work/code" }
files_in() { (cd "$1" && find . -mindepth 1 | sort) }

test_I29_copy_setup_copies_only_the_list() {
  make_setup
  local before=$(snapshot_of "$HOME/.claude") out
  out=$(install_app --no-icon --copy-setup Work 2>&1)
  expect_eq "$(files_in "$(CODE)")" "$(print -rl -- ./CLAUDE.md ./agents './agents/a b.md' ./commands ./commands/c.md ./output-styles \
    ./output-styles/s.md ./rules ./rules/more ./rules/more/r.md ./skills ./skills/Other ./skills/Other/SKILL.md ./skills/mine \
    ./skills/mine/SKILL.md ./skills/mine/scripts ./skills/mine/scripts/go.sh | sort)"
  expect cmp -s "$HOME/.claude/CLAUDE.md" "$(CODE)/CLAUDE.md"
  expect cmp -s "$HOME/.claude/skills/mine/SKILL.md" "$(CODE)/skills/mine/SKILL.md"
  expect test -x "$(CODE)/skills/mine/scripts/go.sh"
  expect_eq "$(snapshot_of "$HOME/.claude")" "$before"
  [[ $out == *"CLAUDE.md, 2 skills, 1 rule, 1 agent, 1 command, 1 output style"* ]] || fail_test "not said: $out"
  [[ $out != *XSECRETX* ]] || fail_test "it shows a file's text"
  # in any capitals, that name is Claude's own
  rm -rf "$HOME/.claude-instances"; mv "$HOME/.claude/skills/synced" "$HOME/.claude/skills/x"; mv "$HOME/.claude/skills/x" "$HOME/.claude/skills/Synced"
  install_app --no-icon --copy-setup Work >/dev/null 2>&1
  expect_eq "$(ls -A "$(CODE)/skills")" $'Other\nmine'
}

test_I30_nothing_is_copied_unasked() {
  make_setup
  install_app --no-icon Work >/dev/null 2>&1
  zsh "$ROOT/update.sh" >/dev/null 2>&1
  expect_eq "$(files_in "$(CODE)")" ""
  # refused, as the folder has files
  mkdir -p "$HOME/mine"; print x > "$HOME/mine/file"
  expect_not install_app --no-icon --copy-setup --data "$HOME/mine" Play >/dev/null 2>&1 </dev/null
  expect_eq "$(files_in "$HOME/mine")" ./file
  # nothing there but what is never copied
  rm -rf "$HOME/.claude"/{CLAUDE.md,rules,agents,commands,output-styles,skills/mine,skills/Other}
  [[ $(install_app --no-icon --copy-setup Work 2>&1) == *"no instructions or skills to copy"* ]] || fail_test "it doesn't say so"
  rm -rf "$HOME/.claude"
  expect install_app --no-icon --copy-setup Work >/dev/null 2>&1
  expect_eq "$(files_in "$(CODE)")" ""
}

test_I31_what_is_there_is_kept() {
  make_setup
  install_app --no-icon Work >/dev/null 2>&1
  mkdir -p "$(CODE)/skills/mine" "$T/outside"
  print own > "$(CODE)/CLAUDE.md"; print own > "$(CODE)/skills/mine/SKILL.md"
  ln -s "$T/outside" "$(CODE)/agents"
  ln -s "$T/outside/none" "$(CODE)/commands"
  local out=$(install_app --no-icon --copy-setup Work 2>&1)
  expect_eq "$(<"$(CODE)/CLAUDE.md")$(<"$(CODE)/skills/mine/SKILL.md")" ownown
  expect_eq "$(ls -A "$(CODE)/skills/mine")" SKILL.md
  expect test -f "$(CODE)/skills/Other/SKILL.md"
  expect test -f "$(CODE)/rules/more/r.md"
  expect_eq "$(ls -A "$T/outside")" ""
  [[ $out == *"Kept what was already there: CLAUDE.md, skills/mine, agents, commands."* ]] || fail_test "not said well: $out"
  local n
  for n in CLAUDE.md skills/mine agents commands; do [[ $out == *Kept*"$n"* ]] || { fail_test "$n isn't named: $out"; return 1 }; done
  # again: all is there, so not even the folder's date changes
  touch -t 202601010000 "$(CODE)"
  local before=$(snapshot_of "$(CODE)")
  install_app --no-icon --copy-setup Work >/dev/null 2>&1
  expect_eq "$(snapshot_of "$(CODE)")" "$before"
  # the Code folder itself is a link
  rm -rf "$(CODE)"; ln -s "$T/outside" "$(CODE)"
  install_app --no-icon --copy-setup Work >/dev/null 2>&1
  expect_eq "$(ls -A "$T/outside")" ""
}

test_I32_links_lead_to_the_same_place() {
  make_setup
  mkdir -p "$HOME/dot/skills/far" "$HOME/dot/agents"
  print far > "$HOME/dot/skills/far/SKILL.md"; print one > "$HOME/dot/agents/one.md"; print shared > "$HOME/dot/shared.md"
  ln -s ../../dot/skills/far "$HOME/.claude/skills/far"
  ln -s SKILL.md "$HOME/.claude/skills/mine/inside.md"
  ln -s ../../../dot/shared.md "$HOME/.claude/skills/mine/out.md"
  rm -r "$HOME/.claude/agents"; ln -s ../dot/agents "$HOME/.claude/agents"
  local out=$(install_app --no-icon --copy-setup Work 2>&1) c=$(CODE)
  expect test -L "$c/skills/far"
  expect_eq "$(<"$c/skills/far/SKILL.md")" far
  expect_eq "$(readlink "$c/skills/mine/inside.md")" SKILL.md
  expect test -L "$c/skills/mine/out.md"
  expect_eq "$(<"$c/skills/mine/out.md")" shared
  expect_not test -L "$c/agents"
  expect_not test -L "$c/agents/one.md"
  expect_eq "$(<"$c/agents/one.md")" one
  [[ $out == *link*"skills/far"* && $out == *link*"skills/mine"* && $out != *link*"skills/Other"* ]] || fail_test "links aren't named: $out"
}

test_I33_a_problem_with_one_is_told() {
  make_setup
  chmod 000 "$HOME/.claude/skills/mine/scripts/go.sh"
  print "see @notes.md, @rules/more/r.md, @none.md and a@b.c" >> "$HOME/.claude/CLAUDE.md"
  print x > "$HOME/.claude/notes.md"
  local out code=0
  out=$(install_app --no-icon --copy-setup Work 2>&1) || code=$?
  expect_eq $code 0
  expect test -d "$(app_of Work)"
  expect_not test -e "$(CODE)/skills/mine"
  expect test -f "$(CODE)/skills/Other/SKILL.md"
  expect_eq "$(cd "$(CODE)" && find . -mindepth 1 -name '.*')" ""
  [[ $out == *"ould not copy"*"skills/mine"* ]] || fail_test "it isn't named: $out"
  [[ $out == *"CLAUDE.md loads"* && $out != *notes.md* ]] || fail_test "the file it loads isn't told: $out"
  # nothing missing: nothing said
  rm -rf "$HOME/.claude-instances" "$HOME/.claude/notes.md"
  [[ $(install_app --no-icon --copy-setup Work 2>&1) != *"CLAUDE.md loads"* ]] || fail_test "it says so for nothing"
}
