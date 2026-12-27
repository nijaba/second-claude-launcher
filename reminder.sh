#!/bin/zsh
# Turns on or off the reminder that says which Claudes to reopen after a Claude update. It is a login item that starts
# SecundOh for one check when Claude.app changes. Unofficial: not made or supported by Anthropic. See docs/design.md, D57.
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: ./reminder.sh on <SecundOh.app> | off

  on     after each Claude update, that SecundOh checks which Claudes still run the old version, and a notification names
         them. Allow SecundOh's notifications first: its switch in the app asks for that
  off    removes the reminder
END
}

case ${1:-} in
  on) (( $# == 2 )) && [[ -n $2 ]] || { usage >&2; exit $E_USAGE } ;;
  off) (( $# == 1 )) || { usage >&2; exit $E_USAGE } ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit $E_USAGE ;;
esac

scl_tools
scl_real_home
agent=$(scl_reminder_agent) domain=gui/$UID
if [[ -e $agent || -L $agent ]]; then
  scl_is_reminder || die_with $E_NOT_OURS "$agent wasn't made by reminder.sh, so it was left alone."
fi

loaded() { "$LAUNCHCTL" print "$domain/$REMINDER_ID" >/dev/null 2>&1 }
unload() {
  local i
  loaded || return 0
  "$LAUNCHCTL" bootout "$domain/$REMINDER_ID" 2>/dev/null
  for i in {1..25}; do loaded || return 0; sleep 0.2; done
  return 1
}

if [[ $1 == off ]]; then
  if scl_is_reminder; then
    unload || die "Couldn't stop the reminder, so nothing was removed. Try again."
    /bin/rm -f -- "$agent" || die "Could not remove $agent."
  fi
  print -r -- "The reminder is off."
  exit 0
fi

app=${2:a} program=${2:a}/Contents/MacOS/SecundOh
[[ -x $program && $(scl_plist_get "$app" CFBundleIdentifier) == io.github.nijaba.secundoh ]] ||
  die_with $E_NOT_OURS "$app isn't SecundOh, so nothing was changed."

/bin/mkdir -p -- "${agent:h}" || die "Could not create ${agent:h}."
new=$(/usr/bin/mktemp "${TMPDIR:-/tmp}/secundoh-reminder.XXXXXX") || die "Could not write a temporary file."
trap '/bin/rm -f -- "$new"' EXIT
trap 'exit 1' INT TERM HUP
# Without KeepAlive or an interval: it runs at login and when Claude.app is replaced, then ends
cat > "$new" <<EOF || die "Could not write the login item."
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key><string>$REMINDER_ID</string>
	<key>ProgramArguments</key><array><string>$(scl_xml "$program")</string><string>--remind</string></array>
	<key>AssociatedBundleIdentifiers</key><array><string>io.github.nijaba.secundoh</string></array>
	<key>WatchPaths</key><array><string>$(scl_xml "$CLAUDE_APP")/Contents/Info.plist</string></array>
	<key>LimitLoadToSessionType</key><string>Aqua</string>
</dict>
</plist>
EOF
unload || die "Couldn't stop the earlier reminder. Nothing was changed."
/bin/cp -- "$new" "$agent" || die "Could not write $agent."
if ! "$LAUNCHCTL" bootstrap "$domain" "$agent"; then
  /bin/rm -f -- "$agent"
  die "macOS didn't start the reminder, so it is off."
fi
print -r -- "The reminder is on. macOS may say that a background item was added."
exit 0
