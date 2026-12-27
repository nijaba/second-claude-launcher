#!/bin/zsh
# Turns on or off the colored borders that SecundOh draws around second Claudes, or says how they are.
# Unofficial: not made or supported by Anthropic. See docs/design.md, "Colored borders".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: ./borders.sh on | off | status

Draws a colored border and a label over the windows of each second Claude made by install.sh, with its name and badge
color. A small helper in SecundOh.app draws them, so that app must be in an Applications folder.

  on        turns them on, now and at each login. Run it again if you moved SecundOh
  off       turns them off, and removes the login item. Do this before you delete SecundOh
  status    says whether they are on
END
}

case ${1:-} in
  on|off|status) (( $# == 1 )) || { usage >&2; exit $E_USAGE } ;;
  '') usage >&2; exit $E_USAGE ;;
  -h|--help) usage; exit 0 ;;
  *) die_with $E_USAGE "Unknown command: $1 (see --help)." ;;
esac

scl_tools
scl_real_home
agent=$(scl_borders_agent)
domain=gui/$UID
helper=SecundOh.app/Contents/Helpers/SecundOhBorders.app/Contents/MacOS/SecundOhBorders

if [[ $1 == status ]]; then
  if ! scl_borders_on; then
    print -r -- "Colored borders are off."
  elif scl_borders_running; then
    print -r -- "Colored borders are on."
  else
    print -r -- "Colored borders are on, but nothing draws them now. Run ./borders.sh on to start them."
  fi
  exit 0
fi

# Only our own login item (D22)
if [[ -e $agent || -L $agent ]]; then
  scl_borders_on || die_with $E_NOT_OURS "$agent wasn't made by borders.sh, so it was left alone."
fi

loaded() { "$LAUNCHCTL" print "$domain/$BORDERS_ID" >/dev/null 2>&1 }
# Waits until launchd has let go of it. Fails if it is still there.
stop() {
  local i
  loaded || return 0
  "$LAUNCHCTL" bootout "$domain/$BORDERS_ID" 2>/dev/null || true
  for i in {1..10}; do
    loaded || return 0
    sleep 0.2
  done
  return 1
}

if [[ $1 == off ]]; then
  stop || die "Couldn't stop the colored borders, so they are still on. Try again."
  /bin/rm -f -- "$agent" || die "The borders are stopped, but $agent couldn't be removed."
  print -r -- "Colored borders are off."
  exit 0
fi

program=
for folder in "$REAL_HOME/Applications" "$SHARED_APPS"; do
  [[ -x $folder/$helper ]] && { program=$folder/$helper; break }
done
[[ -n $program ]] ||
  die_with $E_NO_APP "SecundOh.app isn't in an Applications folder, or is too old. The colored borders need it. Nothing was changed."

stop || die "Couldn't stop the borders that are running. Nothing was changed. Try again."
/bin/mkdir -p -- "${agent:h}" || die "Could not create ${agent:h}."
cat > "$agent" <<END || die "Could not write $agent."
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key><string>$BORDERS_ID</string>
	<key>ProgramArguments</key><array><string>$(scl_xml "$program")</string></array>
	<key>AssociatedBundleIdentifiers</key><array><string>io.github.nijaba.secundoh</string></array>
	<key>RunAtLoad</key><true/>
	<key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
	<key>LimitLoadToSessionType</key><string>Aqua</string>
	<key>ProcessType</key><string>Interactive</string>
</dict>
</plist>
END
if ! "$LAUNCHCTL" bootstrap "$domain" "$agent"; then
  /bin/rm -f -- "$agent"
  die "Couldn't start the colored borders, so they are off. Try again."
fi
print -r -- "Colored borders are on, now and at each login. macOS may say that a background item was added."
if scl_windoh_marks; then
  print -r -- "windOh marks your second Claudes too, so you will see two borders. Turn off Second Claude in windOh's settings, or run ./borders.sh off."
fi
exit 0
