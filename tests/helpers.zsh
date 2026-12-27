# Test helpers. setup_env runs in each test's own subshell.

setup_env() {
  # T, the test's own temporary folder, is made and removed by run.zsh
  export HOME=$T/home
  # not the user's own: a command they installed, such as claude-work, must not count
  export PATH=/usr/bin:/bin:/usr/sbin:/sbin
  mkdir -p "$HOME/Applications"
  TOOLS=$T/tools
  mkdir -p "$TOOLS"
  export SCL_TEST_TOOLS=$TOOLS
  : > "$TOOLS/procs"
  make_fakes
}

make_fakes() {
  # Claude: records its arguments and CLAUDE_CONFIG_DIR
  mkdir -p "$TOOLS/Claude.app/Contents/MacOS"
  cat > "$TOOLS/Claude.app/Contents/MacOS/Claude" <<EOF
#!/bin/zsh
{ print -r -- "CLAUDE_CONFIG_DIR=\${CLAUDE_CONFIG_DIR-unset}"; print -rl -- "\$@" } > "$TOOLS/claude.log"
EOF
  # ps: reads the process table in procs, one "pid<TAB>program<TAB>command line" per line
  cat > "$TOOLS/ps" <<'EOF'
#!/bin/zsh
dir=${0:A:h}
[[ -f $dir/ps.fail ]] && exit 1
if [[ " $* " == *" -p "* ]]; then
  want=${@[-1]}
  # like the real one, it fails only if there's no such process
  while IFS=$'\t' read -r pid comm cmd; do [[ $pid == $want ]] && { print -r -- "$cmd"; exit 0 }; done < "$dir/procs"
  exit 1
else
  while IFS=$'\t' read -r pid comm cmd; do printf '%5s %s\n' "$pid" "$comm"; done < "$dir/procs"
fi
EOF
  # osascript: logs its arguments and any script read from stdin; osa.fail makes it fail; osa.real runs the real one
  cat > "$TOOLS/osascript" <<'EOF'
#!/bin/zsh
dir=${0:A:h}
print -r -- "ARGS: $*" >> "$dir/osa.log"
[[ -f $dir/osa.real ]] && exec /usr/bin/osascript "$@"
# router.js: which app has claude:// is kept in the file scheme; scheme.stuck makes a change do nothing
if [[ " $* " == *"/router.js get "* ]]; then cat "$dir/scheme"; exit; fi
if [[ " $* " == *"/router.js set "* ]]; then
  print -r -- "scheme set ${@[-1]}" >> "$dir/tools.log"
  [[ -f $dir/scheme.stuck ]] || print -r -- "${@[-1]}" > "$dir/scheme"
  exit 0
fi
[[ " $* " == *" - "* ]] && cat >> "$dir/osa.log"
[[ -f $dir/osa.fail ]] && exit 1
exit 0
EOF
  local tool
  for tool in lsregister killall open defaults; do
    print -r -- '#!/bin/zsh
print -r -- "'$tool' $*" >> "${0:A:h}/tools.log"' > "$TOOLS/$tool"
  done
  print -r -- com.anthropic.claudefordesktop > "$TOOLS/scheme"
  # lsof: a process runs the program file that is in Claude.app, unless its ID is in the file old; lsof.fail makes it fail
  cat > "$TOOLS/lsof" <<'EOF4'
#!/bin/zsh
dir=${0:A:h}
[[ -f $dir/lsof.fail ]] && exit 1
pid=${@[(r)<->]}
print -r -- "p$pid"
grep -qx -- "$pid" "$dir/old" 2>/dev/null && print i1 || print "i$(/usr/bin/stat -f %i "$dir/Claude.app/Contents/MacOS/Claude")"
print i2
EOF4
  # launchctl: the file agent is there while SecundOh's login item is loaded, agent.old while the earlier router's is.
  # launchctl.fail makes loading fail. SecundOh ends by itself once its login item is gone, unless window.open is there.
  cat > "$TOOLS/launchctl" <<'EOF3'
#!/bin/zsh
dir=${0:A:h}
[[ $1 == print ]] || print -r -- "launchctl $*" >> "$dir/tools.log"
agent=agent
[[ $* == *link-router* ]] && agent=agent.old
case $1 in
  bootstrap) [[ -f $dir/launchctl.fail ]] && exit 5; : > "$dir/$agent" ;;
  bootout) [[ -f $dir/$agent ]] || exit 3; [[ -f $dir/bootout.fail ]] && exit 5; rm -f "${dir:?}/${agent:?}" ;;
  kickstart) [[ -f $dir/$agent ]] || exit 113; : > "$dir/$agent" ;;
  print) [[ -f $dir/$agent ]] || exit 113
    state=${$(cat "$dir/$agent"):-running}
    [[ $agent == agent && ! -f $dir/window.open ]] &&
      [[ ! -f $HOME/Library/LaunchAgents/local.second-claude-launcher.secundoh-background.plist ]] && state="not running"
    print "	state = $state" ;;
