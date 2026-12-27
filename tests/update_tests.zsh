# SecundOh's own updates: self-update.sh (docs/design.md, "SecundOh's own updates")

NEXT=99.1.0
# The installed SecundOh, with the real scripts in it, and what GitHub would give
set_up_release() {
  make_secundoh
  APP=$HOME/Applications/SecundOh.app
  IN_APP=$APP/Contents/Resources/scripts
  mkdir -p "$IN_APP"
  cp -R "$ROOT/lib" "$ROOT/VERSION" "$ROOT/self-update.sh" "$IN_APP/"
  STAGE=$HOME/Library/Caches/$SECUNDOH_ID/update
  # what a release holds: its version, and a build.zsh that makes an app of that version
  local r=$TOOLS/release
  mkdir -p "$r/app"
  print -r -- $NEXT > "$r/VERSION"
  cat > "$r/app/build.zsh" <<'EOB'
#!/bin/zsh
[[ $1 == --for-update && $# == 2 ]] || { print -u2 "usage"; exit 1 }
root=${0:A:h:h}
[[ -f $root/broken ]] && { print -u2 -r -- "a very long line of the compiler"; print -u2 -r -- "build: it broke."; exit 1 }
a=$2/SecundOh.app
mkdir -p "$a/Contents/MacOS" "$a/Contents/Resources/scripts"
cp /usr/bin/true "$a/Contents/MacOS/SecundOh"
cp -R "$SCL_ROOT/lib" "$SCL_ROOT/self-update.sh" "$root/VERSION" "$a/Contents/Resources/scripts/"
plutil -create xml1 "$a/Contents/Info.plist"
plutil -insert CFBundleIdentifier -string ${"$(cat "$root/id" 2>/dev/null)":-io.github.nijaba.secundoh} "$a/Contents/Info.plist"
plutil -insert CFBundleExecutable -string SecundOh "$a/Contents/Info.plist"
plutil -insert CFBundleShortVersionString -string "$(<"$root/VERSION")" "$a/Contents/Info.plist"
codesign --force --sign - "$a" 2>/dev/null
EOB
  export SCL_ROOT=$ROOT
  release_is v$NEXT
}
release_is() { print -r -- "{\"tag_name\":\"$1\",\"name\":\"x\"}" > "$TOOLS/github.json" }
# another process, not a job of the test's own shell: with one, a failed check was seen to pass
other_process() { print -r -- "$(sleep $1 >/dev/null 2>&1 & print -r -- $!)" }
update_self() { zsh -f "$IN_APP/self-update.sh" "$@" }
version_of() { /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$1/Contents/Info.plist" }
snapshot() { (cd "$HOME" && find . -type f -exec stat -f '%N %z %m' {} + | sort) }

test_V1_check_says_only_a_newer_release() {
  set_up_release
  local before=$(snapshot) t
  expect_eq "$(update_self check 2>&1 | grep -v WARNING)" $NEXT
  expect_eq "$(snapshot)" "$before"
  # one request, to the fixed address, with nothing of this Mac in it
  expect_eq "$(grep -c '^curl ' "$TOOLS/tools.log")" 1
  contains "$TOOLS/tools.log" https://api.github.com/repos/nijaba/secundoh/releases/latest
  expect_not contains "$TOOLS/tools.log" "$HOME"
  expect_not contains "$TOOLS/tools.log" "$(<"$ROOT/VERSION")"
  for t in "v$(<"$ROOT/VERSION")" v0.0.1; do
    release_is $t
    expect_eq "$(update_self check 2>/dev/null)" ""
  done
}

test_V2_check_that_fails_says_so() {
  set_up_release
  local out t
  for t in 'v99.1' 'v1.0.0-rc1' '../../x' 'v99.1.0; ls'; do
    release_is $t
    expect_code_of 1 update_self check
  done
  print -r -- 'not json' > "$TOOLS/github.json"
  out=$(update_self check 2>&1) && fail_test "accepted junk"
  : > "$TOOLS/curl.fail"
  out=$(update_self check 2>&1) && fail_test "accepted no answer"
  [[ $out == *GitHub* ]] || fail_test "doesn't say what it couldn't reach: $out"
}

test_V3_get_builds_the_release_apart() {
  set_up_release
  local before=$(cd "$HOME/Applications" && find . -type f -exec stat -f '%N %z %m' {} + | sort)
  update_self get $NEXT >/dev/null 2>&1 || fail_test "get failed"
  expect_eq "$(version_of "$STAGE/app/SecundOh.app")" $NEXT
  # exactly that release, from the project's own address
  contains "$TOOLS/tools.log" "--branch v$NEXT"
  contains "$TOOLS/tools.log" " https://github.com/nijaba/secundoh.git "
  # what is installed isn't touched yet, and the source is gone
  expect_eq "$(cd "$HOME/Applications" && find . -type f -exec stat -f '%N %z %m' {} + | sort)" "$before"
  expect_eq "$(ls "$STAGE")" app
}

test_V4_get_refuses_what_it_cannot_trust() {
  set_up_release
  local out r=$TOOLS/release t
  for t in "" 99.1 'v99.1.0' '99.1.0/../x' --help2; do expect_code_of 2 update_self get "$t"; done
  expect_code_of 1 update_self get "$(<"$ROOT/VERSION")"    # not newer
  expect_not contains "$TOOLS/tools.log" "git "
  print 98.0.0 > "$r/VERSION"                                # not what it says it is
  expect_code_of 1 update_self get $NEXT
  print $NEXT > "$r/VERSION"
  print com.example.other > "$r/id"
  expect_code_of 1 update_self get $NEXT
  rm "$r/id"; : > "$r/broken"
  out=$(update_self get $NEXT 2>&1) && fail_test "kept a broken build"
  [[ $out == *"it broke"* && $out != *"long line"* ]] || fail_test "doesn't say why, or says too much: $out"
  rm "$r/broken"; : > "$TOOLS/git.fail"
  expect_code_of 1 update_self get $NEXT
  rm "$TOOLS/git.fail"; : > "$TOOLS/xcrun.fail"
  out=$(update_self get $NEXT 2>&1) && fail_test "went on without Xcode"
  [[ $out == *Xcode* ]] || fail_test "doesn't name Xcode: $out"
  expect_not test -e "$STAGE/app/SecundOh.app"
  expect_eq "$(version_of "$APP")" "$(<"$ROOT/VERSION")"
}

expect_code_of() { local want=$1 got=0; shift; "$@" >/dev/null 2>&1 || got=$?; [[ $got == $want ]] || fail_test "expected exit code $want, got $got: $*" }
swap() { zsh -f "$STAGE/app/SecundOh.app/Contents/Resources/scripts/self-update.sh" swap "$@" }

test_V5_swap_waits_then_replaces_and_reopens() {
  set_up_release
  update_self get $NEXT >/dev/null 2>&1
  : > "$TOOLS/agent"    # it has a login item
  local pid=$(other_process 1)
  swap $pid "$APP" >/dev/null 2>&1 || fail_test "swap failed"
  kill -0 $pid 2>/dev/null && fail_test "didn't wait"
  expect_eq "$(version_of "$APP")" $NEXT
  expect_eq "$(ls -A "$HOME/Applications")" SecundOh.app
  expect_not test -e "$STAGE"
  contains "$TOOLS/tools.log" "defaults write $SECUNDOH_ID updatedTo -string $NEXT"
  contains "$TOOLS/tools.log" "launchctl kickstart -k"
  contains "$TOOLS/tools.log" "open $APP"
}

test_V6_a_swap_that_fails_leaves_the_old_one_and_reopens_it() {
  set_up_release
  local old=$(<"$ROOT/VERSION") out
  update_self get $NEXT >/dev/null 2>&1
  # it doesn't quit
  local pid=$(other_process 30)
  swap $pid "$APP" >/dev/null 2>&1 && fail_test "replaced one that runs"
  kill $pid
  expect_eq "$(version_of "$APP")" $old
  contains "$TOOLS/tools.log" "defaults write $SECUNDOH_ID updateProblem -string"
  # it can't be moved into place
  update_self get $NEXT >/dev/null 2>&1
  : > "$TOOLS/mv.update.fail"; : > "$TOOLS/tools.log"
  swap 999999 "$APP" >/dev/null 2>&1 && fail_test "says it worked"
  expect_eq "$(version_of "$APP")" $old
  expect_eq "$(ls -A "$HOME/Applications")" SecundOh.app
  contains "$TOOLS/tools.log" "open $APP"
  rm "$TOOLS/mv.update.fail"
  # another app, a link, or another place: left alone
  update_self get $NEXT >/dev/null 2>&1
  /usr/bin/plutil -replace CFBundleIdentifier -string com.example.other "$APP/Contents/Info.plist"
  swap 999999 "$APP" >/dev/null 2>&1 && fail_test "replaced another app"
  expect_eq "$(version_of "$APP")" $old
  mv "$APP" "$HOME/Real.app"; ln -s "$HOME/Real.app" "$APP"
  swap 999999 "$APP" >/dev/null 2>&1 && fail_test "replaced a link"
  expect test -L "$APP"
  swap 999999 "$HOME/Real.app" >/dev/null 2>&1 && fail_test "replaced an app elsewhere"
  expect test -d "$HOME/Real.app"
}

test_V7_start_leaves_the_swap_on_its_own() {
  set_up_release
  expect_code_of 1 update_self start $$    # nothing was got
  update_self get $NEXT >/dev/null 2>&1
  local pid=$(other_process 2) i
  # it returns while the old one still runs, as the app must quit after it
  update_self start $pid >/dev/null 2>&1 || fail_test "start failed"
  kill -0 $pid 2>/dev/null || fail_test "waited for the app"
  for i in {1..60}; do [[ $(version_of "$APP" 2>/dev/null) == $NEXT ]] && break; sleep 0.2; done
  expect_eq "$(version_of "$APP")" $NEXT
}
