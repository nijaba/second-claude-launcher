# Test helpers. setup_env runs in each test's own subshell.

setup_env() {
  # T, the test's own temporary folder, is made and removed by run.zsh
  export HOME=$T/home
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
  while IFS=$'\t' read -r pid comm cmd; do [[ $pid == $want ]] && print -r -- "$cmd"; done < "$dir/procs"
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
[[ " $* " == *" - "* ]] && cat >> "$dir/osa.log"
[[ -f $dir/osa.fail ]] && exit 1
exit 0
EOF
  local tool
  for tool in lsregister killall; do
    print -r -- '#!/bin/zsh
print -r -- "'$tool' $*" >> "${0:A:h}/tools.log"' > "$TOOLS/$tool"
  done
  # mv: the real one, except that with mv.fail it refuses to move the newly built app into place
  cat > "$TOOLS/mv" <<'EOF2'
#!/bin/zsh
dir=${0:A:h}
print -r -- "mv $*" >> "$dir/tools.log"
[[ -f $dir/mv.fail && " $* " == *"/new/"* ]] && { print -u2 "mv: stand-in failure"; exit 1 }
exec /bin/mv "$@"
EOF2
  chmod +x "$TOOLS"/mv "$TOOLS"/ps "$TOOLS"/osascript "$TOOLS"/lsregister "$TOOLS"/killall "$TOOLS/Claude.app/Contents/MacOS/Claude"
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