esac
exit 0
EOF3
  # mv: the real one, except that with mv.fail it refuses to move the newly built app into place
  cat > "$TOOLS/mv" <<'EOF2'
#!/bin/zsh
dir=${0:A:h}
print -r -- "mv $*" >> "$dir/tools.log"
[[ -f $dir/mv.update.fail && " $* " == *"/.SecundOh.new "* ]] && exit 1
[[ -f $dir/mv.fail && " $* " == *"/new/"* ]] && { print -u2 "mv: stand-in failure"; exit 1 }
exec /bin/mv "$@"
EOF2
  # curl gives github.json; git clone copies the folder release; each fails with its .fail file. xcrun only says that Xcode is there.
  cat > "$TOOLS/curl" <<'EOF5'
#!/bin/zsh
dir=${0:A:h}
print -r -- "curl $*" >> "$dir/tools.log"
[[ -f $dir/curl.fail ]] && exit 6
cat "$dir/github.json"
EOF5
  cat > "$TOOLS/git" <<'EOF6'
#!/bin/zsh
dir=${0:A:h}
print -r -- "git $*" >> "$dir/tools.log"
[[ -f $dir/git.fail ]] && { print -u2 "fatal: stand-in failure"; exit 128 }
[[ " $* " == *" clone "* ]] && cp -R "$dir/release" "${@[-1]}"
EOF6
  print -r -- '#!/bin/zsh
[[ ! -f ${0:A:h}/xcrun.fail ]]' > "$TOOLS/xcrun"
  chmod +x "$TOOLS"/curl "$TOOLS"/git "$TOOLS"/xcrun "$TOOLS"/defaults "$TOOLS"/lsof "$TOOLS"/mv "$TOOLS"/ps "$TOOLS"/osascript "$TOOLS"/lsregister "$TOOLS"/killall "$TOOLS"/open "$TOOLS"/launchctl "$TOOLS/Claude.app/Contents/MacOS/Claude"
}

SECUNDOH_ID=io.github.nijaba.secundoh
LOGIN_ITEM() { print -r -- "$HOME/Library/LaunchAgents/local.second-claude-launcher.secundoh-background.plist" }
# What the login item starts, without the program: "--background" and what is on
background() {
  local i=1 a all=()
  while a=$(/usr/bin/plutil -extract ProgramArguments.$i raw -o - "$(LOGIN_ITEM)" 2>/dev/null); do all+=$a; (( ++i )); done
  print -r -- "$all"
}
login_get() { /usr/libexec/PlistBuddy -c "Print :$1" "$(LOGIN_ITEM)" }
# make_secundoh [Applications folder]: a stand-in for the installed app
make_secundoh() {
  local a="${1:-$HOME/Applications}/SecundOh.app"
  mkdir -p "$a/Contents/MacOS"
  print '#!/bin/zsh' > "$a/Contents/MacOS/SecundOh"; chmod 755 "$a/Contents/MacOS/SecundOh"
  /usr/bin/plutil -create xml1 "$a/Contents/Info.plist"
  /usr/bin/plutil -insert CFBundleIdentifier -string $SECUNDOH_ID "$a/Contents/Info.plist"
  /usr/bin/plutil -insert CFBundleShortVersionString -string "$(<"$ROOT/VERSION")" "$a/Contents/Info.plist"
  /usr/bin/plutil -insert SCLBackground -bool true "$a/Contents/Info.plist"
}

# add_proc <pid> <program path> <command line>
add_proc() { print -r -- "$1"$'\t'"$2"$'\t'"$3" >> "$TOOLS/procs" }

CLAUDE_BIN() { print -r -- "$TOOLS/Claude.app/Contents/MacOS/Claude" }

install_app() { zsh "$ROOT/install.sh" "$@" }
uninstall_app() { zsh "$ROOT/uninstall.sh" "$@" }
app_of() { print -r -- "$HOME/Applications/Claude $1.app" }
launch() { "$(app_of "$1")/Contents/MacOS/claude-$2" }
plist_get() { /usr/libexec/PlistBuddy -c "Print :$2" "$(app_of "$1")/Contents/Info.plist" }

fail_test() { print -r -- "  $*"; return 1 }
expect() { "$@" || fail_test "expected: $*" }
expect_not() { ! "$@" || fail_test "expected not: $*" }
expect_eq() { [[ $1 == $2 ]] || fail_test "expected '$2', got '$1'" }
contains() { grep -qF -- "$2" "$1" 2>/dev/null }
# in_terminal <answer> <command...>: runs it in a pseudo-terminal and types the answer at its "Type ...: " prompt
in_terminal() { SCL_ANSWER=$1 /usr/bin/expect -f "$ROOT/tests/answer.exp" -- "${@:2}" </dev/null }

# make_picture <file> <left color> <right color> [width height]: a picture whose left and right halves differ
make_picture() {
  /usr/bin/osascript -l JavaScript - "$@" <<'EOJ' >/dev/null
ObjC.import("AppKit")
function run([file, left, right, w = "300", h = "300"]) {
  const W = Number(w), H = Number(h)
  const map = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
    null, W, H, 8, 4, true, false, $.NSDeviceRGBColorSpace, 0, 0)
  $.NSGraphicsContext.setCurrentContext($.NSGraphicsContext.graphicsContextWithBitmapImageRep(map))
  const part = (c, i) => parseInt(c.slice(i, i + 2), 16) / 255
  for (const [c, x] of [[left, 0], [right, W / 2]]) {
    $.NSColor.colorWithDeviceRedGreenBlueAlpha(part(c, 0), part(c, 2), part(c, 4), 1).setFill
    $.NSRectFill($.NSMakeRect(x, 0, W / 2, H))
  }
  map.representationUsingTypeProperties(4, $.NSDictionary.dictionary).writeToFileAtomically(file, true)
}
EOJ
}
pixels() { /usr/bin/osascript -l JavaScript "$ROOT/tests/pixels.js" "$@" }
# looks_like <color> <color>: the same but for what a color profile changes
looks_like() {
  [[ "$1 $2" =~ '^[0-9A-F]{6} [0-9A-F]{6}$' ]] || return 1
  local i a b
  for i in 1 3 5; do a=$(( 16#${1[i,i+1]} )) b=$(( 16#${2[i,i+1]} )); (( a - b <= 40 && b - a <= 40 )) || return 1; done
}
# Gives the stand-in Claude.app an icon file, as the real one has
give_claude_an_icon() {
  local c=$TOOLS/Claude.app/Contents
  mkdir -p "$c/Resources" "$T/c.iconset"
  make_picture "$T/c.iconset/icon_512x512@2x.png" "$1" "$1" 1024 1024
  /usr/bin/iconutil -c icns "$T/c.iconset" -o "$c/Resources/some.icns"
  [[ -f $c/Info.plist ]] || /usr/bin/plutil -create xml1 "$c/Info.plist"
  /usr/bin/plutil -replace CFBundleIconFile -string some.icns "$c/Info.plist"
}
icon_file() { print -r -- "$(app_of "$1")/Contents/Resources/AppIcon.icns" }
base_file() { print -r -- "$(app_of "$1")/Contents/Resources/Base.png" }
snapshot_of() { (cd "$1" && find . -exec stat -f '%N %z %i %m' {} + | sort) }
